"""Local preview only. Run --verify-publish first. Requires Python 3.11+."""
import argparse
import hashlib
import os
from pathlib import Path
import tempfile
from zipfile import ZipFile, ZIP_DEFLATED


# Apply Windows leaf rules on the macOS packaging host, including nested folders.
DEVICES = {"CON", "PRN", "AUX", "NUL", "CONIN$", "CONOUT$"} | {
    prefix + number for prefix in ("COM", "LPT") for number in "123456789¹²³"
}


def check_component(part):
    if (not part or part.endswith((" ", ".")) or
            any(ord(c) < 32 or c in '<>:"/\\|?*' for c in part) or
            part.partition(".")[0].rstrip(" ").upper() in DEVICES or
            len(part.encode("utf-16-le")) > 510):
        raise ValueError("Invalid Windows path component")


def manifest_names(root, lines):
    names = set()
    files = set()
    folders = set()
    for line in lines:
        member = Path(line).relative_to(root)
        if not member.parts:
            raise ValueError("Expected a manifest file")
        for part in member.parts:
            check_component(part)
        name = member.as_posix()
        key = name.casefold()
        if key in files:
            raise ValueError("Duplicate manifest member")
        files.add(key)
        names.add(name)
        folders.update(parent.as_posix().casefold() for parent in member.parents)
    if files & folders:
        raise ValueError("Windows file and directory names overlap")
    return names


def tree_files(root):
    if root.is_symlink() or not root.is_dir():
        raise ValueError("Expected a publish directory")
    actual = set()
    for path in root.rglob("*"):
        if path.is_symlink():
            raise ValueError("Linked publish entry")
        if path.is_dir():
            continue
        if not path.is_file() or path.stat().st_size == 0:
            raise ValueError("Empty or nonregular publish entry")
        actual.add(path.relative_to(root).as_posix())
    return actual


def inventory(root, manifest, build_dir=None):
    names = manifest_names(root, manifest.read_text(encoding="utf-8-sig").splitlines())
    actual = tree_files(root)
    required = {"SelectEnglish.exe", "SelectEnglish.dll", "Core.dll", "Windows-README.md", "LICENSE",
                "SelectEnglish.deps.json", "SelectEnglish.runtimeconfig.json"}
    if actual != names or not required <= names:
        raise ValueError("PublishOutputs manifest does not match the publish directory")
    if build_dir is not None:
        # This unsigned, untrimmed preview adds only two documents at publish.
        # Verify those separately with --verify-publish against repository copies.
        expected = names - {"LICENSE", "Windows-README.md"}
        if root.samefile(build_dir) or tree_files(build_dir) != expected:
            raise ValueError("Expected a separate matching build directory")
        for name in sorted(expected):
            with (root / name).open("rb") as published, (build_dir / name).open("rb") as built:
                if digest(published) != digest(built):
                    raise ValueError(f"Build and publish differ: {name}")
    return sorted(name for name in names if not name.lower().endswith(".pdb"))


def digest(stream):
    return hashlib.file_digest(stream, "sha256").hexdigest()


def package(root, manifest, output, build_dir=None):
    destination = output.resolve()
    if output.suffix != ".zip" or any(destination.is_relative_to(tree.resolve())
                                      for tree in (root, build_dir) if tree is not None):
        raise ValueError("Choose a ZIP outside the publish and build trees")
    names = inventory(root, manifest, build_dir)
    sidecar = output.with_suffix(".zip.sha256")
    check_component(output.name)
    check_component(sidecar.name)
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
    parser.add_argument("--build-dir", type=Path, help="compare unsigned preview files with the SDK build")
    args = parser.parse_args()
    root = args.root.absolute()
    if args.output is None:
        print(len(inventory(root, args.manifest, args.build_dir)), "packable files")
    else:
        print(*package(root, args.manifest, args.output, args.build_dir))
