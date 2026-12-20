using SelectEnglish;
using System.Text.Json;

if (args is ["--hold-favorites-lock"])
{
    await FavoriteProcessChecks.HoldLockAsync();
    return;
}

if (args is ["--verify-publish", var directory])
{
    try { PublishChecks.Verify(directory); }
    catch (Exception e) when (e is IOException or InvalidDataException or BadImageFormatException or JsonException
                              or KeyNotFoundException or InvalidOperationException or UnauthorizedAccessException)
    {
        Console.Error.WriteLine($"Publish check failed: {e.Message}");
        Environment.ExitCode = 1;
    }
    return;
}
if (args.Length != 0) throw new ArgumentException("Unknown test mode");

var folder = Directory.CreateTempSubdirectory();
try
{
    var first = new Favorites(folder.FullName);
    var second = new Favorites(folder.FullName);
    var result = new Analysis("好奇心", "例句", [new("curiosity", "n", "好奇心")], []);
    const string sample = "  cafe\u0301 🐈\r\n";
    var saved = first.Add(sample, result).Single();
    if (saved.Matches("生词") || !saved.Matches("CURIOSITY") || !saved.Matches("好奇心") ||
        !saved.Matches("🐈") || !saved.Matches("")) throw new Exception("field search");
    second.Add(sample, result);
    if (first.Remove(saved).Single().Source != sample) throw new Exception("raw source");
    try { first.Remove(saved); throw new Exception("stale delete"); }
    catch (InvalidDataException) { }
    var file = Path.Combine(folder.FullName, "favorites-v1.json");
    using (File.Open(file + ".lock", FileMode.Open, FileAccess.ReadWrite, FileShare.None))
    {
        try { second.Add(sample, result); throw new Exception("lock"); }
        catch (IOException) { }
    }
    try { new Favorites("relative").Read(); throw new Exception("relative path"); }
    catch (InvalidDataException) { }
    var duplicate = JsonSerializer.Serialize(new[] { saved }).Replace("\"Source\":", "\"Source\":\"lost\",\"Source\":");
    foreach (var bad in new[] { duplicate, "{", "[null]", "[{}]", JsonSerializer.Serialize(new[] { saved, saved }) })
    {
        File.WriteAllText(file, bad);
        try { first.Add(sample, result); throw new Exception("corruption"); }
        catch (Exception ex) when (ex is JsonException or InvalidDataException) { }
        if (File.ReadAllText(file) != bad) throw new Exception("overwrite");
    }
    Console.WriteLine("PASS favorites: Unicode, concurrent writers, stale delete, corrupt and duplicate records");
}
finally { folder.Delete(true); }
await HttpChecks.RunAsync();

foreach (var (source, term, expected) in new[] {
    ("xa a a", "a a", true), ("x-a a a", "a a", true), ("𐐀a a a", "a a", true),
    ("aaa...abc", "a", false), ("aaaa...a", "a", true), ("aaaa....a", "a", false),
    (new string('你', 20000), new string('你', 10000), false),
    (new string('a', 10000) + " " + new string('a', 9999), new string('a', 9999), true),
    ("coffee", "off", false), ("coffee, off!", "OFF", true), ("go off now", "go off", true),
    ("well-known", "known", false), ("wasn’t", "wasn", false), ("I’m", "m", false),
    ("C++", "C", false), ("C#", "C", false), ("a_b", "b", false), ("C++.", "C++", true),
    ("node.js", "node", false), ("...go", "go", true), ("....NET", "NET", false),
    ("Use .NET", ".NET", true), ("a𐐀", "a", false), ("𐐀a", "a", false),
    ("a\u0301", "a", false), ("😀a", "a", true), ("", "", false)
})
    if (SourceForm.Contains(source, term) != expected) throw new Exception($"Boundary check failed: {source}");
foreach (string separator in new[] { "-", "’", "'", "‐", "‑", "." })
{
    string term = string.Concat(Enumerable.Repeat("a" + separator, 4999)) + "a";
    string joined = term + separator + term;
    if (SourceForm.Contains(joined, term) || !SourceForm.Contains(term + " " + joined, term) ||
        !SourceForm.Contains("x" + separator + term + " " + term, term))
        throw new Exception("Joined term accepted or later standalone term skipped");
}
Console.WriteLine("PASS: Windows source form boundaries and long joined terms");
ReadingChecks.Run();
FavoriteIntegrityChecks.Run();
await FavoriteLinkChecks.RunAsync();
await HistoryChecks.RunAsync();
await FavoriteProcessChecks.RunAsync();
await BackupChecks.RunAsync();
await SearchChecks.RunAsync();
SearchPublicationChecks.Run();
await LoadChecks.RunAsync();
PreviewChecks.Run();
await WriteChecks.RunAsync();
SetupChecks.Run();
LearningTextChecks.Run();
ResourceChecks.Run();
await SharingChecks.RunAsync();
await SelectionWorkerChecks.RunAsync();
SelectionResultChecks.Run();
HotkeyChecks.Run();
