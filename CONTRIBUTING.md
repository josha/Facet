# Contributing to Facet

Install the pinned toolchain with `rokit install`. Read [AGENTS.md](AGENTS.md)
and [the architecture](docs/guide/architecture.md) before you change the
library.

A change must keep one runtime path:

- Compose owns the native Instances and their lifetime.
- Roblox owns the engine mechanisms.
- Facet owns control behavior.

Do not add a second scheduler, scene representation, renderer, solver, input
transport or application facade. Use native datatypes and native property names
as the ordinary authoring vocabulary.

Work in an isolated checkout. Keep control behavior, public types, examples,
documentation and verification aligned. In source, use `Host` for the native
constructors. Source contains no explanatory comments. Keep the required
directives and notices.

Facet source must not use the `any` type outside `src/vendor`. Use a concrete
type or check an `unknown` value before you use it.
`lute run tools/facet check type-policy` checks this rule. It reads the syntax
tree of each file and counts each `any` type annotation. The tracked limits in
`tools/typecheck/any_budget.json` cover non-vendored examples, tools, tests and
bench. Counts must not exceed these limits. Limits can only decrease. Run
`lute run tools/facet check type-policy --counts` to print the current counts. Run
`lute run tools/facet check type-policy --lower-budgets` to lower the limits after
you remove uses. This command refuses to raise a limit.

## Rules for code

- Write maintainer tooling in strict Luau. Put each command in
  `tools/facet/commands` and each repository check in `tools/facet/checks`, and
  run them with `lute run tools/facet <command>`. Do not add Python or Lune.
  Put a standalone program that runs Facet in the native engine double in
  `tools/engine`, and load Facet there through `tests/lib/loader.luau`.
- Use `app.UI` when building on `Facet.app`. A portable component can call
  `Facet.controls(runtime)` within its mounted owner to inherit the app's
  controls. For a direct Compose mount, configure the controls for that host.
  Name the runtime's constructor table `Host`
  (`local Host = runtime.constructors`) and use it for Roblox objects.
- Mount a screen with `Facet.app` or with Compose directly. Use Compose to
  branch, portal, animate and own resources. Do not add another application
  facade or a second scene graph.
- Use the native engine mechanisms: layout objects, constraints, text editing,
  scrolling, selection, input contexts, drag detectors and StyleSheets. Put only
  control-specific policy in Facet. Do not rebuild a general engine mechanism.
- Before you write custom code, check in this order:
  1. The Roblox engine API reference in
     [creator-docs](https://github.com/Roblox/creator-docs/tree/main/content/en-us/reference/engine).
     Use the native API first and extend it when it falls short.
  2. Compose (`src/vendor/compose/src` and the pinned Compose skill reference
     `skills/compose/references/api.md`). Use what it already provides.
     When Compose is the right home for a missing general mechanism, add it
     upstream in [Compose](https://github.com/voidmeld/compose) with a pull
     request. Then move the `compose` revision in `pkg.luau`, run
     `lute pkg install --vendor` and run `lute run tools/facet sync compose`.
  3. Only when neither fits, write custom code in Facet.

  Name the Roblox and Compose APIs you checked and why they did not fit in the
  commit message or receipt.
- Fix a shared cause in Facet itself, not in an example, the lab or one theme's
  numbers.
- Motion timing belongs to the theme. Durations, easings and springs are theme
  tokens, applied through StyleSheet transitions where the engine supports
  them. Do not hard-code a motion value in a control.
- The consumer game owns game state and server validation. A Compose component
  owns local state. The model owns durable row state and route state.
- Keep existing control behavior and the actual showcase content. Do not remove
  an example or a behavioral test to hide a regression.
- Write self-documenting source. Do not add explanatory code comments or
  docstrings. Keep compiler and tool directives, executable help text and
  legally required notices.
- Current examples, types, snippets and scaffolding must use the current API.
  There are no deprecated aliases and no compatibility runtime.
- Facet requires Compose from `vendor/compose/src` under its own module. Roblox
  require-by-string resolves only relative paths, `@self` and `@game`, so a
  game mounts its Compose's `src` there. Git does not track `src/vendor/compose`:
  `lute run tools/facet sync compose` writes the package's `src` and
  `design-editor` there from `pkg.lock.luau` for tests, the lab and model builds.
  The model includes only `src`. Do not edit it. Change Compose upstream and move the pin
  instead.
  `lute run tools/facet sync compose --check` compares the copy byte for byte
  with the installed package.
- `Facet.VERSION` is set only in `src/init.luau`. Package publication is a
  separate maintainer release operation.
- Use Simplified Technical English for new documentation. Keep API names
  unchanged. Use one term for each technical concept.

## Rules for evidence

- Default to [Verify](https://github.com/voidmeld/verify) when adding or changing
  tests. Use its public APIs through the `@verify` alias for registration,
  assertions, fixtures, execution and reports. Do not add a Facet test harness.
- Before writing custom testing infrastructure, check Verify's public API and
  consumer skill. If a capability is missing, add it upstream in Verify and
  move the `verify` revision in `pkg.luau` and the `.luaurc` alias before using
  it here. Keep only Facet-specific cases and integration policy in this
  repository.
- Declare each producer in `tools/facet/producers.json`. The Verify gate in
  `tools/facet/lib/gate.luau` runs it. Do not add a Facet runner, receipt or
  verdict.
- Verify behavior with meaningful tests. Geometry and input also need live
  Studio evidence. A native engine double does not prove engine behavior.
- Before you propose a completed change, run `lute run tools/facet gate full`,
  `lute run tools/facet bench`, `lute run tools/facet package build` and
  `lute run tools/facet package status`.
- Before the full gate, run `rokit install --no-trust-check`,
  `lute pkg install --vendor` and `lute run tools/facet types prepare`. Fix
  missing tools, network access or typedef write access before running the
  gate. Do not leave these checks to CI.
- Report baseline failures separately from regressions.
- Run `lute run tools/check-agentic.luau` after you edit an instruction file or
  a skill. It applies the
  [agentic standard](https://github.com/voidmeld/execute/blob/main/docs/AGENTIC-STANDARD.md)
  and the Gate runs it as the `agentic` producer.

## Verification

1. While you edit, run the targeted behavioral specs.
2. Run `rokit install --no-trust-check` and `lute run tools/facet types prepare`.
   Resolve missing dependencies or access before the full run. CI uses the
   same preparation command.
3. Run `lute run tools/facet gate full` for a completed change. Read its report,
   including failures and deferrals. The [verification scope](docs/guide/verification-scope.md)
   says what a focused run covers.

`tools/facet/lib/gate.luau` declares every producer as one Verify gate. Verify runs
the producers, bounds each process, keeps the logs and writes the outcome.
Each run writes its outcome to `artifacts/verify/native/gate/latest.json`. Use
`--list` to see each producer, its kind, its tier and what it proves. Use
`--only <producer>` for a focused run, `--rerun` to repeat what the last run
did not pass and `--explain <id>` to see why a producer or a case ran. A
focused run is not tier evidence. A studio, device or timing producer that exits 2 is `deferred`:
its evidence is not recorded, or a host timing budget failed. The `full` tier
reports the deferral and continues. The `release` tier is the complete gate and
is not releasable with a deferral. `lute run tools/facet package publish` accepts only a
releasable `artifacts/verify/native/gate/latest.json` whose build binding matches
the clean source.

Specs return a registration function. The worker supplies a Verify harness. Use `harness:suite`, `harness:case`, and
`Verify.expect(value):toBe(expected)`. Give each case an explicit, stable `id`.
Verify owns assertions, case cleanup, and reports. The consumer gate owns
coverage and release acceptance.

`tests/plan.json` declares the complete executable corpus. It lists the spec
sources. Add a new source to that plan. The `plan` producer checks that each
spec file on disk appears exactly once. There is no committed case list.
The gate runs each case that a planned source registers.

A slow case can require the `full` or `release` tier. Give the case the tag
`tier:full` or `tier:release`.
Below that tier, Verify records the case as deselected. The 40000-row mount
ramp requires `release`.
`lute run tools/facet gate spec <spec> ...` runs the named sources below the release
tier. Use `--tier release` to include the release cases. Each source runs in
its own Lute worker through the Verify gate. The full gate runs the committed
plan the same way with up to eight workers: at most one for each CPU thread and
one for each 2 GiB of memory after a 2 GiB reserve. `FACET_TEST_WORKERS`
overrides the count within those limits. A worker failure, a missing or unreadable
report, or a source that reports no case fails the producer. Verify stops the worker
process tree at its deadline.

The worker `tests/worker.luau` loads each spec through `tests/lib/loader.luau`.
The loader gives the code under test the Roblox globals that Lute does not have:
`warn`, `getfenv` and a `typeof` that names the Verify datatypes. The native
engine double `tests/lib/native_engine.luau` reads class metadata, defaults,
enums, brick colors and fonts from Verify's bundled Studio capture through
`Lute.fixture.load()`. The Verify pin fixes the capture version. Update Verify
to adopt a new capture. Keep Facet-specific service defaults and method doubles
in the fixture.

Verify is a development dependency pinned in `pkg.luau` and `pkg.lock.luau`.
`lute pkg install --vendor` installs it into the untracked `.lpm/`, and `.luaurc`
aliases it as `@verify`. It is not part of the Facet model. Change shared testing
mechanisms in `voidmeld/verify`, then move the revision in `pkg.luau` and the
alias. The consumer guide is
[Verify's skill](https://github.com/voidmeld/verify/blob/v0.18.0/.agents/skills/verify/SKILL.md).
[Verify integration](tools/verify-adoption.md) lists what Verify owns and what
Facet keeps. [Verify UI fixtures](tools/verify-ui-adoption.md) describes the
engine fixture boundary.

The [verification scope](docs/guide/verification-scope.md) describes the
current evidence. The current suite does not claim to equal the tests that
existed before the native cutover.

The `types` producer runs `lute run tools/facet types` with the current Luau
type solver (`LuauSolverV2`) and raised analyzer limits. It must report no owned
diagnostics and must reject all negative probes. The checker accepts no other
solver. [Native Luau type checks](tools/typecheck/README.md) describes the
analysis contexts.

Run `lute run tools/facet bench` when no other verification load runs. Keep the workload
intent and the checked-in baselines. Report changed measurement boundaries and
preexisting threshold failures explicitly. For real layout and input evidence,
exercise the maintained gallery and the virtual monitors in Roblox Studio.

After a source change, run `lute run tools/facet package build` and
`lute run tools/facet package status`. Cloud publication is not part of a code change.

## Tooling

Run `lute run tools/facet lint --repository` to run the Gate's `source-lint`
producer locally. It checks tracked and unignored Luau files, including new
files. For consumer UI usage and types, use `facet lint [paths] --types`.

The Verify rules in `lint.config.luau` use these Facet conventions:

- `tools/typecheck/boundary_limits.luau` records the existing count of type
  assertions and explicit `any` types in each file. New files start at zero.
  Lower a limit when you remove a boundary. The separate `type-policy` check
  still rejects every explicit `any` in owned library source.
- The word lists keep their provenance notices. The parchment theme keeps
  its sync markers. Lute generates the lock file without a strict directive.
- The listed Studio drivers use `shared` to communicate across live probes.
  The listed string files use escaped literal braces in interpolated strings.
  The pinned escape rule reports these valid braces.
- The listed numeric input specs construct NaN to test rejection. Callback
  signatures and registration functions can have unused parameters. The
  generated Compose copy includes a nested assignment to a local function.
- The eleven host specs in `specification_lint.luau` supply a host fixture,
  exercise scheduling or measure time. Verify still checks external mutations
  and native directives in these specs. Facet specs can register cases on
  the supplied harness.

The maintainer tools are strict Luau programs that run on Lute. `rokit install`
installs Lute. Run `lute run tools/facet help` to list the commands.

- `lute run tools/facet check --list` lists each repository check. Run
  `lute run tools/facet check <rule>` to run one check. Add `--selftest` to run
  its cases against planted faults. `lute run tools/facet check --all` runs every
  check.
- `tools/facet/checks` holds one module for each check. A check module returns
  its findings and registers its selftests with Verify. `tools/facet/commands`
  holds the other commands. `tools/facet/lib` holds the shared modules.
- Check and command modules expose `register(harness, prefix)`.
  `tests/tools/rules.verify.luau` and `tests/tools/commands.verify.luau` use these
  registrations in the Lute worker `tests/lute/worker.luau`. CLI selftests select
  the same registrations through the Verify gate. Use Verify assertions and
  `test:defer` for fixture cleanup.
  In a native fixture, use `engine.environment.poke` to supply engine-owned
  geometry and service state. Normal assignments keep reflection restrictions.
  The `tool-specs` producer runs each plan unit that requires `lute`. The
  `suite` producer runs the other plan units in the engine worker
  `tests/worker.luau`.
- Give the tag `tier:full` to a case that runs an external tool or that takes
  more than two seconds.
- `tools/engine` holds the standalone programs that run Facet in the native
  engine double: the public surface check, the package canary, the theme
  artifact builder and probe, and the gate integration selftest.
  `lute run tools/facet bench` and `lute run tools/facet perf run` run the
  benchmarks and the performance scenes.

Do not add Python or Lune programs.

## Versioning

`src/init.luau` is the only version authority. Use only the current API. Do not add compatibility shims or a second supported architecture. Keep documentation focused on current contracts. Describe changes in the pull request, and keep only the latest evaluation evidence in the repository.

## Pull requests

- Open a pull request against `main`. Do not push to `main` directly.
- Every CI job must pass before a pull request merges, including paired
  performance.
- Describe what the change does, why, and the evidence: the specifications you
  added, the gate, bench and package results, and the native and engine APIs
  you checked before you wrote custom code.
- Keep one change in one pull request.

## License

Facet is licensed under the [MIT License](LICENSE). By contributing, you agree
that your contributions are licensed under the same license.
