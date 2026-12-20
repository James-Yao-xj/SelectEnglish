"""Disposable synthetic fixtures for preview.py. No actual app is packed."""
import hashlib
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from zipfile import ZipFile

from preview import inventory, manifest_names, package


class PreviewTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        base = Path(tmp.name)
        self.root = base / "app"
        self.manifest = base / "PublishOutputs.fixture.txt"
        self.zip = base / "本地 preview.zip"
        self.sha = self.zip.with_suffix(".zip.sha256")
        self.files = ["SelectEnglish.exe", "SelectEnglish.dll", "Core.dll", "Windows-README.md",
                      "LICENSE", "SelectEnglish.deps.json", "SelectEnglish.runtimeconfig.json",
                      "zh-Hans/Desktop.resources.dll", "debug.PDB"]
        for name in self.files:
            path = self.root / name
            path.parent.mkdir(exist_ok=True, parents=True)
            path.write_bytes(name.encode())
        self.manifest.write_text("".join(f"{self.root / n}\n" for n in self.files))

    def build(self):
        return package(self.root, self.manifest, self.zip)

    def test_roundtrip(self):
        count, digest = self.build()
        self.assertEqual(count, 8)
        with ZipFile(self.zip) as archive:
            self.assertEqual(archive.namelist(), sorted(self.files[:-1]))
            self.assertIsNone(archive.testzip())
        self.assertEqual(digest, hashlib.sha256(self.zip.read_bytes()).hexdigest())
        self.assertEqual(self.sha.read_text(), f"{digest}  {self.zip.name}\n")
        self.assertRaises(FileExistsError, self.build)

    def test_build_parity(self):
        build = self.root.with_name("build")
        for name in self.files:
            if name in {"Windows-README.md", "LICENSE"}:
                continue
            path = build / name
            path.parent.mkdir(exist_ok=True, parents=True)
            path.write_bytes((self.root / name).read_bytes())
        self.assertRaises(ValueError, inventory, self.root, self.manifest, self.root)
        for name in ("SelectEnglish.exe", "Core.dll", "zh-Hans/Desktop.resources.dll"):
            target = self.root / name
            original = target.read_bytes()
            target.write_bytes(b"x" * len(original))
            with self.assertRaisesRegex(ValueError, "Build and publish differ"):
                package(self.root, self.manifest, self.zip, build)
            self.assertFalse(self.zip.exists() or self.sha.exists())
            target.write_bytes(original)
        extra = build / "stale.dll"
        extra.write_bytes(b"stale")
        self.assertRaises(ValueError, inventory, self.root, self.manifest, build)
        extra.unlink()
        for folder in (self.root, build):
            nested = folder / "zh-Hans" / "test.zip"
            self.assertRaises(ValueError, package, self.root, self.manifest, nested, build)
            self.assertFalse(nested.exists())
        self.assertEqual(package(self.root, self.manifest, self.zip, build)[0], 8)

    def test_collisions(self):
        self.sha.write_text("older")
        self.assertRaises(FileExistsError, self.build)
        self.assertEqual(self.sha.read_text(), "older")
        self.sha.unlink()
        self.zip.write_text("older")
        self.assertRaises(FileExistsError, self.build)
        self.assertEqual(self.zip.read_text(), "older")

    def test_late_collision(self):
        import os
        link = os.link
        def race(src, dest):
            if dest == self.sha:
                self.sha.write_text("other")
            link(src, dest)
        with patch("preview.os.link", race):
            self.assertRaises(FileExistsError, self.build)
        self.assertFalse(self.zip.exists())
        self.assertEqual(self.sha.read_text(), "other")

    def test_tree(self):
        extra = self.root / "stray.json"
        extra.write_text("unexpected")
        self.assertRaises(ValueError, self.build)
        extra.unlink()
        extra.symlink_to(self.manifest)
        self.assertRaises(ValueError, self.build)
        extra.unlink()
        (self.root / "LICENSE").unlink()
        self.assertRaises(ValueError, self.build)
        self.assertFalse(self.zip.exists())

    def test_windows_components(self):
        # Test names before disk access, even where the host cannot create them.
        for part in ("a.", "a ", "NUL", "aUx.txt", "com1 .bin", "LPT².dll", "CONIN$.data",
                     "a\x01b", "x?", "b|c", 'a"b', "foo*", "🐈" * 128):
            for name in (part, f"de/{part}/file.dll"):
                with self.subTest(name=name):
                    self.assertRaises(ValueError, manifest_names, self.root, [self.root / name])
        valid = ["LPT10.txt", "AUXiliary.dll", "zh-Hans/中文 文件.dll", "🐈" * 127 + "a"]
        self.assertEqual(manifest_names(self.root, [self.root / n for n in valid]), set(valid))

    def test_windows_conflicts(self):
        paths = [self.root / "Lib", self.root / "lib" / "nested" / "file.dll"]
        self.assertRaises(ValueError, manifest_names, self.root, paths)
        self.assertRaises(ValueError, manifest_names, self.root, reversed(paths))
        for output in ("CON.zip", "bad\nname.zip", "x" * 250 + ".zip"):
            self.assertRaises(ValueError, package, self.root, self.manifest, self.zip.with_name(output))

    def test_manifest(self):
        original = self.manifest.read_text()
        for name in ["core.dll", "../outside", "Core.dll", "dir\\name", "file:stream"]:
            self.manifest.write_text(original + str(self.root / name) + "\n")
            self.assertRaises(ValueError, inventory, self.root, self.manifest)


if __name__ == "__main__":
    unittest.main()
