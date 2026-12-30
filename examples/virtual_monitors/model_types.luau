--!strict
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type CivilDate = typeof(require("@repo/tools/typecheck/aliases").CivilDate)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Value<T> = typeof(require("@repo/examples/types").Value<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
local catalogModule = require("./catalog")
local chatModule = require("./chat_model")
local flapModule = require("./flap_model")

export type Game = catalogModule.Game
export type Presence = "online" | "away" | "busy" | "offline" | "inExperience"
export type Launch = { id: string, mode: string, stage: number, elapsed: number }
export type Toast = { serial: number, message: string, undo: (() -> ())? }
export type Presentation = { about: Value<boolean>, status: Value<boolean> }
export type PathEntry = { id: string, value: boolean? }
export type SavedSort = { column: string, direction: "ascending" | "descending" }
export type Model = {
	catalog: catalogModule.Catalog,
	chat: chatModule.Chat,
	flap: flapModule.Flap,
	mode: Value<string>,
	selectedTab: Value<string>,
	focused: Value<string>,
	dark: Value<boolean>,
	query: Value<string>,
	searchSelection: Value<string>,
	featuredIndex: Value<number>,
	discoveryScroll: Value<number?>,
	savedScroll: Value<number?>,
	chatScroll: Value<number?>,
	genre: Value<string>,
	launch: Value<Launch?>,
	avatarPath: Value<{ PathEntry }>,
	sort: Value<string>,
	shelf: Value<string>,
	selectedGame: Value<Game?>,
	detailTab: Value<string>,
	saved: Value<{ [string]: boolean }>,
	savedOrder: Value<{ string }>,
	savedSelection: Value<{ [string]: boolean }>,
	savedSort: Value<SavedSort?>,
	savedWidths: Value<{ [string]: number }>,
	notes: Value<{ [string]: string }>,
	ratings: Value<{ [string]: number }>,
	palette: Value<string>,
	hat: Value<boolean>,
	hatTint: Value<{ number }>,
	angle: Value<number>,
	turnStep: Value<number>,
	autoSpin: Value<number>,
	followChat: Value<boolean>,
	avatarSummary: Value<boolean>,
	avatarSummaryDetent: Value<string>,
	avatarSettingsExpanded: Value<boolean>,
	avatarTipsExpanded: Value<boolean>,
	chatPromptUsed: Value<boolean>,
	detailPath: Value<{ PathEntry }>,
	featuredSelection: Value<string>,
	resetAvatarPresented: Value<boolean>,
	lookResets: Value<number>,
	hidden: Value<{ [string]: boolean }>,
	sessions: Value<{ [string]: CivilDate }>,
	similarPage: Value<number>,
	presence: Value<Presence?>,
	chatUnread: Value<number>,
	toasts: { [string]: Value<Toast?> },
	presentations: { [string]: Presentation },
	modeChosen: boolean,
	visibleGames: ReadOnlyValue<{ Game }>,
	savedGames: ReadOnlyValue<{ Game }>,
	flapActive: (Use) -> boolean,
	flapPress: () -> (),
	notify: (app: string, message: string, undo: (() -> ())?) -> (),
	dismissToast: (app: string, id: number) -> (),
	toggleSaved: (id: string) -> (),
	save: (item: Game) -> (),
	hide: (item: Game) -> (),
	schedule: (id: string, date: CivilDate?) -> (),
	launchGame: (id: string, mode: string) -> (),
	deleteMessage: (id: number) -> (),
	reorderSaved: (keys: { string }, slot: number, parentKey: string?) -> (),
	setNote: (id: string, value: string) -> (),
	rate: (id: string, value: number) -> (),
	selectGame: (item: Game?) -> (),
	toggleMode: () -> (),
	focus: (name: string) -> (),
	turn: (direction: number) -> (),
	resetAvatar: () -> (),
	prompt: (value: string) -> (),
	step: (dt: number, reducedMotion: boolean) -> (),
	dispose: () -> (),
}

type FacetModule = typeof(require("@repo/tools/typecheck/aliases").FacetModule)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type Host = typeof(require("@repo/tools/typecheck/aliases").Host)
type Runtime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type RobloxTypes = typeof(require("@repo/tools/typecheck/aliases").RobloxTypes)
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
type ButtonProps = typeof(require("@repo/tools/typecheck/aliases").ButtonProps)
type StageProps = typeof(require("@repo/tools/typecheck/aliases").StageProps)
export type TextValue = typeof(require("@repo/tools/typecheck/aliases").TextPropsText)
export type TextRole = "caption" | "label" | "body" | "heading" | "title" | "control" | "strong" | "numeral"
export type TextExtras = {
	Size: UDim2?,
	AutomaticSize: Enum.AutomaticSize?,
	TextWrapped: boolean?,
	TextTruncate: Enum.TextTruncate?,
	textAlign: ("start" | "center" | "end")?,
	Visible: ((Use) -> boolean)?,
	role: "secondary"?,
	[number]: Child,
}
export type StageContent = (runtime: Runtime, world: WorldModel, live: ReadOnlyValue<boolean>) -> (() -> ())?
export type Actions = {
	model: Model,
	types: RobloxTypes?,
	services: typeof(require("@repo/tools/typecheck/aliases").ControlOptions.services),
	theme: typeof(require("@repo/tools/typecheck/aliases").ControlOptions.theme),
	motionLevel: typeof(require("@repo/tools/typecheck/aliases").ControlOptions.motionLevel),
	pressHaptic: typeof(require("@repo/tools/typecheck/aliases").ControlOptions.pressHaptic),
	spatial: boolean?,
	player: Player?,
	clock: typeof(require("@repo/tools/typecheck/aliases").DateTimePickerProps.clock),
	creatorImageLoader: typeof(require("@repo/tools/typecheck/aliases").AsyncImageProps.loader),
	discoveryContent: StageContent?,
	gameContent: ((ReadOnlyValue<Game>) -> StageContent)?,
	avatarContent: StageContent?,
}
export type Context = {
	Facet: FacetModule,
	Compose: ComposeModule,
	Host: Host,
	UI: FacetControls,
	runtime: Runtime,
	model: Model,
	types: RobloxTypes,
	D: typeof(UDim),
	D2: typeof(UDim2),
	V2: typeof(Vector2),
	C3: typeof(Color3),
	CF: typeof(CFrame),
	E: typeof(Enum),
	words: (name: string, value: TextValue, role: TextRole?, extras: TextExtras?) -> GuiObject,
	quiet: (name: string, value: TextValue, role: TextRole?, extras: TextExtras?) -> GuiObject,
	button: (name: string, label: TextValue, activate: () -> (), extras: ButtonProps?) -> TextButton,
	stage: (name: string, content: StageContent?, extras: StageProps?) -> Child,
	observeSize: (node: GuiObject) -> Value<Vector2>,
	measure: (node: GuiObject, value: Value<Vector2>) -> GuiObject,
	collection: (source: Value<number?>, build: (canvas: ((Use) -> Vector2)?) -> ScrollingFrame) -> ScrollingFrame,
	actions: Actions,
	rounded: (radius: number?) -> UICorner,
	panelShadow: () -> Frame,
	toastFor: (app: string) -> Child,
}

return {}
