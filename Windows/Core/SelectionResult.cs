namespace SelectEnglish;

// Never retain text on failure or include it in generated diagnostic strings.
public sealed class SelectionResult
{
    public const int Limit = ReadingSource.Limit;
    public string? Text { get; }
    public string? Guidance { get; }

    private SelectionResult(string? text, string? guidance) => (Text, Guidance) = (text, guidance);

    public static SelectionResult Unavailable { get; } =
        new(null, "无法安全读取选区，请重新选择或改用手动输入。");
    public static SelectionResult Unsupported { get; } =
        new(null, "当前控件未提供可读取的文字，请改用手动输入。");
    private static readonly SelectionResult Empty =
        new(null, "没有选中可用文字，请拖选一段英文再按 Ctrl+Alt+T。");
    private static readonly SelectionResult Multiple =
        new(null, "检测到多段选区，请只选一段连续的文字。");

    // Called only after the adapter verifies the focused control. Do not fetch
    // any range text when there is no unambiguous single selection.
    public static SelectionResult ReadRange(int count, Func<string?> read, Func<bool> stillSafe)
    {
        // Focus can move between controls in the same foreground window.
        if (!stillSafe()) return Unavailable;
        if (count == 0) return Empty;
        if (count != 1) return Multiple;
        var text = read();
        if (!stillSafe()) return Unavailable;
        if (string.IsNullOrWhiteSpace(text)) return Empty;
        if (text.Length > Limit) return new(null, "选文超过 20,000 个 UTF-16 单元，请缩短后重试。");
        if (!ReadingSource.CanCompare(text)) return new(null, "选文含无效字符，请重新选择或手动输入。");
        return new(text, null);
    }
}
