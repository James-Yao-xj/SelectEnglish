using System.Text;

namespace SelectEnglish;

public static class LearningText
{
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
        if (answer.Vocabulary.Length == 0) text.Append('无');
        for (int i = 0; i < answer.Vocabulary.Length; i++)
        {
            var word = answer.Vocabulary[i];
            if (i > 0) text.Append('\n');
            text.Append($"{word.Word}   {word.PartOfSpeech}   {word.Meaning}");
        }
        text.Append(explanation).Append(answer.SentenceExplanation).Append(phrases);
        if (answer.Expressions.Length == 0) text.Append('无');
        for (int i = 0; i < answer.Expressions.Length; i++)
        {
            var phrase = answer.Expressions[i];
            if (i > 0) text.Append("\n\n");
            text.Append($"{phrase.Phrase}   {phrase.Meaning}\n{phrase.Usage}\n{phrase.Example}");
        }
        return text.ToString();
    }
}
