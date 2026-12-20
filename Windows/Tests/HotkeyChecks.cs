namespace SelectEnglish;

internal static class HotkeyChecks
{
    public static void Run()
    {
        foreach (int successAt in new[] { 1, 3, 0 })
        {
            int attempts = 0, releases = 0;
            using var registration = new HotkeyRegistration(() => ++attempts == successAt, () => releases++);
            for (int i = 1; i <= 3; i++)
            {
                bool expected = successAt > 0 && i >= successAt;
                if (registration.TryRegister() != expected || registration.Registered != expected ||
                    attempts != (expected ? successAt : i) || releases != 0)
                    throw new Exception("Unexpected registration retry or release");
            }
            int beforeClose = attempts;
            registration.Dispose();
            registration.Dispose();
            if (registration.Registered || registration.TryRegister() || attempts != beforeClose ||
                releases != (successAt == 0 ? 0 : 1))
                throw new Exception("Incorrect shortcut ownership after close");
        }
        Console.WriteLine("PASS: shortcut conflict, explicit recovery, duplicate attempts and close");
    }
}
