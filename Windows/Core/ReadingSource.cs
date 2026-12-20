namespace SelectEnglish;

/// A text editor can represent a captured line break as CRLF. Keep the original
/// for translation and saving, but only while the editor still shows that source.
public sealed record ReadingSource(string Text)
{
    public override string ToString() => nameof(ReadingSource);

    public const int Limit = 20_000;

    // U+FFFE survives UTF-8 encoding but fails .NET normalization during source matching.
    internal static bool CanCompare(string text) => !text.Contains('\ufffe') && Analysis.ValidText(text);

    public static string? InputProblem(string text)
    {
        if (text is { Length: > Limit })
            return "原文超过 20,000 个 UTF-16 单元，请缩短后重试。";
        if (string.IsNullOrWhiteSpace(text))
            return "请先输入英文，或在其他应用中选中英文后按 Ctrl+Alt+T。";
        return CanCompare(text) ? null : "原文包含无法处理的字符，请重新选取。";
    }

    public string LengthHint() => Text.Length > Limit
        ? FormattableString.Invariant($"超出 {Text.Length - Limit:N0} 个 UTF-16 单元，请缩短原文")
        : FormattableString.Invariant($"{Text.Length:N0} / {Limit:N0} UTF-16 单元");

    // Display equivalence alone cannot authorize reusing an answer for another raw source.
    public bool MatchesDisplay(string displayed, ReadingSource? previous, out bool canRetainAnswer)
    {
        bool matches = MatchesDisplay(displayed);
        canRetainAnswer = matches && previous?.Text == Text;
        return matches;
    }

    public bool MatchesDisplay(string displayed)
    {
        if (Text.Contains('\0')) return false;
        if (Text == displayed) return true;

        // Compare ordinary text verbatim. Only CR, LF and CRLF are interchangeable.
        var raw = Text.AsSpan();
        var editor = displayed.AsSpan();
        while (true)
        {
            int end = raw.IndexOfAny('\r', '\n');
            if (end < 0) return raw.SequenceEqual(editor);
            if (end >= editor.Length || editor[end] is not ('\r' or '\n') ||
                !raw[..end].SequenceEqual(editor[..end])) return false;
            raw = AfterBreak(raw[end..]);
            editor = AfterBreak(editor[end..]);
        }

        static ReadOnlySpan<char> AfterBreak(ReadOnlySpan<char> rest) =>
            rest.StartsWith("\r\n") ? rest[2..] : rest[1..];
    }
}
