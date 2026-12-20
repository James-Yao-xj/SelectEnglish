namespace SelectEnglish;

internal static class LearningTextChecks
{
    public static void Run()
    {
        string[] fields = ["", "  ", "cafe\u0301", "甲\r\n乙", "👨‍👩‍👦", "\n\n固定表达\n", "a\tb"];
        int count = 0;
        foreach (var field in fields)
        foreach (var prefix in new string?[] { null, "", "离线示例  /  预设讲解", field })
        foreach (int words in new[] { 0, 1, 8, 12 })
        foreach (int phrases in new[] { 0, 1, 5, 11 })
        {
            var data = new Analysis(field, field + "!",
                Enumerable.Range(0, words).Select(i => new Vocabulary(field + i, "n", field)).ToArray(),
                Enumerable.Range(0, phrases).Select(i => new Expression(field, field + i, "用法", field)).ToArray());
            if (LearningText.StudyLabels(data) != ($"生词 {words} 个", $"固定表达 {phrases} 条"))
                throw new Exception("Study labels disagreed with saved array lengths");
            var expected = (prefix == null ? "" : prefix + "\n\n") + Reference(data);
            if (LearningText.Format(data, prefix) != expected) throw new Exception("Changed learning text");
            if (LearningText.Section(data, LearningSection.All, prefix) != expected ||
                LearningText.Section(data, LearningSection.Original, prefix) != (prefix ?? string.Empty))
                throw new Exception("Original-only or full text lost the stored source");
            var expectedWords = data.Vocabulary.Select(v => $"{v.Word}   {v.PartOfSpeech}   {v.Meaning}");
            var expectedPhrases = data.Expressions.Select(x => $"{x.Phrase}   {x.Meaning}\n{x.Usage}\n{x.Example}");
            if (LearningText.Section(data, LearningSection.All) != Reference(data) ||
                LearningText.Section(data, LearningSection.Translation) != "译文\n" + data.Translation ||
                LearningText.Section(data, LearningSection.Explanation) != "整句解释\n" + data.SentenceExplanation ||
                LearningText.Section(data, LearningSection.Vocabulary) != "生词\n" + string.Join("\n", expectedWords.DefaultIfEmpty("无")) ||
                LearningText.Section(data, LearningSection.Expressions) != "固定表达\n" + string.Join("\n\n", expectedPhrases.DefaultIfEmpty("无")))
                throw new Exception("Section display mixed fields or changed text");
            count++;
        }
        var longSource = "  café\r\n译文\n" + new string('文', 30000) + "🐈e\u0301\n ";
        var sample = ReadingExample.ForEmptyEditor("", false)!;
        if (!ReferenceEquals(LearningText.Section(sample, LearningSection.Original, longSource), longSource))
            throw new Exception("Stored original was copied or reformatted");
        foreach (var section in new[] { LearningSection.Translation, LearningSection.Vocabulary,
                                        LearningSection.Explanation, LearningSection.Expressions })
            if (LearningText.Section(sample, section, longSource) != LearningText.Section(sample, section))
                throw new Exception("Original text appeared in an answer-only section");
        Console.WriteLine("PASS: unabridged favorite original, Unicode and answer-only section isolation");
        if (LearningText.StudyLabels(sample) != ("生词 1 个", "固定表达 1 条"))
            throw new Exception("Example navigation counts changed");
        Console.WriteLine($"PASS: {count} full and section comparisons, labels, sample and exact separators");
    }

    // Original join-based presentation is the compatibility oracle.
    private static string Reference(Analysis a)
    {
        var words = a.Vocabulary.Select(v => $"{v.Word}   {v.PartOfSpeech}   {v.Meaning}");
        var phrases = a.Expressions.Select(x => $"{x.Phrase}   {x.Meaning}\n{x.Usage}\n{x.Example}");
        return $"译文\n{a.Translation}\n\n生词\n{string.Join("\n", words.DefaultIfEmpty("无"))}" +
               $"\n\n整句解释\n{a.SentenceExplanation}\n\n固定表达\n{string.Join("\n\n", phrases.DefaultIfEmpty("无"))}";
    }
}
