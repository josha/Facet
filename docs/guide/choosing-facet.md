# Choosing the abstraction

Use Facet when you need reusable Roblox UI behaviors (editable inputs, adaptive navigation, modal focus, virtual collections, themed controls) alongside direct Compose and engine composition.

## Facet or native primitives

Build native primitives and scenes with Compose Roblox constructors. Use Facet controls only where they add interaction policy; frames, layouts, ScreenGuis, parts, cameras, and bindings need no wrapper.

Mixing native Frames and UIListLayouts with Facet controls under Compose ownership, structure, and animation is the intended pattern. Keep game state machines and networking outside the UI library.

## What Facet does not supply

- A portable rendering backend
- A general layout engine
- A separate signal type
- An application owner

Decide those outside this package. See [architecture](architecture.md), [the public contract](../reference/api.md), and [choosing controls](choosing-controls.md).
