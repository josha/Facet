# Building with Facet

Facet is a library of Roblox UI controls. The controls use Compose and the
Roblox engine. Read [the API reference](docs/reference/api.md) and
[the architecture](docs/guide/architecture.md) before you change a public
contract.

For UI design, implementation, examples or review, use the
[use-facet skill](skills/use-facet/SKILL.md). Load it before you build or
change any Facet UI, a game HUD or a small edit included. Before you report
a UI change as done, run the
[critique-ui quick review](skills/critique-ui/SKILL.md#quick-review) on
captures of each form. Follow the use-facet skill's task-based reading
routes before choosing controls or layouts. The skill's current examples and
compact compositions define the authoring workflow; retain older design
chapters as reference, not as a second required reading path.

## Rules for code

- Do not use the `any` type in `src` outside `src/vendor`. Use concrete types or narrow `unknown`. The `any` budgets for examples, tools, tests and bench can only decrease. Run `lute run tools/facet check type-policy` to check this rule.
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
  2. Compose (`src/vendor/compose` and the pinned Compose skill reference
     `skills/compose/references/api.md`). Use what it
     already provides. When Compose is the right home for a missing general
     mechanism, add it upstream in [Compose](https://github.com/voidmeld/compose)
     with a pull request, then move the `compose` revision in `pkg.luau`, run
     `lute pkg install --vendor` and `lute run tools/facet sync compose`.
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
- `src/vendor/compose` is a generated, read-only copy of the Compose package
  that `lute pkg install --vendor` installs from `pkg.lock.luau`. Roblox
  require-by-string resolves only relative paths, `@self` and `@game`, so the
  shipped library keeps this relative copy. Do not edit it. Change Compose
  upstream and move the pin instead.
  `lute run tools/facet sync compose --check` compares the copy byte for byte
  with the installed package.
- `Facet.VERSION` is set only in `src/init.luau`. Package publication is a
  separate maintainer release operation. A local build does not publish.

## Rules for evidence

- Default to [Verify](https://github.com/voidmeld/verify) when adding or changing
  tests. Use its public APIs through the `@verify` alias for registration,
  assertions, fixtures, execution and reports. Do not add a Facet test harness.
- Before writing custom testing infrastructure, check Verify's public API and
  consumer skill. If a capability is missing, add it upstream in Verify and
  move the `verify` revision in `pkg.luau` and the `.luaurc` alias before using
  it here. Keep only
  Facet-specific cases and integration policy in this repository.
- Declare each producer in `tools/facet/producers.json`. The Verify gate in
  `tools/facet/lib/gate.luau` runs it. Do not add a Facet runner, receipt or verdict.
- Keep `tests/plan.json` aligned with the spec files. The plan lists the spec
  sources. Each spec file on disk must appear exactly once. The `plan` producer
  checks this rule. There is no committed case list. The full gate uses the
  committed plan. A focused run is not full evidence.
- Verify is a development dependency in `pkg.luau`. `lute pkg install --vendor`
  installs it into the untracked `.lpm/`, and `.luaurc` aliases it as `@verify`.
  Change shared testing mechanisms upstream in `voidmeld/verify`, then move the
  pin. Keep Verify out of the consumer model.

- Verify behavior with meaningful tests. Geometry and input also need live
  Studio evidence. A native engine double does not prove engine behavior.
- Before you propose a completed change, run `lute run tools/facet gate full`,
  `lute run tools/facet bench`, `lute run tools/facet package build` and `lute run tools/facet package status`.
- Before the full gate, run `rokit install --no-trust-check`,
  `lute pkg install --vendor` and `lute run tools/facet types prepare`. Fix missing tools, network access or
  typedef write access before running the gate. Do not leave these checks to CI.
- Report baseline failures separately from regressions. Do not call a targeted
  run full evidence.
- The current suite is the evidence. A passing run proves only the selected cases. Read the
  [verification scope](docs/guide/verification-scope.md).

## Keep consumer guidance general

For changes to `skills/use-facet`, its linked design guides or `skills/critique-ui`:

- State the user need and the conditions under which the advice applies.
  Separate an API or lifecycle requirement from a design heuristic or example.
- Keep evaluation prompts, expected solutions, screen inventories, scoring
  targets and author time budgets in evaluation material. Do not turn them
  into consumer requirements. An evaluation failure can reveal a real issue;
  document the reusable cause rather than its task-specific answer.
- Check the advice against materially different tasks and one valid case
  where it should not apply. Include text-led, visually quiet and plugin UI
  when relevant. If the advice forces one style or structure, narrow it.
- Keep concrete examples labeled with their assumptions. Sample dimensions,
  game vocabulary and theme assets are not defaults for unrelated projects.
- Review warnings against the brief and actual use. A clean heuristic report
  does not prove visual quality, input behavior or user preference.

Record that reasoning in the change description. For behavioral evaluation,
use tasks not used to write the guidance, freeze the candidate before running,
and report failures as well as successes. A task used to revise guidance is
development evidence, not an independent test of the revised guidance.

When evaluating control choice, describe the player task and constraints
without prescribing a control. A brief that requires a particular control
tests its implementation and fit; it does not test whether the author would
choose it. Keep unaided output, internal review repairs and user-directed
changes distinct in the evidence.

## Internal showcase review

Before you add a demo, identify its player task and visible result.
Compare its layout and interaction with the other demos.
If it repeats an existing task, improve the existing demo.
Keep the control catalog in the lab.
Use the showcase to show controls in complete tasks.
Do not add unrelated features only to include more controls.
Keep these instructions in internal Facet development files.
Public documents and the consumer skill explain UI use in games.

Check these interactions:

- Open each contextual menu. Check its text, position, and Close action.
- Open child pages at wide and compact sizes. Check motion and Back.
- Check that the root page has no Back command.
- Enter filter text. Press Clear. Check the full collection and the empty result state.
- For each Sheet, compare DisclosureGroup, Popover, and NavigationStack. Select the control that fits the task.
- Keep theme, input, and device settings available during these checks.

Use Simplified Technical English for new documentation.
Keep API names unchanged. Use one term for each technical concept.

## Where to read next

- [Maintainers](docs/MAINTAINERS.md)
- [Choosing controls](docs/guide/choosing-controls.md)
- [Components](docs/guide/components.md)
- [Device verification](docs/guide/device-verification.md)
