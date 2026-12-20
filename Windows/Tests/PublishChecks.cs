using System.Reflection.PortableExecutable;
using System.Text.Json;

namespace SelectEnglish;

internal static class PublishChecks
{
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

        foreach (var name in new[] { "SelectEnglish.dll", "Core.dll", "PresentationFramework.dll",
                     "UIAutomationClient.dll", "coreclr.dll", "hostfxr.dll", "hostpolicy.dll" })
            Require(name);

        using var config = JsonDocument.Parse(File.ReadAllBytes(Require("SelectEnglish.runtimeconfig.json")));
        var options = config.RootElement.GetProperty("runtimeOptions");
        var frameworks = options.GetProperty("includedFrameworks").EnumerateArray()
            .Select(f => f.GetProperty("name").GetString()).ToHashSet();
        if (options.GetProperty("tfm").GetString() != "net10.0" ||
            !frameworks.Contains("Microsoft.NETCore.App") || !frameworks.Contains("Microsoft.WindowsDesktop.App"))
            throw new InvalidDataException("Expected self-contained .NET 10 desktop runtime");

        using var deps = JsonDocument.Parse(File.ReadAllBytes(Require("SelectEnglish.deps.json")));
        const string target = ".NETCoreApp,Version=v10.0/win-x64";
        if (deps.RootElement.GetProperty("runtimeTarget").GetProperty("name").GetString() != target)
            throw new InvalidDataException("Unexpected publish target");
        var assets = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (var library in deps.RootElement.GetProperty("targets").GetProperty(target).EnumerateObject())
        foreach (var group in library.Value.EnumerateObject())
        {
            if (group.Name is not ("runtime" or "native")) continue;
            foreach (var asset in group.Value.EnumerateObject())
            {
                Require(asset.Name);
                assets.Add(asset.Name);
            }
        }
        if (!assets.IsSupersetOf(["SelectEnglish.dll", "Core.dll", "PresentationFramework.dll", "coreclr.dll"]))
            throw new InvalidDataException("Incomplete dependency manifest");

        foreach (var (name, source) in new[] { ("Windows-README.md", "Windows/README.md"), ("LICENSE", "LICENSE") })
            if (!File.ReadAllBytes(Require(name)).SequenceEqual(File.ReadAllBytes(source)))
                throw new InvalidDataException($"Outdated bundled document: {name}");
        Console.WriteLine($"PASS: Windows x64 GUI, .NET desktop, {assets.Count} declared assets and public documents");
    }
}
