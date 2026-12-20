using System.Globalization;
using System.Text;

namespace SelectEnglish;

public static class FavoritePreview
{
    public static string SavedTime(DateTimeOffset saved) =>
        saved.ToString("yyyy-MM-dd HH:mm zzz", CultureInfo.InvariantCulture);

    public static string AccessibleName(Favorite row) =>
        $"原文 {SingleLine(row.Source)}，译文 {SingleLine(row.Result.Translation)}，收藏时间 {SavedTime(row.Saved)}";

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
            if (element.IsWhiteSpace() || element[0] == '\0')
            {
                space = label.Length > 0;
                continue;
            }
            if (label.Length + (space ? 1 : 0) + size > 80) return label.Append('…').ToString();
            if (space) label.Append(' ');
            label.Append(element);
            space = false;
        }
        return label.ToString();
    }
}
