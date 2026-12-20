using System.Text.Json;

namespace SelectEnglish;

internal static class PreviewChecks
{
    public static void Run()
    {
        var prefix = new string('a', 79);
        foreach (var (input, expected) in new[] {
            ("\r\n  A\u00a0\t B\u2028\u2029C\r", "A B C"),
            ("  cafe\u0301  🧑‍💻", "cafe\u0301 🧑‍💻"), ("甲\0乙", "甲 乙"),
            (prefix + "b", prefix + "b"), (prefix + "🐈", prefix + "…"),
            (prefix + "e\u0301", prefix + "…"), (prefix + "👨‍👩‍👦", prefix + "…"),
            (new string(' ', 1023) + "🐈", "…"), (new string(' ', 1022) + "🐈", "🐈"),
            ("ok " + "x" + new string('\u0301', 100000), "ok…"),
            (new string('\n', 2000) + "late", "…")
        })
        {
            if (FavoritePreview.SingleLine(input) != expected) throw new Exception("Preview boundary failed");
        }
        var row = new Favorite(Guid.NewGuid(), DateTimeOffset.UtcNow, prefix + "\r\nlate",
            new Analysis("  例\n子", "说明", [], []));
        var bytes = JsonSerializer.SerializeToUtf8Bytes(row);
        if (FavoritePreview.SingleLine(row.Source).Contains("late") || !row.Matches("late") ||
            FavoritePreview.SingleLine(row.Result.Translation) != "例 子" ||
            !bytes.SequenceEqual(JsonSerializer.SerializeToUtf8Bytes(row)))
            throw new Exception("Preview affected saved data or search");
        var saved = new DateTimeOffset(2026, 12, 20, 23, 59, 58, TimeSpan.FromMinutes(345));
        var first = row with { Saved = saved, Source = "  cafe\u0301\r\n🐈 " };
        var second = first with { Id = Guid.NewGuid(), Result = first.Result with { Translation = "另一译文" } };
        var later = first with { Id = Guid.NewGuid(), Saved = saved.AddMinutes(1) };
        if (FavoritePreview.AccessibleName(first) != "原文 cafe\u0301 🐈，译文 例 子，收藏时间 2026-12-20 23:59 +05:45" ||
            !FavoritePreview.AccessibleName(second).Contains("另一译文") ||
            !FavoritePreview.AccessibleName(later).EndsWith("2026-12-21 00:00 +05:45", StringComparison.Ordinal) ||
            FavoritePreview.SavedTime(saved.ToOffset(TimeSpan.FromHours(-4))) != "2026-12-20 14:14 -04:00")
            throw new Exception("Saved row name lost translation, date or offset");
        var large = first with
        {
            Source = prefix + "🐈hidden",
            Result = first.Result with { Translation = "译" + new string('\u0301', 100000) + "hidden" }
        };
        var before = JsonSerializer.SerializeToUtf8Bytes(large);
        if (FavoritePreview.AccessibleName(large) != $"原文 {prefix}…，译文 …，收藏时间 2026-12-20 23:59 +05:45" ||
            !large.Matches("hidden") || !before.SequenceEqual(JsonSerializer.SerializeToUtf8Bytes(large)))
            throw new Exception("Automation label exposed full fields or changed data");
        Console.WriteLine("PASS: duplicate source labels, offset dates and bounded accessible text");
        Console.WriteLine("PASS: bounded single-line labels, Unicode clusters and full-field search");
    }
}
