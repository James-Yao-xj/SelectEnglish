namespace SelectEnglish;

public static class ReadingExample
{
    public const string Sentence = "A little curiosity can open doors.";

    public static Analysis? ForEmptyEditor(string text, bool busy)
    {
        if (busy || text.Length != 0) return null;
        return new Analysis(
            "一点好奇心就能带来新的机会。",
            "A little curiosity 是主语，can 表示可能性。这里的 doors 借指新的机会。",
            [new("curiosity", "n.", "好奇心，想要了解事物的愿望")],
            [new("open doors", "带来机会", "常用 open doors for someone 表示为某人创造机会。",
                "Learning a language can open doors for you.")]);
    }
}
