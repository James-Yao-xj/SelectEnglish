using System.Text;

namespace SelectEnglish;

public enum LearningSection { All, Translation, Vocabulary, Explanation, Expressions, Original }

public static class LearningText
{
    // Navigation only. Historical favorites may exceed the current provider limits.
    public static (string Vocabulary, string Expressions) StudyLabels(Analysis answer) =>
        ($"生词 {answer.Vocabulary.Length} 个", $"固定表达 {answer.Expressions.Length} 条");

    public static string Format(Analysis answer, string? introduction = null)
    {
        const string translation = "译文\n", words = "\n\n生词\n";
        const string explanation = "\n\n整句解释\n", phrases = "\n\n固定表达\n";
        // A translation without study items needs no intermediate growable buffer.
        if (answer.Vocabulary.Length == 0 && answer.Expressions.Length == 0)
        {
            const string middle = words + "无" + explanation;
            const string end = phrases + "无";
            return introduction == null
                ? string.Concat(translation, answer.Translation, middle, answer.SentenceExplanation, end)
                : string.Concat(introduction, "\n\n" + translation, answer.Translation, middle, answer.SentenceExplanation, end);
        }

        var text = new StringBuilder(128);
        if (introduction != null) text.Append(introduction).Append("\n\n");
        text.Append(translation).Append(answer.Translation).Append(words);
        AppendWords(text, answer);
        text.Append(explanation).Append(answer.SentenceExplanation).Append(phrases);
        AppendExpressions(text, answer);
        return text.ToString();
    }

    public static string Section(Analysis answer, LearningSection section, string? original = null)
    {
        if (section == LearningSection.All) return Format(answer, original);
        if (section == LearningSection.Original) return original ?? string.Empty;
        if (section == LearningSection.Translation) return "译文\n" + answer.Translation;
        if (section == LearningSection.Explanation) return "整句解释\n" + answer.SentenceExplanation;
        var text = new StringBuilder();
        if (section == LearningSection.Vocabulary) AppendWords(text.Append("生词\n"), answer);
        else if (section == LearningSection.Expressions) AppendExpressions(text.Append("固定表达\n"), answer);
        else throw new ArgumentOutOfRangeException(nameof(section));
        return text.ToString();
    }

    private static void AppendWords(StringBuilder text, Analysis answer)
    {
        if (answer.Vocabulary.Length == 0) text.Append('无');
        for (int i = 0; i < answer.Vocabulary.Length; i++)
        {
            var word = answer.Vocabulary[i];
            if (i > 0) text.Append('\n');
            text.Append($"{word.Word}   {word.PartOfSpeech}   {word.Meaning}");
        }
    }

    private static void AppendExpressions(StringBuilder text, Analysis answer)
    {
        if (answer.Expressions.Length == 0) text.Append('无');
        for (int i = 0; i < answer.Expressions.Length; i++)
        {
            var phrase = answer.Expressions[i];
            if (i > 0) text.Append("\n\n");
            text.Append($"{phrase.Phrase}   {phrase.Meaning}\n{phrase.Usage}\n{phrase.Example}");
        }
    }
}
