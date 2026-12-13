"""Exercise direct-build preflight in isolated synthetic roots, without signing or compiling."""
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess

project = next(p for p in Path(__file__).resolve().parents if (p / "Probe/build.sh").is_file())
base = project / ".build/engineering-optimization-tests"
base.mkdir(parents=True, exist_ok=True)
inputs = ("Probe/Info.plist", "LICENSE", "PRIVACY.md")
count = 0
for name in inputs:
    for kind in ("missing", "empty", "directory", "link"):
        with TemporaryDirectory(dir=base) as root:
            root = Path(root)
            (root / "Probe").mkdir()
            (root / "Probe/build.sh").write_bytes((project / "Probe/build.sh").read_bytes())
            (root / "Probe/test.sh").write_text('echo ran > unexpected-test; exit 91\n')
            sentinel = root / ".build/probe/SelectEnglish.app/previous"
            sentinel.parent.mkdir(parents=True)
            sentinel.write_text("existing")
            for other in inputs:
                if other != name:
                    (root / other).write_text("fixture")
            path = root / name
            if kind == "empty":
                path.touch()
            elif kind == "directory":
                path.mkdir()
            elif kind == "link":
                target = root / "other"
                target.write_text("unrelated")
                path.symlink_to(target)
            result = subprocess.run(["nice", "-n", "10", "bash", "Probe/build.sh", "--unsigned"],
                                    cwd=root, capture_output=True, text=True, timeout=5)
            assert result.returncode == 2 and name in result.stderr, (name, kind, result.returncode)
            assert not (root / "unexpected-test").exists()
            assert sentinel.read_text() == "existing"
            count += 1
print(count, "invalid inputs rejected before testing, prior output retained")
