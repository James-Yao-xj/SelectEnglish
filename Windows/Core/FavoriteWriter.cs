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
    public string? SuccessMessage { get; private set; }
    public bool CanSave => !Busy && Current != null;

    public async Task WriteAsync(Func<Favorite[]> write, Candidate? saving, Action<Favorite[]?> publish)
    {
        if (Busy || (saving != null && !ReferenceEquals(saving, Current))) return;
        Busy = true;
        SuccessMessage = null;
        Favorite[]? updated;
        try { updated = await Task.Run(write); }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or JsonException or InvalidDataException)
        {
            updated = null;
        }
        finally { Busy = false; }

        if (updated != null)
        {
            // Report the submitted instance even if a newer, identical answer arrived.
            if (saving == null) SuccessMessage = "已删除一条收藏。";
            else if (ReferenceEquals(saving, Current))
            {
                Current = null;
                SuccessMessage = "已收藏本次分析结果。";
            }
            else SuccessMessage = "已收藏之前提交的分析结果。";
        }
        publish(updated);
    }
}
