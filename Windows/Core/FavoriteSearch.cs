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
        rows.Where(row =>
        {
            token.ThrowIfCancellationRequested();
            return row.Matches(query);
        }).ToArray();

    public static Favorite? Select(Favorite[] matches, Guid? previous) =>
        (previous is Guid id ? Array.Find(matches, row => row.Id == id) : null) ?? matches.FirstOrDefault();
}
