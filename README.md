# Native Linux x86-64 validation

This test branch applies a local correction to the published flatc change. Release and inherited jobs check the packaged compiler against 95 reference hashes from the original build in run 50829697250. The inherited job first reproduces the strict Fortify level 2 failure. The performance jobs compare the published version (base) with the correction (patched), two builds per variant in reverse order and 40 pairs per workload. See the results artifacts for actual ZIP sizes and measurements.
