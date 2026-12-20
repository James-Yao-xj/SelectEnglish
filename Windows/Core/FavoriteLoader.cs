using System.Text.Json;

namespace SelectEnglish;

// Owned by the dispatcher. Keep the slot until the previous reader has actually exited.
public sealed class FavoriteLoader(Func<CancellationToken, Task<Favorite[]>> read)
{
    private readonly ReadingWork requests = new();
    private readonly SemaphoreSlim slot = new(1, 1);
    public bool Busy => requests.Busy;
    public void Cancel() => requests.Cancel();

    private async Task<Favorite[]> ReadAsync(CancellationToken token)
    {
        await slot.WaitAsync(token).ConfigureAwait(false);
        try { return await Task.Run(() => read(token), token).ConfigureAwait(false); }
        finally { slot.Release(); }
    }

    public async Task ReloadAsync(Action<Favorite[]?> publish)
    {
        using var request = requests.Begin();
        var token = request.Token;
        Favorite[]? snapshot;
        try { snapshot = await ReadAsync(token); }
        catch (OperationCanceledException) when (token.IsCancellationRequested) { return; }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or JsonException or InvalidDataException)
        {
            snapshot = null;
        }

        // A superseded read may have succeeded or failed after a newer operation started.
        if (request.TryFinish()) publish(snapshot);
    }
}
