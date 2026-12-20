"""Local preview only. Run --verify-publish first. Requires Python 3.11+."""
import argparse
import hashlib
import os
from pathlib import Path
import tempfile
from zipfile import ZipFile, ZIP_DEFLATED


def inventory(root, manifest):
    if root.is_symlink() or not root.is_dir():
        raise ValueError("Expected a publish directory")
    names = set()
    portable = set()
    for line in manifest.read_text(encoding="utf-8-sig").splitlines():
        member = Path(line).relative_to(root)
        name = member.as_posix()
        if ".." in member.parts or "\\" in name or ":" in name or name.casefold() in portable:
            raise ValueError("Unsafe or duplicate manifest member")
        names.add(name)
        portable.add(name.casefold())
    actual = set()
    for path in root.rglob("*"):
        if path.is_symlink():
            raise ValueError("Linked publish entry")
        if path.is_dir():
            continue
        if not path.is_file() or path.stat().st_size == 0:
            raise ValueError("Empty or nonregular publish entry")
        actual.add(path.relative_to(root).as_posix())
    required = {"SelectEnglish.exe", "SelectEnglish.dll", "Core.dll", "Windows-README.md", "LICENSE",
                "SelectEnglish.deps.json", "SelectEnglish.runtimeconfig.json"}
    if actual != names or not required <= names:
        raise ValueError("PublishOutputs manifest does not match the publish directory")
    return sorted(name for name in names if not name.lower().endswith(".pdb"))


def digest(stream):
    return hashlib.file_digest(stream, "sha256").hexdigest()


def package(root, manifest, output):
    if output.suffix != ".zip" or output.resolve().is_relative_to(root.resolve()):
        raise ValueError("Choose a ZIP outside the publish tree")
    names = inventory(root, manifest)
    sidecar = output.with_suffix(".zip.sha256")
    if os.path.lexists(output) or os.path.lexists(sidecar):
        raise FileExistsError("Choose a new preview name")
    with tempfile.TemporaryDirectory(dir=output.parent) as temp:
        archive = Path(temp) / "preview.zip"
        checksum = Path(temp) / "checksum"
        with ZipFile(archive, "x", ZIP_DEFLATED) as z:
            for name in names:
                z.write(root / name, name)
        with ZipFile(archive) as z:
            if z.namelist() != names:
                raise ValueError("ZIP member mismatch")
            for name in names:
                with z.open(name) as member, (root / name).open("rb") as source:
                    if digest(member) != digest(source):
                        raise ValueError("ZIP content mismatch")
        with archive.open("rb") as stream:
            sha = digest(stream)
        checksum.write_text(f"{sha}  {output.name}\n", encoding="utf-8")
        # Hard links publish complete files without replacing a competing output.
        os.link(archive, output)
        try:
            os.link(checksum, sidecar)
        except OSError:
            if output.samefile(archive):
                output.unlink()
            raise
    return len(names), sha


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("manifest", type=Path)
    parser.add_argument("output", type=Path, nargs="?", help="omit to check inventory only")
    args = parser.parse_args()
    root = args.root.absolute()
    if args.output is None:
        print(len(inventory(root, args.manifest)), "packable files")
    else:
        print(*package(root, args.manifest, args.output))
