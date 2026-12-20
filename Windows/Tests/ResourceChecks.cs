namespace SelectEnglish;

internal static class ResourceChecks
{
    public static void Run()
    {
        var root = Directory.CreateTempSubdirectory();
        try
        {
            void Reject()
            {
                try { PublishChecks.VerifyResources(root); }
                catch (InvalidDataException) { return; }
                throw new Exception("Accepted incomplete localized desktop resources");
            }
            Reject();
            var chinese = root.CreateSubdirectory("zh-Hans");
            Reject();
            foreach (var name in new[] { "PresentationCore", "PresentationFramework", "WindowsBase", "UIAutomationClient" })
                File.WriteAllText(Path.Combine(chinese.FullName, name + ".resources.dll"), "fixture");
            var other = root.CreateSubdirectory("de");
            Reject();
            foreach (var file in chinese.GetFiles()) file.CopyTo(Path.Combine(other.FullName, file.Name));
            if (PublishChecks.VerifyResources(root) != 2) throw new Exception("Lost valid locale");
            File.WriteAllText(Path.Combine(other.FullName, "PresentationCore.resources.dll"), "");
            Reject();
            Console.WriteLine("PASS: missing, partial and empty satellite resources");
        }
        finally { root.Delete(true); }
    }
}
