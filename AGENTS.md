# Building with Facet

Facet is a library of Roblox UI controls built on Compose and the Roblox engine.
It owns control behavior and leaves game state and server validation to the consumer.

First action: find the task below and read only its owner.
Load the use-facet skill before you build or change any UI, a game HUD or a small edit included.
Follow its task-based reading routes before you choose controls or layouts.
Run the critique-ui quick review on captures of each form before you report a UI change done.

## Where things are

| Task | Search from the root | Owner |
| --- | --- | --- |
| Design, build or change UI | `rg -n "^## " skills/use-facet/SKILL.md` | [use-facet skill](skills/use-facet/SKILL.md) |
| Review UI before you report it done | `rg -n 'quick review' skills/critique-ui/SKILL.md` | [critique-ui skill](skills/critique-ui/SKILL.md#quick-review) |
| Change a public contract | `rg -n 'Facet.app' docs/reference/api.md` | [API](docs/reference/api.md), [architecture](docs/guide/architecture.md) |
| Write code, tools or tests | `rg -n '^## Rules' CONTRIBUTING.md` | [Rules for code and evidence](CONTRIBUTING.md#rules-for-code) |
| Find the file for a module | `rg -n 'src/' docs/MAINTAINERS.md` | [Maintainers](docs/MAINTAINERS.md) |
| Add a control, theme or other extension | `ls docs/extending` | [Extending](docs/extending/new-control.md) |
| Change consumer guidance or the showcase | `rg -n 'showcase' docs/extending` | [Guidance](docs/extending/guidance.md) |
| Run the Gate | `lute run tools/facet gate full` | [Verification](CONTRIBUTING.md#verification), [policy](tools/agentic.policy) |
