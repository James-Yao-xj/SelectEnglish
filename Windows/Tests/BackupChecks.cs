using System.Text.Json;

namespace SelectEnglish;

internal static class BackupChecks
{
    public static void Run()
    {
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
            File.WriteAllText(file, "{");
            Reject(output + ".json");
            if (File.Exists(output + ".json") || File.ReadAllText(file) != "{")
                throw new Exception("Exported corrupt data");
            Console.WriteLine("PASS: complete v1 backup, fresh read, Unicode, invalid targets and no overwrite");
        }
        finally { folder.Delete(true); }
    }
}
