namespace SelectEnglish;

internal static class SearchChecks
{
    public static async Task RunAsync()
    {
        var row = new Favorite(Guid.NewGuid(), DateTimeOffset.UtcNow, "cafe\u0301 🐈", new Analysis(
            "译文", "explanation", [new("vocabulary", "noun", "生词含义")],
            [new("fixed phrase", "短语含义", "usage", "last example")]));
        foreach (var query in new[] { "", "e\u0301", "🐈", "译文", "EXPLANATION", "abu", "noun",
                                      "生词含义", "fixed ph", "短语含义", "USAGE", "last example" })
            if (!row.Matches(query)) throw new Exception("Lost searchable field");
        foreach (var query in new[] { "café", "🐈译文", "fixed  phrase", row.Id.ToString() })
            if (row.Matches(query)) throw new Exception("Search changed field or comparison boundaries");
        var second = row with { Id = Guid.NewGuid(), Source = "Another" };
        Favorite[] rows = [row, second];
        var search = new FavoriteSearch();
        var stale = search.FindAsync(rows, "Another", true);
        var cleared = await search.FindAsync(rows, "  ", true);
        if (!ReferenceEquals(cleared, rows) || await stale != null || search.Busy)
            throw new Exception("Clear failed to supersede typing");
        var canceled = search.FindAsync(rows, "word", true);
        search.Cancel();
        if (await canceled != null || search.Busy) throw new Exception("Published canceled results");
        var matches = await search.FindAsync(rows, "  EXPLANATION ", false);
        if (matches is null || !matches.SequenceEqual(rows) ||
            FavoriteSearch.Select(matches, second.Id) != second || FavoriteSearch.Select(matches, null) != row ||
            FavoriteSearch.Select([second], row.Id) != second || FavoriteSearch.Select([], row.Id) != null)
            throw new Exception("Order or selection mismatch");
        try
        {
            FavoriteSearch.Filter(rows, "absent", new CancellationToken(true));
            throw new Exception("Canceled scan completed");
        }
        catch (OperationCanceledException) { }
        Console.WriteLine("PASS: search supersession, clear, cancellation and UUID selection");
        Console.WriteLine("PASS: persisted fields, ordinal case, Unicode and search boundaries");
    }
}
