"""Synthetic compiler interleaving and failure fixture. No app or Swift compiler runs."""
from pathlib import Path
import os
import subprocess
import sys
import tempfile
import time

if sys.argv[1:] not in ([], ["baseline"]):
    raise SystemExit("Usage: python3 test-isolation.py [baseline]")
baseline = bool(sys.argv[1:])
root = next(p for p in Path(__file__).resolve().parents if (p / "Probe/test.sh").is_file())
parent = root / ".build/engineering-optimization-tests"
parent.mkdir(parents=True, exist_ok=True)
with tempfile.TemporaryDirectory(dir=parent, prefix="suite fixture ") as tmp:
    work = Path(tmp)
    script = work / "Probe/test.sh"
    script.parent.mkdir()
    runner = (root / "Probe/test.sh").read_bytes()
    if baseline:
        # Reintroduce only the shared output and launch paths in this disposable copy.
        path = b'"$suite_dir/$name"'
        if runner.count(path) != 2:
            raise SystemExit("Cannot reconstruct the old shared executable paths")
        runner = runner.replace(path, b'"$probe_tests/$name"')
    script.write_bytes(runner)
    compiler = work / "swiftc"
    compiler.write_text("""#!/bin/bash
set -eu
out="${!#}"
if [[ $TAG == compileFail ]]; then exit 37; fi
printf '#!/bin/bash\necho %s\nexit %s\n' "$TAG" "$STATUS" > "$out"
chmod +x "$out"
if [[ $TAG == A && ! -f ready ]]; then
    touch ready
    for ((i=0; i<500; i++)); do
        if [[ -f proceed ]]; then exit 0; fi
        sleep 0.02
    done
    exit 39
fi
""")
    compiler.chmod(0o700)
    def start(tag, status=0):
        return subprocess.Popen(["nice","-n","10","bash",str(script)], cwd=work,
            env=dict(os.environ, PATH=str(work)+":"+os.environ["PATH"], TAG=tag, STATUS=str(status)),
            stdout=subprocess.PIPE, text=True)
    def finish(proc, code=0):
        try:
            out, _ = proc.communicate(timeout=8)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait()
            raise
        assert proc.returncode == code, proc.returncode
        return out.splitlines()
    a = start("A")
    try:
        deadline = time.monotonic()+4
        while not (work / "ready").exists():
            assert time.monotonic() < deadline and a.poll() is None
            time.sleep(0.01)
        second = finish(start("B"))
    finally:
        (work / "proceed").touch()
        first = finish(a)
    count = sum(line.startswith("run_test ") for line in script.read_text().splitlines())
    assert count and second == ["B"]*count
    if baseline:
        assert first == ["B"] + ["A"]*(count-1)
        print("Reproduced wrong first executable in overlapping baseline suites")
    else:
        assert first == ["A"]*count
        assert finish(start("compileFail"),37) == []
        assert finish(start("testFail",42),42) == ["testFail"]
        products = work / ".build/tests"
        assert sorted(p.name for p in products.iterdir()) == ["module-cache"]
        print("PASS: independent", count, "executables per suite, failure codes and cleanup")
