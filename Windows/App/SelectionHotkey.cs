using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Interop;

namespace SelectEnglish;

/// Created and disposed on the window dispatcher. Only WM_HOTKEY initiates a read.
internal sealed class SelectionHotkey : IDisposable
{
    private const int Id = 0x5345, HotkeyMessage = 0x0312;
    private const uint AltControl = 3, NoRepeat = 0x4000, KeyT = 0x54;
    private static readonly TimeSpan Timeout = TimeSpan.FromSeconds(2);
    private readonly HwndSource source;
    private readonly nint handle;
    private readonly Action<string> selected;
    private readonly Action<string, bool> failed;
    private readonly ReadingWork work;
    private readonly Action started;
    private readonly SelectionWorker worker = new();
    private bool disposed;

    private readonly HotkeyRegistration registration;

    public bool TryRegister() => !source.IsDisposed && registration.TryRegister();

    public SelectionHotkey(Window window, ReadingWork work, Action started,
                           Action<string> selected, Action<string, bool> failed)
    {
        this.work = work;
        this.started = started;
        this.selected = selected;
        this.failed = failed;
        handle = new WindowInteropHelper(window).Handle;
        source = HwndSource.FromHwnd(handle) ?? throw new InvalidOperationException("窗口尚未初始化。");
        registration = new(() => RegisterHotKey(handle, Id, AltControl | NoRepeat, KeyT),
                           () => UnregisterHotKey(handle, Id));
        source.AddHook(Hook);
    }

    private nint Hook(nint hwnd, int message, nint wParam, nint lParam, ref bool handled)
    {
        if (registration.Registered && hwnd == handle && message == HotkeyMessage && wParam == Id &&
            ((lParam.ToInt64() >> 16) & 0xffff) == KeyT && (lParam.ToInt64() & 0xf) == AltControl)
        {
            handled = true;
            Capture();
        }
        return 0;
    }

    private readonly record struct Target(nint Window, uint Thread, uint Process)
    {
        public static Target Current()
        {
            var window = GetForegroundWindow();
            var thread = GetWindowThreadProcessId(window, out var process);
            return new(window, thread, process);
        }
    }

    private async void Capture()
    {
        var target = Target.Current();
        bool external = target.Window != 0 && target.Thread != 0 && target.Process != 0 &&
                        target.Process != Environment.ProcessId;
        using var operation = work.TryBeginCapture(external);
        if (operation == null)
        {
            if (!work.Busy) failed("请在其他应用中选中英文，再按 Ctrl+Alt+T。", false);
            return;
        }

        started();
        var token = operation.Token;
        // A delayed failure must not pull focus away from a different application.
        void Fail(string reason) => failed(reason, target == Target.Current());

        var start = Stopwatch.GetTimestamp();
        bool Current() => !token.IsCancellationRequested &&
                          Stopwatch.GetElapsedTime(start) < Timeout && target == Target.Current();
        var pending = worker.TryRead(() => ReadSelection(target, Current), Timeout, token);
        if (pending == null)
        {
            if (operation.TryFinish()) Fail("上次取词仍在处理中，请稍后重试或手动输入。");
            return;
        }

        SelectionResult result;
        try { result = await pending; }
        catch (OperationCanceledException) when (token.IsCancellationRequested) { return; }
        catch (TimeoutException) { result = SelectionResult.Unavailable; }
        if (disposed || !operation.TryFinish()) return;
        if (!Current()) Fail("取词超时或窗口已切换，请重新选中后重试。");
        else if (result.Text is { } text) selected(text);
        else Fail(result.Guidance!);
    }

    private static SelectionResult ReadSelection(Target target, Func<bool> current)
    {
        if (!current()) return SelectionResult.Unavailable;
        var element = AutomationElement.FocusedElement;
        if (element == null) return SelectionResult.Unavailable;

        // Suppress UIA fallback defaults: unknown password status must fail closed.
        bool Safe() => current() && element.Current.ProcessId == target.Process &&
                       element.GetCurrentPropertyValue(AutomationElement.IsPasswordProperty, true) is false &&
                       element.Current.HasKeyboardFocus && current();

        if (!Safe()) return SelectionResult.Unavailable;
        if (!element.TryGetCurrentPattern(TextPattern.Pattern, out var pattern) ||
            pattern is not TextPattern textPattern)
            return Safe() ? SelectionResult.Unsupported : SelectionResult.Unavailable;
        if (!current()) return SelectionResult.Unavailable;
        var ranges = textPattern.GetSelection();
        if (ranges == null || !Safe()) return SelectionResult.Unavailable;
        return SelectionResult.ReadRange(ranges.Length,
            () => ranges[0].GetText(SelectionResult.Limit + 1),
            () => Safe() && AutomationElement.FocusedElement is { } focused &&
                  Automation.Compare(element, focused) && current());
    }

    public void Dispose()
    {
        if (disposed) return;
        disposed = true;
        registration.Dispose();
        if (!source.IsDisposed) source.RemoveHook(Hook);
    }

    [DllImport("user32.dll")]
    private static extern bool RegisterHotKey(nint hwnd, int id, uint modifiers, uint key);
    [DllImport("user32.dll")]
    private static extern bool UnregisterHotKey(nint hwnd, int id);
    [DllImport("user32.dll")]
    private static extern nint GetForegroundWindow();
    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(nint hwnd, out uint process);
}
