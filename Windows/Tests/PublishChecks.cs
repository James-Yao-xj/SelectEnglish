using System.Reflection.Metadata;
using System.Reflection.PortableExecutable;
using System.Text.Json;

namespace SelectEnglish;

internal static class PublishChecks
{
    // GetProperty otherwise selects the last occurrence of an ambiguous declaration.
    internal static JsonDocument ParseManifest(byte[] bytes) =>
        JsonDocument.Parse(bytes, new JsonDocumentOptions { AllowDuplicateProperties = false });

    public static void Verify(string directory)
    {
        var files = new DirectoryInfo(directory).EnumerateFiles()
            .ToDictionary(file => file.Name, StringComparer.OrdinalIgnoreCase);

        string Require(string name)
        {
            if (!files.TryGetValue(name, out var file) || file.Length == 0 || file.LinkTarget != null)
                throw new InvalidDataException($"Missing, empty or linked publish file: {name}");
            return file.FullName;
        }

        using var host = File.OpenRead(Require("SelectEnglish.exe"));
        using var pe = new PEReader(host);
        var headers = pe.PEHeaders;
        if (headers.CoffHeader.Machine != Machine.Amd64 || headers.IsDll ||
            headers.PEHeader is not { Magic: PEMagic.PE32Plus, Subsystem: Subsystem.WindowsGui })
            throw new InvalidDataException("Expected a Windows x64 GUI executable");

        using var config = ParseManifest(File.ReadAllBytes(Require("SelectEnglish.runtimeconfig.json")));
        var options = config.RootElement.GetProperty("runtimeOptions");
        var frameworks = options.GetProperty("includedFrameworks").EnumerateArray()
            .Select(f => f.GetProperty("name").GetString()).ToHashSet();
        if (options.GetProperty("tfm").GetString() != "net10.0" ||
            !frameworks.Contains("Microsoft.NETCore.App") || !frameworks.Contains("Microsoft.WindowsDesktop.App"))
            throw new InvalidDataException("Expected self-contained .NET 10 desktop runtime");

        using var deps = ParseManifest(File.ReadAllBytes(Require("SelectEnglish.deps.json")));
        const string target = ".NETCoreApp,Version=v10.0/win-x64";
        if (deps.RootElement.GetProperty("runtimeTarget").GetProperty("name").GetString() != target)
            throw new InvalidDataException("Unexpected publish target");
        var assets = new List<string>();
        foreach (var library in deps.RootElement.GetProperty("targets").GetProperty(target).EnumerateObject())
        foreach (var group in library.Value.EnumerateObject())
        {
            if (group.Name is not ("runtime" or "native")) continue;
            foreach (var asset in group.Value.EnumerateObject())
            {
                VerifyAsset(Require(asset.Name), group.Name == "native");
                assets.Add(asset.Name);
            }
        }
        VerifyInventory(files.Keys, assets);

        foreach (var (name, source) in new[] { ("Windows-README.md", "Windows/README.md"), ("LICENSE", "LICENSE") })
            if (!File.ReadAllBytes(Require(name)).SequenceEqual(File.ReadAllBytes(source)))
                throw new InvalidDataException($"Outdated bundled document: {name}");
        var locales = VerifyResources(new DirectoryInfo(directory));
        Console.WriteLine($"PASS: Windows x64 GUI, .NET desktop, {assets.Count} declared assets, {locales} locales and public documents");
    }

    internal static void VerifyInventory(IEnumerable<string> files, IEnumerable<string> assets)
    {
        var declared = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (var asset in assets)
            if (!declared.Add(asset)) throw new InvalidDataException($"Duplicate dependency: {asset}");

        foreach (var name in new[] { "SelectEnglish.dll", "Core.dll", "PresentationFramework.dll",
                     "UIAutomationClient.dll", "coreclr.dll", "hostfxr.dll", "hostpolicy.dll" })
            if (!declared.Contains(name)) throw new InvalidDataException($"Missing dependency declaration: {name}");

        foreach (var name in files)
            if ((name.EndsWith(".dll", StringComparison.OrdinalIgnoreCase) ||
                 name.EndsWith(".exe", StringComparison.OrdinalIgnoreCase)) &&
                !name.Equals("SelectEnglish.exe", StringComparison.OrdinalIgnoreCase) && !declared.Contains(name))
                throw new InvalidDataException($"Undeclared publish image: {name}");
    }

    internal static void VerifyAsset(string path, bool native)
    {
        var name = Path.GetFileName(path);
        try
        {
            using var pe = new PEReader(File.OpenRead(path));
            var h = pe.PEHeaders;
            var x64 = h.CoffHeader.Machine == Machine.Amd64 && h.PEHeader?.Magic == PEMagic.PE32Plus;
            if (native)
            {
                if (x64 && h.CorHeader == null && Path.GetExtension(name) == (h.IsDll ? ".dll" : ".exe")) return;
            }
            else if (h.CorHeader is { } clr && !clr.Flags.HasFlag(CorFlags.Requires32Bit) && pe.HasMetadata)
            {
                var anyCpu = h.CoffHeader.Machine == Machine.I386 && h.PEHeader?.Magic == PEMagic.PE32 &&
                             clr.Flags.HasFlag(CorFlags.ILOnly);
                // The managed app has a .dll filename but an executable PE header.
                var correctKind = name == "SelectEnglish.dll"
                    ? !h.IsDll && clr.EntryPointTokenOrRelativeVirtualAddress != 0
                    : h.IsDll;
                var metadata = pe.GetMetadataReader();
                if ((x64 || anyCpu) && correctKind && metadata.IsAssembly &&
                    metadata.GetString(metadata.GetAssemblyDefinition().Name) == Path.GetFileNameWithoutExtension(name))
                    return;
            }
        }
        catch (BadImageFormatException error)
        {
            throw new InvalidDataException($"Invalid dependency image: {name}", error);
        }
        throw new InvalidDataException($"Unexpected dependency architecture, kind or assembly name: {name}");
    }

    // Desktop satellite assemblies are not listed in the app's deps.json.
    internal static int VerifyResources(DirectoryInfo root)
    {
        var folders = root.GetDirectories();
        var baseline = folders.SingleOrDefault(d => d.Name == "zh-Hans");
        if (baseline == null || baseline.LinkTarget != null)
            throw new InvalidDataException("Missing or linked Simplified Chinese resources");
        var expected = baseline.GetFiles("*.resources.dll").Select(f => f.Name).ToHashSet();
        if (!expected.IsSupersetOf(["PresentationCore.resources.dll", "PresentationFramework.resources.dll",
                                   "WindowsBase.resources.dll", "UIAutomationClient.resources.dll"]))
            throw new InvalidDataException("Incomplete Simplified Chinese desktop resources");

        foreach (var folder in folders)
        {
            if (folder.LinkTarget != null) throw new InvalidDataException("Linked resource directory");
            var resources = folder.GetFiles("*.resources.dll");
            if (!expected.SetEquals(resources.Select(f => f.Name)) ||
                resources.Any(f => f.LinkTarget != null || f.Length == 0))
                throw new InvalidDataException($"Incomplete resources in {folder.Name}");
            foreach (var file in resources) VerifySatellite(file, folder.Name);
        }
        return folders.Length;
    }

    private static void VerifySatellite(FileInfo file, string culture)
    {
        try
        {
            using var pe = new PEReader(file.OpenRead());
            if (pe.HasMetadata && pe.PEHeaders.IsDll)
            {
                var metadata = pe.GetMetadataReader();
                if (metadata.IsAssembly && metadata.ManifestResources.Count > 0)
                {
                    var identity = metadata.GetAssemblyDefinition();
                    if (metadata.GetString(identity.Name) == Path.GetFileNameWithoutExtension(file.Name) &&
                        metadata.GetString(identity.Culture) == culture) return;
                }
            }
        }
        catch (BadImageFormatException error)
        {
            throw new InvalidDataException($"Invalid satellite image: {culture}/{file.Name}", error);
        }
        throw new InvalidDataException($"Unexpected satellite metadata: {culture}/{file.Name}");
    }
}
