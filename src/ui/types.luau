--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Engine = require("./engine_types")
local Theme = require("./theme_types")
local tag = require("./tag")
local inputRead = require("./input_read")
local sourceRead = require("./source_read")

export type TextRole = "caption" | "label" | "body" | "heading" | "title" | "control" | "strong" | "numeral"
export type ComposeModule = typeof(ComposeTypes)
export type Runtime = ComposeTypes.Runtime
local runtime: Runtime
export type Source<T> = ComposeTypes.Source<T>
export type ReadOnlyValue<T> = ComposeTypes.ReadOnlyValue<T>
export type Value<T> = ComposeTypes.Value<T>
export type Use = ComposeTypes.Use
export type Child = Engine.Child | ComposeTypes.ReadOnlyValue<Instance?>
export type ChildList = { read [number]: Child? }
export type Dispose = ComposeTypes.Dispose
export type Input<T> = Engine.Input<T>
export type ValueString = Engine.ValueString
export type ValueBoolean = Engine.ValueBoolean
export type ValueNumber = Engine.ValueNumber

export type Constructor<P, N> = (P | string, string?) -> N & setmetatable<{}, { __call: (unknown, P) -> N }>
export type GuiButtonInstance = GuiButton | TextButton | ImageButton
export type GuiInstance =
	GuiObject
	| GuiButtonInstance
	| GuiLabel
	| TextLabel
	| ImageLabel
	| Frame
	| ScrollingFrame
	| CanvasGroup
	| TextBox
	| ViewportFrame
	| VideoFrame
export type Host = Engine.Host
export type NamedHost = Engine.NamedHost
export type Attributes = Engine.Attributes
export type AttributeValue = Engine.AttributeValue
export type RobloxTypes = Engine.RobloxTypes
export type Observe = Engine.Observe & {
	AbsoluteCellSize: (UIGridLayout) -> ComposeTypes.ReadOnlyValue<Vector2>,
	CFrame: (Camera) -> ComposeTypes.ReadOnlyValue<CFrame>,
	Image: (ImageLabel) -> ComposeTypes.ReadOnlyValue<string>,
	IsLoaded: (ImageLabel) -> ComposeTypes.ReadOnlyValue<boolean>,
	ScrollBarThickness: (ScrollingFrame) -> ComposeTypes.ReadOnlyValue<number>,
}
export type Playback = typeof(runtime.timeline())
export type ControlSize = "xsmall" | "compact" | "regular" | "large"
export type SpaceStep = "xs" | "s" | "m" | "l" | "xl"
export type Space = number | SpaceStep | string
export type Sides = { top: Space?, right: Space?, bottom: Space?, left: Space?, [string]: nil }
export type Padding = Space | Sides
export type Extent = number | "fill" | "hug"
export type Align = "start" | "center" | "end" | "stretch"
export type Distribute = "start" | "center" | "end" | "spaceBetween" | "spaceAround" | "spaceEvenly"
export type Edge = "start" | "center" | "end"
export type Box = {
	padding: Input<Padding>?,
	width: Input<Extent>?,
	height: Input<Extent>?,
}
export type Flow = {
	padding: Input<Padding>?,
	width: Input<Extent>?,
	height: Input<Extent>?,
	gap: Input<Space>?,
	align: Input<Align>?,
	distribute: Input<Distribute>?,
	wrap: Engine.ValueBoolean?,
}

export type BillboardGuiProps = Engine.BillboardGuiProps
export type BillboardGuiNativeProps = Engine.BillboardGuiNativeProps
export type StyleLinkNativeProps = Engine.StyleLinkNativeProps
export type CameraProps = Engine.CameraProps
export type CameraNativeProps = Engine.CameraNativeProps
export type CanvasGroupProps = Engine.CanvasGroupProps
export type CanvasGroupNativeProps = Engine.CanvasGroupNativeProps
export type FolderProps = Engine.FolderProps
export type FolderNativeProps = Engine.FolderNativeProps
export type FrameProps = Engine.FrameProps
export type FrameNativeProps = Engine.FrameNativeProps
export type GuiButtonProps = Engine.GuiButtonProps
export type GuiButtonNativeProps = Engine.GuiButtonNativeProps
export type GuiObjectProps = Engine.GuiObjectProps
export type GuiObjectNativeProps = Engine.GuiObjectNativeProps
export type ImageButtonProps = Engine.ImageButtonProps
export type ImageButtonNativeProps = Engine.ImageButtonNativeProps
export type ImageLabelProps = Engine.ImageLabelProps
export type ImageLabelNativeProps = Engine.ImageLabelNativeProps
export type InputActionProps = Engine.InputActionProps
export type InputActionNativeProps = Engine.InputActionNativeProps
export type InputBindingProps = Engine.InputBindingProps
export type InputBindingNativeProps = Engine.InputBindingNativeProps
export type InputContextProps = Engine.InputContextProps
export type InputContextNativeProps = Engine.InputContextNativeProps
export type Path2DProps = Engine.Path2DProps
export type Path2DNativeProps = Engine.Path2DNativeProps
export type ScreenGuiProps = Engine.ScreenGuiProps
export type ScreenGuiNativeProps = Engine.ScreenGuiNativeProps
export type ScrollingFrameProps = Engine.ScrollingFrameProps
export type ScrollingFrameNativeProps = Engine.ScrollingFrameNativeProps
export type StyleRuleProps = Engine.StyleRuleProps
export type StyleRuleNativeProps = Engine.StyleRuleNativeProps
export type StyleSheetProps = Engine.StyleSheetProps
export type StyleSheetNativeProps = Engine.StyleSheetNativeProps
export type SurfaceGuiProps = Engine.SurfaceGuiProps
export type SurfaceGuiNativeProps = Engine.SurfaceGuiNativeProps
export type TextBoxProps = Engine.TextBoxProps
export type TextBoxNativeProps = Engine.TextBoxNativeProps
export type TextButtonProps = Engine.TextButtonProps
export type TextButtonNativeProps = Engine.TextButtonNativeProps
export type TextLabelProps = Engine.TextLabelProps
export type TextLabelNativeProps = Engine.TextLabelNativeProps
export type UIAspectRatioConstraintProps = Engine.UIAspectRatioConstraintProps
export type UIAspectRatioConstraintNativeProps = Engine.UIAspectRatioConstraintNativeProps
export type UICornerProps = Engine.UICornerProps
export type UICornerNativeProps = Engine.UICornerNativeProps
export type UIDragDetectorProps = Engine.UIDragDetectorProps
export type UIDragDetectorNativeProps = Engine.UIDragDetectorNativeProps
export type UIFlexItemProps = Engine.UIFlexItemProps
export type UIFlexItemNativeProps = Engine.UIFlexItemNativeProps
export type UIGradientProps = Engine.UIGradientProps
export type UIGradientNativeProps = Engine.UIGradientNativeProps
export type UIGridLayoutProps = Engine.UIGridLayoutProps
export type UIGridLayoutNativeProps = Engine.UIGridLayoutNativeProps
export type UIListLayoutProps = Engine.UIListLayoutProps
export type UIListLayoutNativeProps = Engine.UIListLayoutNativeProps
export type UIPaddingProps = Engine.UIPaddingProps
export type UIPaddingNativeProps = Engine.UIPaddingNativeProps
export type UIPageLayoutProps = Engine.UIPageLayoutProps
export type UIPageLayoutNativeProps = Engine.UIPageLayoutNativeProps
export type UIScaleProps = Engine.UIScaleProps
export type UIScaleNativeProps = Engine.UIScaleNativeProps
export type UIShadowProps = Engine.UIShadowProps
export type UIShadowNativeProps = Engine.UIShadowNativeProps
export type UISizeConstraintProps = Engine.UISizeConstraintProps
export type UISizeConstraintNativeProps = Engine.UISizeConstraintNativeProps
export type UIStrokeProps = Engine.UIStrokeProps
export type UIStrokeNativeProps = Engine.UIStrokeNativeProps
export type ViewportFrameProps = Engine.ViewportFrameProps
export type ViewportFrameNativeProps = Engine.ViewportFrameNativeProps
export type WorldModelProps = Engine.WorldModelProps
export type WorldModelNativeProps = Engine.WorldModelNativeProps

export type Services = {
	GamepadService: GamepadService?,
	GuiService: GuiService?,
	UserInputService: UserInputService?,
	Players: Players?,
	RunService: RunService?,
	TextService: TextService?,
	ContentProvider: ContentProvider?,
	Workspace: Workspace?,
	TweenService: TweenService?,
	ReplicatedStorage: ReplicatedStorage?,
}
export type MotionLevel = "normal" | "limited" | "none"
export type HapticKind = "selection" | "impact" | "success" | "warning" | "error"
export type TouchReservation = Input<(Rect | GuiObject)?>
export type Config = {
	types: RobloxTypes?,
	services: Services?,
	guiService: GuiService?,
	userInputService: UserInputService?,
	inputParent: Instance?,
	overlayParent: Instance?,
	toastParent: Input<GuiBase2d?>?,
	toastMaxVisible: number?,
	toastQueueCapacity: number?,
	toastPaused: Input<boolean>?,
	compositionScope: Instance?,
	touchReservations: Input<{ TouchReservation }>?,
	controlSize: Input<ControlSize?>?,
	theme: Input<Theme.ReadOnlyThemePackage>?,
	icons: Input<{ [string]: Theme.IconEntry }>?,
	motionLevel: (Input<MotionLevel> | Input<MotionLevel?>)?,
	pressHaptic: (HapticEffect | HapticKind)?,
	onError: ((unknown) -> ())?,
	strictBuild: boolean?,
	buildMode: { strict: boolean }?,
	environment: EnvironmentPreview?,
	keyboardNavigation: boolean?,
	escapeNavigation: boolean?,
	translator: Input<Translator?>?,
	buttonGuides: Input<boolean>?,
	suspendGameplay: boolean?,
}
export type OverscanInsets = { top: number, left: number, bottom: number, right: number } | "none"
export type EnvironmentPreview = {
	preferredInput: Input<(Enum.PreferredInput | string)?>?,
	touchEnabled: Input<boolean?>?,
	mouseEnabled: Input<boolean?>?,
	gamepadEnabled: Input<boolean?>?,
	keyboardEnabled: Input<boolean?>?,
	preferredTextSize: Input<(Enum.PreferredTextSize | string)?>?,
	displaySize: Input<(Enum.DisplaySize | string)?>?,
	viewportSize: Input<Vector2?>?,
	viewingDistance: Input<("automatic" | "near" | "ten-foot")?>?,
	overscanInsets: Input<OverscanInsets?>?,
}
export type ResolvedConfig = Config & { services: Services }
export type Read = typeof(inputRead(ComposeTypes.isValue))

export type MotionCodecs = {
	Vector2: ComposeTypes.Codec<Vector2>,
	Vector3: ComposeTypes.Codec<Vector3>,
	Color3: ComposeTypes.Codec<Color3>,
	UDim: ComposeTypes.Codec<UDim>,
	UDim2: ComposeTypes.Codec<UDim2>,
	CFrame: ComposeTypes.Codec<CFrame>,
}
export type PathPoint = {
	x: number,
	y: number,
	inX: number,
	inY: number,
	outX: number,
	outY: number,
}
export type ModalPortal = { node: Instance, anchor: Instance }
export type ActionBinding = string | Enum.KeyCode | InputBindingNativeProps
export type ActionBindings = { ActionBinding } | { Enum.KeyCode } | { InputBindingNativeProps } | { string }
export type ActionSettings = {
	priority: number?,
	sink: boolean?,
	onReleased: (() -> ())?,
	capture: boolean?,
	group: string?,
	conditional: { binding: ActionBinding, when: (ComposeTypes.Use) -> boolean }?,
	direction2D: ((Vector2) -> ())?,
	keepEscape: boolean?,
}
export type ReservedKeyHandler = {
	keys: { [string]: boolean },
	priority: number,
	sink: boolean,
	editing: ((TextBox) -> boolean)?,
	node: Instance?,
	gui: GuiService?,
	selected: (() -> GuiObject?)?,
	enabled: () -> boolean,
	press: (InputObject?) -> (),
	release: () -> (),
}
export type Modifier = "Shift" | "Control" | "Meta" | "Alt"
export type Modifiers = {
	of: (InputObject?, Modifier) -> boolean,
}
export type ListRow = {
	leading: { Child }?,
	captions: { GuiObject },
	trailing: { Child }?,
	described: boolean,
	controlSize: Input<ControlSize?>?,
}
export type SkinStateOptions = {
	fullPanelArtFade: boolean?,
	emphasis: boolean?,
	disabled: Engine.ValueBoolean?,
	selected: Engine.ValueBoolean?,
	label: Engine.ValueString?,
	onCaption: ((boolean) -> ())?,
	ZIndex: number?,
	visible: Engine.ValueBoolean?,
}
export type ResponderOptions = {
	passive: boolean?,
	gameplayGuard: boolean?,
	traversalWrap: boolean?,
	engageOnPress: boolean?,
	resignOnActivate: boolean?,
}
export type ResponderState = "passive" | "engaged"
export type Responder = { read state: ReadOnlyValue<ResponderState>, read engage: () -> (), read resign: () -> () }
export type HostSelection = {
	hidden: (GuiObject) -> boolean,
	get: () -> GuiObject?,
	set: (GuiObject?) -> (),
	changed: (() -> ()) -> () -> (),
	observe: () -> ReadOnlyValue<GuiObject?>,
}
export type Context = {
	motionCodecs: MotionCodecs?,
	runtime: Runtime,
	lifetime: ComposeTypes.Owner,
	Host: Host,
	Compose: ComposeModule,
	types: RobloxTypes,
	config: ResolvedConfig,
	metrics: { textSize: number, controlHeight: number, gap: number, cornerRadius: number },
	read: Read,
	readSource: typeof(sourceRead),
	haptic: (kind: unknown) -> HapticEffect?,
	metric: (string, Use?, boolean?) -> number,
	phrase: (key: string, source: string, args: { [string]: string | number }, Use?) -> string,
	motionTiming: (string, Use?) -> { enter: number, exit: number },
	motionSpring: (string, Use?) -> { period: number, damping: number },
	motionEase: (string, Use?) -> (number) -> number,
	motionStyle: (string, Use?) -> Enum.EasingStyle,
	neutralMetrics: (Use?) -> Theme.Metrics,
	controlSize: (Input<ControlSize?>?, "height" | "paddingX" | "iconSize", Use?) -> number,
	pointerOnly: () -> (Use?) -> boolean,
	hitFloor: () -> (Use?) -> number,
	tenFoot: () -> (Use?) -> boolean,
	viewingDistance: (Use?) -> "automatic" | "near" | "ten-foot",
	effectiveInput: () -> (Use?) -> "Touch" | "Gamepad" | "KeyboardAndMouse",
	touchFloor: () -> (Use?) -> number,
	touchFloorActive: () -> ReadOnlyValue<boolean>,
	overlayHosts: { [Instance]: Instance },
	thumbFloor: (ReadOnlyValue<number>) -> (Use?) -> number,
	observe: Observe,
	afterLayout: (() -> ()) -> () -> (),
	observeStyled: Observe,
	shiftRoute: (Instance, () -> ()) -> (),
	whenSelected: (Instance, Instance, () -> ()) -> (),
	selectionHooks: { (unknown) -> () },
	selectionInput: () -> "Keyboard" | "Gamepad" | "Pointer",
	selection: HostSelection,
	shiftActivation: (Instance, InputObject?) -> (() -> ())?,
	watchShown: (Instance, (boolean) -> ()) -> (),
	playWhileShown: (Playback, Instance) -> (),
	pathPoints: ({ PathPoint }) -> { Path2DControlPoint },
	props: <P>(P, { string } | { [string]: boolean }?, unknown?) -> P,
	construct: (string, (never) -> unknown) -> never,
	build: <P>(string, (P) -> Instance, P?, string?) -> Instance,
	styled: typeof(tag),
	padding: (number, number) -> UIPadding,
	round: (ComposeTypes.Use?, ...UDim?) -> UDim,
	corner: (number?) -> UICorner,
	fade: (CanvasGroupProps, boolean?, boolean?, boolean?) -> Frame,
	fadeTo: (Instance, Engine.ValueNumber) -> (),
	text: (TextLabelNativeProps?, boolean?, Input<TextRole>?) -> TextLabel,
	textRole: (Instance, Input<TextRole>?) -> (),
	clampLines: (TextLabel, number, boolean?) -> (),
	textLayout: (TextLabel | TextButton, boolean?, boolean?, boolean?) -> (),
	row: (ChildList, FrameNativeProps?) -> Frame,
	layoutUnit: (GuiBase2d, string?) -> ComposeTypes.ReadOnlyValue<number>,
	layoutSize: (GuiBase2d, ComposeTypes.ReadOnlyValue<number>?) -> ComposeTypes.ReadOnlyValue<Vector2>,
	layoutBounds: (
		TextLabel | TextButton | TextBox,
		ComposeTypes.ReadOnlyValue<number>?
	) -> ComposeTypes.ReadOnlyValue<Vector2>,
	column: (ChildList, FrameNativeProps?) -> Frame,
	listRow: (ListRow) -> (Frame, Input<UDim2>, (GuiObject) -> ()),
	recover: (string) -> boolean,
	skinSlots: { [unknown]: string },
	icon: (Input<Theme.ResolvedIcon?>, ImageLabelNativeProps?, Input<Theme.SkinState>?) -> ImageLabel,
	iconVaries: (Input<Theme.ResolvedIcon?>?) -> boolean,
	iconShows: (string) -> boolean,
	modalScopes: Value<{ Instance }>,
	modalReturn: { target: GuiObject? },
	modalPortals: Value<{ ModalPortal }>,
	modalPortal: (Instance, Instance) -> (),
	available: (Instance, Use?) -> boolean,
	withinModal: (Instance, Use?) -> boolean,
	navigationGamepads: () -> { Enum.UserInputType },
	inputRoot: () -> (Instance?, Instance?),
	contextParent: (Use?) -> (Instance?, Instance?),
	reserveKeys: (ReservedKeyHandler) -> (),
	modifiers: Modifiers,
	action: (
		Instance,
		string,
		ActionBindings,
		Engine.ValueBoolean?,
		() -> (),
		ActionSettings?
	) -> (InputAction, InputContext),
	skin: (GuiObject, string, SkinStateOptions?) -> (Dispose?, GuiObject?),
	whenTheme: (string, (Theme.ReadOnlyThemePackage?) -> boolean, () -> ()) -> (),
	responder: (Instance, ResponderOptions?) -> Responder,
	spaceActivates: (Instance) -> (Use) -> boolean,
	layoutKit: unknown?,
	showHelp: unknown?,
}

return {}
