using System.Text.Json;

namespace SelectEnglish;

internal static class PreviewChecks
{
    private static void CheckImplicitFormatting()
    {
        const string marker = "private-synthetic-🐈";
        var source = new ReadingSource(marker);
        var word = new Vocabulary(marker, marker, marker);
        var phrase = new Expression(marker, marker, marker, marker);
        var answer = new Analysis(marker, marker, [word], [phrase]);
        var row = new Favorite(Guid.NewGuid(), DateTimeOffset.UnixEpoch, marker, answer);
        var saving = new FavoriteWriter.Candidate(source, answer);
        object[] values = [source, word, phrase, answer, row, saving];
        var exposed = values.Where(value => $"{value}" != value.GetType().Name)
                            .Select(value => value.GetType().Name).ToArray();
        if (exposed.Length != 0) throw new Exception("Implicit text exposure in " + string.Join(", ", exposed));

        var restored = JsonSerializer.Deserialize<Favorite>(JsonSerializer.SerializeToUtf8Bytes(row));
        if (restored == null || !row.SameSnapshot(restored) || !restored.Matches(marker) ||
            !FavoritePreview.AccessibleName(row).Contains(marker) || !LearningText.Format(answer).Contains(marker))
            throw new Exception("Implicit formatting affected explicit data use");
        Console.WriteLine("PASS: private record formatting, explicit display, search and storage");
    }

    public static void Run()
    {
        CheckImplicitFormatting();
        var prefix = new string('a', 79);
        foreach (var (input, expected) in new[] {
            ("\r\n  A\u00a0\t B\u2028\u2029C\r", "A B C"),
            ("  cafe\u0301  🧑‍💻", "cafe\u0301 🧑‍💻"), ("甲\0乙", "甲 乙"),
            (prefix + "b ", prefix + "b"), (prefix + "bc", prefix + "b…"),
            (prefix + " b", prefix + "…"), (prefix + "b", prefix + "b"), (prefix + "🐈", prefix + "…"),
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
        var rapid = first with { Id = Guid.NewGuid(), Saved = saved.AddSeconds(1) };
        if (FavoritePreview.AccessibleName(first) == FavoritePreview.AccessibleName(rapid) ||
            FavoritePreview.DeletePrompt(first) == FavoritePreview.DeletePrompt(rapid))
            throw new Exception("Duplicate previews hid different save seconds");
        var tied = first with { Id = Guid.NewGuid(), Saved = saved.AddMilliseconds(1) };
        if (FavoritePreview.AccessibleName(first) != FavoritePreview.AccessibleName(tied) ||
            FavoritePreview.DeletePrompt(first) != FavoritePreview.DeletePrompt(tied) ||
            first.SameSnapshot(tied) || FavoriteSearch.Select([first, tied], tied.Id)?.Id != tied.Id)
            throw new Exception("Same-second labels became row identity");
        if (FavoritePreview.AccessibleName(first) != "原文 cafe\u0301 🐈，译文 例 子，收藏时间 2026-12-20 23:59:58 +05:45" ||
            !FavoritePreview.AccessibleName(second).Contains("另一译文") ||
            !FavoritePreview.AccessibleName(later).EndsWith("2026-12-21 00:00:58 +05:45", StringComparison.Ordinal) ||
            FavoritePreview.SavedTime(saved.ToOffset(TimeSpan.FromHours(-4))) != "2026-12-20 14:14:58 -04:00")
            throw new Exception("Saved row name lost translation, date or offset");
        var large = first with
        {
            Source = prefix + "🐈hidden",
            Result = first.Result with { Translation = "译" + new string('\u0301', 100000) + "hidden" }
        };
        var before = JsonSerializer.SerializeToUtf8Bytes(large);
        if (FavoritePreview.AccessibleName(large) != $"原文 {prefix}…，译文 …，收藏时间 2026-12-20 23:59:58 +05:45" ||
            !large.Matches("hidden") || !before.SequenceEqual(JsonSerializer.SerializeToUtf8Bytes(large)))
            throw new Exception("Automation label exposed full fields or changed data");
        var controls = first with
        {
            Source = "A\r\n\u2028B\u202eC\u2066D\u2069\t🧑‍💻",
            Result = first.Result with { Translation = "\0\u001b\u0085" }
        };
        const string placeholder = "（无可显示内容）";
        foreach (var hidden in new[] { "\u202e\u2069", "\0\u001b\u0085", "\u200b \u200d\ufeff", "\U000E0001" })
        {
            var invisible = first with { Source = hidden, Result = first.Result with { Translation = hidden } };
            if (FavoritePreview.SingleLine(hidden) != placeholder ||
                !FavoritePreview.AccessibleName(invisible).StartsWith($"原文 {placeholder}，译文 {placeholder}，", StringComparison.Ordinal) ||
                !FavoritePreview.DeletePrompt(invisible).Contains($"原文　{placeholder}\n译文　{placeholder}") ||
                !invisible.Matches(hidden) || LearningText.Section(invisible.Result, LearningSection.Original, invisible.Source) != hidden)
                throw new Exception("Invisible preview disagreed with prompt, search or original");
        }
        if (FavoritePreview.SingleLine("\u0600A 🧑‍💻") != "\u0600A 🧑‍💻")
            throw new Exception("Visible text lost its format characters");
        var prompt = FavoritePreview.DeletePrompt(controls);
        if (prompt != "删除这条收藏？删除后无法撤销。\n\n原文　A B C D 🧑‍💻\n译文　（无可显示内容）\n收藏时间　2026-12-20 23:59:58 +05:45" ||
            FavoritePreview.DeletePrompt(large).Contains("hidden") ||
            FavoritePreview.DeletePrompt(first) == FavoritePreview.DeletePrompt(second) ||
            FavoritePreview.DeletePrompt(first) == FavoritePreview.DeletePrompt(later) ||
            !controls.Matches("\u202e"))
            throw new Exception("Unsafe or ambiguous delete preview");
        Console.WriteLine("PASS: bounded delete prompt, control characters and saved time");
        Console.WriteLine("PASS: duplicate source labels, second precision, tied labels, offset dates and bounded accessible text");
        Console.WriteLine("PASS: bounded single-line labels, Unicode clusters and full-field search");
    }
}
