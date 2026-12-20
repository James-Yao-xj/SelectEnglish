namespace SelectEnglish;

internal static class SelectionWorkerChecks
{
    public static async Task RunAsync()
    {
        var watchdog = TimeSpan.FromSeconds(5);
        foreach (bool cancel in new[] { true, false })
        {
            var worker = new SelectionWorker();
            var entered = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
            using var release = new ManualResetEventSlim();
            using var stop = new CancellationTokenSource();
            int calls = 0;
            SelectionResult Read()
            {
                Interlocked.Increment(ref calls);
                entered.SetResult();
                release.Wait(watchdog);
                return SelectionResult.ReadRange(1, () => "late", () => true);
            }
            var pending = worker.TryRead(Read, cancel ? TimeSpan.FromMinutes(1) : TimeSpan.Zero, stop.Token)!;
            await entered.Task.WaitAsync(watchdog);
            try
            {
                if (cancel) stop.Cancel();
                try { await pending.WaitAsync(watchdog); throw new Exception("Late selection escaped"); }
                catch (OperationCanceledException e) when (cancel && e.CancellationToken == stop.Token) { }
                catch (TimeoutException) when (!cancel && pending.IsFaulted) { }
                for (int i = 0; i < 100; i++)
                    if (worker.TryRead(Read, watchdog, default) != null)
                        throw new Exception("Queued overlapping provider read");
            }
            finally { release.Set(); }

            using var recovery = new CancellationTokenSource(watchdog);
            Task<SelectionResult>? next;
            var fresh = SelectionResult.ReadRange(1, () => "fresh", () => true);
            while ((next = worker.TryRead(() => fresh, watchdog, default)) == null)
                await Task.Delay(1, recovery.Token);
            if (await next != fresh || calls != 1) throw new Exception("Worker did not recover");
            if (await worker.TryRead(() => throw new Exception("private"), watchdog, default)! != SelectionResult.Unavailable)
                throw new Exception("Provider error leaked");
        }
        Console.WriteLine("PASS: canceled and expired selection waits retain one worker until recovery");
    }
}
