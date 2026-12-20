namespace SelectEnglish;

internal static class ReadingChecks
{
    public static void Run()
    {
        var work = new ReadingWork();
        using var old = work.Begin();
        using var capture = work.Begin();
        if (!old.Token.IsCancellationRequested || old.TryFinish() || !work.Busy)
            throw new Exception("Late translation can take over a new capture");
        using var manual = work.Begin();
        if (!capture.Token.IsCancellationRequested || capture.TryFinish() || !work.Busy)
            throw new Exception("Late selection can replace manual input");
        work.Cancel();
        if (manual.TryFinish() || !manual.Token.IsCancellationRequested || work.Busy)
            throw new Exception("Cancelled translation could publish");

        using var selected = work.Begin();
        if (!selected.TryFinish() || selected.TryFinish()) throw new Exception("Capture must finish once");
        using var translation = work.Begin();
        selected.Dispose();
        if (!work.Busy || translation.Token.IsCancellationRequested || !translation.TryFinish() ||
            translation.TryFinish() || work.Busy) throw new Exception("Stale cleanup disrupted handoff");

        using var pending = work.Begin();
        work.Cancel();
        work.Cancel();
        if (!pending.Token.IsCancellationRequested || pending.TryFinish()) throw new Exception("Late capture after close");
        Console.WriteLine("PASS: capture supersession, cancel, handoff and single publication");
    }
}
