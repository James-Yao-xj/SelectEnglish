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
    private const int Limit = 20_000;
    private static readonly TimeSpan Timeout = TimeSpan.FromSeconds(2);
    private readonly HwndSource source;
    private readonly nint handle;
    private readonly Action<string> selected;
    private readonly Action<string, bool> failed;
    private readonly Func<ReadingWork.Operation> beginCapture;
    private int busy;
    private bool disposed;

    public bool Registered { get; private set; }

    public SelectionHotkey(Window window, Func<ReadingWork.Operation> beginCapture,
                           Action<string> selected, Action<string, bool> failed)
    {
        this.beginCapture = beginCapture;
        this.selected = selected;
        this.failed = failed;
        handle = new WindowInteropHelper(window).Handle;
        source = HwndSource.FromHwnd(handle) ?? throw new InvalidOperationException("窗口尚未初始化。");
        source.AddHook(Hook);
        Registered = RegisterHotKey(handle, Id, AltControl | NoRepeat, KeyT);
    }

    private nint Hook(nint hwnd, int message, nint wParam, nint lParam, ref bool handled)
    {
        if (Registered && hwnd == handle && message == HotkeyMessage && wParam == Id &&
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
        using var operation = beginCapture();
        var token = operation.Token;
        // A delayed failure must not pull focus away from a different application.
        void Fail(string reason) => failed(reason, target.Window != 0 && target == Target.Current());

        if (target.Window == 0 || target.Thread == 0 || target.Process == 0 ||
            target.Process == Environment.ProcessId)
        {
            if (operation.TryFinish()) Fail("请在其他应用中选中英文，再按 Ctrl+Alt+T。");
            return;
        }

        // A UIA provider can block indefinitely. Expire publication, but do not
        // queue more calls or release the worker slot until the call returns.
        if (Interlocked.Exchange(ref busy, 1) != 0)
        {
            if (operation.TryFinish()) Fail("上次取词仍在处理中，请稍后重试或手动输入。");
            return;
        }

        var start = Stopwatch.GetTimestamp();
        bool Current() => !token.IsCancellationRequested &&
                          Stopwatch.GetElapsedTime(start) < Timeout && target == Target.Current();
        var work = Task.Run(() =>
        {
            try { return ReadSelection(target, Current); }
            catch (Exception) { return null; } // Never surface provider details or text.
            finally { Volatile.Write(ref busy, 0); }
        });

        string? text;
        try { text = await work.WaitAsync(Timeout); }
        catch (TimeoutException) { text = null; }
        if (disposed || !operation.TryFinish()) return;
        if (!Current()) Fail("取词超时或窗口已切换，请重新选中后重试。");
        else if (string.IsNullOrWhiteSpace(text)) Fail("无法读取有效选区，请尝试手动输入。");
        else if (text.Length > Limit) Fail("选文超过 20,000 个 UTF-16 单元，请缩短后重试。");
        else selected(text);
    }

    private static string? ReadSelection(Target target, Func<bool> current)
    {
        if (!current()) return null;
        var element = AutomationElement.FocusedElement;
        if (element == null) return null;

        // Suppress UIA fallback defaults: unknown password status must fail closed.
        bool Safe() => current() && element.Current.ProcessId == target.Process &&
                       element.GetCurrentPropertyValue(AutomationElement.IsPasswordProperty, true) is false &&
                       element.Current.HasKeyboardFocus && current();

        if (!Safe() || !element.TryGetCurrentPattern(TextPattern.Pattern, out var pattern) ||
            pattern is not TextPattern textPattern || !current()) return null;
        var ranges = textPattern.GetSelection();
        if (ranges is not { Length: 1 } || !Safe()) return null;
        var text = ranges[0].GetText(Limit + 1);
        if (!Safe() || AutomationElement.FocusedElement is not { } focused ||
            !Automation.Compare(element, focused) || !current()) return null;
        return text;
    }

    public void Dispose()
    {
        if (disposed) return;
        disposed = true;
        if (Registered) UnregisterHotKey(handle, Id);
        Registered = false;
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
