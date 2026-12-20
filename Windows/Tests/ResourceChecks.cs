using System.Reflection;
using System.Reflection.Metadata;
using System.Reflection.Metadata.Ecma335;
using System.Reflection.PortableExecutable;

namespace SelectEnglish;

internal static class ResourceChecks
{
    // Metadata-only fixtures keep the portable suite independent of WindowsDesktop.
    private static byte[] Satellite(string name, string culture, bool includeResource = true)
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
            new BlobBuilder(), managedResources: resources).Serialize(image);
        return image.ToArray();
    }

    public static void Run()
    {
        var root = Directory.CreateTempSubdirectory();
        try
        {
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
                                   Satellite(name + ".resources", chinese.Name));
            var other = root.CreateSubdirectory("de");
            Reject();
            foreach (var name in names)
                File.WriteAllBytes(Path.Combine(other.FullName, name + ".resources.dll"),
                                   Satellite(name + ".resources", other.Name));
            if (PublishChecks.VerifyResources(root) != 2) throw new Exception("Lost valid locale");

            const string stem = "PresentationCore.resources";
            var file = Path.Combine(other.FullName, stem + ".dll");
            foreach (var bytes in new byte[][] { [], "dummy"u8.ToArray(), Satellite(stem, chinese.Name),
                         Satellite("WindowsBase.resources", other.Name), Satellite(stem, other.Name, false) })
            {
                File.WriteAllBytes(file, bytes);
                Reject();
            }
            Console.WriteLine("PASS: satellite coverage, assembly identity, culture and resource metadata");
        }
        finally { root.Delete(true); }
    }
}
