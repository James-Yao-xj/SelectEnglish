using System.Globalization;

namespace SelectEnglish;

/// Both operands are already NFC with collapsed whitespace. Never rewrite the displayed text.
internal static class SourceForm
{
    private static bool Atom(string text, int index)
    {
        if (index < 0 || index >= text.Length) return false;
        if (char.IsLowSurrogate(text[index]) && index > 0) index--;
        return text[index] is '+' or '#' or '_' || char.IsLetterOrDigit(text, index)
            || CharUnicodeInfo.GetUnicodeCategory(text, index) is UnicodeCategory.NonSpacingMark
                or UnicodeCategory.SpacingCombiningMark or UnicodeCategory.EnclosingMark
                or UnicodeCategory.LetterNumber or UnicodeCategory.OtherNumber;
    }

    private static bool Connector(char c) => c is '-' or '\'' or '’' or '‐' or '‑';

    private static bool InsideLeft(string source, int start)
    {
        if (start == 0) return false;
        var previous = source[start - 1];
        // Three dots end a clause. A fourth can introduce a technical name like .NET.
        if (previous == '.') return start < 3 || source[start - 2] != '.' || source[start - 3] != '.'
            || (start > 3 && source[start - 4] == '.');
        return Atom(source, start - 1) || (Connector(previous) && Atom(source, start - 2));
    }

    public static bool Contains(string source, string term)
    {
        if (term.Length == 0) return false;
        int offset = 0;
        while (offset <= source.Length - term.Length)
        {
            int start = source.IndexOf(term, offset, StringComparison.OrdinalIgnoreCase);
            if (start < 0) return false;
            int end = start + term.Length;
            bool insideRight = Atom(source, end) || (end < source.Length &&
                (Connector(source[end]) || source[end] == '.') && Atom(source, end + 1));
            if (!insideRight && !InsideLeft(source, start)) return true;
            offset = start + 1;
        }
        return false;
    }
}
