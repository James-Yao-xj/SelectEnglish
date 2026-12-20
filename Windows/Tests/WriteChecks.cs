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
        if (writer.SuccessMessage != "已收藏之前提交的分析结果。")
            throw new Exception("Attributed an earlier save to the new answer");
        await writer.WriteAsync(Unexpected, first, _ => throw new Exception());
        await writer.WriteAsync(() => throw new IOException(), second, rows =>
        {
            if (rows != null || !writer.CanSave || writer.SuccessMessage != null) throw new Exception("Failed save cannot retry");
        });
        await writer.WriteAsync(() => [], null, _ => { });
        if (!writer.CanSave || writer.SuccessMessage != "已删除一条收藏。")
            throw new Exception("Deletion changed translation or reported a save");
        await writer.WriteAsync(() => updated, second, _ => publications++);
        if (writer.CanSave || publications != 2 || writer.SuccessMessage != "已收藏本次分析结果。")
            throw new Exception("Retry did not commit the current translation once");
        await CheckDiskAsync();
        Console.WriteLine("PASS: overlapping writes, identical new translation, delete, failure and retry");
    }

    private static async Task CheckDiskAsync()
    {
        var directory = Directory.CreateTempSubdirectory();
        try
        {
            var store = new Favorites(directory.FullName);
            var source = new ReadingSource("  cafe\u0301 🌱\r\n");
            var candidate = new FavoriteWriter.Candidate(source, new("咖啡", "说明", [], []));
            var writer = new FavoriteWriter { Current = candidate };
            Favorite[] Add() => store.Add(source.Text, candidate.Answer);
            var file = Path.Combine(directory.FullName, "favorites-v1.json");
            using (File.Open(file + ".lock", FileMode.CreateNew, FileAccess.ReadWrite, FileShare.None))
            {
                bool rejected = false;
                await writer.WriteAsync(Add, candidate, rows => rejected = rows is null);
                if (!rejected || !writer.CanSave || File.Exists(file)) throw new Exception("Lock failure lost retry");
            }
            var other = new Favorites(directory.FullName);
            var existing = other.Add("another", candidate.Answer).Single();
            await writer.WriteAsync(Add, candidate, rows =>
            {
                var disk = store.Read();
                if (rows is not [var saved, var previous] || saved.Source != source.Text ||
                    previous.Id != existing.Id || !disk.Select(r => r.Id).SequenceEqual(rows.Select(r => r.Id)))
                    throw new Exception("Published before replacement or lost intervening record");
            });
            if (writer.CanSave) throw new Exception("Committed candidate still active");
            other.Remove(existing);
            var before = File.ReadAllBytes(file);
            bool conflict = false;
            await writer.WriteAsync(() => store.Remove(existing), null, rows => conflict = rows is null);
            if (!conflict || !before.SequenceEqual(File.ReadAllBytes(file)))
                throw new Exception("Stale background removal changed history");
            Console.WriteLine("PASS: background lock failure, retry, committed snapshot and stale removal");
        }
        finally { directory.Delete(true); }
    }
}
