namespace SelectEnglish;

internal static class SearchChecks
{
    public static void Run()
    {
        var row = new Favorite(Guid.NewGuid(), DateTimeOffset.UtcNow, "cafe\u0301 🐈", new Analysis(
            "译文", "explanation", [new("vocabulary", "noun", "生词含义")],
            [new("fixed phrase", "短语含义", "usage", "last example")]));
        foreach (var query in new[] { "", "e\u0301", "🐈", "译文", "EXPLANATION", "abu", "noun",
                                      "生词含义", "fixed ph", "短语含义", "USAGE", "last example" })
            if (!row.Matches(query)) throw new Exception("Lost searchable field");
        foreach (var query in new[] { "café", "🐈译文", "fixed  phrase", row.Id.ToString() })
            if (row.Matches(query)) throw new Exception("Search changed field or comparison boundaries");
        Console.WriteLine("PASS: persisted fields, ordinal case, Unicode and search boundaries");
    }
}
