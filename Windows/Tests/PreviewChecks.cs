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
        Console.WriteLine("PASS: bounded single-line labels, Unicode clusters and full-field search");
    }
}
