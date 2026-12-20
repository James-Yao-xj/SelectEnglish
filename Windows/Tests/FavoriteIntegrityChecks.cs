using System.Text.Json;

namespace SelectEnglish;

internal static class FavoriteIntegrityChecks
{
    public static void Run()
    {
        var folder = Directory.CreateTempSubdirectory();
        try
        {
            var store = new Favorites(folder.FullName);
            var file = Path.Combine(folder.FullName, "favorites-v1.json");
            var good = new Analysis("好奇心", "说明", [new("curiosity", "n", "好奇心")], []);
            CheckDeletion(folder.FullName);
            var history = new Favorites(Path.Combine(folder.FullName, "history"));
            history.Add("curiosity", good with
            {
                Vocabulary = Enumerable.Repeat(good.Vocabulary[0], 9).ToArray(),
                Expressions = Enumerable.Repeat(new Expression("x", "y", "z", "a"), 6).ToArray()
            });
            var restored = history.Read().Single().Result;
            if (restored.Vocabulary.Length != 9 || restored.Expressions.Length != 6)
                throw new Exception("Provider limits affected historical favorites");
            var parent = Path.Combine(folder.FullName, "parent");
            var nested = new Favorites(Path.Combine(parent, "child"));
            if (nested.Read().Length != 0 || Directory.Exists(parent)) throw new Exception("First run touched disk");
            File.WriteAllText(parent, "occupied");
            try { nested.Read(); throw new Exception("Blocked storage reported as empty"); }
            catch (Exception e) when (e is IOException || (OperatingSystem.IsWindows() && e is UnauthorizedAccessException)) { }
            try { nested.Add("test", good); throw new Exception("Overwrote parent"); }
            catch (Exception e) when (e is IOException || (OperatingSystem.IsWindows() && e is UnauthorizedAccessException)) { }
            if (File.ReadAllText(parent) != "occupied") throw new Exception("Lost parent file");
            var saved = store.Add("curiosity", good).Single();
            var original = File.ReadAllBytes(file);
            void Reject(string source, Analysis analysis)
            {
                try
                {
                    store.Add(source, analysis);
                    throw new Exception("Bad favorite was committed");
                }
                catch (InvalidDataException) { }
                if (!original.SequenceEqual(File.ReadAllBytes(file)) || store.Read().Single().Id != saved.Id)
                    throw new Exception("Rejected favorite changed the previous snapshot");
            }

            foreach (var invalid in new[] { "  ", "x\0y", "\ud800", "\udc00" })
                Reject(invalid, good);
            Reject("x", good with { Translation = "" });
            Reject("x", good with { SentenceExplanation = "x\0y" });
            Reject("x", good with { Vocabulary = [null!] });
            Reject("x", good with { Vocabulary = [new("word", "n", "\ud800")] });
            Reject("x", good with { Expressions = [null!] });
            Reject("x", good with { Expressions = [new("go on", "继续", "描述", "\0")] });

            var attempt = Guid.NewGuid();
            var sibling = file + "." + attempt.ToString("N") + ".tmp";
            File.WriteAllText(sibling, "interrupted");
            try { Favorites.SaveSnapshot(file, [], attempt, overwrite: true); throw new Exception("Reused occupied sibling"); }
            catch (IOException) { }
            if (!original.SequenceEqual(File.ReadAllBytes(file)) || File.ReadAllText(sibling) != "interrupted")
                throw new Exception("Collision discarded another writer's bytes");

            var blocked = Path.Combine(folder.FullName, "blocked");
            Directory.CreateDirectory(blocked);
            try { Favorites.SaveSnapshot(blocked, [saved], Guid.NewGuid(), overwrite: true); throw new Exception("Replaced directory"); }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
            if (!Directory.Exists(blocked) || Directory.EnumerateFiles(folder.FullName, "blocked.*.tmp").Any())
                throw new Exception("Failed move left an owned sibling");

            // A previous display selection cannot authorize deleting a changed row with the same UUID.
            var changed = saved with { Result = good with { SentenceExplanation = "另一条说明" } };
            if (FavoritePreview.DeletePrompt(changed) != FavoritePreview.DeletePrompt(saved))
                throw new Exception("Delete preview unexpectedly exposes study details");
            foreach (var revision in new[] { changed, saved with { Result = good with { Translation = "求知欲" } } })
            {
                var edited = JsonSerializer.SerializeToUtf8Bytes(new[] { revision });
                File.WriteAllBytes(file, edited);
                try { store.Remove(saved); throw new Exception("Stale favorite deletion"); }
                catch (InvalidDataException) { }
                if (!edited.SequenceEqual(File.ReadAllBytes(file))) throw new Exception("Stale delete changed bytes");
            }
            if (store.Add("curiosity", good).Length != 2) throw new Exception("Duplicate sources must remain valid");
            if (File.ReadAllText(sibling) != "interrupted") throw new Exception("Swept unrelated temp");
            Console.WriteLine("PASS: owned sibling cleanup, rejected writes preserve readable bytes, same-ID stale delete and duplicate sources");
        }
        finally { folder.Delete(true); }
    }

    private static void CheckDeletion(string root)
    {
        var directory = Path.Combine(root, "delete");
        var store = new Favorites(directory);
        var word = new Vocabulary("coffee", "n", "咖啡");
        var phrase = new Expression("go on", "继续", "描述", "Go on.");
        var analysis = new Analysis("译文", "说明", [word, new("go", "v", "去")],
            [phrase, new("give up", "放弃", "描述", "Give up.")]);
        var saved = store.Add("cafe\u0301\ufffd", analysis).Single();
        var file = Path.Combine(directory, "favorites-v1.json");
        var original = File.ReadAllBytes(file);

        void Reject(Favorite stale)
        {
            try { store.Remove(stale); throw new Exception("Stale selection removed the disk row"); }
            catch (InvalidDataException) { }
            if (!original.SequenceEqual(File.ReadAllBytes(file))) throw new Exception("Rejected delete changed bytes");
        }

        Reject(saved with { Result = null! });
        Reject(saved with { Result = analysis with { Vocabulary = null! } });
        Reject(saved with { Result = analysis with { Expressions = null! } });
        Reject(saved with { Id = Guid.NewGuid() });
        Reject(saved with { Saved = saved.Saved.AddTicks(1) });
        Reject(saved with { Saved = saved.Saved.ToOffset(TimeSpan.FromHours(8)) });
        Reject(saved with { Source = saved.Source.Normalize() });
        Reject(saved with { Result = analysis with { Translation = "译文 " } });
        Reject(saved with { Result = analysis with { SentenceExplanation = "说明\r\n" } });
        Reject(saved with { Result = analysis with { Vocabulary = [word] } });
        Reject(saved with { Result = analysis with { Expressions = [phrase] } });
        Reject(saved with { Result = analysis with { Vocabulary = [.. analysis.Vocabulary.Reverse()] } });
        Reject(saved with { Result = analysis with { Expressions = [.. analysis.Expressions.Reverse()] } });
        foreach (var changed in new[] { word with { Word = "Coffee" }, word with { PartOfSpeech = "N" },
                                        word with { Meaning = "咖啡豆" } })
            Reject(saved with { Result = analysis with { Vocabulary = [changed, analysis.Vocabulary[1]] } });
        foreach (var changed in new[] { phrase with { Phrase = "Go on" }, phrase with { Meaning = "继续 " },
                                        phrase with { Usage = "描述 " }, phrase with { Example = "Go on!" } })
            Reject(saved with { Result = analysis with { Expressions = [changed, analysis.Expressions[1]] } });
        Reject(saved with { Source = "cafe\u0301\ud800" });
        if (store.Remove(store.Read().Single()).Length != 0) throw new Exception("Rejected equal independent arrays");
        // The same selection can move when another writer inserts or reorders rows.
        var left = saved with { Id = Guid.NewGuid() };
        var right = saved with { Id = Guid.NewGuid() };
        var expected = JsonSerializer.SerializeToUtf8Bytes(new[] { left, right });
        foreach (int index in new[] { 0, 1, 2 })
        {
            var fresh = new List<Favorite> { left, right };
            fresh.Insert(index, saved);
            File.WriteAllBytes(file, JsonSerializer.SerializeToUtf8Bytes(fresh));
            var remaining = store.Remove(saved);
            if (!JsonSerializer.SerializeToUtf8Bytes(remaining).SequenceEqual(expected) ||
                !File.ReadAllBytes(file).SequenceEqual(expected))
                throw new Exception("Deletion changed the order or contents of adjacent favorites");
        }
        Console.WriteLine("PASS: first, middle and last deletion preserve same-content neighbors");
        Console.WriteLine("PASS: exact delete fields, offset, ordered rows and Unicode");
    }
}
