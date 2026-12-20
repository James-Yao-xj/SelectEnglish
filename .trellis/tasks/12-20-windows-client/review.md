# First Windows preview, 2026-12-20
Base 8deeb28 on local main. GPT-6.3 Astra agents implemented selection and transport and independently reviewed planning and integration. Review findings addressed in 77be644 and 77b979b cover relative storage, duplicate JSON properties, false search hits and multiline previews. Endpoint edits clear the key, source edits invalidate results.

At 77b979b the portable Release tests and .NET 10.0.405 self-contained win-x64 publish passed on macOS arm64. PE32+ GUI x64 host. Local ZIP excludes PDBs, 402 entries, CRC and SHA-256 verified. No Probe changes. No Windows execution, hosted CI, live API or signing claims. See Windows/README.md for pending native acceptance and limitations.
