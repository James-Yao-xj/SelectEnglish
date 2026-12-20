using System.Globalization;
using System.Text.Json;

namespace SelectEnglish;

internal static class BackupChecks
{
    private static void CheckRegionalSettings()
    {
        var original = CultureInfo.CurrentCulture;
        var saved = new DateTimeOffset(2026, 12, 20, 23, 7, 9, TimeSpan.FromMinutes(345));
        var row = new Favorite(Guid.NewGuid(), saved, "INTEREST", new Analysis("兴趣", "说明", [], []));
        var source = new ReadingSource(new string('a', 1234));
        try
        {
            foreach (var tag in new[] { "zh-CN", "en-US", "th-TH", "ar-SA", "fa-IR", "tr-TR", "de-DE" })
            {
                CultureInfo.CurrentCulture = new CultureInfo(tag, useUserOverride: false);
                string suggested = Favorites.SuggestedBackupName(saved.DateTime);
                if (suggested != "SelectEnglish-20261220-230709.json" ||
                    Favorites.BackupPathProblem(Path.Combine(Path.GetTempPath(), suggested)) != null ||
                    Favorites.BackupPathProblem(Path.Combine(Path.GetTempPath(), "FAVORITES-V1.JSON")) == null ||
                    FavoritePreview.SavedTime(saved) != "2026-12-20 23:07:09 +05:45" ||
                    !row.Matches("interest") || source.LengthHint() != "1,234 / 20,000 UTF-16 单元")
                    throw new Exception($"Culture-dependent filename, timestamp, search or length: {tag}");
            }
        }
        finally { CultureInfo.CurrentCulture = original; }
        Console.WriteLine("PASS: backup name, offset, search and input length across seven cultures");
    }

    public static async Task RunAsync()
    {
        CheckRegionalSettings();
        string PathFor(string name) => Path.Combine(Path.GetTempPath(), "private-synthetic", name);
        foreach (string name in new[] { "NuL.json", "PRN .data.json", "CONIN$.json", "conout$.json", "AUX.json",
                 "CON.json", "COM1.json", "Lpt9.json", "COM¹.json", "lpt².json", "com³.old.JSON", "a:b.json",
                 "bad?.json", "favorites-v1.JSON", new string('x', 249) + "🐈.json" })
        {
            var issue = Favorites.BackupPathProblem(PathFor(name));
            if (string.IsNullOrWhiteSpace(issue) || issue.Contains("private-synthetic") || issue.Contains(name) ||
                issue.Contains("保留") != (name == "favorites-v1.JSON"))
                throw new Exception("Invalid backup guidance or exposed path");
        }
        foreach (string name in new[] { "COM10.json", "LPT0.JSON", "auxiliary.json", "cons.old.json",
                 "中文 备份.json", Path.Combine("nested", "b.json"), new string('x', 248) + "🐈.json" })
            if (Favorites.BackupPathProblem(PathFor(name)) != null) throw new Exception("Rejected ordinary backup leaf");
        Console.WriteLine("PASS: Windows backup leaf names and UTF-16 boundaries");

        var folder = Directory.CreateTempSubdirectory();
        try
        {
            var store = new Favorites(folder.FullName);
            var file = Path.Combine(folder.FullName, "favorites-v1.json");
            var output = Path.Combine(folder.FullName, "个人 backup.JSON");
            void Reject(string path)
            {
                try { store.ExportBackup(path); throw new Exception("Allowed invalid export"); }
                catch (Exception e) when (e is IOException or InvalidDataException or JsonException) { }
                if (folder.EnumerateFiles("*.tmp").Any()) throw new Exception("Left temporary export");
            }
            Reject(output);
            if (folder.EnumerateFileSystemInfos().Any()) throw new Exception("Empty export touched disk");
            var example = new Analysis("例子", "说明", [new("one", "n", "一")], [new("go on", "继续", "动词", "Go on.")]);
            store.Add("one\r\n  cafe\u0301 😀", example);
            var current = new Favorites(folder.FullName).Add("two", example);
            var original = File.ReadAllBytes(file);
            var sidecar = File.ReadAllBytes(file + ".lock");
            foreach (var invalid in new[] { "backup.json", file, file + ".lock", file + ":copy.json", output + ".txt" })
                Reject(invalid);
            var missing = Path.Combine(folder.FullName, "missing-private-folder");
            var blocked = Path.Combine(folder.FullName, "blocked-private-folder");
            File.WriteAllText(blocked, "keep");
            foreach (var parent in new[] { missing, blocked })
            {
                var target = Path.Combine(parent, "private-name.json");
                try { store.ExportBackup(target); throw new Exception("Exported to unavailable folder"); }
                catch (BackupWriteException error)
                {
                    if (!error.Message.Contains("可写") || error.Message.Contains("private") ||
                        error.Message.Contains(folder.FullName) || error.InnerException != null)
                        throw new Exception("Missing safe backup write guidance");
                }
                if (Path.Exists(missing) || File.ReadAllText(blocked) != "keep" ||
                    !original.SequenceEqual(File.ReadAllBytes(file)) || !sidecar.SequenceEqual(File.ReadAllBytes(file + ".lock")) ||
                    folder.EnumerateFiles("*.tmp").Any())
                    throw new Exception("Failed backup changed source, lock or destination");
            }
            Console.WriteLine("PASS: unavailable backup folders preserve source and give path-free guidance");
            if (store.ExportBackup(output) != 2 || !File.ReadAllBytes(output).SequenceEqual(original))
                throw new Exception("Export lost fields or fresh rows");
            var longName = Path.Combine(folder.FullName, new string('a', 240) + ".json");
            if (store.ExportBackup(longName) != 2 || !File.ReadAllBytes(longName).SequenceEqual(original))
                throw new Exception("Long backup name lost records");
            store.Remove(current[0]);
            Reject(longName);
            if (!File.ReadAllBytes(longName).SequenceEqual(original))
                throw new Exception("Replaced long-name backup");
            var attempt = Guid.NewGuid();
            var occupied = Path.Combine(folder.FullName, $"SelectEnglish-{attempt:N}.tmp");
            var fresh = Path.Combine(folder.FullName, "fresh.json");
            File.WriteAllText(occupied, "other writer");
            try { Favorites.SaveSnapshot(fresh, current, attempt, overwrite: false); throw new Exception("Reused sibling"); }
            catch (IOException) { }
            if (File.Exists(fresh) || File.ReadAllText(occupied) != "other writer")
                throw new Exception("Removed another backup's temporary file");
            File.Delete(occupied);
            Reject(output);
            if (!original.SequenceEqual(File.ReadAllBytes(output)) || store.Read().Length != 1 ||
                !sidecar.SequenceEqual(File.ReadAllBytes(file + ".lock"))) throw new Exception("Clobbered existing data");
            // Bypass preflight: another writer may have claimed the name before the move.
            try
            {
                Favorites.SaveSnapshot(output, store.Read(), Guid.NewGuid(), overwrite: false);
                throw new Exception("Final move overwrote another backup");
            }
            catch (IOException) { }
            if (!File.ReadAllBytes(output).SequenceEqual(original) || folder.EnumerateFiles("*.tmp").Any())
                throw new Exception("Late collision changed existing data or leaked a sibling");

            // The macOS runtime can report two successful File.Move(false) calls
            // in a simultaneous race. Exercise the shipping filesystem API on Windows.
            if (OperatingSystem.IsWindows()) await RacePublishAsync(folder, current);
            else Console.WriteLine("SKIP: Windows-only concurrent backup publication");
            File.WriteAllText(file, "{");
            // These must fail before opening even a damaged library or writing a sibling.
            foreach (string badName in new[] { "bad?.json", "bad\u0001.json", new string('a', 251) + ".json" })
            {
                try { store.ExportBackup(Path.Combine(folder.FullName, badName)); throw new Exception("Used invalid name"); }
                catch (InvalidDataException) { }
            }
            var occupiedFolder = Path.Combine(folder.FullName, "directory.json");
            Directory.CreateDirectory(occupiedFolder);
            foreach (var existing in new[] { output, occupiedFolder })
            {
                try { store.ExportBackup(existing); throw new Exception("Used occupied name"); }
                catch (BackupDestinationExistsException e)
                {
                    if (e.Message.Contains(Path.GetFileName(existing)) || e.InnerException != null)
                        throw new Exception("Backup guidance leaked the destination");
                }
            }
            try { store.ExportBackup(file); throw new Exception("Allowed the live filename"); }
            catch (InvalidDataException) { }
            try { store.ExportBackup(output + ".json"); throw new Exception("Accepted corrupt source"); }
            catch (JsonException) { }
            if (!File.ReadAllBytes(output).SequenceEqual(original) || !Directory.Exists(occupiedFolder) ||
                folder.EnumerateFiles("*.tmp").Any()) throw new Exception("Collision affected destination");
            Console.WriteLine("PASS: occupied backup names before decode, late collision and source errors");
            if (File.Exists(output + ".json") || File.ReadAllText(file) != "{")
                throw new Exception("Exported corrupt data");
            Console.WriteLine("PASS: complete v1 backup, fresh read, Unicode, invalid targets and no overwrite");
        }
        finally { folder.Delete(true); }
    }

    // Both writers have already passed the destination check. Neither may
    // replace the winner or remove a sibling belonging to the other attempt.
    private static async Task RacePublishAsync(DirectoryInfo folder, Favorite[] rows)
    {
        var target = Path.Combine(folder.FullName, "shared.json");
        using var start = new Barrier(2);
        Task<bool> Publish(Favorite row) => Task.Run(() =>
        {
            if (!start.SignalAndWait(TimeSpan.FromSeconds(10))) throw new TimeoutException("Backup barrier");
            try
            {
                Favorites.SaveSnapshot(target, [row], Guid.NewGuid(), overwrite: false);
                return true;
            }
            catch (IOException) { return false; }
        });

        var results = await Task.WhenAll(Publish(rows[0]), Publish(rows[1]));
        if (results[0] == results[1]) throw new Exception("Expected exactly one published backup");
        var winner = rows[results[0] ? 0 : 1];
        if (!File.ReadAllBytes(target).SequenceEqual(JsonSerializer.SerializeToUtf8Bytes(new[] { winner })) ||
            folder.EnumerateFiles("*.tmp").Any()) throw new Exception("Concurrent backup incomplete or leaked");
        Console.WriteLine("PASS: two competing backup publications, one complete winner and no temporary files");
    }
}
