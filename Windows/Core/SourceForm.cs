using System.Text;
using System.Globalization;

namespace SelectEnglish;

/// Normalize comparison copies only. Never rewrite displayed text.
internal static class SourceForm
{
    public static string Normalize(string text)
    {
        var input = text.AsSpan().Trim();
        int length = input.Length;
        bool replace = false;
        // A trimmed span cannot start with whitespace. Count extra units in
        // each run so a large field needs no growable intermediate buffer.
        for (int i = 1; i < input.Length; i++)
        {
            if (!char.IsWhiteSpace(input[i])) continue;
            if (input[i] != ' ') replace = true;
            if (char.IsWhiteSpace(input[i - 1])) length--;
        }
        if (!replace && length == input.Length)
            return (input.Length == text.Length ? text : input.ToString()).Normalize();

        return string.Create(length, input, static (output, value) =>
        {
            int written = 0;
            foreach (char c in value)
            {
                if (!char.IsWhiteSpace(c)) output[written++] = c;
                else if (output[written - 1] != ' ') output[written++] = ' ';
            }
        }).Normalize();
    }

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

    // Ignore surrounding punctuation for the isolated-word rule only. Contains still
    // checks the original comparison form, including technical prefixes and suffixes.
    public static string Unwrap(string text)
    {
        int first = -1, last = 0, offset = 0;
        foreach (var rune in text.EnumerateRunes())
        {
            int start = offset;
            offset += rune.Utf16SequenceLength;
            if (Rune.IsWhiteSpace(rune) || Rune.IsPunctuation(rune)) continue;
            if (first < 0) first = start;
            last = offset;
        }
        return first < 0 ? "" : text[first..last];
    }

    public static bool IsSingleWord(string unwrapped)
    {
        if (unwrapped.EndsWith("++", StringComparison.Ordinal)) unwrapped = unwrapped[..^2];
        else if (unwrapped.EndsWith('+')) unwrapped = unwrapped[..^1];

        bool letter = false, component = false;
        foreach (var rune in unwrapped.EnumerateRunes())
        {
            if (Rune.IsLetter(rune)) letter = true;
            else if (rune.IsBmp && Connector((char)rune.Value))
            {
                if (!component) return false;
                component = false;
                continue;
            }
            else if (!Rune.IsDigit(rune) && Rune.GetUnicodeCategory(rune) is not
                     (UnicodeCategory.NonSpacingMark or UnicodeCategory.SpacingCombiningMark
                      or UnicodeCategory.EnclosingMark)) return false;
            component = true;
        }
        return letter && component;
    }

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
            // Skip only positions that would fail the same left boundary check.
            // A later valid phrase can still overlap the rejected occurrence.
            offset = start + 1;
            while (offset <= source.Length - term.Length && InsideLeft(source, offset)) offset++;
        }
        return false;
    }
}
