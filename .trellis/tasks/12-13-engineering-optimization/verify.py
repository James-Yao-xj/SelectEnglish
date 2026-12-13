"""Run the real offline suite or an unsigned build with isolated output roots."""
from pathlib import Path
import subprocess
import sys

root = next(p for p in Path(__file__).resolve().parents if (p / "Probe/build.sh").is_file())
def run(name, old, new, *args):
    script = root / "Probe" / name
    source = script.read_text()
    assignment = f'="$PWD/.build/{old}"'
    if source.count(assignment) != 1:
        raise SystemExit("Unexpected build output configuration")
    source = source.replace(assignment, f'="$PWD/.build/engineering-optimization{new}"')
    subprocess.run(["nice", "-n", "10", "bash", "-c", source, str(script), *args], cwd=root, check=True)

if sys.argv[1:] == ["test"]:
    run("test.sh", "tests", "-tests")
elif sys.argv[1:] == ["build"]:
    run("build.sh", "probe", "", "--unsigned", "--skip-tests")
else:
    raise SystemExit("Supply test, then build after tests pass")
