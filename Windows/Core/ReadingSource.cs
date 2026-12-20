namespace SelectEnglish;

/// A text editor can represent a captured line break as CRLF. Keep the original
/// for translation and saving, but only while the editor still shows that source.
public sealed record ReadingSource(string Text)
{
    public const int Limit = 20_000;

    // U+FFFE survives UTF-8 encoding but fails .NET normalization during source matching.
    internal static bool CanCompare(string text) => !text.Contains('\ufffe') && Analysis.ValidText(text);

    public static string? InputProblem(string text)
    {
        if (text is { Length: > Limit } || string.IsNullOrWhiteSpace(text))
            return "请选中非空英文，长度上限为 20,000 个 UTF-16 单元。";
        return CanCompare(text) ? null : "原文包含无法处理的字符，请重新选取。";
    }

    public string LengthHint() => Text.Length > Limit
        ? FormattableString.Invariant($"超出 {Text.Length - Limit:N0} 个 UTF-16 单元，请缩短原文")
        : FormattableString.Invariant($"{Text.Length:N0} / {Limit:N0} UTF-16 单元");

    // Display equivalence alone cannot authorize reusing an answer for another raw source.
    public bool CanRetainAnswer(ReadingSource? previous, string displayed) =>
        previous?.Text == Text && MatchesDisplay(displayed);

    public bool MatchesDisplay(string displayed)
    {
        if (Text.Contains('\0')) return false;
        if (Text == displayed) return true;
        static string Lines(string value) => value.Replace("\r\n", "\n").Replace('\r', '\n');
        return Lines(Text) == Lines(displayed);
    }
}
