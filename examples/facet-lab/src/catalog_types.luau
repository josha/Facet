--!strict

export type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
export type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
export type RobloxTypes = typeof(require("@repo/tools/typecheck/aliases").RobloxTypes)
export type CellFactory = typeof(require("@repo/tools/typecheck/aliases").CellFactory)
export type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
export type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
export type FacetModule = typeof(require("@repo/tools/typecheck/aliases").FacetModule)
export type App = typeof(require("@repo/tools/typecheck/aliases").App)
export type ControlSize = typeof(require("@repo/tools/typecheck/aliases").ControlSizeValue)
export type MenuItem = typeof(require("@repo/tools/typecheck/aliases").MenuItem)
export type PickerOption = typeof(require("@repo/tools/typecheck/aliases").PickerOption)
export type OverlayAction = typeof(require("@repo/tools/typecheck/aliases").OverlayAction)
export type DialogAction = typeof(require("@repo/tools/typecheck/aliases").DialogAction)
export type StackProps = typeof(require("@repo/tools/typecheck/aliases").StackProps)
export type SheetDetent = typeof(require("@repo/tools/typecheck/aliases").SheetDetent)
export type DropInfo = typeof(require("@repo/tools/typecheck/aliases").DropInfo)
export type TextValue = typeof(require("@repo/tools/typecheck/aliases").TextPropsText)
export type TextRole = typeof(require("@repo/tools/typecheck/aliases").TextProps.role)
type ExampleContext = typeof(require("@repo/examples/types").Context)
export type Use = typeof(require("@repo/tools/typecheck/aliases").Use)

export type Context = {
	UI: FacetControls,
	Compose: ComposeModule,
	Facet: FacetModule,
	Host: RobloxHost,
	types: RobloxTypes,
	app: App,
	ctx: ExampleContext?,
	logical: ReadOnlyValue<{ width: number, height: number }>,
	cell: CellFactory,
	log: (string) -> (...unknown) -> (),
}
export type EditorContext = {
	read UI: FacetControls,
	read Compose: ComposeModule,
	read Facet: FacetModule,
	read Host: RobloxHost,
	read types: RobloxTypes,
	read ctx: ExampleContext?,
	read cell: CellFactory,
	read log: (string) -> (...unknown) -> (),
}
export type Properties = { [unknown]: unknown }
export type Builder = (Context) -> Properties
export type Source = Properties | Builder
export type Axis = {
	key: string,
	values: { unknown },
	matrix: boolean?,
	read props: Source?,
	implies: { [string]: Source }?,
}
export type State = {
	name: string,
	read props: Source,
	across: (string | boolean)?,
	matrixOnly: boolean?,
	cellWidth: number?,
	cellHeight: number?,
}
export type AxisMaker = (string, { unknown }, boolean?, Source?, { [string]: Source }?) -> Axis
export type StateMaker = (string, Properties, (string | boolean)?, number?, number?, boolean?) -> State
export type LiveStateMaker = (string, Builder, (string | boolean)?, number?, number?) -> State
export type Make = (FacetControls, never, Context) -> Instance
export type Valid = (never) -> boolean
export type PageDefinition = {
	family: string,
	title: string?,
	alias: string?,
	purpose: string,
	note: string?,
	alternatives: string?,
	snippet: string?,
	scenarios: { string }?,
	demonstrates: { string }?,
	surface: string?,
	host: string?,
	recipe: boolean?,
	facet: boolean?,
	matrix: boolean?,
	fills: boolean?,
	stateAxis: string?,
	cellWidth: number?,
	cellHeight: number?,
	read base: Builder?,
	read axes: { Axis }?,
	read states: { State }?,
	read make: Make?,
	read valid: Valid?,
}

export type MenuCheck = typeof(require("@repo/tools/typecheck/aliases").MenuCheck)
export type MenuChoice = typeof(require("@repo/tools/typecheck/aliases").StringMenuChoice)
export type MenuSubmenu = typeof(require("@repo/tools/typecheck/aliases").StringMenuSubmenu)
export type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
export type MenuCommand = typeof(require("@repo/tools/typecheck/aliases").MenuCommand)
export type RadialMenuSpec = typeof(require("@repo/tools/typecheck/aliases").RadialMenuSpec)
export type RadialItem = typeof(require("@repo/tools/typecheck/aliases").StringRadialItem)
export type PopoverSpec = typeof(require("@repo/tools/typecheck/aliases").PopoverSpec)
export type AdaptiveStackProps = typeof(require("@repo/tools/typecheck/aliases").AdaptiveStackProps)
export type CivilDate = typeof(require("@repo/tools/typecheck/aliases").CivilDate)
export type CivilLocale = typeof(require("@repo/tools/typecheck/aliases").CivilLocale)
export type SliderProps = typeof(require("@repo/tools/typecheck/aliases").SliderProps)
export type ToggleCellProps = typeof(require("@repo/tools/typecheck/aliases").ToggleCellProps)
export type SliderCellProps = typeof(require("@repo/tools/typecheck/aliases").SliderCellProps)
export type TextInputCellProps = typeof(require("@repo/tools/typecheck/aliases").TextInputCellProps)
export type ChipCellProps = typeof(require("@repo/tools/typecheck/aliases").ChipCellProps)
export type StringSinglePickerSpec = typeof(require("@repo/tools/typecheck/aliases").StringSinglePickerSpec)

export type AvatarProps = typeof(require("@repo/tools/typecheck/aliases").AvatarProps)
export type AvatarMember = typeof(require("@repo/tools/typecheck/aliases").AvatarMember)
export type DialogSpec = typeof(require("@repo/tools/typecheck/aliases").DialogSpec)
export type SheetSpec = typeof(require("@repo/tools/typecheck/aliases").SheetSpec)
export type CalloutSpec = typeof(require("@repo/tools/typecheck/aliases").CalloutSpec)
export type DisclosureGroupSpec = typeof(require("@repo/tools/typecheck/aliases").DisclosureGroupSpec)
export type CardSpec = typeof(require("@repo/tools/typecheck/aliases").CardSpec)
export type GridProps = typeof(require("@repo/tools/typecheck/aliases").GridProps)
export type ScrollViewProps = typeof(require("@repo/tools/typecheck/aliases").ScrollViewProps)
export type ButtonProps = typeof(require("@repo/tools/typecheck/aliases").ButtonProps)
export type ToastSpec = typeof(require("@repo/tools/typecheck/aliases").ToastSpec)
export type HelpSpec = typeof(require("@repo/tools/typecheck/aliases").HelpSpec)
export type HapticKind = typeof(require("@repo/tools/typecheck/aliases").HapticKind)
export type AdjustableOptions = typeof(require("@repo/tools/typecheck/aliases").AdjustableOptions)
export type WorldAnchorOptions = typeof(require("@repo/tools/typecheck/aliases").WorldAnchorOptions)
export type AlertBuilder = typeof(require("@repo/tools/typecheck/aliases").AlertBuilder)
export type RadialMenuBuilder = typeof(require("@repo/tools/typecheck/aliases").RadialMenuBuilder)
export type DropTargetSpec = typeof(require("@repo/tools/typecheck/aliases").DropTargetSpec)
export type CollectionBuilder = typeof(require("@repo/tools/typecheck/aliases").CollectionBuilder)
export type TableBuilder = typeof(require("@repo/tools/typecheck/aliases").TableBuilder)
export type NamedAlertSpec = typeof(require("@repo/tools/typecheck/aliases").NamedAlertSpec)
export type DividerProps = typeof(require("@repo/tools/typecheck/aliases").DividerProps)
export type SpacerProps = typeof(require("@repo/tools/typecheck/aliases").SpacerProps)
export type ScreenProps = typeof(require("@repo/tools/typecheck/aliases").ScreenProps)
export type CompositionProps = typeof(require("@repo/tools/typecheck/aliases").CompositionProps)
export type Zone = typeof(require("@repo/tools/typecheck/aliases").Zone)
export type Status = "neutral" | "info" | "success" | "warning" | "error" | "danger" | "accent" | "voice" | "contrast"
export type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(
	nil :: never
))
export type Value<T> = typeof(require("@repo/src/vendor/compose/src/core").cell<<T>>(nil :: never))
export type Kit = {
	SIZES: Axis,
	DISABLED: State,
	ALIGN: Axis,
	DISTRIBUTE: Axis,
	GAP: Axis,
	DEFAULT: string,
	NONE: Properties,
	ART: string,
	EMPTY: Builder,
	plate: (Context, string, number, number) -> Frame,
	stackDemo: (Context, Properties) -> Properties,
	strips: { scrolls: Builder, fallback: Builder },
	state: StateMaker,
	liveState: LiveStateMaker,
	axis: AxisMaker,
	Color3: typeof(Color3),
	Enum: typeof(Enum),
	UDim2: typeof(UDim2),
}

return {}
