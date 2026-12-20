using System.Globalization;
using System.Text;

namespace SelectEnglish;

public static class FavoritePreview
{
    public static string SavedTime(DateTimeOffset saved) =>
        saved.ToString("yyyy-MM-dd HH:mm:ss zzz", CultureInfo.InvariantCulture);

    public static string AccessibleName(Favorite row) =>
        $"原文 {SingleLine(row.Source)}，译文 {SingleLine(row.Result.Translation)}，收藏时间 {SavedTime(row.Saved)}";

    public static string DeletePrompt(Favorite row)
    {
        return $"删除这条收藏？删除后无法撤销。\n\n原文　{SingleLine(row.Source)}\n" +
               $"译文　{SingleLine(row.Result.Translation)}\n收藏时间　{SavedTime(row.Saved)}";
    }

    public static string SingleLine(string text)
    {
        const int limit = 1024;
        // Bound even the first grapheme scan. Drop the last element of a cut prefix:
        // another combining mark or part of an emoji may still follow it.
        int length = Math.Min(text.Length, limit);
        if (length < text.Length && char.IsHighSurrogate(text[length - 1])) length--;
        var remaining = text.AsSpan(0, length);
        var label = new StringBuilder(80);
        bool space = false;
        while (!remaining.IsEmpty)
        {
            int size = StringInfo.GetNextTextElementLength(remaining);
            if (size == remaining.Length && length < text.Length) return label.Append('…').ToString();
            var element = remaining[..size];
            remaining = remaining[size..];
            // Keep field boundaries in labels and prompts. Preserve emoji joiners.
            if (element.IsWhiteSpace() || char.IsControl(element[0]) ||
                element[0] is '\u061C' or '\u200E' or '\u200F' or >= '\u202A' and <= '\u202E'
                    or >= '\u2066' and <= '\u2069')
            {
                space = label.Length > 0;
                continue;
            }
            if (label.Length + (space ? 1 : 0) + size > 80) return label.Append('…').ToString();
            if (space) label.Append(' ');
            label.Append(element);
            space = false;
        }
        // Classify the bounded label as a whole. Format characters may be
        // essential parts of visible text, including joined emoji.
        var result = label.ToString();
        foreach (var rune in result.EnumerateRunes())
            if (!Rune.IsWhiteSpace(rune) && Rune.GetUnicodeCategory(rune) != UnicodeCategory.Format)
                return result;
        return "（无可显示内容）";
    }
}
