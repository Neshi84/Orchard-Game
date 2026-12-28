---
name: orchard-performance
description: Benchmark or optimize Orchard frame time, memory, loading or scaling. Use for measured regressions and profiling requests.
---

# Locate a bottleneck

1. Select a workload from [Benchmarks](../../../docs/DEVELOPMENT.md#benchmarks). Record engine, build, renderer, flags, machine, camera, crew and tree counts. Keep a baseline from the same checkout before editing. If available, consult only the relevant section of `docs/PERFORMANCE_AUDIT.md`.
2. Separate costs. Use headless runs for simulation, rendered runs for frame time and a separate timer for loading or saves. The probe excludes startup and persistence. Instrument one suspect path, such as crew refresh, target searches or visible rig redraws.
3. Compare at least three alternating baseline and candidate trials with identical settings. Report median, p95, p99, outliers and variation. Account for randomized gestures. Avoid claiming a release frame rate from editor runs.
4. Verify workload counts and results, off-camera clocks, re-entry and the relevant regressions. For rendering changes compare matched frames. Remove temporary instrumentation and report tradeoffs or inconclusive results.
