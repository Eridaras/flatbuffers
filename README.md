# Linux flatc benchmark

This isolated branch compares two builds of google/flatbuffers at c38782a85f0460c22fb231f7673d916efc76e567. One uses the original static Linux Release settings. The second applies the included Dart generator compatibility change and enables static PIE and libstdc++ assertions. The experiment measures the combined change.

Each compiler runs on its own Ubuntu x86-64 runner. Clean builds use three make jobs in ABBA order. Build time excludes configuration. The GNU time build RSS field is a peak child measurement, not simultaneous memory across compiler processes.

Each runtime workload generates C++ from a schema with 1, 100 or 1,000 tables. After four warmups per variant, the benchmark collects 40 pairs per size, balancing which executable goes first. Each timed invocation includes process launch and file output. A separate invocation measures peak RSS. Every generated header must match its reference SHA-256.

The reported runtime change compares medians. The 95% interval resamples pairs within a single job and cannot capture between-host variation. ZIP sizes use Python deflate level 6. No release is created.
