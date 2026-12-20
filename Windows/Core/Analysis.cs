namespace SelectEnglish;

public sealed record Analysis(string Translation, string SentenceExplanation,
                              Vocabulary[] Vocabulary, Expression[] Expressions);
public sealed record Vocabulary(string Word, string PartOfSpeech, string Meaning);
public sealed record Expression(string Phrase, string Meaning, string Usage, string Example);
