namespace SelectEnglish;

/// A text editor can represent a captured line break as CRLF. Keep the original
/// for translation and saving, but only while the editor still shows that source.
public sealed record ReadingSource(string Text)
{
    // Display equivalence alone cannot authorize reusing an answer for another raw source.
    public bool CanRetainAnswer(ReadingSource? previous, string displayed) =>
        previous?.Text == Text && MatchesDisplay(displayed);

    public bool MatchesDisplay(string displayed)
    {
        if (Text.Contains('\0')) return false;
        if (Text == displayed) return true;
        static string Lines(string value) => value.Replace("\r\n", "\n").Replace('\r', '\n');
        return Lines(Text) == Lines(displayed);
    }
}
