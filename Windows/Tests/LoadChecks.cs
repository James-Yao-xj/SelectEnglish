namespace SelectEnglish;

internal static class LoadChecks
{
    public static async Task RunAsync()
    {
        var timeout = TimeSpan.FromSeconds(10);
        foreach (var fail in new[] { false, true })
        {
            var entered = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
            using var release = new ManualResetEventSlim();
            int reads = 0, published = 0;
            Favorite[] newest = [new(Guid.NewGuid(), DateTimeOffset.UtcNow, "new", new("译", "说明", [], []))];
            var loader = new FavoriteLoader(() =>
            {
                if (Interlocked.Increment(ref reads) != 1) return newest;
                entered.SetResult();
                if (!release.Wait(timeout)) throw new TimeoutException();
                if (fail) throw new IOException();
                return [];
            });
            void Stale(Favorite[]? _) => throw new Exception("Stale load published");
            var old = loader.ReloadAsync(Stale);
            await entered.Task.WaitAsync(timeout);
            var skipped = loader.ReloadAsync(Stale);
            var latest = loader.ReloadAsync(snapshot =>
            {
                if (!ReferenceEquals(snapshot, newest) || loader.Busy) throw new Exception("Incorrect load");
                published++;
            });
            if (!loader.Busy || reads != 1) throw new Exception("Overlapping decodes");
            release.Set();
            await Task.WhenAll(old, skipped, latest).WaitAsync(timeout);
            if (reads != 2 || published != 1 || loader.Busy) throw new Exception("Wrong request count");
        }

        var broken = new FavoriteLoader(() => throw new InvalidDataException());
        bool failed = false;
        await broken.ReloadAsync(snapshot => failed = snapshot is null);
        if (!failed || broken.Busy) throw new Exception("Failed load mistaken for empty history");

        var started = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        using var finish = new ManualResetEventSlim();
        var closing = new FavoriteLoader(() =>
        {
            started.SetResult();
            if (!finish.Wait(timeout)) throw new TimeoutException();
            return [];
        });
        var pending = closing.ReloadAsync(_ => throw new Exception("Published after cancellation"));
        await started.Task.WaitAsync(timeout);
        closing.Cancel();
        finish.Set();
        await pending.WaitAsync(timeout);
        if (closing.Busy) throw new Exception("Still loading");
        Console.WriteLine("PASS: serialized refresh, skipped reads, stale success/failure, close and load errors");
    }
}
