namespace SelectEnglish;

internal static class SharingChecks
{
    // Force the write between reads, even when the JSON reader requests a large buffer.
    private sealed class ReplacingReader(string path, Action replace)
        : FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read | FileShare.Delete, 4096, useAsync: true)
    {
        public int Chunks { get; private set; }

        public override async ValueTask<int> ReadAsync(Memory<byte> buffer, CancellationToken token = default)
        {
            int count = await base.ReadAsync(buffer[..Math.Min(buffer.Length, 16384)], token);
            if (count > 0 && ++Chunks == 1) replace();
            return count;
        }
    }

    private static async Task CheckAsyncReplacement(DirectoryInfo folder)
    {
        var store = new Favorites(folder.FullName);
        var file = Path.Combine(folder.FullName, "favorites-v1.json");
        var data = new Analysis("译文", "说明", [new("one", "n", "一")], []);
        var tail = store.Add("one", data).Single();
        var head = store.Add(new string('汉', 32768) + "🐈", data)[0];
        var original = File.ReadAllBytes(file);
        bool retry = false;
        void Replace()
        {
            try { store.Remove(tail); }
            catch (Exception e) when (OperatingSystem.IsWindows() && e is IOException or UnauthorizedAccessException)
            {
                if (!File.ReadAllBytes(file).SequenceEqual(original) || folder.EnumerateFiles("*.tmp").Any())
                    throw new Exception("Denied mid-read replacement changed the snapshot");
                retry = true;
            }
        }

        using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(10));
        using (var reader = new ReplacingReader(file, Replace))
        {
            var old = await Favorites.DecodeAsync(reader, timeout.Token);
            if (reader.Chunks < 2 || old is not [var a, var b] || !a.SameSnapshot(head) || !b.SameSnapshot(tail))
                throw new Exception("Async refresh mixed snapshots across a replacement");
        }
        if (retry) store.Remove(tail);
        var fresh = await store.ReadAsync(timeout.Token);
        if (fresh is not [var remaining] || !remaining.SameSnapshot(head) || folder.EnumerateFiles("*.tmp").Any())
            throw new Exception("Fresh async read missed replacement or leaked a sibling");
        Console.WriteLine($"PASS: multi-buffer async snapshot, replacement and fresh read (retry={retry})");
    }

    public static async Task RunAsync()
    {
        var root = Directory.CreateTempSubdirectory();
        try
        {
            await CheckAsyncReplacement(root.CreateSubdirectory("异步 refresh"));
            var folder = root.CreateSubdirectory("收藏 with spaces");
            var store = new Favorites(folder.FullName);
            var file = Path.Combine(folder.FullName, "favorites-v1.json");
            var data = new Analysis("释义", "说明", [], []);
            var first = store.Add("one", data).Single();
            var original = File.ReadAllBytes(file);

            void AssertUnchanged()
            {
                if (!original.SequenceEqual(File.ReadAllBytes(file)) || folder.EnumerateFiles("*.tmp").Any())
                    throw new Exception("Denied replacement changed data or leaked a sibling");
            }

            var backup = Path.Combine(folder.FullName, "retry.json");
            using (File.Open(file, FileMode.Open, FileAccess.Read, FileShare.None))
            {
                try { store.ExportBackup(backup); throw new Exception("Backed up an exclusively held source"); }
                catch (IOException error) when (error is not (BackupWriteException or BackupDestinationExistsException)) { }
                if (Path.Exists(backup) || folder.EnumerateFiles("*.tmp").Any())
                    throw new Exception("Source sharing denial left backup data");
            }
            AssertUnchanged();
            if (store.ExportBackup(backup) != 1 || !original.SequenceEqual(File.ReadAllBytes(backup)))
                throw new Exception("Backup retry after source unlock lost the snapshot");
            Console.WriteLine("PASS: exclusive library lock stays a read failure and allows same-name retry");

            if (OperatingSystem.IsWindows())
            {
                using (File.Open(file, FileMode.Open, FileAccess.Read, FileShare.Read))
                {
                    try { store.Remove(first); throw new Exception("Ignored Windows delete sharing"); }
                    catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
                    AssertUnchanged();
                }
                Console.WriteLine("PASS: Windows denied replacement preserves the original");
            }
            else Console.WriteLine("SKIP: Windows-only no-delete-share check");

            bool retry = false;
            using (var reader = File.Open(file, FileMode.Open, FileAccess.Read, FileShare.Read | FileShare.Delete))
            {
                try { store.Add("two", data); }
                catch (Exception e) when (OperatingSystem.IsWindows() && e is IOException or UnauthorizedAccessException)
                {
                    AssertUnchanged();
                    retry = true;
                }
                using var copy = new MemoryStream();
                reader.CopyTo(copy);
                if (!copy.ToArray().SequenceEqual(original)) throw new Exception("Torn reader snapshot");
            }
            if (retry) store.Add("two", data);
            if (store.Read() is not [{ Source: "two" }, var previous] || previous.Id != first.Id ||
                store.Remove(first) is not [{ Source: "two" }] || folder.EnumerateFiles("*.tmp").Any())
                throw new Exception("Did not recover after the reader closed");
            Console.WriteLine($"PASS: stable open snapshot, replacement and cleanup (retry={retry})");
        }
        finally { root.Delete(true); }
    }
}
