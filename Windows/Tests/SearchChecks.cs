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
        foreach (var (query, section) in new[] {
            ("🐈", FavoriteMatch.Source), ("译文", FavoriteMatch.Translation),
            ("EXPLANATION", FavoriteMatch.Explanation), ("abu", FavoriteMatch.Vocabulary),
            ("noun", FavoriteMatch.Vocabulary), ("生词含义", FavoriteMatch.Vocabulary),
            ("fixed ph", FavoriteMatch.Expressions), ("短语含义", FavoriteMatch.Expressions),
            ("usage", FavoriteMatch.Expressions), ("last example", FavoriteMatch.Expressions),
            ("missing", FavoriteMatch.None)
        })
            if (row.FirstMatch(query, default) != section) throw new Exception("Incorrect search section");
        var overlap = row with { Result = row.Result with { Translation = "猫", SentenceExplanation = "猫 noun" } };
        if (overlap.FirstMatch("猫", default) != FavoriteMatch.Translation ||
            overlap.FirstMatch("noun", default) != FavoriteMatch.Explanation ||
            (overlap with { Source = "猫" }).FirstMatch("猫", default) != FavoriteMatch.Source)
            throw new Exception("Search field priority changed");
        Console.WriteLine("PASS: first search section, nested fields and priority");
        // Cancellation checkpoints must not truncate larger historical lists.
        using var active = new CancellationTokenSource();
        foreach (int count in new[] { 63, 64, 65, 129 })
        {
            var words = Enumerable.Repeat(row.Result.Vocabulary[0], count).ToArray();
            var phrases = Enumerable.Repeat(row.Result.Expressions[0], count).ToArray();
            words[^1] = words[^1] with { PartOfSpeech = "tail-word" };
            phrases[^1] = phrases[^1] with { Example = "tail-example" };
            var large = row with { Result = row.Result with { Vocabulary = words, Expressions = phrases } };
            foreach (string query in new[] { "TAIL-WORD", "tail-example" })
                if (!large.Matches(query) || FavoriteSearch.Filter([large], query, active.Token).Rows.Single() != large)
                    throw new Exception("Search skipped the tail of a historical list");
        }
        var second = row with { Id = Guid.NewGuid(), Source = "Another" };
        Favorite[] rows = [row, second];
        var third = row with { Id = Guid.NewGuid() };
        var fourth = row with { Id = Guid.NewGuid() };
        Favorite[] visible = [row, second, third, fourth];
        var neighbors = FavoriteSearch.Around(visible, 1, second);
        var revised = third with { Source = "new content" };
        var last = FavoriteSearch.Around(visible, 3, fourth);
        if (!ReferenceEquals(FavoriteSearch.Select([fourth, row, revised], second.Id, neighbors), revised) ||
            FavoriteSearch.Select([fourth, row], second.Id, neighbors) != row ||
            FavoriteSearch.Select([row, second, third], fourth.Id, last) != third ||
            FavoriteSearch.Select([fourth], second.Id, neighbors) != fourth ||
            FavoriteSearch.Select([], second.Id, neighbors) != null ||
            FavoriteSearch.Select(visible, second.Id, neighbors) != second ||
            FavoriteSearch.Around(visible, 0, row) != new FavoriteSearch.Neighbors(second.Id, null) ||
            FavoriteSearch.Around([row], 0, row) != default ||
            FavoriteSearch.Around(visible, -1, row) != default ||
            FavoriteSearch.Around(visible, 2, revised) != default)
            throw new Exception("Neighbor selection used stale positions or objects");
        Console.WriteLine("PASS: filtered neighbors, stale indices, refreshed identity and empty results");
        var filtered = FavoriteSearch.Filter(visible, "🐈", default).Rows;
        if (!ReferenceEquals(FavoriteSearch.Adjacent(filtered, 0, row, true), third) ||
            !ReferenceEquals(FavoriteSearch.Adjacent(filtered, 1, third, false), row) ||
            FavoriteSearch.Adjacent(filtered, 0, row, false) != null ||
            FavoriteSearch.Adjacent(filtered, 2, fourth, true) != null ||
            FavoriteSearch.Adjacent(filtered, 1, third with { }, true) != null ||
            FavoriteSearch.Adjacent([], -1, row, false) != null ||
            FavoriteSearch.Adjacent([row], 0, row, true) != null)
            throw new Exception("Detail navigation escaped the filtered view");
        Console.WriteLine("PASS: adjacent visible rows, no wrap or stale-instance navigation");
        foreach (var section in Enum.GetValues<LearningSection>())
        foreach (bool forward in new[] { true, false })
        foreach (bool keep in new[] { true, false })
        {
            int index = forward ? 0 : 1;
            int edge = forward ? 0 : filtered.Length - 1;
            var origin = filtered[index];
            var to = filtered[1 - index];
            if (FavoriteSearch.MoveDetail(filtered, index, origin, forward, section, keep) is not { } move ||
                !ReferenceEquals(move.Target, to) ||
                move.SectionFor(to) != (keep ? section : LearningSection.All) ||
                move.SectionFor(to with { }) != LearningSection.All ||
                FavoriteSearch.MoveDetail(filtered, index, origin with { }, forward, section, keep) != null ||
                FavoriteSearch.MoveDetail(filtered, edge, filtered[edge], !forward, section, keep) != null)
                throw new Exception("Section retention escaped explicit adjacent navigation");
        }
        Console.WriteLine("PASS: 24 adjacent section choices, stale destination and boundary stops");
        var search = new FavoriteSearch();
        if (search.RestoreSelection([], third.Id, true) != null ||
            search.RestoreSelection([], null, true) != null ||
            !ReferenceEquals(search.RestoreSelection([row, revised], null, true), revised))
            throw new Exception("Lost place after consecutive search misses");
        if (search.RestoreSelection(visible, null, true) != row)
            throw new Exception("Reused a consumed search hint");
        search.RestoreSelection([], second.Id, true);
        if (search.RestoreSelection([fourth, row], null, true) != fourth)
            throw new Exception("Restored a row outside the current filter");
        search.RestoreSelection([], second.Id, true);
        search.RestoreSelection([], null, false);
        if (search.RestoreSelection(visible, null, true) != row ||
            search.RestoreSelection([fourth, row, revised], second.Id, true, neighbors) != revised)
            throw new Exception("Empty library or deletion fallback retained a stale selection");
        Console.WriteLine("PASS: search misses, refreshed UUID, consumed hint and empty library");
        async Task<Favorite[]?> Find(Favorite[] snapshot, string input, bool typing)
        {
            Favorite[]? bound = null;
            await search.FindAsync(snapshot, input, typing, result =>
            {
                if (search.Busy || bound != null) throw new Exception("Premature or duplicate search callback");
                bound = result;
            });
            return bound;
        }

        // Exercise the same published section and body used by keyboard navigation.
        foreach (var (query, expected) in new[] {
            ("🐈", LearningSection.Original), ("译文", LearningSection.Translation),
            ("EXPLANATION", LearningSection.Explanation), ("abu", LearningSection.Vocabulary),
            ("noun", LearningSection.Vocabulary), ("生词含义", LearningSection.Vocabulary),
            ("fixed ph", LearningSection.Expressions), ("短语含义", LearningSection.Expressions),
            ("USAGE", LearningSection.Expressions), ("last example", LearningSection.Expressions)
        })
        {
            var result = (await Find([row], query, false))!;
            if (search.MatchHint(result, 0, row) is not { } hint || hint.Section != expected ||
                !LearningText.Section(row.Result, hint.Section, row.Source).Contains(query, StringComparison.OrdinalIgnoreCase))
                throw new Exception("Matched section did not contain the searched field");
        }
        Console.WriteLine("PASS: all ten searchable fields resolve to readable study sections");

        // Identical source text can match in different fields, even after nonmatching rows.
        var nested = third with { Result = third.Result with { Translation = "last example" } };
        var skipped = second with { Result = second.Result with { Expressions = [] } };
        var hits = (await Find([skipped, row, nested], " LAST example ", false))!;
        if (hits.Length != 2 || search.MatchHint(hits, 0, row) != (LearningSection.Expressions, "匹配固定表达") ||
            search.MatchHint(hits, 1, nested) != (LearningSection.Translation, "匹配译文") || search.MatchHint(hits, -1, row) != null ||
            search.MatchHint(hits, 2, null) != null || search.MatchHint(hits, 1, row) != null ||
            search.MatchHint(hits, 0, row with { }) != null || search.MatchHint([.. hits], 0, row) != null)
            throw new Exception("Match hint used a stale row or incorrect section");
        var replaced = Find(rows, "Another", true);
        if (search.MatchHint(hits, 0, row) != null) throw new Exception("Pending query retained old hints");
        var same = (await Find(rows, "noun", false))!;
        if (await replaced != null || search.MatchHint(same, 0, row) != (LearningSection.Vocabulary, "匹配生词") ||
            search.MatchHint(hits, 0, row) != null) throw new Exception("Old search replaced current hints");
        search.Cancel();
        if (search.MatchHint(same, 0, row) != null) throw new Exception("Canceled hints retained");
        var bySource = (await Find(rows, "🐈", false))!;
        if (search.MatchHint(bySource, 0, row) != (LearningSection.Original, "匹配原文")) throw new Exception("Missing source hint");
        var stale = Find(rows, "Another", true);
        var cleared = await Find(rows, "  ", true);
        if (!ReferenceEquals(cleared, rows) || await stale != null || search.Busy ||
            search.MatchHint(cleared, 0, row) != null || search.MatchHint(bySource, 0, row) != null)
            throw new Exception("Clear failed to supersede typing");
        string padding = new('\u3000', 65536);
        if (!Find(rows, " \t\u3000", true).IsCompletedSuccessfully ||
            !Find([], padding, true).IsCompletedSuccessfully)
            throw new Exception("Ordinary blank or empty snapshot was delayed");
        var longHits = (await Find(rows, padding + "nOuN" + padding, false))!;
        if (search.MatchHint(longHits, 0, row) != (LearningSection.Vocabulary, "匹配生词"))
            throw new Exception("Large padded search lost its hint");
        var all = await Find(rows, padding, false);
        if (!ReferenceEquals(all, rows) || search.MatchHint(all, 0, row) != null || search.Busy)
            throw new Exception("Long blank created filtered rows or retained a hint");
        Console.WriteLine("PASS: search Unicode trimming for long input and immediate small clears");
        var canceled = Find(rows, "word", true);
        search.Cancel();
        if (await canceled != null || search.Busy) throw new Exception("Published canceled results");
        var matches = await Find(rows, "  EXPLANATION ", false);
        if (matches is null || !matches.SequenceEqual(rows) || search.MatchHint(matches, 0, row) != (LearningSection.Explanation, "匹配整句解释") ||
            FavoriteSearch.Select(matches, second.Id) != second || FavoriteSearch.Select(matches, null) != row ||
            FavoriteSearch.Select([second], row.Id) != second || FavoriteSearch.Select([], row.Id) != null)
            throw new Exception("Order or selection mismatch");
        try
        {
            FavoriteSearch.Filter(rows, "absent", new CancellationToken(true));
            throw new Exception("Canceled scan completed");
        }
        catch (OperationCanceledException) { }
        Console.WriteLine("PASS: search hints, supersession, clear, cancellation and UUID selection");
        Console.WriteLine("PASS: persisted fields, ordinal case, Unicode and search boundaries");
    }
}
