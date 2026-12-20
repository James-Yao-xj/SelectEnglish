using System.Reflection;
using System.Reflection.Metadata;
using System.Reflection.Metadata.Ecma335;
using System.Reflection.PortableExecutable;
using System.Text.Json;

namespace SelectEnglish;

internal static class ResourceChecks
{
    // Metadata-only fixtures keep the portable suite independent of WindowsDesktop.
    private static byte[] ManagedImage(string name, string culture, bool includeResource = true,
                                       CorFlags flags = CorFlags.ILOnly)
    {
        var metadata = new MetadataBuilder();
        metadata.AddModule(0, metadata.GetOrAddString(name + ".dll"), metadata.GetOrAddGuid(Guid.NewGuid()), default, default);
        metadata.AddAssembly(metadata.GetOrAddString(name), new Version(1, 0, 0, 0),
                             metadata.GetOrAddString(culture), default, 0, AssemblyHashAlgorithm.None);
        var resources = new BlobBuilder();
        if (includeResource)
        {
            metadata.AddManifestResource(ManifestResourceAttributes.Public, metadata.GetOrAddString("sample"), default, 0);
            resources.WriteInt32(1);
            resources.WriteByte(42);
        }
        var image = new BlobBuilder();
        new ManagedPEBuilder(PEHeaderBuilder.CreateLibraryHeader(), new MetadataRootBuilder(metadata),
            new BlobBuilder(), managedResources: resources, flags: flags).Serialize(image);
        return image.ToArray();
    }

    public static void Run()
    {
        foreach (var bytes in new[]
        {
            """{"runtimeOptions":{},"runtimeOptions":{}}"""u8.ToArray(),
            """{"targets":{"app":{"runtime":{},"runtim\u0065":{}}}}"""u8.ToArray()
        })
        {
            try
            {
                using var document = PublishChecks.ParseManifest(bytes);
                throw new Exception("Duplicate publish declaration accepted");
            }
            catch (JsonException) { }
        }
        Console.WriteLine("PASS: duplicate publish fields including nested escaped names rejected");
        var root = Directory.CreateTempSubdirectory();
        try
        {
            string[] declared = ["SelectEnglish.dll", "Core.dll", "PresentationFramework.dll",
                                 "UIAutomationClient.dll", "coreclr.dll", "hostfxr.dll", "hostpolicy.dll"];
            string[] files = [.. declared, "SelectEnglish.exe", "Core.pdb", "LICENSE"];
            PublishChecks.VerifyInventory(files, declared);
            void RejectInventory(string[] published, string[] dependencies)
            {
                try { PublishChecks.VerifyInventory(published, dependencies); }
                catch (InvalidDataException) { return; }
                throw new Exception("Accepted inconsistent dependency manifest");
            }
            RejectInventory(files, [.. declared, "CORE.dll"]);
            RejectInventory([.. files, "Old.DLL"], declared);
            RejectInventory([.. files, "Old.EXE"], declared);
            RejectInventory(declared[..^1], declared[..^1]);
            Console.WriteLine("PASS: duplicate, undeclared and missing Windows dependencies");

            var core = Path.Combine(root.FullName, "Core.dll");
            var valid = ManagedImage("Core", "", false);
            File.WriteAllBytes(core, valid);
            PublishChecks.VerifyAsset(core, false);
            foreach (var (image, native) in new[] {
                (valid, true), ("junk"u8.ToArray(), true), ("junk"u8.ToArray(), false),
                (ManagedImage("Wrong", "", false), false),
                (ManagedImage("Core", "", false, CorFlags.ILOnly | CorFlags.Requires32Bit), false),
                (ManagedImage("Core", "", false, 0), false)
            })
            {
                File.WriteAllBytes(core, image);
                try { PublishChecks.VerifyAsset(core, native); }
                catch (InvalidDataException e) when (e.Message.Contains("Core.dll")) { continue; }
                throw new Exception("Accepted invalid dependency");
            }
            Console.WriteLine("PASS: managed dependency identity, AnyCPU, architecture and image kind");

            void Reject()
            {
                try { PublishChecks.VerifyResources(root); }
                catch (InvalidDataException) { return; }
                throw new Exception("Accepted invalid localized desktop resources");
            }
            Reject();
            var chinese = root.CreateSubdirectory("zh-Hans");
            Reject();
            string[] names = ["PresentationCore", "PresentationFramework", "WindowsBase", "UIAutomationClient"];
            foreach (var name in names)
                File.WriteAllBytes(Path.Combine(chinese.FullName, name + ".resources.dll"),
                                   ManagedImage(name + ".resources", chinese.Name));
            var other = root.CreateSubdirectory("de");
            Reject();
            foreach (var name in names)
                File.WriteAllBytes(Path.Combine(other.FullName, name + ".resources.dll"),
                                   ManagedImage(name + ".resources", other.Name));
            if (PublishChecks.VerifyResources(root) != 2) throw new Exception("Lost valid locale");

            const string stem = "PresentationCore.resources";
            var file = Path.Combine(other.FullName, stem + ".dll");
            foreach (var bytes in new byte[][] { [], "dummy"u8.ToArray(), ManagedImage(stem, chinese.Name),
                         ManagedImage("WindowsBase.resources", other.Name), ManagedImage(stem, other.Name, false) })
            {
                File.WriteAllBytes(file, bytes);
                Reject();
            }
            Console.WriteLine("PASS: satellite coverage, assembly identity, culture and resource metadata");
        }
        finally { root.Delete(true); }
    }
}
