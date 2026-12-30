# Performance

Measure identical workloads on the same host with no competing build, test, or Studio activity. Headless CPU timing does not measure engine layout or paint.

## Local checks

```sh
lute run tools/facet bench
lute run tools/facet perf footprint
```

`bench` covers binding, collection, mutation, and lifecycle workloads. `perf footprint` counts Instances, connections, and Compose resources through mount, interaction, and teardown; all owned resources must release. Preserve workload intent across refactors.

For native frame and memory behavior, see `lute run tools/facet perf --help`. Compare settled idle, active task, repeated navigation, and successful return with identical viewport, frame cap, graphics settings, warm-up, and sample count. A failed return is not a low-memory result.

## Paired source comparison

Run isolated source trees with the same toolchain and engine fixture:

```sh
lute run tools/facet perf paired run --out artifacts/paired --rounds 5 base=<base-tree> candidate=<candidate-tree>
lute run tools/facet perf paired report artifacts/paired base candidate --rounds 5 --gate
```

The runner interleaves arms and reverses order each round, sharing measurement code while loading each tree's own source. CI supplies the candidate reflection fixture to both trees.

Each scene finishes a full garbage collection, including the sweep, after setup and before its warm-up. Without this step, the start point of the collector changes with heap size, and heap size changes with the length of the checkout path. The same source then measured up to 40% slower in a different directory.

Missing rounds, command failures, unstable calibration, and missing samples fail as incomplete evidence. A slowdown fails only when the median ratio AND every paired ratio exceed 1.05 (p50/p95 are medians of per-run percentiles). Rounds within 5% do not flag a regression, so inspect full measurements for variable slowdowns.

CI compares scenes and microbenchmarks on Linux; releases also run macOS and Windows under the required Verify check. A statistical slowdown triggers a 6-round recheck, then one fresh confirmation run; the gate fails only if slower in both. Execution failures cannot narrow to a pass. CPU calibration checks median yardstick drift (25% limit) with one full retry preserving the failed attempt; a second failure fails the job. Check the workflow and producer catalog for exact CI commands.

## Library benchmarks

The required Verify check also runs the `Library benchmarks` job. It checks out [luau-library-benchmarks](https://github.com/voidmeld/luau-library-benchmarks) at a pinned commit and puts the base and the candidate `src` in place of its Facet package. `.github/library-benchmarks/check.luau` runs in that checkout:

- `parity` runs every `ui-components` workload in the plain and Facet lanes. It fails when a snapshot differs or when a lane leaves instances or connections.
- `measure OUT` records, for each gated workload, the Facet time per plain time and the median mounted and after-teardown heap of the Facet lane.
- `compare BASE[,...] CANDIDATE[,...]` reads three alternating base and candidate rounds. It fails when the median time ratio grows by more than 10%, or a median heap grows by more than 5% plus 16 KiB, and the candidate is also above every base round.

To run it locally, link the benchmark's `.lpm/facet@<commit>` to a Facet `src` tree and copy the script to `.scratch/ci/check.luau` in the benchmark checkout.

## Published results

Each push to `main` publishes the PR arm of paired shards to `perf-results` via `lute run tools/facet perf publish`, writing one file per commit in `results/` and a `README.md` with scene p50, p95, retained heap, microbenchmark p50/p95, commit deltas, and trend charts. Compare values only within the CI Ubuntu runner history.

## Measure runner noise

Run the CI workflow manually with `diagnostic = true` and `base` = `candidate` (same full commit SHA). This runs three independent A/A Linux samples using the full gate (3-round checkpoint, 6-round continuation, no retries, does not replace Verify).

Track every sample's exit status: `0` = valid pass, `1` = false positive, `75` = invalid CPU calibration, `2`/setup = unusable. Count false positives over valid samples, report unusable separately, and keep platforms separate (three samples is a pilot, not a precise rate).

Inspect absolute times, p50, and p95 before tuning the gate—median calibration does not prove tail stability. Any threshold must catch a planted slowdown. Retain the first failure; a passing rerun alone does not prove noise.

## Interpret results

Ratios below 1 mean the candidate is faster. Note workload differences, host load, and limits. Headless timings need Studio evidence for native behavior; whole-client frame cadence includes the 3D world and can mask UI cost. Do not claim savings from omitted features. Keep run data in artifacts.
