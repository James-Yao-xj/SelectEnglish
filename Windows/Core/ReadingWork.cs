namespace SelectEnglish;

/// Dispatcher-owned. A capture supersedes a translation immediately, even before
/// the selection provider returns. Only the cancellation token crosses threads.
public sealed class ReadingWork
{
    private Operation? current;
    public bool Busy => current != null;

    public Operation Begin()
    {
        var previous = current;
        var next = new Operation(this);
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

        internal Operation(ReadingWork owner)
        {
            this.owner = owner;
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
