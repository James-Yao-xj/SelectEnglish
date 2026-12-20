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
}
