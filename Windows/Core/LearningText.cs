using System.Text;

namespace SelectEnglish;

public static class LearningText
{
    public static string Format(Analysis answer, string? introduction = null)
    {
        var text = new StringBuilder(128);
        if (introduction != null) text.Append(introduction).Append("\n\n");
        text.Append("译文\n").Append(answer.Translation).Append("\n\n生词\n");
        if (answer.Vocabulary.Length == 0) text.Append('无');
        for (int i = 0; i < answer.Vocabulary.Length; i++)
        {
            var word = answer.Vocabulary[i];
            if (i > 0) text.Append('\n');
            text.Append($"{word.Word}   {word.PartOfSpeech}   {word.Meaning}");
        }
        text.Append("\n\n整句解释\n").Append(answer.SentenceExplanation).Append("\n\n固定表达\n");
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
