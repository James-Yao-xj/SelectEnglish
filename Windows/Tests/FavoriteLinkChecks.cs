namespace SelectEnglish;

internal static class FavoriteLinkChecks
{
    private static void Reject(Action action)
    {
        try { action(); }
        catch (InvalidDataException) { return; }
        throw new Exception("Accepted a linked favorites file or lock");
    }

    public static async Task RunAsync()
    {
        var root = Directory.CreateTempSubdirectory();
        try
        {
            var folder = root.CreateSubdirectory("store");
            var store = new Favorites(folder.FullName);
            var file = Path.Combine(folder.FullName, "favorites-v1.json");
            var target = Path.Combine(root.FullName, "target.json");
            var backup = Path.Combine(root.FullName, "export.json");
            var link = file + ".lock";
            var data = new Analysis("译文", "说明", [], []);
            var row = store.Add("one", data).Single();
            var original = File.ReadAllBytes(file);
            File.Move(file, target);
            try { File.CreateSymbolicLink(file, target); }
            catch (Exception e) when (OperatingSystem.IsWindows() &&
                (e is UnauthorizedAccessException || e is IOException && (e.HResult & 0xffff) == 1314))
            {
                Console.WriteLine("SKIP: Windows symbolic link creation not permitted");
                return;
            }

            Reject(() => store.Read());
            try { await store.ReadAsync(default); throw new Exception("Async read followed a link"); }
            catch (InvalidDataException) { }
            Reject(() => store.Add("two", data));
            Reject(() => store.Remove(row));
            Reject(() => store.ExportBackup(backup));
            Reject(() => Favorites.SaveSnapshot(file, [], Guid.NewGuid(), overwrite: true));
            if (new FileInfo(file).LinkTarget == null || !File.ReadAllBytes(target).SequenceEqual(original) ||
                Path.Exists(backup) || folder.EnumerateFiles("*.tmp").Any())
                throw new Exception("Changed linked data or leaked a temporary file");

            File.Delete(target);
            Reject(() => store.Read());
            Reject(() => store.Add("two", data));
            if (new FileInfo(file).LinkTarget == null || Path.Exists(target))
                throw new Exception("Replaced a dangling favorites link");
            File.Delete(file);
            File.WriteAllBytes(file, original);

            File.Delete(link);
            File.CreateSymbolicLink(link, target);
            Reject(() => store.Add("two", data));
            if (Path.Exists(target)) throw new Exception("Created an unrelated lock target");
            File.WriteAllText(target, "other");
            Reject(() => store.Remove(row));
            if (new FileInfo(link).LinkTarget == null || File.ReadAllText(target) != "other" ||
                !File.ReadAllBytes(file).SequenceEqual(original) || !store.Read().Single().SameSnapshot(row))
                throw new Exception("Rejection damaged lock target or readable history");
            File.Delete(link);
            if (store.Add("two", data).Length != 2) throw new Exception("Lock repair did not restore writes");
            var alias = Path.Combine(root.FullName, "alias");
            Directory.CreateSymbolicLink(alias, folder.FullName);
            try
            {
                var redirected = new Favorites(alias);
                if ((await redirected.ReadAsync(default)).Length != 2 ||
                    redirected.Remove(row).Length != 1 || store.Read().Single().Source != "two")
                    throw new Exception("Ordinary files under a redirected directory lost their shared history");
            }
            finally { Directory.Delete(alias); }
            Console.WriteLine("PASS: linked history and lock, dangling targets, cleanup and recovery");
        }
        finally { root.Delete(true); }
    }
}
