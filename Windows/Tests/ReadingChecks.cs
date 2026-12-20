namespace SelectEnglish;

internal static class ReadingChecks
{
    public static void Run()
    {
        // The previous expression is an independent oracle for comparison copies.
        string[] pieces = ["", " ", "\t", "\r\n", "\u0085", "\u00a0", "\u2003", "\u200b",
                           "\u2028", "\u2029", "\u3000", "e", "\u0301", "🐈", "中文", "a b"];
        foreach (var a in pieces)
        foreach (var b in pieces)
        foreach (var c in pieces)
        {
            var input = a + b + c;
            var expected = System.Text.RegularExpressions.Regex.Replace(input.Trim(), @"\s+", " ").Normalize();
            if (SourceForm.Normalize(input) != expected) throw new Exception("Source whitespace mismatch");
        }
        Console.WriteLine("PASS: 4096 Unicode comparison forms match trim, regex and NFC");

        // Exhaust short combinations, including a CRLF formed across two pieces.
        string[] parts = ["", "\r", "\n", "\r\n", "a", "A", "\0", "\u0085", "\u2028", "🐈"];
        var samples = (from a in parts from b in parts from c in parts select a + b + c).Distinct().ToArray();
        static string Lines(string text) => text.Replace("\r\n", "\n").Replace('\r', '\n');
        var normalized = samples.Select(Lines).ToArray();
        foreach (var raw in samples)
        {
            var candidate = new ReadingSource(raw);
            var expected = raw.Contains('\0') ? null : Lines(raw);
            for (int i = 0; i < samples.Length; i++)
                if (candidate.MatchesDisplay(samples[i]) != (expected == normalized[i]))
                    throw new Exception("Display comparison changed a line break or non-break");
        }
        Console.WriteLine($"PASS: {samples.Length * samples.Length} raw/editor line comparisons");

        const string original = " e\u0301\r\nA\n🐈\r";
        var source = new ReadingSource(original);
        if (!source.MatchesDisplay(original) || !source.MatchesDisplay(" e\u0301\nA\r\n🐈\n") ||
            source.MatchesDisplay(original.Trim()) || source.MatchesDisplay(original.Normalize()) ||
            source.MatchesDisplay(original + "!") || source.MatchesDisplay(original.Replace("A", "a")) ||
            source.Text != original || new ReadingSource("a\0b").MatchesDisplay("a\0b"))
            throw new Exception("Raw source identity or display check failed");

        var exact = new ReadingSource(new string('x', 19997) + "\n🐈");
        var displayed = exact.Text.Replace("\n", "\r\n");
        if (!exact.MatchesDisplay(displayed) ||
            exact.LengthHint() != "20,000 / 20,000 UTF-16 单元" ||
            new ReadingSource(displayed).LengthHint() != "超出 1 个 UTF-16 单元，请缩短原文" ||
            new ReadingSource("").LengthHint() != "0 / 20,000 UTF-16 单元" ||
            new ReadingSource(" e\u0301🐈 ").LengthHint() != "6 / 20,000 UTF-16 单元" ||
            new ReadingSource(new string(' ', 22000)).LengthHint() != "超出 2,000 个 UTF-16 单元，请缩短原文")
            throw new Exception("Length hint changed the raw UTF-16 budget");
        if (ReadingSource.InputProblem(exact.Text) != null || ReadingSource.InputProblem(original) != null)
            throw new Exception("Valid raw input rejected");
        foreach (var invalid in new[] { "", " \r\n", displayed, "private\0text", "private\ud800", "private\ufffe" })
            if (ReadingSource.InputProblem(invalid) is not { Length: > 0 } problem || problem.Contains("private"))
                throw new Exception("Missing or unredacted input guidance");
        var blank = ReadingSource.InputProblem(" \t\u3000\n");
        var excess = ReadingSource.InputProblem(displayed);
        if (blank == null || !blank.Contains("输入") || blank.Contains("20,000") || blank.Contains("Ctrl+Alt+T") ||
            excess == null || !excess.Contains("20,000") || !excess.Contains("缩短") ||
            ReadingSource.InputProblem("") != blank || ReadingSource.InputProblem(new string(' ', 22000)) != excess ||
            ReadingSource.InputProblem("private\0") is not { } malformed || malformed == blank || malformed == excess)
            throw new Exception("Missing distinct blank, excessive or malformed draft guidance");
        Console.WriteLine("PASS: exact captured length, edited CRLF, emoji and oversized drafts");

        var rendered = original.Replace("\r\n", "\n");
        if (!source.MatchesDisplay(rendered, new ReadingSource(original), out bool retain) || !retain ||
            !source.MatchesDisplay(rendered, new ReadingSource(rendered), out retain) || retain ||
            !source.MatchesDisplay(original, null, out retain) || retain ||
            source.MatchesDisplay(original.Trim(), source, out retain) || retain ||
            !source.MatchesDisplay(original, new ReadingSource(original.Normalize()), out retain) || retain)
            throw new Exception("Retry crossed the exact raw-source boundary");

        foreach (var draft in new[] { " ", "\r\n", original, ReadingExample.Sentence })
            if (ReadingExample.ForEmptyEditor(draft, false) != null) throw new Exception("Overwrote draft");
        if (ReadingExample.ForEmptyEditor("", true) != null) throw new Exception("Interrupted capture");
        var demo = ReadingExample.ForEmptyEditor("", false);
        if (demo is null || !demo.HasCompleteText() ||
            !SourceForm.Contains(ReadingExample.Sentence, demo.Vocabulary.Single().Word) ||
            !SourceForm.Contains(ReadingExample.Sentence, demo.Expressions.Single().Phrase))
            throw new Exception("Example does not explain its own source");
        Console.WriteLine("PASS: exact retry source, idle-only offline example and preserved drafts");

        var work = new ReadingWork();
        if (work.TryBeginCapture(false) != null || work.Busy)
            throw new Exception("Invalid target acquired a capture slot");
        using var prior = work.TryBeginCapture(true)!;
        if (work.TryBeginCapture(false) != null || !prior.Token.IsCancellationRequested ||
            prior.TryFinish() || work.Busy)
            throw new Exception("Lost target left a stale selection active");
        using var submitted = work.TryBeginTranslation()!;
        if (work.TryBeginCapture(false) != null || submitted.Token.IsCancellationRequested ||
            !submitted.TryFinish() || work.Busy)
            throw new Exception("Invalid shortcut stole translation completion");
        Console.WriteLine("PASS: invalid shortcut preserves submitted work and retires stale selection");

        using var old = work.TryBeginTranslation()!;
        using var capture = work.TryBeginCapture(true)!;
        if (!old.Token.IsCancellationRequested || old.TryFinish() || !work.Busy)
            throw new Exception("Late translation can take over a new capture");
        using var manual = work.TryBeginTranslation()!;
        if (!capture.Token.IsCancellationRequested || capture.TryFinish() || !work.Busy)
            throw new Exception("Late selection can replace manual input");
        work.Cancel();
        if (manual.TryFinish() || !manual.Token.IsCancellationRequested || work.Busy)
            throw new Exception("Cancelled translation could publish");

        using var selected = work.Begin();
        if (!selected.TryFinish() || selected.TryFinish()) throw new Exception("Capture must finish once");
        using var translation = work.TryBeginTranslation()!;
        selected.Dispose();
        if (!work.Translating || translation.Token.IsCancellationRequested || !translation.TryFinish() ||
            translation.TryFinish() || work.Busy) throw new Exception("Stale cleanup disrupted handoff");

        using (var retry = work.TryBeginTranslation())
        {
            if (retry == null || work.TryBeginTranslation() != null || !retry.TryFinish())
                throw new Exception("Completed translation did not permit exactly one retry");
        }
        using var pending = work.Begin();
        work.Cancel();
        work.Cancel();
        if (!pending.Token.IsCancellationRequested || pending.TryFinish()) throw new Exception("Late capture after close");
        Console.WriteLine("PASS: capture supersession, cancel, handoff and single publication");
    }
}
