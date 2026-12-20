using System.Text.Json;
using System.Text.Json.Serialization;

namespace SelectEnglish;

internal enum FavoriteMatch : byte { None, Source, Translation, Explanation, Vocabulary, Expressions }

public sealed record Favorite(Guid Id, DateTimeOffset Saved, string Source, Analysis Result)
{
    public override string ToString() => nameof(Favorite);

    // Match all v1 fields. DateTimeOffset equality ignores offsets and record
    // equality alone compares arrays by reference. Never normalize saved text.
    internal bool SameSnapshot(Favorite other) =>
        Id == other.Id && Saved.EqualsExact(other.Saved) && Source == other.Source &&
        other.Result is { Vocabulary: not null, Expressions: not null } answer &&
        Result.Translation == answer.Translation && Result.SentenceExplanation == answer.SentenceExplanation &&
        Result.Vocabulary.AsSpan().SequenceEqual(answer.Vocabulary) &&
        Result.Expressions.AsSpan().SequenceEqual(answer.Expressions);

    public bool Matches(string query) => FirstMatch(query, default) != FavoriteMatch.None;

    internal FavoriteMatch FirstMatch(string query, CancellationToken token)
    {
        token.ThrowIfCancellationRequested();
        bool Hit(string value) => value.Contains(query, StringComparison.OrdinalIgnoreCase);
        if (Hit(Source)) return FavoriteMatch.Source;
        if (Hit(Result.Translation)) return FavoriteMatch.Translation;
        if (Hit(Result.SentenceExplanation)) return FavoriteMatch.Explanation;
        // A single saved row can exceed the provider's current 8/5 limits.
        int scanned = 0;
        foreach (var word in Result.Vocabulary)
        {
            if ((++scanned & 63) == 0) token.ThrowIfCancellationRequested();
            if (Hit(word.Word) || Hit(word.Meaning) || Hit(word.PartOfSpeech)) return FavoriteMatch.Vocabulary;
        }
        foreach (var phrase in Result.Expressions)
        {
            if ((++scanned & 63) == 0) token.ThrowIfCancellationRequested();
            if (Hit(phrase.Phrase) || Hit(phrase.Meaning) || Hit(phrase.Usage) || Hit(phrase.Example))
                return FavoriteMatch.Expressions;
        }
        return FavoriteMatch.None;
    }
}

public sealed class BackupDestinationExistsException : IOException
{
    public BackupDestinationExistsException() : base("备份名称已被占用，请换一个新的 JSON 文件名。") { }
}

public sealed class BackupWriteException : IOException
{
    public BackupWriteException() : base("备份写入失败。请选择可写的文件夹和新文件名，并检查剩余空间。") { }
}

public sealed class Favorites(string directory)
{
    private string FilePath => Path.IsPathFullyQualified(directory)
        ? Path.Combine(directory, "favorites-v1.json")
        : throw new InvalidDataException();
    private static readonly JsonSerializerOptions Format = new()
    {
        AllowDuplicateProperties = false,
        UnmappedMemberHandling = JsonUnmappedMemberHandling.Disallow,
        RespectNullableAnnotations = true,
        RespectRequiredConstructorParameters = true
    };

    // Larger batches reduce async read overhead while keeping cancellation
    // checkpoints throughout a large refresh. Writers retain their original buffer.
    private static readonly JsonSerializerOptions RefreshFormat = new(Format) { DefaultBufferSize = 64 * 1024 };

    public Favorite[] Read()
    {
        using var stream = OpenSnapshot(asynchronous: false);
        return stream == null ? [] : Validate(JsonSerializer.Deserialize<Favorite[]>(stream, Format), default);
    }

    public async Task<Favorite[]> ReadAsync(CancellationToken token)
    {
        token.ThrowIfCancellationRequested();
        using var stream = OpenSnapshot(asynchronous: true);
        return stream == null ? [] : await DecodeAsync(stream, token).ConfigureAwait(false);
    }

    internal static async Task<Favorite[]> DecodeAsync(Stream stream, CancellationToken token)
    {
        var rows = await JsonSerializer.DeserializeAsync<Favorite[]>(stream, RefreshFormat, token).ConfigureAwait(false);
        return Validate(rows, token);
    }

    private static Favorite[] Validate(Favorite[]? rows, CancellationToken token)
    {
        token.ThrowIfCancellationRequested();
        if (rows is null) throw new InvalidDataException();
        foreach (var row in rows)
        {
            token.ThrowIfCancellationRequested();
            if (row is null || row.Id == Guid.Empty ||
                string.IsNullOrWhiteSpace(row.Source) || string.IsNullOrWhiteSpace(row.Result.Translation) ||
                row.Result.Vocabulary.Any(v => v is null) || row.Result.Expressions.Any(e => e is null))
                throw new InvalidDataException();
        }
        // Reject sparse or malformed rows before allocating a full identifier set.
        var ids = new HashSet<Guid>(rows.Length);
        foreach (var row in rows)
        {
            token.ThrowIfCancellationRequested();
            if (!ids.Add(row.Id)) throw new InvalidDataException();
        }
        return rows;
    }

    // Opening follows a file link but replacing by name can discard the link.
    // Inspect the leaf only. This cannot make the subsequent open or move atomic with the check.
    private static void RejectLinkedFile(string path)
    {
        if (new FileInfo(path).LinkTarget != null) throw new InvalidDataException();
    }

    private FileStream? OpenSnapshot(bool asynchronous)
    {
        try
        {
            RejectLinkedFile(FilePath);
            return new FileStream(FilePath, FileMode.Open, FileAccess.Read, FileShare.Read | FileShare.Delete,
                                  bufferSize: 4096, useAsync: asynchronous);
        }
        catch (Exception e) when (e is FileNotFoundException or DirectoryNotFoundException)
        {
            // A file in place of an ancestor can also surface as DirectoryNotFound.
            // Only accept absence below an accessible directory, never a missing drive.
            for (var path = FilePath; path != null; path = Path.GetDirectoryName(path))
            {
                FileAttributes attributes;
                try { attributes = File.GetAttributes(path); }
                catch (Exception missing) when (missing is FileNotFoundException or DirectoryNotFoundException)
                {
                    continue;
                }
                if (path != FilePath && attributes.HasFlag(FileAttributes.Directory)) return null;
                break;
            }
            throw;
        }
    }

    public Favorite[] Add(string source, Analysis result)
    {
        if (!Analysis.ValidText(source) || result?.Vocabulary is null || result.Expressions is null)
            throw new InvalidDataException();
        // Snapshot the caller-owned arrays before validation so later edits cannot reach disk.
        var snapshot = result with { Vocabulary = [.. result.Vocabulary], Expressions = [.. result.Expressions] };
        if (!snapshot.HasCompleteText()) throw new InvalidDataException();
        return Update(rows => [new Favorite(Guid.NewGuid(), DateTimeOffset.UtcNow, source, snapshot), .. rows]);
    }

    public Favorite[] Remove(Favorite selected) => Update(rows =>
    {
        int index = Array.FindIndex(rows, row => row.Id == selected.Id);
        if (index < 0 || !rows[index].SameSnapshot(selected))
            throw new InvalidDataException();
        return [.. rows.AsSpan(0, index), .. rows.AsSpan(index + 1)];
    });

    private Favorite[] Update(Func<Favorite[], Favorite[]> change)
    {
        var file = FilePath;
        Directory.CreateDirectory(directory);
        var lockPath = file + ".lock";
        RejectLinkedFile(lockPath);
        using var guard = File.Open(lockPath, FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.None);
        var next = change(Read());
        SaveSnapshot(file, next, Guid.NewGuid(), overwrite: true);
        return next;
    }

    public static string SuggestedBackupName(DateTime localTime) =>
        FormattableString.Invariant($"SelectEnglish-{localTime:yyyyMMdd-HHmmss}.json");

    // Use Windows leaf rules even when exercising Core on another host.
    private static bool ValidBackupName(string name)
    {
        if (name.Length > 255 || !name.EndsWith(".json", StringComparison.OrdinalIgnoreCase) ||
            name.Any(c => c < ' ' || "<>:\"/\\|?*".Contains(c))) return false;

        // Device names stay reserved with extensions, including multiple suffixes.
        string stem = name[..name.IndexOf('.')].TrimEnd(' ').ToUpperInvariant();
        if (stem is "CON" or "PRN" or "AUX" or "NUL" or "CONIN$" or "CONOUT$") return false;
        return !(stem.Length == 4 && stem[..3] is "COM" or "LPT" && "123456789¹²³".Contains(stem[3]));
    }

    // No disk access. The dialog and writer share the same fixed, path-free guidance.
    public static string? BackupPathProblem(string destination)
    {
        var name = Path.GetFileName(destination);
        if (name.Equals("favorites-v1.json", StringComparison.OrdinalIgnoreCase))
            return "此名称已为收藏库保留，请换一个新的 JSON 文件名。";
        return Path.IsPathFullyQualified(destination) && ValidBackupName(name) ? null
            : "备份名称无效，请选择较短的 JSON 文件名，避开特殊字符和设备名。";
    }

    public int ExportBackup(string destination)
    {
        if (BackupPathProblem(destination) != null) throw new InvalidDataException();

        // Avoid creating a plaintext sibling for a known collision. Only the
        // non-overwriting move below decides whether publication succeeds.
        if (Path.Exists(destination)) throw new BackupDestinationExistsException();

        // Read the complete current snapshot, independent of any UI filter or stale selection.
        var snapshot = Read();
        if (snapshot.Length == 0) throw new InvalidDataException();
        try { SaveSnapshot(destination, snapshot, Guid.NewGuid(), overwrite: false); }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException)
        {
            // Only destination failures belong here. A failed library read needs different recovery.
            throw new BackupWriteException();
        }
        return snapshot.Length;
    }

    internal static void SaveSnapshot(string file, Favorite[] next, Guid attempt, bool overwrite)
    {
        // A valid backup leaf may already be near the filesystem component limit.
        var temp = overwrite ? file + "." + attempt.ToString("N") + ".tmp"
            : Path.Combine(Path.GetDirectoryName(file)!, $"SelectEnglish-{attempt:N}.tmp");
        // Only a successful exclusive create gives this attempt a sibling to clean up.
        var output = File.Open(temp, FileMode.CreateNew, FileAccess.Write, FileShare.None);
        try
        {
            using (output)
            {
                JsonSerializer.Serialize(output, next, Format);
                output.Flush(true);
            }
            if (overwrite) RejectLinkedFile(file);
            File.Move(temp, file, overwrite);
        }
        catch
        {
            File.Delete(temp);
            throw;
        }
    }
}
