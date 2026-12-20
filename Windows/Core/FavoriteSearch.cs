namespace SelectEnglish;

// Called from the dispatcher with a snapshot that is never edited in place.
public sealed class FavoriteSearch
{
    private readonly ReadingWork requests = new();
    private Guid? beforeMiss;
    private Results? published;
    internal sealed record Results(Favorite[] Rows, List<FavoriteMatch> Sections);
    public bool Busy => requests.Busy;
    public void Cancel()
    {
        published = null;
        requests.Cancel();
    }

    public async Task FindAsync(Favorite[] rows, string input, bool typing, Action<Favorite[]> publish)
    {
        published = null;
        using var request = requests.Begin();
        var token = request.Token;
        // Keep ordinary clears synchronous without scanning a large paste on the dispatcher.
        const int immediateBlankLimit = 1024;
        if (rows.Length == 0 || (input.Length <= immediateBlankLimit && string.IsNullOrWhiteSpace(input)))
        {
            if (request.TryFinish()) publish(rows);
            return;
        }

        Results? matches;
        try
        {
            if (typing) await Task.Delay(90, token);
            matches = await Task.Run(() =>
            {
                var query = input.Trim();
                return query.Length == 0 ? null : Filter(rows, query, token);
            }, token);
        }
        catch (OperationCanceledException) when (token.IsCancellationRequested) { return; }

        // A separate caller continuation could run after another query or reload.
        if (!request.TryFinish()) return;
        published = matches;
        publish(matches?.Rows ?? rows);
    }

    internal static Results Filter(Favorite[] rows, string query, CancellationToken token)
    {
        List<FavoriteMatch> sections = [];
        IEnumerable<Favorite> Hits()
        {
            foreach (var row in rows)
            {
                var section = row.FirstMatch(query, token);
                if (section == FavoriteMatch.None) continue;
                sections.Add(section);
                yield return row;
            }
        }
        return new Results(Hits().ToArray(), sections);
    }

    public (LearningSection Section, string Label)? MatchHint(Favorite[]? visible, int index, Favorite? selected)
    {
        if (published is not { } result || !ReferenceEquals(result.Rows, visible) ||
            (uint)index >= (uint)result.Rows.Length || !ReferenceEquals(result.Rows[index], selected))
            return null;
        return result.Sections[index] switch
        {
            FavoriteMatch.Source => (LearningSection.Original, "匹配原文"),
            FavoriteMatch.Translation => (LearningSection.Translation, "匹配译文"),
            FavoriteMatch.Explanation => (LearningSection.Explanation, "匹配整句解释"),
            FavoriteMatch.Vocabulary => (LearningSection.Vocabulary, "匹配生词"),
            FavoriteMatch.Expressions => (LearningSection.Expressions, "匹配固定表达"),
            _ => null
        };
    }

    public readonly record struct Neighbors(Guid? Next, Guid? Previous);

    // The index is a hint in the old filtered view only. Never apply it to fresh data.
    public static Neighbors Around(Favorite[] visible, int index, Favorite selected) =>
        new(Adjacent(visible, index, selected, forward: true)?.Id,
            Adjacent(visible, index, selected, forward: false)?.Id);

    public static Favorite? Adjacent(Favorite[] visible, int index, Favorite selected, bool forward)
    {
        if ((uint)index >= (uint)visible.Length || !ReferenceEquals(visible[index], selected))
            return null;
        int target = index + (forward ? 1 : -1);
        return (uint)target < (uint)visible.Length ? visible[target] : null;
    }

    // A section choice belongs only to this exact destination, never a later reload or list click.
    public readonly record struct DetailMove(Favorite Target, LearningSection Section)
    {
        public LearningSection SectionFor(Favorite actual) =>
            ReferenceEquals(Target, actual) ? Section : LearningSection.All;
    }

    public static DetailMove? MoveDetail(Favorite[] visible, int index, Favorite selected, bool forward,
                                         LearningSection current, bool keepSection)
    {
        var target = Adjacent(visible, index, selected, forward);
        return target == null ? null : new DetailMove(target, keepSection ? current : LearningSection.All);
    }

    public Favorite? RestoreSelection(Favorite[] matches, Guid? previous, bool hasRows, Neighbors fallback = default)
    {
        // Only published empty filters carry a hint. Never retain the old record.
        previous ??= beforeMiss;
        beforeMiss = hasRows && matches.Length == 0 ? previous : null;
        return Select(matches, previous, fallback);
    }

    internal static Favorite? Select(Favorite[] matches, Guid? previous, Neighbors fallback = default)
    {
        Favorite? Find(Guid? id) => id is Guid value ? Array.Find(matches, row => row.Id == value) : null;
        return Find(previous) ?? Find(fallback.Next) ?? Find(fallback.Previous) ?? matches.FirstOrDefault();
    }
}
