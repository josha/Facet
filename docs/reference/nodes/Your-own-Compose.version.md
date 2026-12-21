### Compose version check

<!-- aliases: Compose version check | COMPOSE_VERSION | Compose.version -->

Facet runs only on a Compose from the release line that it is built against.
`Facet.COMPOSE_VERSION` names that release, and `Compose.version` is the
version of the Compose that you mounted or gave to `bind`.

The two must have the same major and minor numbers, and the patch number of
your Compose must not be lower. A Facet that is built against `0.9.0` accepts
`0.9.0` and `0.9.3`. It refuses `0.8.12` and `0.10.0`. A Compose that reports
no version is older than `0.9.0`, and Facet refuses it.

The check runs before any control is made:

- With the default table, it runs at the first read of a `Facet` field other
  than `bind`, `VERSION`, `COMPOSE_COMMIT` and `COMPOSE_VERSION`.
- With `Facet.bind(Compose, Roblox, designs?)`, it runs in the call, before the
  check for the functions that Facet uses.

The error names the version that it found and the version that Facet is built
against. It gives two remedies:

1. Mount a Compose of that release line at `vendor/compose/src` under Facet.
   Pin `compose` to the tag of `Facet.COMPOSE_VERSION`, or to a later patch
   release, in your `pkg.luau`.
2. Use the Facet release that is built against your Compose. The changelog
   names the Compose release of each Facet release.

Read both versions without making the default table:

```luau
local Facet = require(game.ReplicatedStorage.Packages.Facet)
print(Facet.VERSION, Facet.COMPOSE_VERSION)
```

Back to [Your own Compose](Your-own-Compose.md).
