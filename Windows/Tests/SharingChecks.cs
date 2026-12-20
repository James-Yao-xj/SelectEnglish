namespace SelectEnglish;

internal static class SharingChecks
{
    public static void Run()
    {
        var root = Directory.CreateTempSubdirectory();
        try
        {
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
