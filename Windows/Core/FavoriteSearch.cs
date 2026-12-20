namespace SelectEnglish;

// Called from the dispatcher with a snapshot that is never edited in place.
public sealed class FavoriteSearch
{
    private readonly ReadingWork requests = new();
    public bool Busy => requests.Busy;
    public void Cancel() => requests.Cancel();

    public async Task<Favorite[]?> FindAsync(Favorite[] rows, string input, bool typing)
    {
        using var request = requests.Begin();
        var token = request.Token;
        var query = input.Trim();
        if (query.Length == 0 || rows.Length == 0)
            return request.TryFinish() ? rows : null;

        try
        {
            if (typing) await Task.Delay(90, token);
            var matches = await Task.Run(() => Filter(rows, query, token), token);
            return request.TryFinish() ? matches : null;
        }
        catch (OperationCanceledException) when (token.IsCancellationRequested) { return null; }
    }

    internal static Favorite[] Filter(Favorite[] rows, string query, CancellationToken token) =>
        rows.Where(row => row.Matches(query, token)).ToArray();

    public readonly record struct Neighbors(Guid? Next, Guid? Previous);

    // The index is a hint in the old filtered view only. Never apply it to fresh data.
    public static Neighbors Around(Favorite[] visible, int index, Favorite selected)
    {
        if ((uint)index >= (uint)visible.Length || !ReferenceEquals(visible[index], selected))
            return default;
        return new(index + 1 < visible.Length ? visible[index + 1].Id : null,
                   index > 0 ? visible[index - 1].Id : null);
    }

    public static Favorite? Select(Favorite[] matches, Guid? previous, Neighbors fallback = default)
    {
        Favorite? Find(Guid? id) => id is Guid value ? Array.Find(matches, row => row.Id == value) : null;
        return Find(previous) ?? Find(fallback.Next) ?? Find(fallback.Previous) ?? matches.FirstOrDefault();
    }
}
