namespace SelectEnglish;

// Dispatcher-owned. RegisterHotKey can create duplicate registrations for the
// same window and ID, so never call it again after the first success.
public sealed class HotkeyRegistration(Func<bool> register, Action unregister) : IDisposable
{
    private bool disposed;
    public bool Registered { get; private set; }

    public bool TryRegister()
    {
        if (!disposed && !Registered) Registered = register();
        return Registered;
    }

    public void Dispose()
    {
        disposed = true;
        if (!Registered) return;
        Registered = false;
        unregister();
    }
}
