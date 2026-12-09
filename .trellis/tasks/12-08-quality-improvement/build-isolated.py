"""Build into task-only output without signing or launching the app.

Run task-isolated tests unless --skip-tests follows a successful offline suite.
Only the original build script output directory is substituted; its tests are
run separately to keep their binaries and caches out of the default output.
"""
import argparse
from pathlib import Path
import subprocess
import sys

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--skip-tests", action="store_true")
options = parser.parse_args()
# Find the repository from active or archived task locations.
project = next(parent for parent in Path(__file__).resolve().parents
               if (parent / "Probe/build.sh").is_file() and (parent / ".trellis/workflow.md").is_file())
script = (project / "Probe/build.sh").read_text()
original = 'probe_build="$PWD/.build/probe"'
assert script.count(original) == 1, "Review the build output assignment before running this helper."
script = script.replace(original, 'probe_build="$PWD/.build/quality-improvement"')
if not options.skip_tests:
    subprocess.run([sys.executable, str(Path(__file__).with_name("test-isolated.py"))], cwd=project, check=True)
subprocess.run(["nice", "-n", "10", "bash", "-c", script, "Probe/build.sh", "--unsigned", "--skip-tests"],
               cwd=project, check=True)
