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

            // A previous display selection cannot authorize deleting a changed row with the same UUID.
            var changed = saved with { Result = good with { Translation = "求知欲" } };
            var edited = JsonSerializer.SerializeToUtf8Bytes(new[] { changed });
            File.WriteAllBytes(file, edited);
            try { store.Remove(saved); throw new Exception("Stale favorite deletion"); }
            catch (InvalidDataException) { }
            if (!edited.SequenceEqual(File.ReadAllBytes(file))) throw new Exception("Stale delete changed bytes");
            if (store.Add("curiosity", good).Length != 2) throw new Exception("Duplicate sources must remain valid");
            Console.WriteLine("PASS: rejected writes preserve readable bytes, same-ID stale delete and duplicate sources");
        }
        finally { folder.Delete(true); }
    }
}
