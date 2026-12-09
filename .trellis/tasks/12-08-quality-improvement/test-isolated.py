"""Run the offline suite with task-only binaries and module caches.

Read the current test script and change only its output directory. No native app,
clipboard adapter, credential store or network service is opened by this helper.
"""
from pathlib import Path
import subprocess

# Find the repository from active or archived task locations.
project = next(parent for parent in Path(__file__).resolve().parents
               if (parent / "Probe/build.sh").is_file() and (parent / ".trellis/workflow.md").is_file())
script = (project / "Probe/test.sh").read_text()
original = 'probe_tests="$PWD/.build/tests"'
assert script.count(original) == 1, "Review the test output assignment before running this helper."
script = script.replace(original, 'probe_tests="$PWD/.build/quality-improvement-tests"')
subprocess.run(["nice", "-n", "10", "bash", "-c", script, "Probe/test.sh"], cwd=project, check=True)
