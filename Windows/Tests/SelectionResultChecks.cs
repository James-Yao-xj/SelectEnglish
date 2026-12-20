namespace SelectEnglish;

internal static class SelectionResultChecks
{
    public static void Run()
    {
        const string marker = "private-synthetic";
        static string Unexpected() => throw new Exception("Read an ambiguous selection");
        var empty = SelectionResult.ReadRange(0, Unexpected, () => true);
        var multiple = SelectionResult.ReadRange(2, Unexpected, () => true);
        var blank = SelectionResult.ReadRange(1, () => " \r\n", () => true);
        var invalid = SelectionResult.ReadRange(1, () => marker + "\0", () => true);
        var broken = SelectionResult.ReadRange(1, () => marker + "\ud800", () => true);
        var unsupported = SelectionResult.ReadRange(1, () => marker + "\ufffe", () => true);
        foreach (int count in new[] { 0, 1, 2 })
            if (SelectionResult.ReadRange(count, Unexpected, () => false) != SelectionResult.Unavailable)
                throw new Exception("Reported selection details after a focus change");

        int checks = 0, reads = 0;
        var changed = SelectionResult.ReadRange(1, () =>
        {
            if (checks != 1 || ++reads != 1) throw new Exception("Read outside focus checks");
            return marker;
        }, () => ++checks == 1);
        if (checks != 2 || reads != 1) throw new Exception("Missing before/after selection checks");
        var exact = marker.PadRight(19998, 'a') + "🐈";
        var over = SelectionResult.ReadRange(1, () => exact + "x", () => true);
        foreach (var rejected in new[] { empty, multiple, blank, invalid, broken, unsupported, changed, over,
                                        SelectionResult.Unsupported, SelectionResult.Unavailable })
            if (rejected.Text != null || string.IsNullOrWhiteSpace(rejected.Guidance) ||
                rejected.Guidance.Contains(marker)) throw new Exception("Rejected selection exposed content");
        if (changed != SelectionResult.Unavailable || blank != empty || multiple.Guidance == empty.Guidance ||
            invalid.Guidance != broken.Guidance || !over.Guidance!.Contains("20,000"))
            throw new Exception("Wrong selection guidance");
        foreach (var raw in new[] { exact, "  cafe\u0301 \r\n🐈 " })
        {
            var accepted = SelectionResult.ReadRange(1, () => raw, () => true);
            if (accepted.Text != raw || accepted.Guidance != null || accepted.ToString()!.Contains(raw))
                throw new Exception("Selection was changed or included in diagnostics");
        }
        Console.WriteLine("PASS: selection guidance, ambiguous ranges, changed focus and exact UTF-16");
    }
}
