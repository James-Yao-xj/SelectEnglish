using System.Text;

namespace SelectEnglish;

public sealed record Analysis(string Translation, string SentenceExplanation,
                              Vocabulary[] Vocabulary, Expression[] Expressions)
{
    public override string ToString() => nameof(Analysis);

    private static readonly UTF8Encoding StrictUtf8 = new(false, true);

    // Apply current input policy only to new data. Older files keep their read contract.
    internal static bool ValidText(string? text)
    {
        if (string.IsNullOrWhiteSpace(text) || text.Contains('\0')) return false;
        try { StrictUtf8.GetByteCount(text); }
        catch (EncoderFallbackException) { return false; }
        return true;
    }

    internal bool HasCompleteText() =>
        ValidText(Translation) && ValidText(SentenceExplanation) &&
        Vocabulary is not null && Vocabulary.All(v => v is not null &&
            ValidText(v.Word) && ValidText(v.PartOfSpeech) && ValidText(v.Meaning)) &&
        Expressions is not null && Expressions.All(e => e is not null &&
            ValidText(e.Phrase) && ValidText(e.Meaning) && ValidText(e.Usage) && ValidText(e.Example));
}
public sealed record Vocabulary(string Word, string PartOfSpeech, string Meaning)
{
    public override string ToString() => nameof(Vocabulary);
}
public sealed record Expression(string Phrase, string Meaning, string Usage, string Example)
{
    public override string ToString() => nameof(Expression);
}
