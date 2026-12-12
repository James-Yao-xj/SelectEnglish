"""Read only this task's unsigned app; print deterministic input/artifact provenance JSON.

Run via nice10. This never launches the app, reads signing identities, or rebuilds.
Redirect stdout to a new task evidence file; compare hashes again only after a
source change or at final verification. Repository discovery survives archiving.
"""
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys

project = next(parent for parent in Path(__file__).resolve().parents
               if (parent / "Probe/build.sh").is_file() and (parent / ".trellis/workflow.md").is_file())
app = project / ".build/learning-features/SelectEnglish.app"
binary = app / "Contents/MacOS/SelectEnglishProbe"

def require(condition, message):
    if not condition:
        sys.exit(message)

def run(*args):
    result = subprocess.run(args, capture_output=True, text=True)
    require(result.returncode == 0, "Static artifact tool failed: " + args[0])
    return result.stdout

require(app.is_dir() and not app.is_symlink(), "Missing or symlinked task app")
paths = list(app.rglob("*"))
require(not any(path.is_symlink() for path in paths), "Unexpected bundle symlink")
files = sorted(path.relative_to(app).as_posix() for path in paths if path.is_file())
require(files == sorted(["Contents/Info.plist", "Contents/MacOS/SelectEnglishProbe",
                          "Contents/Resources/LICENSE", "Contents/Resources/PRIVACY.md"]), "Unexpected bundle file list")
for relative, source in [("Contents/Info.plist", "Probe/Info.plist"),
                         ("Contents/Resources/LICENSE", "LICENSE"),
                         ("Contents/Resources/PRIVACY.md", "PRIVACY.md")]:
    require((app / relative).read_bytes() == (project / source).read_bytes(), "Stale bundled public input: " + source)
architectures = sorted(run("xcrun", "lipo", "-archs", str(binary)).split())
require(architectures == ["arm64", "x86_64"], "Unexpected task architectures")
build_metadata = run("xcrun", "vtool", "-show-build", str(binary))
minimum_versions = re.findall(r"\bminos\s+(\S+)", build_metadata)
require(minimum_versions == ["13.0", "13.0"], "Unexpected deployment target")
require(len(re.findall(r"\bplatform\s+MACOS\b", build_metadata)) == 2, "Unexpected Mach-O platform")
dependency_metadata = run("otool", "-L", str(binary))
dependencies = sorted(set(re.findall(r"^\s+(.+?)\s+\(compatibility version", dependency_metadata, re.MULTILINE)))
require(bool(dependencies) and all(path.startswith(("/System/Library/", "/usr/lib/")) for path in dependencies),
        "Unexpected non-system dynamic dependency")
inputs = sorted([*project.glob("Probe/Sources/*.swift"), project / "Probe/build.sh",
                 project / "Probe/Info.plist", project / "LICENSE", project / "PRIVACY.md"],
                key=lambda path: path.relative_to(project).as_posix())
require(not any(path.is_symlink() for path in inputs), "Unexpected source input symlink")
manifest = [{"path": path.relative_to(project).as_posix(), "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}
            for path in inputs]
canonical = json.dumps(manifest, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")
print(json.dumps({"inspected_at_utc": datetime.now(timezone.utc).isoformat(),
                  "app": app.relative_to(project).as_posix(), "files": files,
                  "architectures": architectures, "minimum_versions": minimum_versions,
                  "system_dependencies": dependencies, "input_manifest": manifest,
                  "source_input_sha256": hashlib.sha256(canonical).hexdigest(),
                  "executable_sha256": hashlib.sha256(binary.read_bytes()).hexdigest(),
                  "scope": "Static metadata/content checks only; no runtime OS13/Intel/native/audio/model verification"},
                 ensure_ascii=False, indent=2))
