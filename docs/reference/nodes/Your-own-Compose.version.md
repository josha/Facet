### Compose version check

<!-- aliases: Compose version check | COMPOSE_VERSION | Compose.version -->

Facet checks the version of the Compose that it runs on before it makes any
control. `Compose.version` is the version of the Compose that you mounted or
gave to `bind`. `Facet.COMPOSE_VERSION` is the Compose release that Facet is
tested with.

| Your Compose | Result |
|---|---|
| Older than the oldest Compose that this Facet runs on, or with no version | Facet stops with an error. |
| That oldest release up to the release line of `COMPOSE_VERSION`, any patch | Facet runs. |
| A newer minor or major release | Facet gives one warning with both versions, and runs. Without a global `warn`, such as in plain Lute, it runs with no warning. |

Facet 0.23 runs on Compose `0.9.0` and newer, because it uses
`runtime.onFrame`. A Compose that reports no version is older than `0.9.0`.
A new Compose release never stops a game and never needs a Facet release.
Run your tests when you move to a Compose that Facet warns about.

The check runs at one of two points, and the message names that point:

- With the default table, at the first read of a `Facet` field other than
  `bind`, `VERSION`, `COMPOSE_COMMIT` and `COMPOSE_VERSION`. The message starts
  with `Facet: the Compose mounted at vendor/compose/src` and points at the
  line of your code that read the field.
- With `Facet.bind(Compose, Roblox, designs?)`, in the call. The message
  starts with `Facet.bind: the Compose given to bind`.

The error gives the version that Facet found, the oldest version that it runs
on, and two remedies:

1. Mount a Compose of that version or newer at `vendor/compose/src` under
   Facet, or give it to `bind`. Pin `compose` to the tag of
   `Facet.COMPOSE_VERSION` in your `pkg.luau`.
2. Use the Facet release that runs on your Compose. The changelog names the
   Compose release of each Facet release.

Read both versions without making the default table:

```luau
local Facet = require(game.ReplicatedStorage.Packages.Facet)
print(Facet.VERSION, Facet.COMPOSE_VERSION)
```

Back to [Your own Compose](Your-own-Compose.md).
