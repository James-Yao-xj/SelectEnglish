using System.Text.Json;
using System.Text.Json.Nodes;

namespace SelectEnglish;

internal static class HistoryChecks
{
    public static async Task RunAsync()
    {
        var folder = Directory.CreateTempSubdirectory();
        try
        {
            var store = new Favorites(folder.FullName);
            var file = Path.Combine(folder.FullName, "favorites-v1.json");
            var backup = Path.Combine(folder.FullName, "backup.json");
            if ((await store.ReadAsync(default)).Length != 0 || File.Exists(file))
                throw new Exception("Initial async read created a file");
            var blocked = new Favorites(Path.Combine(folder.FullName, "blocked"));
            File.WriteAllText(Path.Combine(folder.FullName, "blocked"), "occupied");
            try { await blocked.ReadAsync(default); throw new Exception("Blocked path reported empty"); }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
            var answer = new Analysis("译文", "说明", [new("one", "n", "一")],
                [new("go on", "继续", "usage", "example-marker")]);
            store.Add("one", answer);
            var selected = store.Add("two", answer)[0];
            var original = File.ReadAllBytes(file);
            using var canceled = new CancellationTokenSource();
            canceled.Cancel();
            try { await store.ReadAsync(canceled.Token); throw new Exception("Canceled read returned rows"); }
            catch (OperationCanceledException e) when (e.CancellationToken == canceled.Token) { }
            var large = selected with { Source = new string('汉', 65536) + "🐈" };
            File.WriteAllBytes(file, JsonSerializer.SerializeToUtf8Bytes(new[] { large, selected with { Id = Guid.NewGuid() } }));
            var asyncRows = await store.ReadAsync(default);
            if (asyncRows.Length != 2 || !asyncRows[0].SameSnapshot(large) ||
                !asyncRows.Zip(store.Read()).All(pair => pair.First.SameSnapshot(pair.Second)))
                throw new Exception("Async history differed from the disk snapshot");
            Console.WriteLine("PASS: async history path errors, cancellation and multi-buffer snapshot parity");
            var loader = new FavoriteLoader(store.ReadAsync);
            var writer = new FavoriteWriter { Current = new(new("three"), answer) };
            int failures = 0;
            foreach (var damaged in Damaged(original))
            {
                File.WriteAllBytes(file, damaged);
                int reports = 0;
                void Failed(Favorite[]? rows)
                {
                    if (rows != null) throw new Exception("Published a partial or empty history");
                    reports++;
                }
                await loader.ReloadAsync(Failed);
                await writer.WriteAsync(() => store.Add("three", answer), writer.Current, Failed);
                await writer.WriteAsync(() => store.Remove(selected), null, Failed);
                try { store.ExportBackup(backup); throw new Exception("Exported damaged history"); }
                catch (Exception e) when (e is JsonException or InvalidDataException) { }
                if (reports != 3 || !writer.CanSave || loader.Busy || File.Exists(backup) ||
                    !File.ReadAllBytes(file).SequenceEqual(damaged))
                    throw new Exception("Damaged history was changed or a retry was lost");
                failures++;
            }

            File.WriteAllBytes(file, original);
            Favorite[]? repaired = null;
            await loader.ReloadAsync(rows => repaired = rows);
            if (repaired is not { Length: 2 } || repaired[0].Id != selected.Id ||
                !repaired[1].Matches("example-marker") || store.ExportBackup(backup) != 2 ||
                !File.ReadAllBytes(backup).SequenceEqual(original))
                throw new Exception("Failed to recover after repair");
            await CheckSavedTimes(store, file, selected, Path.Combine(folder.FullName, "dates.json"));
            // v1 allowed blank study details, even though new submissions need content.
            var legacy = selected with
            {
                Result = answer with
                {
                    SentenceExplanation = "",
                    Vocabulary = [new("one", "", " ")],
                    Expressions = [new("go on", "继续", "", "")]
                }
            };
            var legacyBytes = JsonSerializer.SerializeToUtf8Bytes(new[] { legacy });
            File.WriteAllBytes(file, legacyBytes);
            Favorite[]? historical = null;
            await loader.ReloadAsync(rows => historical = rows);
            var old = historical?.Single() ?? throw new Exception("Lost readable history");
            if (!old.Matches("go on") || old.Matches("absent") ||
                !LearningText.Format(old.Result).Contains("go on") ||
                FavoritePreview.SingleLine(old.Result.Translation) != answer.Translation)
                throw new Exception("Could not display or search historical fields");
            var copy = Path.Combine(folder.FullName, "legacy.json");
            if (store.ExportBackup(copy) != 1 || !File.ReadAllBytes(copy).SequenceEqual(legacyBytes))
                throw new Exception("Backup changed historical fields");
            if (store.Remove(old).Length != 0 || store.Read().Length != 0 ||
                !File.ReadAllBytes(copy).SequenceEqual(legacyBytes))
                throw new Exception("Legacy deletion failed or changed the independent backup");
            Console.WriteLine($"PASS: {failures} damaged histories blocked reload, writes and backup, then recovered");
        }
        finally { folder.Delete(true); }
    }

    private static async Task CheckSavedTimes(Favorites store, string file, Favorite sample, string backup)
    {
        DateTimeOffset[] stamps =
        [
            DateTimeOffset.MinValue,
            new DateTimeOffset(2024, 2, 29, 23, 59, 59, TimeSpan.FromMinutes(345)).AddTicks(1234567),
            new DateTimeOffset(2024, 3, 1, 0, 0, 0, TimeSpan.FromHours(-14)).AddTicks(1),
            new DateTimeOffset(2024, 3, 1, 0, 0, 0, TimeSpan.FromHours(14)),
            DateTimeOffset.MaxValue
        ];
        var rows = stamps.Select(time => sample with { Id = Guid.NewGuid(), Saved = time }).ToArray();
        var original = JsonSerializer.SerializeToUtf8Bytes(rows);
        File.WriteAllBytes(file, original);
        var loaded = await store.ReadAsync(default);
        if (loaded.Length != rows.Length || !loaded.Zip(rows).All(pair => pair.First.SameSnapshot(pair.Second)))
            throw new Exception("Async read changed timestamp precision or offset");

        var added = store.Add(sample.Source, sample.Result)[0];
        store.Remove(added);
        if (!File.ReadAllBytes(file).SequenceEqual(original) || store.ExportBackup(backup) != rows.Length ||
            !File.ReadAllBytes(backup).SequenceEqual(original))
            throw new Exception("Mutation or backup changed stored timestamps");
        Console.WriteLine("PASS: v1 timestamp precision, leap day, offset extremes and round-trip bytes");
    }

    private static IEnumerable<byte[]> Damaged(byte[] original)
    {
        var decoded = JsonSerializer.Deserialize<Favorite[]>(original)!;
        var sparse = new Favorite?[4096];
        sparse[0] = decoded[0];
        yield return JsonSerializer.SerializeToUtf8Bytes(sparse);
        yield return JsonSerializer.SerializeToUtf8Bytes(new[] { decoded[0], decoded[1] with { Id = Guid.Empty } });
        // A duplicate ID is invalid even when source and content belong to different rows.
        var many = Enumerable.Range(0, 512).Select(_ => decoded[1] with { Id = Guid.NewGuid() }).ToArray();
        many[0] = decoded[0];
        foreach (int index in new[] { 1, many.Length - 1 })
        {
            var saved = many[index];
            many[index] = saved with { Id = many[0].Id };
            yield return JsonSerializer.SerializeToUtf8Bytes(many);
            many[index] = saved;
        }
        var rows = JsonNode.Parse(original)!;
        var row = rows[1]!;
        // Leave the selected first row intact. An invalid neighbor must still block deletion.
        var timestamp = row["Saved"];
        foreach (var badTime in new[] { "2023-02-29T00:00:00Z", "2024-02-29T01:00:00+14:01",
                                        "0001-01-01T00:00:00+00:01", "9999-12-31T23:59:59-01:00",
                                        "2024-02-29T24:00:00Z" })
        {
            row["Saved"] = badTime;
            yield return JsonSerializer.SerializeToUtf8Bytes(rows);
        }
        row["Saved"] = timestamp;
        var result = row["Result"]!;
        foreach (var node in new[] { row, result, result["Vocabulary"]![0]!, result["Expressions"]![0]! })
        {
            var obj = node.AsObject();
            foreach (var key in obj.Select(pair => pair.Key).ToArray())
            {
                var value = obj[key];
                obj.Remove(key);
                yield return JsonSerializer.SerializeToUtf8Bytes(rows);
                obj[key] = null;
                yield return JsonSerializer.SerializeToUtf8Bytes(rows);
                obj[key] = value;
            }
        }
        foreach (var key in new[] { "Vocabulary", "Expressions" })
        {
            var items = result[key]!;
            var value = items[0];
            items[0] = null;
            yield return JsonSerializer.SerializeToUtf8Bytes(rows);
            items[0] = value;
        }
        var marker = original.AsSpan().LastIndexOf("example-marker"u8);
        var invalid = original.ToArray();
        invalid[marker] = 0xff;
        yield return invalid;
        yield return [.. original[..marker], .. "\\ud800"u8.ToArray(), .. original[(marker + 1)..]];
    }
}
