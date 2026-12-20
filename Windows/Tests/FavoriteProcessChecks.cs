using System.Diagnostics;

namespace SelectEnglish;

internal static class FavoriteProcessChecks
{
    private static readonly Analysis Example = new("示例", "说明", [], []);

    public static async Task HoldLockAsync()
    {
        using (File.Open("favorites-v1.json.lock", FileMode.Open, FileAccess.ReadWrite, FileShare.None))
        {
            Console.WriteLine("locked");
            // Release even if a future regression makes the parent block on the lock.
            if (await Task.Run(Console.ReadLine).WaitAsync(TimeSpan.FromSeconds(10)) != "continue") return;
        }
        new Favorites(Environment.CurrentDirectory).Add("child", Example);
    }

    public static async Task RunAsync()
    {
        var folder = Directory.CreateTempSubdirectory();
        try
        {
            var store = new Favorites(folder.FullName);
            var original = store.Add("original", Example).Single();
            var path = Path.Combine(folder.FullName, "favorites-v1.json");
            var bytes = File.ReadAllBytes(path);
            var exe = Environment.ProcessPath ?? throw new Exception("Missing process path");
            var start = new ProcessStartInfo(exe)
            {
                WorkingDirectory = folder.FullName, UseShellExecute = false,
                RedirectStandardInput = true, RedirectStandardOutput = true, CreateNoWindow = true
            };
            if (Path.GetFileNameWithoutExtension(exe).Equals("dotnet", StringComparison.OrdinalIgnoreCase))
                start.ArgumentList.Add(typeof(FavoriteProcessChecks).Assembly.Location);
            start.ArgumentList.Add("--hold-favorites-lock");
            using var child = Process.Start(start) ?? throw new Exception("Cannot start lock holder");
            try
            {
                using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(15));
                if (await child.StandardOutput.ReadLineAsync(timeout.Token) != "locked")
                    throw new Exception("No child lock");
                try { store.Add("blocked", Example); throw new Exception("Concurrent add succeeded"); }
                catch (IOException) { }
                try { store.Remove(original); throw new Exception("Concurrent delete succeeded"); }
                catch (IOException) { }
                if (!bytes.SequenceEqual(File.ReadAllBytes(path)) || store.Read().Single().Id != original.Id)
                    throw new Exception("Changed during contention");
                await child.StandardInput.WriteLineAsync("continue");
                await child.WaitForExitAsync(timeout.Token);
                if (child.ExitCode != 0) throw new Exception("Child write failed");
            }
            finally
            {
                if (!child.HasExited) child.Kill();
                child.WaitForExit();
            }
            var rows = store.Add("parent", Example);
            if (!rows.Select(r => r.Source).SequenceEqual(["parent", "child", "original"]) ||
                store.Remove(original).Length != 2 || !File.Exists(path + ".lock"))
                throw new Exception("Lost a writer's changes or removed sidecar");
            Console.WriteLine("PASS: cross-process lock contention, retry and fresh merge");
        }
        finally { folder.Delete(true); }
    }
}
