namespace SelectEnglish;

// An unresponsive provider can outlive its caller. Never queue a second read behind it.
public sealed class SelectionWorker
{
    private int busy;

    // No task means the previous synchronous call still owns the slot.
    public Task<SelectionResult>? TryRead(Func<SelectionResult> read, TimeSpan timeout, CancellationToken token)
    {
        if (Interlocked.CompareExchange(ref busy, 1, 0) != 0) return null;
        // Do not pass the token to Task.Run: even pre-start cancellation must release the slot.
        var work = Task.Run(() =>
        {
            try { return token.IsCancellationRequested ? SelectionResult.Unavailable : read(); }
            catch (Exception) { return SelectionResult.Unavailable; } // Do not surface provider exceptions or text.
            finally { Volatile.Write(ref busy, 0); }
        });
        return work.WaitAsync(timeout, token);
    }
}
