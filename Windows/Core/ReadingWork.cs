namespace SelectEnglish;

/// Dispatcher-owned. A capture supersedes a translation immediately, even before
/// the selection provider returns. Only the cancellation token crosses threads.
public sealed class ReadingWork
{
    private Operation? current;
    public bool Busy => current != null;

    public bool Translating => current?.IsTranslation == true;

    public Operation Begin() => Begin(false);

    public Operation? TryBeginCapture(bool externalTarget)
    {
        if (externalTarget) return Begin();
        // Losing the target invalidates an older selection, not submitted text.
        if (!Translating) Cancel();
        return null;
    }

    // Edits already invalidate current work. While HTTP owns this slot another
    // manual submission would resend the same input and session settings.
    public Operation? TryBeginTranslation() => Translating ? null : Begin(true);

    private Operation Begin(bool translation)
    {
        var previous = current;
        var next = new Operation(this, translation);
        current = next;
        previous?.Cancel();
        return next;
    }

    public void Cancel()
    {
        var previous = current;
        current = null;
        previous?.Cancel();
    }

    public sealed class Operation : IDisposable
    {
        private readonly ReadingWork owner;
        private readonly CancellationTokenSource cancellation = new();
        public CancellationToken Token { get; }

        internal bool IsTranslation { get; }

        internal Operation(ReadingWork owner, bool translation)
        {
            this.owner = owner;
            IsTranslation = translation;
            Token = cancellation.Token;
        }

        internal void Cancel() => cancellation.Cancel();

        public bool TryFinish()
        {
            if (owner.current != this) return false;
            owner.current = null;
            return true;
        }

        public void Dispose()
        {
            if (TryFinish()) Cancel();
            cancellation.Dispose();
        }
    }
}
