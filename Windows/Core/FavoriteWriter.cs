using System.Text.Json;

namespace SelectEnglish;

// Dispatcher-owned. Once admitted, a disk mutation must run to completion.
public sealed class FavoriteWriter
{
    public sealed record Candidate(ReadingSource Source, Analysis Answer)
    {
        public override string ToString() => nameof(Candidate);
    }
    public Candidate? Current { get; set; }
    public bool Busy { get; private set; }
    public bool CanSave => !Busy && Current != null;

    public async Task WriteAsync(Func<Favorite[]> write, Candidate? saving, Action<Favorite[]?> publish)
    {
        if (Busy || (saving != null && !ReferenceEquals(saving, Current))) return;
        Busy = true;
        Favorite[]? updated;
        try { updated = await Task.Run(write); }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or JsonException or InvalidDataException)
        {
            updated = null;
        }
        finally { Busy = false; }

        if (updated != null && saving != null && ReferenceEquals(saving, Current)) Current = null;
        publish(updated);
    }
}
