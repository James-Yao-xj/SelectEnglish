# Integration steps
1. Record baseline and focused cost samples. Use .build/engineering-optimization{,-tests} at nice 10.
2. Isolate measured improvements, retain reference behavior and run targeted offline checks. Revert experiments without benefit.
3. Validate app and engineering loop together with isolated Probe/test.sh and unsigned Probe/build.sh. Inspect diff, resource and architecture checks, update relevant contracts and record evidence.
4. Finalize only this task locally and report limits. No push or release.
