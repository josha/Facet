--!strict
local Aliases = require("./aliases")
local ExampleTypes = require("../../examples/types")
local Screen = require("../../examples/gallery/client/screen")
local Facet = require("../../src")
local Verify = require("@verify/src/core")
local CollectionDemo = require("../../examples/gallery/scenarios/collection_demo")
local MonitorModel = require("../../examples/virtual_monitors/model")
local Compose = require("../../src/vendor/compose/src/core")

type Classes = Aliases.Classes
type FacetModule = typeof(Aliases.FacetModule)
type FacetControls = typeof(Aliases.FacetControls)
type RobloxHost = typeof(Aliases.RobloxHost)
type RobloxTypes = typeof(Aliases.RobloxTypes)
type ComposeModule = typeof(Aliases.ComposeModule)
type ComposeRuntime = typeof(Aliases.ComposeRuntime)
type ThemePackage = typeof(Aliases.ThemePackage)
type ThemeCell = typeof(Aliases.ThemeCell)
type StringCell = typeof(Aliases.StringCell)
type ControlOptions = typeof(Aliases.ControlOptions)
export type Context = ExampleTypes.Context
local context: Context
export type ScenarioBuilds = {
	cards: typeof(require("../../examples/gallery/scenarios/cards").build(context)),
	action_controls: typeof(require("../../examples/gallery/scenarios/action_controls").build(context)),
	adaptive_controls: typeof(require("../../examples/gallery/scenarios/adaptive_controls").build(context)),
	all_controls: typeof(require("../../examples/gallery/scenarios/all_controls").build(context)),
	callout: typeof(require("../../examples/gallery/scenarios/callout").build(context)),
	card_rail: typeof(require("../../examples/gallery/scenarios/card_rail").build(context)),
	containers: typeof(require("../../examples/gallery/scenarios/containers").build(context)),
	hud: typeof(require("../../examples/gallery/scenarios/hud").build(context)),
	inherited_subtree: typeof(require("../../examples/gallery/scenarios/inherited_subtree").build(context)),
	level_picker: typeof(require("../../examples/gallery/scenarios/level_picker").build(context)),
	notice: typeof(require("../../examples/gallery/scenarios/notice").build(context)),
	overlays: typeof(require("../../examples/gallery/scenarios/overlays").build(context)),
	paging: typeof(require("../../examples/gallery/scenarios/paging").build(context)),
	radial_menu: typeof(require("../../examples/gallery/scenarios/radial_menu").build(context)),
	recipes_common: typeof(require("../../examples/gallery/scenarios/recipes_common").build(context)),
	selection_controls: typeof(require("../../examples/gallery/scenarios/selection_controls").build(context)),
	sensory_feedback: typeof(require("../../examples/gallery/scenarios/sensory_feedback").build(context)),
	sheet: typeof(require("../../examples/gallery/scenarios/sheet").build(context)),
	sponsor_toast: typeof(require("../../examples/gallery/scenarios/sponsor_toast").build(context)),
	status_family: typeof(require("../../examples/gallery/scenarios/status_family").build(context)),
	steps: typeof(require("../../examples/gallery/scenarios/steps").build(context)),
	text_controls: typeof(require("../../examples/gallery/scenarios/text_controls").build(context)),
	text_degrade: typeof(require("../../examples/gallery/scenarios/text_degrade").build(context)),
	variable_extents: typeof(require("../../examples/gallery/scenarios/variable_extents").build(context)),
	virtual_grid: typeof(require("../../examples/gallery/scenarios/virtual_grid").build(context)),
	with_animation: typeof(require("../../examples/gallery/scenarios/with_animation").build(context)),
}
export type ExampleBuilds = {
	["01_temperature_converter"]: typeof(require("../../examples/gallery/examples/01_temperature_converter").build(
		context
	)),
	["02_playlist_table"]: typeof(require("../../examples/gallery/examples/02_playlist_table").build(context)),
	["03_settings_sync"]: typeof(require("../../examples/gallery/examples/03_settings_sync").build(context)),
	["04_confirm_dialog"]: typeof(require("../../examples/gallery/examples/04_confirm_dialog").build(context)),
	["05_word_game"]: typeof(require("../../examples/gallery/examples/05_word_game").build(context)),
	["07_match3"]: typeof(require("../../examples/gallery/examples/07_match3").build(context)),
}
export type ScenarioModules = {
	callout: typeof(require("../../examples/gallery/scenarios/callout")),
	card_rail: typeof(require("../../examples/gallery/scenarios/card_rail")),
	collection_demo: typeof(require("../../examples/gallery/scenarios/collection_demo")),
	collection_workbench: typeof(require("../../examples/gallery/scenarios/collection_workbench")),
	hud: typeof(require("../../examples/gallery/scenarios/hud")),
	inherited_subtree: typeof(require("../../examples/gallery/scenarios/inherited_subtree")),
	sensory_feedback: typeof(require("../../examples/gallery/scenarios/sensory_feedback")),
}
export type LoadScenario = <K>(name: K | "") -> index<ScenarioModules, K>
export type Rect = { x: number, y: number, w: number, h: number, r: number, b: number }
export type Bounds =
	{ read x: number, read y: number, read r: number, read b: number, read w: number?, read h: number? }
export type Area = Bounds | GuiBase2d
export type TextNode = TextLabel | TextButton | TextBox
export type ThemeEntry = { name: string, package: ThemePackage }
export type ViewportCell = Compose.ReadOnlyValue<ExampleTypes.Size>
export type MountEnvironment = {
	runtime: ComposeRuntime,
	viewport: ViewportCell,
	theme: ThemeCell,
	palette: StringCell,
	types: RobloxTypes,
}
export type Build = (FacetControls, RobloxHost, ComposeModule, MountEnvironment) -> Instance
export type MountOptions = {
	read size: (Vector2 | Compose.ReadOnlyValue<Vector2>)?,
	read emulate: boolean?,
	read theme: ThemePackage?,
	read palette: string?,
	read motionLevel: ExampleTypes.MotionLevel?,
	read environment: index<ControlOptions, "environment">,
	read frames: number?,
}
export type OpenOptions = MountOptions & { read patch: ((Context) -> ())? }
export type OpenScenario = <K>(name: K | "", options: OpenOptions?) -> (Frame, index<ScenarioBuilds, K>)
export type OpenExample = <K>(name: K | "", options: OpenOptions?) -> (Frame, index<ExampleBuilds, K>)
export type GalleryOptions = {
	read size: (Vector2 | Compose.ReadOnlyValue<Vector2>)?,
	read theme: ThemePackage?,
	read frames: number?,
	read demo: string?,
	read preferredTextSize: string?,
}
type EnvironmentFacts = typeof(Aliases.FacetControls.environment())
type GalleryReport = Screen.Report
type Configured = {
	viewingDistance: Compose.Value<ExampleTypes.ViewingDistance?>,
	inputPreview: Compose.Value<string>,
	textPreview: Compose.Value<string>,
	selection: Compose.Value<string>,
}
export type GalleryContext = Context & GalleryExtras & Configured
export type DeviceOptions = {
	read device: string?,
	read orientation: Enum.ScreenOrientation?,
	read width: number?,
	read height: number?,
	read frames: number?,
	read input: Enum.PreferredInput?,
	read restore: string?,
}
export type Offenders = { lateral: { { unknown } }, vertical: { { unknown } }, clipped: { { unknown } } }
export type Check = { name: string, ok: boolean, detail: unknown }
export type Record = {
	id: string,
	contracts: { string },
	checks: { Check },
	notes: { [string]: unknown },
	steps: { string }?,
	held: boolean?,
}
export type Environment = {
	viewport: { number | string },
	guiInset: { number | string },
	preferredTextSize: string,
	preferredTransparency: number,
	reducedMotion: boolean,
	touch: boolean,
	preferredInput: string,
	studio: boolean,
	version: string,
	stamp: unknown,
}
export type As = <K>(value: Instance?, class: K | "") -> index<Classes, K>
export type Get = <K>(root: Instance, name: string, class: K | "") -> index<Classes, K>
export type Maybe = <K>(value: Instance?, class: K | "") -> index<Classes, K>?
export type ShowcaseReport = {
	ok: boolean,
	current: string?,
	mounted: string?,
	error: string?,
	theme: string?,
	panel: string?,
	demo: { active: string? }?,
}
export type GalleryExtras = {
	show: (string) -> GalleryReport,
	dispatch: (string, unknown) -> GalleryReport,
	environmentFacts: EnvironmentFacts,
}
export type Test = {
	read Facet: FacetModule,
	read themes: { ThemeEntry },
	read environment: Environment,
	read invoke: (Instance, string, unknown?) -> ShowcaseReport,
	read inputContexts: () -> { InputContext },
	read check: (string, boolean?, unknown?) -> (),
	read near: (string, number, number, number?) -> (),
	read note: (string, unknown) -> (),
	read attach: (string, unknown) -> (),
	read settle: (number?) -> (),
	read stable: (GuiBase2d?, number?, number?) -> number,
	read find: (Instance, string) -> Instance?,
	read get: Get,
	read maybe: Maybe,
	read as: As,
	read all: (Instance, string) -> { Instance },
	read rect: (GuiBase2d) -> Rect,
	read ruleValue: (StyleRule, string) -> unknown,
	read inside: (string, Area, Area, number?) -> (),
	read fits: (TextNode) -> boolean,
	read visible: (Instance) -> boolean,
	read mount: (Build, MountOptions?) -> Frame,
	read context: (FacetControls, RobloxHost, ComposeModule, MountEnvironment) -> Context,
	read clipped: (GuiObject) -> Rect?,
	read offenders: (Instance, Area, { read margin: number? }?) -> Offenders,
	read gallery: (GalleryOptions?) -> (Frame, GalleryContext),
	read device: (DeviceOptions) -> Vector2,
	read scenario: LoadScenario,
	read openScenario: OpenScenario,
	read openExample: OpenExample,
	read hold: (unknown) -> (),
	read held: () -> unknown,
	cleanup: () -> (),
}
export type Case = {
	read id: string,
	read contracts: { string }?,
	read plan: string?,
	read run: ((Test) -> ())?,
	read setup: ((Test) -> unknown)?,
	read steps: { read [string]: (Test, never) -> () }?,
	read keepGallery: boolean?,
	read input: string?,
	read requires: { string }?,
	read probe: boolean?,
}

export type VerifyContext = Verify.Context
export type VerifyReport = Verify.Report

export type Racer = { id: string, name: string, artist: string, laps: number }

local function exports(): {
	Racer: Racer,
	RacerValue: Compose.ReadOnlyValue<Racer>,
	RacerColumn: Facet.TableColumn<Racer, string>,
	RacerTableSpec: Facet.KeyedTableSpec<Racer, string>,
	MountSize: index<MountOptions, "size">,
	DeviceOptions: DeviceOptions,
	Environment: Environment,
	GalleryOptions: GalleryOptions,
	Offenders: Offenders,
	VerifyContext: VerifyContext,
	VerifyReport: VerifyReport,
	Area: Area,
	ExampleBuilds: ExampleBuilds,
	ScenarioBuilds: ScenarioBuilds,
	As: As,
	Get: Get,
	Maybe: Maybe,
	LoadScenario: LoadScenario,
	OpenExample: OpenExample,
	OpenOptions: OpenOptions,
	OpenScenario: OpenScenario,
	Case: Case,
	Context: Context,
	GalleryContext: GalleryContext,
	GalleryExtras: GalleryExtras,
	MailRow: CollectionDemo.Row,
	MonitorActions: MonitorModel.Actions,
	MountEnvironment: MountEnvironment,
	MountOptions: MountOptions,
	Rect: Rect,
	Record: Record,
	ShowcaseReport: ShowcaseReport,
	Test: Test,
	TextNode: TextNode,
	ThemeEntry: ThemeEntry,
	ThemePackage: ThemePackage,
}
	error("tools/typecheck/live.luau holds types only")
end

return exports()
