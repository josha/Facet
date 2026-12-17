--!strict

local Core = require("../vendor/compose/src/core")
local Design = require("../vendor/compose/src/design/types")
local Library = require("../vendor/compose/src/design/library")
local DesignEnvironment = require("../vendor/compose/src/design/environment")
local Engine = require("../ui/engine_types")
local ControlTypes = require("../ui/control_types")
local ThemeTypes = require("../ui/theme_types")

export type Literal = Design.Literal
export type Extension = Library.Extension
export type RobloxTypes = Engine.RobloxTypes

export type FieldSpec = {
	type: Design.FieldType,
	label: string,
	order: number,
	options: { string }?,
	format: string?,
	default: Literal?,
	perRow: boolean?,
	tokens: boolean?,
}

export type DerivedField = { type: Design.FieldType, options: { string }?, datatype: string?, also: { string }? }

export type DerivedKind = { children: boolean, fields: { [string]: DerivedField } }

export type Derived = { controls: { [string]: DerivedKind }, host: { [string]: DerivedKind } }

export type Seed = { kind: string, props: { [string]: Literal }?, children: { Seed }? }

export type RegisteredDesign = {
	contract: Design.Contract,
	call: string,
	prelude: { string }?,
	category: string?,
	build: (UI: unknown, props: { [string]: unknown }, name: string) -> unknown,
}

export type ControlSpec = {
	category: string,
	defaults: { [string]: Literal },
	fields: { [string]: FieldSpec },
	container: boolean?,
	content: string?,
	state: string?,
	states: { string }?,
	anchor: string?,
	nativeSize: boolean?,
	seeds: { Seed }?,
}

export type Context = {
	UI: unknown,
	space: ("2d" | "3d")?,
	types: RobloxTypes?,
	host: ((className: string, name: string, props: { [unknown]: unknown }) -> unknown)?,
	provide: ((content: unknown) -> unknown)?,
	tokens: Tokens?,
	motion: Motion?,
	extension: Library.Extension?,
	designs: { [string]: RegisteredDesign }?,
	theme: ThemeTypes.ReadOnlyThemePackage?,
}

export type Motion = {
	animate: (source: Core.ReadOnlyValue<Literal?>, role: string) -> Core.ReadOnlyValue<Literal?>,
	sequence: (
		sequence: Design.Sequence,
		states: { [string]: Core.Value<Literal?> },
		outputs: { [string]: () -> () }
	) -> Design.Player,
}

export type Tokens = {
	path: string,
	require: string,
}

export type StudioEnvironment = DesignEnvironment.Environment
export type StudioSession = typeof(require("../vendor/compose/src/design/session")(nil :: never, nil :: never))
export type StudioPoint = { read X: number, read Y: number }
export type StudioInsets = { read left: number, read top: number, read right: number, read bottom: number }
export type StudioRect = { read x: number, read y: number, read width: number, read height: number }
export type StudioStage = {
	read id: string,
	read name: string,
	read size: StudioPoint,
	read aspect: number,
	read guiInset: StudioInsets,
	read topbar: StudioRect,
	read notch: StudioInsets,
	read safeArea: StudioInsets,
	read inputMode: "touch" | "mouse" | "gamepad" | "VR",
	read textScale: number,
	read tenFoot: boolean,
	read fieldOfView: number,
	read verifyId: string?,
	read orientation: string?,
}
export type StudioVector2 = { X: number, Y: number }
export type StudioVector3 = { X: number, Y: number, Z: number }
export type StudioView = {
	surface: Core.Node,
	overlay: Core.Node,
	nodes: { [string]: Core.Node },
	zoom: Core.Value<number>,
	fit: () -> (),
	zoomTo: (scale: number, around: StudioVector2?) -> (),
	pan: (offset: StudioVector2) -> (),
	play: (sequence: string) -> (),
	dispose: () -> (),
}
export type StudioCameraPreset = "fit" | "eye-height" | "approach-20" | "close-up" | "top-down"
export type StudioCamera = {
	preset: string,
	yaw: number,
	pitch: number,
	distance: number,
	focus: StudioVector3,
	frame: { number },
	fieldOfView: number,
}
export type StudioScene = {
	viewport: Core.Node,
	world: Core.Node,
	camera: Core.Node,
	nodes: { [string]: Core.Node },
	zoom: Core.Value<number>,
	fit: () -> (),
	zoomTo: (scale: number, around: StudioVector2?) -> (),
	pick: (point: StudioVector2) -> string?,
	preset: Core.ReadOnlyValue<string>,
	setCamera: (preset: StudioCameraPreset) -> (),
	orbit: (yaw: number, pitch: number) -> (),
	pan: (offset: StudioVector2) -> (),
	play: (sequence: string) -> (),
	guides: (enabled: boolean) -> (),
	readCamera: () -> StudioCamera,
	reframe: () -> (),
	dispose: () -> (),
}
export type StudioFrame = {
	device: StudioStage,
	root: Core.Node,
	stage: StudioView?,
	scene: StudioScene?,
	scale: Core.Value<number>,
	actualSize: Core.Value<boolean>,
}
export type StudioCanvas = {
	read current: () -> StudioFrame,
	read frames: () -> { StudioFrame },
}
export type StudioCommand =
	{ action: "Read" }
	| { action: "Fit" }
	| { action: "Undo" }
	| { action: "Redo" }
	| { action: "Duplicate" }
	| { action: "Delete" }
	| { action: "Copy" }
	| { action: "Paste" }
	| { action: "Wrap" }
	| { action: "Unwrap" }
	| { action: "Select", ids: { string } }
	| { action: "Change", field: string, value: Design.Value? }
	| { action: "Insert", kind: string }
	| { action: "Device", id: string }
	| { action: "AllDevices", enabled: boolean }
	| { action: "Preview", name: string, choice: string }
	| { action: "ActualSize", enabled: boolean }
	| { action: "Rename", name: string }
	| { action: "Replace", document: Design.Document }
	| { action: "TextSize", size: number }
	| { action: "Export" }
	| { action: "Capture", name: string }
	| { action: "Close" }
export type StudioResult = {
	read ok: boolean,
	read action: string,
	read design: string,
	read target: string,
	read closed: boolean,
	read commit: string?,
	read path: string?,
	read files: { string },
	read selection: { string },
	read device: string,
	read previews: { [string]: string },
	read previewChoices: { [string]: { string } },
	read devices: { string },
	read allDevices: boolean,
	read actualSize: boolean,
	read zoom: number,
	read textSize: number,
	read source: string?,
	read problem: string?,
	read next: string?,
}
export type StudioEditor = {
	read root: Core.Node,
	read session: StudioSession,
	read canvas: StudioCanvas,
	read execute: (StudioCommand) -> StudioResult,
	dispose: () -> (),
}
export type StudioRenderPreview = (
	document: Design.Document,
	library: Design.Library,
	use: Core.Use
) -> (Design.Document, { [string]: Design.Resolved })
export type StudioFrameContext = {
	renderPreview: StudioRenderPreview?,
	library: Design.Library?,
	token: ((string) -> Design.Literal)?,
	resolveToken: ((string) -> Design.Resolved)?,
	bindings: { [string]: Design.Resolved }?,
	outputs: { [string]: (args: { Design.Literal }) -> () }?,
	slots: { [string]: () -> unknown }?,
	slotSamples: { [string]: (Design.Library, StudioStage) -> unknown }?,
	backdrop: (() -> unknown)?,
	dispose: (() -> ())?,
}
export type StudioPreview = {
	name: string,
	choices: { string },
	initial: string?,
	select: (choice: string) -> (),
}
export type StudioSceneTarget = { world: Core.Node, camera: Core.Node, eyeHeight: number? }
export type StudioPromptRequest = {
	designPath: string,
	nodePath: { { id: string, name: string, kind: string } },
	props: { [string]: Design.Value },
	tokens: { string },
	frame: StudioStage,
	source: string,
	request: string,
	count: number,
}
export type StudioDraft = {
	message: string,
	variants: { { title: string, source: string } },
	pick: (number) -> string,
	discard: (() -> ())?,
}
export type StudioPrompt = {
	designPath: string,
	submit: (StudioPromptRequest) -> string | StudioDraft,
	theme: ((StudioPromptRequest) -> string)?,
}
export type StudioThemeField = {
	id: string,
	label: string,
	kind: "color" | "type" | "spacing",
	read: (Core.Use) -> string | number,
	minimum: number?,
	maximum: number?,
}
export type StudioThemeStore = { fields: { StudioThemeField }, write: (string, string | number) -> boolean }
export type StudioEditorOptions = {
	renderPreview: StudioRenderPreview?,
	identity: { commit: string, path: string }?,
	scene: StudioSceneTarget?,
	stageSize: StudioVector2?,
	devices: { StudioStage }?,
	device: string?,
	frame: ((StudioStage, Core.ReadOnlyValue<number>) -> StudioFrameContext)?,
	bindings: { [string]: Design.Resolved }?,
	outputs: { [string]: (args: { Design.Literal }) -> () }?,
	backdrop: (() -> unknown)?,
	previews: { StudioPreview }?,
	token: ((name: string) -> Design.Literal)?,
	resolveToken: ((name: string) -> Design.Resolved)?,
	tokens: { string }?,
	slots: { [string]: () -> unknown }?,
	slotSamples: { [string]: (Design.Library, StudioStage) -> unknown }?,
	capture: ((name: string, frame: StudioFrame) -> { string })?,
	onClose: (() -> ())?,
	onExport: ((source: string) -> ())?,
	link: Design.LinkStore?,
	prompt: StudioPrompt?,
	theme: StudioThemeStore?,
	runtime: Core.Runtime,
	environment: StudioEnvironment,
}
export type EditorModule = {
	read create: (
		library: Design.Library,
		document: Design.Document,
		parent: Core.Node,
		options: StudioEditorOptions
	) -> StudioEditor,
	read devices: {
		read all: { StudioStage },
		read custom: (name: string, size: StudioPoint) -> StudioStage,
	},
}
export type StudioSampleBindings = (UI: ControlTypes.Controls, stage: StudioStage) -> { [string]: Design.Resolved }
export type StudioSample = {
	design: string,
	name: string,
	props: { [string]: Literal },
	bindings: StudioSampleBindings?,
}
export type StudioTheme = { name: string, theme: ThemeTypes.ReadOnlyThemePackage }
export type StudioOptions = {
	slotSamples: { [string]: { [string]: (Design.Library, StudioStage) -> unknown } }?,
	registry: { [string]: RegisteredDesign }?,
	samples: { StudioSample }?,
	extension: Library.Extension?,
	tokens: Tokens?,
	resolveToken: ((name: string) -> Design.Resolved)?,
	tokenPaths: { string }?,
	stages: { StudioStage }?,
	resolution: { X: number, Y: number }?,
	theme: ThemeTypes.ReadOnlyThemePackage?,
	themes: { string | StudioTheme }?,
	textSizes: { string }?,
	capture: ((name: string, frame: StudioFrame) -> { string })?,
}
export type StudioKit = {
	read name: string,
	read edit: (parent: unknown, name: string, link: Design.LinkStore?) -> Design.OpenDesign,
}
export type StudioEditorKit = {
	name: string,
	edit: (parent: unknown, name: string, link: Design.LinkStore?) -> StudioEditor,
}

return {}
