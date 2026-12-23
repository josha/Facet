# Made with Facet

Two public Roblox games build their UI as typed Facet designs (rendering from sample data in tests/Studio and live state in play) styled via Facet themes and StyleSheets:
- [Word Amigos](#word-amigos): two-player word game.
- [Realms of Artinel](#realms-of-artinel): online RPG.

## Word Amigos

[Word Amigos](https://www.roblox.com/share?code=994a73c59fd9544e88798cbea6e34c21&type=ExperienceDetails) is a two-player turn-based word game supporting phone, tablet, desktop, and console across touch, mouse, keyboard, and gamepad.

### How the screens are built

1. Author 44 screen design documents.
2. Extend `Facet.design()` with game kinds (tiles, words, new-game button, glyphs, previews, Sparks) using one token table.
3. Generate `(UI, props)` view modules with `_design` contracts (checked against documents; never hand-edited).
4. Wire screen modules with shared controls and model readables.
5. Visually review Profile, Leaderboard, and Achievements in a Studio fixture.

The match header, Friends, How to play, and 3D room views are hand-written with the same controls.

### App shell and theming

| Mechanism | Use in Word Amigos |
| --- | --- |
| [Facet.app](../reference/nodes/Mounting.Facet.app.md) | Mounts `WordAmigos` ScreenGui (`CoreUISafeInsets`) with reactive theme, `motionLevel`, `translator`, and environment via `Facet.bind`. |
| Three ScreenGuis | Backdrop gradient, app layer (focus ring), and `Overlays` (`overlayParent` for sheets, menus, dialogs). |
| [Theme definition](../reference/nodes/Themes.definition.md) | `Facet.themes.define` extends `neutralPackage` with icons, board square rules, light/dark/seasonal palettes, and a larger 2D regular variant. |
| [StyleSheet](../reference/nodes/Themes.stylesheet.md) | App StyleSheet linked by overlays; `createStyleSheet` with `tenFoot` for room HUD; `Facet.tag` for game rules. |
| [Skin](../reference/nodes/Themes.skin.md) | `Facet.themes.skin` (`fab`) draws the new-game button. |
| [environment](../reference/nodes/environment.environment.md) | Supplies `preferredTextSize` and measured `viewportSize`. |

### Navigation

| Control | Use in Word Amigos |
| --- | --- |
| [TabView](../reference/nodes/TabView.card.md) | `style = "sidebarAdaptable"` (Games, Leaderboard, Profile, Achievements; rail/bottom bar, icon-only compact, hides in compact/short matches). Second `placement = "none"` TabView slides between Games and Settings. |
| [NavigationSplitView](../reference/nodes/NavigationSplitView.card.md) | Games list sidebar + fading match detail (single-column with Back on compact). |
| [NavigationStack](../reference/nodes/NavigationStack.card.md) | Detail column with hidden chrome; root prompts choosing a game. |
| [NavBar](../reference/nodes/NavBar.card.md) | Match title bar with Back and trailing commands. |
| [Composition](../reference/nodes/Composition.card.md) / [Region](../reference/nodes/Region.card.md) | Top bar: leading wordmark; trailing Sparks, 2D/3D toggle, menu button. |
| [Screen](../reference/nodes/Screen.card.md) / [ErrorBoundary](../reference/nodes/ErrorBoundary.card.md) | Safe-area pages (Games, Leaderboard, Profile, Achievements), each with Retry error boundary. |
| [Sheet](../reference/nodes/Sheet.card.md) | `placement = "side"` right-edge navigation menu. |

### Home and games list

| Control | Use in Word Amigos |
| --- | --- |
| [ScrollView](../reference/nodes/ScrollView.card.md) / [Skeleton](../reference/nodes/Skeleton.card.md) | Games home/match list and loading placeholders. |
| [PageView](../reference/nodes/PageView.card.md) | Auto-advancing home spotlight (paused under reduced motion) and 3-page How to play. |
| [RadialMenu](../reference/nodes/RadialMenu.card.md) | Anchored bottom-right new-game choices (AmigoBot, Pass and play, Friend, disabled Online). |
| [Path](../reference/nodes/Path.card.md) | `Facet.pathShapes.needle` new-game glyph; navigation, spotlight, and Sparks marks. |
| [StatusIndicator](../reference/nodes/StatusIndicator.card.md) / [Badge](../reference/nodes/Badge.card.md) | Turn indicator, turn label, and section match counts. |
| [Label](../reference/nodes/Label.card.md) / [Travel](../reference/nodes/Travel.card.md) | Sparks balance receiving flying earned Sparks. |
| [Avatar](../reference/nodes/Avatar.card.md) / [ProgressView](../reference/nodes/ProgressView.card.md) / [Button](../reference/nodes/Button.card.md) | Match opponents, matchmaking spinner, and home/match/friend/ranked actions. |

### Match board and rack

| Control | Use in Word Amigos |
| --- | --- |
| [ZoomView](../reference/nodes/ZoomView.card.md) | Pinch/scroll/pan/double-tap board using `fit`, `zoomAt`, and `zoomTo`. |
| [Grid](../reference/nodes/Grid.card.md) / [HStack](../reference/nodes/HStack.card.md) | Board square rows (each square is a Button). |
| [VirtualList](../reference/nodes/VirtualList.card.md) | Horizontal `reorderable = true` tile rack with fixed slots. |
| [draggable and dropTarget](../reference/nodes/draggable-and-dropTarget.md) | Drag tiles between rack and board squares (accept/refuse validation). |
| [Travel](../reference/nodes/Travel.card.md) | Arcing tile placement, bag refill, recall, flying word points, and Sparks. |
| [commandScope](../reference/nodes/Focus-and-command-scopes.md) | Keyboard letter placement and Backspace recall on focused squares. |
| [Menu](../reference/nodes/Menu.card.md) | Define-word context menu and More menu (history, bag, powers, Resign); sheet on compact. |
| [Path](../reference/nodes/Path.card.md) | Outline and shadow around played words. |
| [VirtualGrid](../reference/nodes/VirtualGrid.card.md) | Tile bag, swap selector, and blank-tile letter picker. |
| [Avatar](../reference/nodes/Avatar.card.md) / [Badge](../reference/nodes/Badge.card.md) | Match header players, turn mark, and Sparks count. |

### Chat

| Control | Use in Word Amigos |
| --- | --- |
| [VirtualList](../reference/nodes/VirtualList.card.md) | Messages (`follow = "end"`, `arrival = "rise"`, measured rows) + horizontal stock replies. |
| [Notice](../reference/nodes/Notice.card.md) / [Avatar](../reference/nodes/Avatar.card.md) / [Sheet](../reference/nodes/Sheet.card.md) | Empty/unavailable chat notice, opponent header, full-height headerless sheet. |

### Leaderboard

| Control | Use in Word Amigos |
| --- | --- |
| [AdaptiveStack](../reference/nodes/AdaptiveStack.card.md) | Side-by-side wide / stacked narrow rank columns, filters, and player's own rank record. |
| [Picker](../reference/nodes/Picker.card.md) | Segmented scope picker; menu pickers for week and word language. |
| [VirtualList](../reference/nodes/VirtualList.card.md) / [Avatar](../reference/nodes/Avatar.card.md) / [Badge](../reference/nodes/Badge.card.md) | Rank rows with player avatars and "You" badge. |
| [Pagination](../reference/nodes/Pagination.card.md) | `form = "label"` rank page controls. |

### Profile and achievements

| Control | Use in Word Amigos |
| --- | --- |
| [ProgressView](../reference/nodes/ProgressView.card.md) | Win-rate ring; win/draw/loss, weekly quest, and achievement bars. |
| [Toggle](../reference/nodes/Toggle.card.md) / [Toast](../reference/nodes/Toast.card.md) / [Divider](../reference/nodes/Divider.card.md) / [Flash](../reference/nodes/Flash.card.md) | Seasonal themes toggle, "Choice saved" toast, section dividers, earned reward sweep. |

### Friends and settings

| Control | Use in Word Amigos |
| --- | --- |
| [TextInput](../reference/nodes/TextInput.card.md) | `presentation = "search"` Roblox username lookup with Find button. |
| [Picker](../reference/nodes/Picker.card.md) | Query friend picker, card format picker, Settings appearance/text size pickers, New game language/opponent/difficulty/table pickers. |
| [Toggle](../reference/nodes/Toggle.card.md) / [DisclosureGroup](../reference/nodes/DisclosureGroup.card.md) | Invitations, 3D mode, seasonal themes, audio/mute, haptics, reduced motion; Appearance and Credits groups. |
| [Notice](../reference/nodes/Notice.card.md) / [VirtualList](../reference/nodes/VirtualList.card.md) / [AdaptiveStack](../reference/nodes/AdaptiveStack.card.md) | Empty/rematch notices, invitation/history lists, invitation/Settings/Profile action layouts. |

### Sheets, dialogs and menus

| Control | Use in Word Amigos |
| --- | --- |
| [Sheet](../reference/nodes/Sheet.card.md) | Word definitions, new game, friends, matchmaking, rematch, report, profile, history, bag, Lucky Tile, How to play; compact/short game result (`hug`/`large` detents), swap, blank picker. |
| [Dialog](../reference/nodes/Dialog.card.md) | Wide game result, blank picker, swap, and Pass-and-play handoff. |
| [Alert](../reference/nodes/Alert.card.md) | Confirms Pass, Resign, Block player; Retry on unconfirmed turn. |
| [Popover](../reference/nodes/Popover.card.md) / [Menu](../reference/nodes/Menu.card.md) | 3D room game/result panel and 3D room HUD More menu. |

### Room and 3D surfaces

| Control | Use in Word Amigos |
| --- | --- |
| [DiegeticScreen](../reference/nodes/DiegeticScreen.reference.md) | Moves app layers onto a 3D tablet display while the room HUD takes input. |
| [cameraRig](../reference/nodes/cameraRig.reference.md) | Home, play, and tall-play presets with focus, distance, and pitch bounds. |
| [draggable and dropTarget](../reference/nodes/draggable-and-dropTarget.world.md) | `world` plane drag for 3D tiles between rack and board cells. |
| [Grid](../reference/nodes/Grid.card.md) / [Menu](../reference/nodes/Menu.card.md) / [TabView](../reference/nodes/TabView.card.md) | 3D board input cells, define-word menu, and `placement = "none"` room panels. |
| [VirtualList](../reference/nodes/VirtualList.card.md) / [AdaptiveStack](../reference/nodes/AdaptiveStack.card.md) | Room HUD match cards and rails (uses its own `Facet.controls` and StyleSheet). |

### Input and focus

| Mechanism | Use in Word Amigos |
| --- | --- |
| [focusSection](../reference/nodes/focusSection.md) / [focusRing](../reference/nodes/focusRing.md) | Home tabs, match (initial focus on rack, `returnFocus`), Settings, room HUD; one focus ring. |
| [commandScope](../reference/nodes/Focus-and-command-scopes.md) | Board letter and Backspace keys. |
| [environment](../reference/nodes/environment.md) / [layoutSize](../reference/nodes/layoutSize.md) / [Adaptive facts](../reference/nodes/Facet-adaptive.md) | `isCompact`/`isShort`/`isWide`/`sizeClass`, `scaled`/`metricScale`/`thumbTarget`, `viewportSize` camera framing, region measurements, and touch auto-zoom (`Facet.adaptive.sizeClass` disables on wide). |

### Motion

| Mechanism | Use in Word Amigos |
| --- | --- |
| [sequence, countUp and shake](../reference/nodes/Effect-sequences.md) | Daylight/glow/meld/refill `sequence`, score/Sparks/rate `countUp`, refused-tile `shake`. |
| [Flash](../reference/nodes/Flash.card.md) / [Haptics](../reference/nodes/Haptics.md) | Score/Play/turn/quest/word flashes; `UI.feedback "success"` on scored words. |
| [motionLevel](../reference/nodes/Motion.motionLevel.md) / [fill](../reference/nodes/fill.md) / [Spacer](../reference/nodes/Spacer.card.md) | `"limited"` for reduced motion; stack spacing. |

`Facet.Roblox.cleanup` cancels deferred tasks on teardown; `translator` localizes control text.

## Realms of Artinel

[Realms of Artinel](https://www.roblox.com/share?code=59f659534e7a01429cad08b7f2c75bb8&type=ExperienceDetails) is an online RPG whose HUD, windows, character creation, dialogue, and world markers run on Facet across phone, tablet, desktop, and console (touch and ten-foot HUDs).

### How the screens are built

154 Facet designs register typed `_design` contracts and sample data via a `Facet.design()` catalog/library, bound to live HUD state. Game controls wrap stock controls while keeping styling in the theme:
- `UI.WindowSheet` wraps `UI.Sheet` with detent plans (windows, trainers, compendium, crafting); dialogue, book reader, and talents use `UI.Sheet` directly.
- Two `UI.TabView` wrappers add `TabOverflow` fade for character sheet and compendium.
- Shared meters return `UI.ProgressView`; HUD meters place it inside `UI.VitalsBar`.

### App shell and theming

| Mechanism | Use in Realms of Artinel |
| --- | --- |
| [Facet.app](../reference/nodes/Mounting.Facet.app.md) | One ScreenGui (`CoreUISafeInsets`), `suspendGameplay`, reactive theme, `motionLevel`, `preferredTextSize`, single-toast host; screens inherit via `UI.provide`. |
| [Theme definition](../reference/nodes/Themes.definition.md) | `Facet.themes.define` extends `neutralPackage` with realm themes switched by allegiance or previewed in character creation. |
| [Theme resolution](../reference/nodes/Themes.resolution.md) / [StyleSheet](../reference/nodes/Themes.stylesheet.md) | `forResolution` adapts realm themes to viewport; front door has own StyleSheet; `Facet.tag` applies custom rules like tab fade. |

### Player-facing surfaces

| Surface | Facet controls |
| --- | --- |
| Battle HUD | [ProgressView](../reference/nodes/ProgressView.card.md) (health, resource, cast, XP, party), [Button](../reference/nodes/Button.card.md) (action bar, touch combat), [Path](../reference/nodes/Path.card.md) (minimap roads, pins, target). |
| Notices and arrival | [Toast](../reference/nodes/Toast.card.md) (rewards/loot/level-up/war), [Composition](../reference/nodes/Composition.card.md) / [Region](../reference/nodes/Region.card.md) (captions, arrival), [Notice](../reference/nodes/Notice.card.md) (gear status). |
| Game windows | Window [Sheet](../reference/nodes/Sheet.card.md) + [TabView](../reference/nodes/TabView.card.md), [AdaptiveStack](../reference/nodes/AdaptiveStack.card.md) / [ScrollView](../reference/nodes/ScrollView.card.md) (character, spellbook, market/trade/bank/mail/guild), segmented [Picker](../reference/nodes/Picker.card.md) (professions). |
| Bag and items | [VirtualGrid](../reference/nodes/VirtualGrid.card.md) slots, [AsyncImage](../reference/nodes/AsyncImage.card.md) icons, Button `help` inspection, [Stage](../reference/nodes/Stage.card.md) 3D previews. |
| Abilities | [draggable and dropTarget](../reference/nodes/draggable-and-dropTarget.md) drag, swap, and clear between spellbook and action bar. |
| Character creation | [NavigationStack](../reference/nodes/NavigationStack.card.md), [Screen](../reference/nodes/Screen.card.md), [TabView](../reference/nodes/TabView.card.md), [sequence](../reference/nodes/Effect-sequences.md) fades, [focusSection](../reference/nodes/focusSection.md). |
| Quests and dialogue | [Badge](../reference/nodes/Badge.card.md), [DisclosureGroup](../reference/nodes/DisclosureGroup.card.md), [Sheet](../reference/nodes/Sheet.card.md), [Typewriter](../reference/nodes/Typewriter.card.md), Stage speaker portrait. |
| Chat | [TextInput](../reference/nodes/TextInput.card.md) composer, [scrollTo](../reference/nodes/scrollTo-and-scrollToVisible.md), Slash Button `shortcut`. |
| World markers | [worldAnchor](../reference/nodes/worldAnchor.md) (party markers), [WorldMarker](../reference/nodes/WorldMarker.card.md) (gathering nodes), BillboardGui nameplates via `UI.provide`. |
| Settings and modals | [Toggle](../reference/nodes/Toggle.card.md) (reduced motion, high contrast, sticky target), [Dialog](../reference/nodes/Dialog.card.md) (death, character select return). |

### Input, devices and motion

| Mechanism | Use in Realms of Artinel |
| --- | --- |
| `Facet.inputPriority.belowControls` | Keeps game InputContexts below Facet controls. |
| [environment](../reference/nodes/environment.environment.md) | `gameplaySuspended`, `interactionClasses.touch`, `isTenFoot`, `effectiveInput`. |
| [layoutSize](../reference/nodes/layoutSize.md) / [motionLevel](../reference/nodes/Motion.motionLevel.md) | Fits talent tree/tooltips; gates press scale and ready pulse on normal motion. |

Item tooltips use Popover; the thumbstick uses Facet controls; layer order and teleport loading cover are Facet designs; enemy reward floats use their own ScreenGui.
