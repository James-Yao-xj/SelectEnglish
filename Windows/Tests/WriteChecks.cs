namespace SelectEnglish;

internal static class WriteChecks
{
    public static async Task RunAsync()
    {
        var timeout = TimeSpan.FromSeconds(10);
        var first = new FavoriteWriter.Candidate(new("test"), new("译", "说明", [], []));
        var second = first with { };
        var writer = new FavoriteWriter { Current = first };
        using var gate = new ManualResetEventSlim();
        var entered = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        Favorite[] updated = [new(Guid.NewGuid(), DateTimeOffset.UtcNow, "test", first.Answer)];
        int publications = 0;
        var saving = writer.WriteAsync(() =>
        {
            entered.SetResult();
            if (!gate.Wait(timeout)) throw new TimeoutException();
            return updated;
        }, first, rows =>
        {
            if (writer.Busy || !ReferenceEquals(rows, updated)) throw new Exception("Wrong publication");
            publications++;
        });
        await entered.Task.WaitAsync(timeout);
        if (!writer.Busy || writer.CanSave || publications != 0) throw new Exception("Optimistic save");
        Favorite[] Unexpected() => throw new Exception("Stale or overlapping mutation");
        await writer.WriteAsync(Unexpected, first, _ => throw new Exception());
        await writer.WriteAsync(Unexpected, null, _ => throw new Exception());
        writer.Current = second;
        gate.Set();
        await saving.WaitAsync(timeout);
        if (!writer.CanSave || !ReferenceEquals(writer.Current, second) || publications != 1)
            throw new Exception("Old save consumed identical new translation");
        await writer.WriteAsync(Unexpected, first, _ => throw new Exception());
        await writer.WriteAsync(() => throw new IOException(), second, rows =>
        {
            if (rows != null || !writer.CanSave) throw new Exception("Failed save cannot retry");
        });
        await writer.WriteAsync(() => [], null, _ => { });
        if (!writer.CanSave) throw new Exception("Deletion consumed a translation");
        await writer.WriteAsync(() => updated, second, _ => publications++);
        if (writer.CanSave || publications != 2) throw new Exception("Retry did not commit once");
        Console.WriteLine("PASS: overlapping writes, identical new translation, delete, failure and retry");
    }
}
