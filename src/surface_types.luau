--!strict
local Compose = require("./vendor/compose/src/core")
local Roblox = require("./vendor/compose/src/roblox")
local ComposeDesign = require("./vendor/compose/src/design/types")
local FacetDesign = require("./design/types")
local ControlTypes = require("./ui/control_types")
local SharedTypes = require("./ui/types")
local ThemeTypes = require("./ui/theme_types")
local CivilTypes = require("./ui/civil_date_types")
local AppTypes = require("./ui/app_types")
local adaptive = require("./ui/adaptive")
local gamepadContention = require("./ui/gamepad_contention")
local pathShapes = require("./ui/nav_path_shapes")
local richText = require("./ui/rich_text")
local format = require("./ui/format")

export type ComposeModule = typeof(Compose)
export type ComposeRobloxModule = typeof(Roblox)
export type DesignModule = typeof(require("./vendor/compose/src/design"))
export type DesignEditorModule = FacetDesign.EditorModule
export type DesignModules = { design: DesignModule, editor: (() -> DesignEditorModule)? }
export type ReviewModule = typeof(require("./ui/review"))
export type DesignKit = {
	Design: DesignModule,
	library: (FacetDesign.Context) -> ComposeDesign.Library,
	controls: { [string]: FacetDesign.ControlSpec },
	seeds: (kind: string) -> { FacetDesign.Seed },
	motion: (ControlTypes.Controls) -> FacetDesign.Motion,
}
export type StyleTags = SharedTypes.Input<string | { string }>
export type Facet = {
	VERSION: string,
	COMPOSE_COMMIT: string,
	COMPOSE_VERSION: string,
	Compose: ComposeModule,
	Roblox: ComposeRobloxModule,
	design: () -> DesignKit,
	composeDesign: (FacetDesign.StudioOptions?) -> FacetDesign.StudioEditorKit,
	designEditor: (load: () -> DesignEditorModule) -> (),
	tag: <T>(instance: T, tags: StyleTags) -> T,
	present: <T>(active: Compose.Value<T?>, value: T) -> Compose.Value<boolean>,
	controls: (Compose.Runtime, ControlTypes.Config?) -> ControlTypes.Controls,
	host: (Compose.Runtime | { read runtime: Compose.Runtime }) -> SharedTypes.NamedHost,
	app: (AppTypes.AppOptions?) -> AppTypes.App,
	themes: ThemeTypes.Themes,
	civilDate: CivilTypes.Module,
	adaptive: adaptive.Adaptive,
	gamepadContention: gamepadContention.GamepadContention,
	pathShapes: typeof(pathShapes),
	richText: typeof(richText),
	format: typeof(format),
	review: ReviewModule,
	recipes: { arithmetic: { parse: (unknown) -> number? } },
	inputPriority: { read belowControls: number, read aboveFacet: number },
	bind: (ComposeModule, ComposeRobloxModule, DesignModules?) -> Facet,
}

return {}
