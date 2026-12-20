namespace SelectEnglish;

internal static class LoadChecks
{
    private sealed class StalledSnapshot(TimeSpan timeout) : MemoryStream("["u8.ToArray())
    {
        public TaskCompletionSource Waiting { get; } = new(TaskCreationOptions.RunContinuationsAsynchronously);
        public override async ValueTask<int> ReadAsync(Memory<byte> buffer, CancellationToken token = default)
        {
            if (Position < Length) return Read(buffer.Span);
            Waiting.TrySetResult();
            await Task.Delay(timeout, token);
            throw new TimeoutException("Superseded read did not observe cancellation");
        }
    }

    private static async Task CheckInterruptedRead(TimeSpan timeout)
    {
        using var stalled = new StalledSnapshot(timeout);
        int attempts = 0;
        var loader = new FavoriteLoader(async token =>
        {
            if (Interlocked.Increment(ref attempts) == 1)
            {
                using (stalled) return await Favorites.DecodeAsync(stalled, token);
            }
            if (stalled.CanRead) throw new Exception("Replacement overlapped a retiring stream");
            token.ThrowIfCancellationRequested();
            return [];
        });
        var old = loader.ReloadAsync(_ => throw new Exception("Published interrupted JSON"));
        await stalled.Waiting.Task.WaitAsync(timeout);
        int published = 0;
        var latest = loader.ReloadAsync(rows =>
        {
            if (rows is not { Length: 0 } || loader.Busy) throw new Exception("Incorrect replacement");
            published++;
        });
        await Task.WhenAll(old, latest).WaitAsync(timeout);
        if (attempts != 2 || published != 1 || stalled.CanRead) throw new Exception("Invalid refresh lifecycle");
        Console.WriteLine("PASS: stalled JSON read canceled and disposed before replacement");
    }

    public static async Task RunAsync()
    {
        var timeout = TimeSpan.FromSeconds(10);
        await CheckInterruptedRead(timeout);
        foreach (var fail in new[] { false, true })
        {
            var entered = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
            using var release = new ManualResetEventSlim();
            int reads = 0, published = 0;
            Favorite[] newest = [new(Guid.NewGuid(), DateTimeOffset.UtcNow, "new", new("译", "说明", [], []))];
            var loader = new FavoriteLoader(_ =>
            {
                if (Interlocked.Increment(ref reads) != 1) return Task.FromResult(newest);
                entered.SetResult();
                if (!release.Wait(timeout)) throw new TimeoutException();
                if (fail) throw new IOException();
                return Task.FromResult<Favorite[]>([]);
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

        var broken = new FavoriteLoader(_ => throw new InvalidDataException());
        bool failed = false;
        await broken.ReloadAsync(snapshot => failed = snapshot is null);
        if (!failed || broken.Busy) throw new Exception("Failed load mistaken for empty history");

        var started = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        using var finish = new ManualResetEventSlim();
        var closing = new FavoriteLoader(_ =>
        {
            started.SetResult();
            if (!finish.Wait(timeout)) throw new TimeoutException();
            return Task.FromResult<Favorite[]>([]);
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
