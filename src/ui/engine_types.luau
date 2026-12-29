--!strict
local Compose = require("../vendor/compose/src/core")
local ChildTypes = require("./child_types")

export type Input<T> = Compose.Input<T>
export type StaticValue = typeof(Compose.static(nil))
export type EventKey = typeof(Compose.event(""))
export type Constructor<P, N> = (P, string?) -> N
export type NamedConstructor<P, N> = (
	P | string,
	string?
) -> N & typeof(setmetatable({} :: {}, {} :: { __call: (unknown, P) -> N }))
export type AttributeValue =
	string
	| boolean
	| number
	| UDim
	| UDim2
	| BrickColor
	| Color3
	| Vector2
	| Vector3
	| CFrame
	| NumberSequence
	| ColorSequence
	| NumberRange
	| Rect
	| Font
export type Attributes = { [string]: Input<AttributeValue?> }
export type ValueBasePartOptional = Input<BasePart?>
export type ValueBoolean = Input<boolean>
export type ValueCameraOptional = Input<Camera?>
export type ValueGuiBase2dOptional = Input<GuiBase2d?>
export type ValueGuiButtonOptional = Input<GuiButton?>
export type ValueGuiObjectOptional = Input<GuiObject?>
export type ValueHapticEffectOptional = Input<HapticEffect?>
export type ValueHumanoidBasePartNilOptional = Input<Humanoid | BasePart | nil?>
export type ValueInstanceOptional = Input<Instance?>
export type ValueLocalizationTableOptional = Input<LocalizationTable?>
export type ValueNumber = Input<number>
export type ValueSoundGroupOptional = Input<SoundGroup?>
export type ValueString = Input<string>
export type ValueStyleSheetOptional = Input<StyleSheet?>
type function flatten(source: type, reads: type?): (type, type)
	local parts: { type } = {}
	local function collect(part: type)
		if part:is("intersection") then
			for _, component in part:components() do
				collect(component)
			end
		else
			table.insert(parts, part)
		end
	end
	collect(source)
	local props, input = types.newtable(), types.newtable()
	local fields: { [type]: { read: type?, write: type? } } = {}
	for _, part in parts do
		for key, property in part:properties() do
			fields[key] = property
		end
		local own = part:indexer()
		if own then
			input = part
			props:setindexer(own.index, own.readresult)
		end
	end
	for key, property in fields do
		if property.write then
			props:setproperty(key, property.read)
		else
			props:setreadproperty(key, property.read)
		end
		input:setproperty(key, nil)
		input:setreadproperty(key, property.read)
	end
	if reads then
		for key, property in reads:properties() do
			input:setproperty(key, nil)
			input:setreadproperty(key, property.read)
		end
	end
	return props, input
end

export type function Forms(source: type): type
	local out = types.newtable()
	for name, form in source:properties() do
		local own = tostring(name:value())
		if string.sub(own, -5) ~= "Input" then
			local props, input = flatten(assert(form.read), source:readproperty(types.singleton(`{own}Input`)))
			out:setproperty(name, props)
			out:setproperty(types.singleton(`{own}Input`), input)
		end
	end
	return out
end

type function Classes(source: type): type
	local out = types.newtable()
	for name, form in source:properties() do
		local props, native = flatten(assert(form.read))
		native:setproperty(types.singleton("ref"), nil)
		out:setproperty(types.singleton(`{name:value()}Props`), props)
		out:setproperty(types.singleton(`{name:value()}NativeProps`), native)
	end
	return out
end

export type Child = ChildTypes.Child
export type ReadOnlyChildren = { read [number]: Child? }
export type Root<Form, N> = { ref: ((N) -> ())?, read [number]: Child? }
export type Leaf<Form> = { read [number]: Child? }

export type InstanceFields = {
	Changed: ((string) -> ())?,
	Attributes: Attributes?,
	AncestryChanged: ((Instance, Instance?) -> ())?,
	Archivable: ValueBoolean?,
	AttributeChanged: ((string) -> ())?,
	Capabilities: Input<SecurityCapabilities>?,
	ChildAdded: ((Instance) -> ())?,
	ChildRemoved: ((Instance) -> ())?,
	DescendantAdded: ((Instance) -> ())?,
	DescendantRemoving: ((Instance) -> ())?,
	Destroying: (() -> ())?,
	Name: ValueString?,
	Parent: (ValueInstanceOptional | StaticValue)?,
	Sandboxed: ValueBoolean?,
	StyledPropertiesChanged: (() -> ())?,
}
export type GuiBase2dFields = InstanceFields & {
	AutoLocalize: ValueBoolean?,
	RootLocalizationTable: (ValueLocalizationTableOptional | StaticValue)?,
	SelectionBehaviorDown: Input<Enum.SelectionBehavior>?,
	SelectionBehaviorLeft: Input<Enum.SelectionBehavior>?,
	SelectionBehaviorRight: Input<Enum.SelectionBehavior>?,
	SelectionBehaviorUp: Input<Enum.SelectionBehavior>?,
	SelectionChanged: ((boolean, GuiObject, GuiObject) -> ())?,
	SelectionGroup: ValueBoolean?,
}
export type LayerCollectorFields = GuiBase2dFields & {
	Enabled: ValueBoolean?,
	ResetOnSpawn: ValueBoolean?,
	ZIndexBehavior: Input<Enum.ZIndexBehavior>?,
}
export type BillboardGuiFields = LayerCollectorFields & {
	Active: ValueBoolean?,
	Adornee: (ValueInstanceOptional | StaticValue)?,
	AlwaysOnTop: ValueBoolean?,
	Brightness: ValueNumber?,
	ClipsDescendants: ValueBoolean?,
	DistanceStep: ValueNumber?,
	ExtentsOffset: Input<Vector3>?,
	ExtentsOffsetWorldSpace: Input<Vector3>?,
	LightInfluence: ValueNumber?,
	MaxDistance: ValueNumber?,
	PlayerToHideFrom: (ValueInstanceOptional | StaticValue)?,
	Size: Input<UDim2>?,
	SizeOffset: Input<Vector2>?,
	StudsOffset: Input<Vector3>?,
	StudsOffsetWorldSpace: Input<Vector3>?,
}

export type CameraFields = InstanceFields & {
	CFrame: Input<CFrame>?,
	CameraSubject: (ValueHumanoidBasePartNilOptional | StaticValue)?,
	CameraType: Input<Enum.CameraType>?,
	DiagonalFieldOfView: ValueNumber?,
	FieldOfView: ValueNumber?,
	FieldOfViewMode: Input<Enum.FieldOfViewMode>?,
	Focus: Input<CFrame>?,
	HeadLocked: ValueBoolean?,
	HeadScale: ValueNumber?,
	InterpolationFinished: (() -> ())?,
	MaxAxisFieldOfView: ValueNumber?,
	VRTiltAndRollEnabled: ValueBoolean?,
}

export type GuiObjectFields = GuiBase2dFields & {
	Active: ValueBoolean?,
	AnchorPoint: Input<Vector2>?,
	AutomaticSize: Input<Enum.AutomaticSize>?,
	BackgroundColor3: Input<Color3>?,
	BackgroundTransparency: ValueNumber?,
	BorderColor3: Input<Color3>?,
	BorderMode: Input<Enum.BorderMode>?,
	BorderSizePixel: ValueNumber?,
	ClipsDescendants: ValueBoolean?,
	InputBegan: ((InputObject) -> ())?,
	InputChanged: ((InputObject) -> ())?,
	InputEnded: ((InputObject) -> ())?,
	InputSink: Input<Enum.InputSink>?,
	Interactable: ValueBoolean?,
	LayoutOrder: ValueNumber?,
	MouseEnter: ((number, number) -> ())?,
	MouseLeave: ((number, number) -> ())?,
	MouseMoved: ((number, number) -> ())?,
	MouseWheelBackward: ((number, number) -> ())?,
	MouseWheelForward: ((number, number) -> ())?,
	NextSelectionDown: (ValueGuiObjectOptional | StaticValue)?,
	NextSelectionLeft: (ValueGuiObjectOptional | StaticValue)?,
	NextSelectionRight: (ValueGuiObjectOptional | StaticValue)?,
	NextSelectionUp: (ValueGuiObjectOptional | StaticValue)?,
	Position: Input<UDim2>?,
	Rotation: ValueNumber?,
	Selectable: ValueBoolean?,
	SelectionGained: (() -> ())?,
	SelectionImageObject: (ValueGuiObjectOptional | StaticValue)?,
	SelectionLost: (() -> ())?,
	SelectionOrder: ValueNumber?,
	Size: Input<UDim2>?,
	SizeConstraint: Input<Enum.SizeConstraint>?,
	TouchLongPress: (({ Vector2 }, Enum.UserInputState) -> ())?,
	TouchPan: (({ Vector2 }, Vector2, Vector2, Enum.UserInputState) -> ())?,
	TouchPinch: (({ Vector2 }, number, number, Enum.UserInputState) -> ())?,
	TouchRotate: (({ Vector2 }, number, number, Enum.UserInputState) -> ())?,
	TouchSwipe: ((Enum.SwipeDirection, number) -> ())?,
	TouchTap: (({ Vector2 }) -> ())?,
	Visible: ValueBoolean?,
	ZIndex: ValueNumber?,
}

export type CanvasGroupFields = GuiObjectFields & {
	GroupColor3: Input<Color3>?,
	GroupTransparency: ValueNumber?,
}

export type ClickDetectorFields = InstanceFields & {
	CursorIcon: ValueString?,
	CursorIconContent: Input<Content>?,
	MaxActivationDistance: ValueNumber?,
	MouseClick: ((Player) -> ())?,
	MouseHoverEnter: ((Player) -> ())?,
	MouseHoverLeave: ((Player) -> ())?,
	RightMouseClick: ((Player) -> ())?,
}

export type DragDetectorFields = ClickDetectorFields & {
	ActivatedCursorIcon: ValueString?,
	ActivatedCursorIconContent: Input<Content>?,
	ApplyAtCenterOfMass: ValueBoolean?,
	Axis: Input<Vector3>?,
	DragContinue: ((Player, Ray, CFrame, CFrame?, boolean) -> ())?,
	DragContinueReplicate: ((Player, Ray, CFrame, CFrame?, boolean) -> ())?,
	DragEnd: ((Player) -> ())?,
	DragEndReplicate: ((Player) -> ())?,
	DragFrame: Input<CFrame>?,
	DragStart: ((Player, Ray, CFrame, CFrame, BasePart, CFrame?, boolean) -> ())?,
	DragStartReplicate: ((Player, Ray, CFrame, CFrame, BasePart, CFrame?, boolean) -> ())?,
	DragStyle: Input<Enum.DragDetectorDragStyle>?,
	Enabled: ValueBoolean?,
	GamepadModeSwitchKeyCode: Input<Enum.KeyCode>?,
	KeyboardModeSwitchKeyCode: Input<Enum.KeyCode>?,
	MaxDragAngle: ValueNumber?,
	MaxDragTranslation: Input<Vector3>?,
	MaxForce: ValueNumber?,
	MaxTorque: ValueNumber?,
	MinDragAngle: ValueNumber?,
	MinDragTranslation: Input<Vector3>?,
	Orientation: Input<Vector3>?,
	PermissionPolicy: Input<Enum.DragDetectorPermissionPolicy>?,
	ReferenceInstance: (ValueInstanceOptional | StaticValue)?,
	ResponseStyle: Input<Enum.DragDetectorResponseStyle>?,
	Responsiveness: ValueNumber?,
	RestartPhysicalDragReplicate: ((Vector3) -> ())?,
	RunLocally: ValueBoolean?,
	SecondaryAxis: Input<Vector3>?,
	TrackballRadialPullFactor: ValueNumber?,
	TrackballRollFactor: ValueNumber?,
	VRSwitchKeyCode: Input<Enum.KeyCode>?,
	WorldAxis: Input<Vector3>?,
	WorldSecondaryAxis: Input<Vector3>?,
}

export type FrameFields = GuiObjectFields & {
	Style: Input<Enum.FrameStyle>?,
}

export type GetTextBoundsParamsFields = InstanceFields & {
	Font: Input<Font>?,
	RichText: ValueBoolean?,
	Size: ValueNumber?,
	Text: ValueString?,
	Width: ValueNumber?,
}

export type GuiButtonFields = GuiObjectFields & {
	Activated: ((InputObject, number) -> ())?,
	AutoButtonColor: ValueBoolean?,
	HoverHapticEffect: (ValueHapticEffectOptional | StaticValue)?,
	Modal: ValueBoolean?,
	MouseButton1Click: (() -> ())?,
	MouseButton1Down: ((number, number) -> ())?,
	MouseButton1Up: ((number, number) -> ())?,
	MouseButton2Click: (() -> ())?,
	MouseButton2Down: ((number, number) -> ())?,
	MouseButton2Up: ((number, number) -> ())?,
	PressHapticEffect: (ValueHapticEffectOptional | StaticValue)?,
	SecondaryActivated: ((InputObject) -> ())?,
	Selected: ValueBoolean?,
	Style: Input<Enum.ButtonStyle>?,
}

export type HapticEffectFields = InstanceFields & {
	Ended: (() -> ())?,
	Looped: ValueBoolean?,
	Position: Input<Vector3>?,
	Radius: ValueNumber?,
	Type: Input<Enum.HapticEffectType>?,
}

export type HighlightFields = InstanceFields & {
	Adornee: (ValueInstanceOptional | StaticValue)?,
	DepthMode: Input<Enum.HighlightDepthMode>?,
	Enabled: ValueBoolean?,
	FillColor: Input<Color3>?,
	FillTransparency: ValueNumber?,
	OutlineColor: Input<Color3>?,
	OutlineTransparency: ValueNumber?,
}

export type ImageButtonFields = GuiButtonFields & {
	HoverImage: ValueString?,
	HoverImageContent: Input<Content>?,
	Image: ValueString?,
	ImageColor3: Input<Color3>?,
	ImageContent: Input<Content>?,
	ImageRectOffset: Input<Vector2>?,
	ImageRectSize: Input<Vector2>?,
	ImageTransparency: ValueNumber?,
	PressedImage: ValueString?,
	PressedImageContent: Input<Content>?,
	ResampleMode: Input<Enum.ResamplerMode>?,
	ScaleType: Input<Enum.ScaleType>?,
	SliceCenter: Input<Rect>?,
	SliceScale: ValueNumber?,
	TileSize: Input<UDim2>?,
}

export type ImageLabelFields = GuiObjectFields & {
	Image: ValueString?,
	ImageColor3: Input<Color3>?,
	ImageContent: Input<Content>?,
	ImageRectOffset: Input<Vector2>?,
	ImageRectSize: Input<Vector2>?,
	ImageTransparency: ValueNumber?,
	ResampleMode: Input<Enum.ResamplerMode>?,
	ScaleType: Input<Enum.ScaleType>?,
	SliceCenter: Input<Rect>?,
	SliceScale: ValueNumber?,
	TileSize: Input<UDim2>?,
}

export type InputActionFields = InstanceFields & {
	DisplayName: ValueString?,
	Enabled: ValueBoolean?,
	Pressed: (() -> ())?,
	Released: (() -> ())?,
	StateChanged: ((unknown) -> ())?,
	Type: Input<Enum.InputActionType>?,
}

export type InputBindingFields = InstanceFields & {
	Backward: Input<Enum.KeyCode>?,
	ClampMagnitudeToOne: ValueBoolean?,
	DisplayImage: Input<Content>?,
	DisplayName: ValueString?,
	Down: Input<Enum.KeyCode>?,
	Forward: Input<Enum.KeyCode>?,
	KeyCode: Input<Enum.KeyCode>?,
	Left: Input<Enum.KeyCode>?,
	PointerIndex: ValueNumber?,
	PressedThreshold: ValueNumber?,
	PrimaryModifier: Input<Enum.KeyCode>?,
	ReleasedThreshold: ValueNumber?,
	ResponseCurve: ValueNumber?,
	Right: Input<Enum.KeyCode>?,
	Scale: ValueNumber?,
	SecondaryModifier: Input<Enum.KeyCode>?,
	Type: Input<Enum.InputBindingType>?,
	UIButton: (ValueGuiButtonOptional | StaticValue)?,
	UIModifier: (ValueGuiButtonOptional | StaticValue)?,
	Up: Input<Enum.KeyCode>?,
	Vector2Scale: Input<Vector2>?,
	Vector3Scale: Input<Vector3>?,
}

export type InputContextFields = InstanceFields & {
	Enabled: ValueBoolean?,
	Priority: ValueNumber?,
	Sink: ValueBoolean?,
}

export type ModelFields = InstanceFields & {
	ModelStreamingMode: Input<Enum.ModelStreamingMode>?,
	PrimaryPart: (ValueBasePartOptional | StaticValue)?,
	WorldPivot: Input<CFrame>?,
}

export type FormFactorPartFields = InstanceFields & {
	Anchored: ValueBoolean?,
	AssemblyAngularVelocity: Input<Vector3>?,
	AssemblyLinearVelocity: Input<Vector3>?,
	AudioCanCollide: ValueBoolean?,
	BackSurface: Input<Enum.SurfaceType>?,
	BottomSurface: Input<Enum.SurfaceType>?,
	BrickColor: Input<BrickColor>?,
	CFrame: Input<CFrame>?,
	CanCollide: ValueBoolean?,
	CanQuery: ValueBoolean?,
	CanTouch: ValueBoolean?,
	CastShadow: ValueBoolean?,
	CollisionGroup: ValueString?,
	Color: Input<Color3>?,
	CustomPhysicalProperties: Input<PhysicalProperties>?,
	EnableFluidForces: ValueBoolean?,
	FrontSurface: Input<Enum.SurfaceType>?,
	LeftSurface: Input<Enum.SurfaceType>?,
	LocalTransparencyModifier: ValueNumber?,
	Locked: ValueBoolean?,
	Massless: ValueBoolean?,
	Material: Input<Enum.Material>?,
	MaterialVariant: ValueString?,
	Orientation: Input<Vector3>?,
	PivotOffset: Input<CFrame>?,
	Position: Input<Vector3>?,
	Reflectance: ValueNumber?,
	RightSurface: Input<Enum.SurfaceType>?,
	RootPriority: ValueNumber?,
	Rotation: Input<Vector3>?,
	Size: Input<Vector3>?,
	TopSurface: Input<Enum.SurfaceType>?,
	TouchEnded: ((BasePart) -> ())?,
	Touched: ((BasePart) -> ())?,
	Transparency: ValueNumber?,
}
export type PartFields = FormFactorPartFields & {
	Shape: Input<Enum.PartType>?,
}

export type Path2DFields = InstanceFields & {
	Closed: ValueBoolean?,
	Color3: Input<Color3>?,
	ControlPointChanged: (() -> ())?,
	Thickness: ValueNumber?,
	Visible: ValueBoolean?,
	ZIndex: ValueNumber?,
}

export type PointLightFields = InstanceFields & {
	Brightness: ValueNumber?,
	Color: Input<Color3>?,
	Enabled: ValueBoolean?,
	Shadows: ValueBoolean?,
	Range: ValueNumber?,
}

export type ScreenGuiFields = LayerCollectorFields & {
	ClipToDeviceSafeArea: ValueBoolean?,
	DisplayOrder: ValueNumber?,
	IgnoreGuiInset: ValueBoolean?,
	SafeAreaCompatibility: Input<Enum.SafeAreaCompatibility>?,
	ScreenInsets: Input<Enum.ScreenInsets>?,
}

export type ScrollingFrameFields = GuiObjectFields & {
	AutomaticCanvasSize: Input<Enum.AutomaticSize>?,
	BottomImage: ValueString?,
	BottomImageContent: Input<Content>?,
	CanvasPosition: Input<Vector2>?,
	CanvasSize: Input<UDim2>?,
	ElasticBehavior: Input<Enum.ElasticBehavior>?,
	HorizontalScrollBarInset: Input<Enum.ScrollBarInset>?,
	MidImage: ValueString?,
	MidImageContent: Input<Content>?,
	ScrollBarImageColor3: Input<Color3>?,
	ScrollBarImageTransparency: ValueNumber?,
	ScrollBarThickness: ValueNumber?,
	ScrollingDirection: Input<Enum.ScrollingDirection>?,
	ScrollingEnabled: ValueBoolean?,
	TopImage: ValueString?,
	TopImageContent: Input<Content>?,
	VerticalScrollBarInset: Input<Enum.ScrollBarInset>?,
	VerticalScrollBarPosition: Input<Enum.VerticalScrollBarPosition>?,
}

export type SoundFields = InstanceFields & {
	AudioContent: Input<Content>?,
	DidLoop: ((string, number) -> ())?,
	Ended: ((string) -> ())?,
	Loaded: ((string) -> ())?,
	LoopRegion: Input<NumberRange>?,
	Looped: ValueBoolean?,
	Paused: ((string) -> ())?,
	PlayOnRemove: ValueBoolean?,
	PlaybackRegion: Input<NumberRange>?,
	PlaybackRegionsEnabled: ValueBoolean?,
	PlaybackSpeed: ValueNumber?,
	Played: ((string) -> ())?,
	Playing: ValueBoolean?,
	Resumed: ((string) -> ())?,
	RollOffMaxDistance: ValueNumber?,
	RollOffMinDistance: ValueNumber?,
	RollOffMode: Input<Enum.RollOffMode>?,
	SoundGroup: (ValueSoundGroupOptional | StaticValue)?,
	SoundId: ValueString?,
	Stopped: ((string) -> ())?,
	TimePosition: ValueNumber?,
	Volume: ValueNumber?,
}

export type StringValueFields = InstanceFields & {
	Value: ValueString?,
}

export type StyleLinkFields = InstanceFields & {
	StyleSheet: (ValueStyleSheetOptional | StaticValue)?,
}

export type StyleBaseFields = InstanceFields & {
	StyleRulesChanged: (() -> ())?,
}
export type StyleRuleFields = StyleBaseFields & {
	Priority: ValueNumber?,
	Selector: ValueString?,
}

export type SurfaceGuiFields = LayerCollectorFields & {
	Active: ValueBoolean?,
	Adornee: (ValueInstanceOptional | StaticValue)?,
	Face: Input<Enum.NormalId>?,
	AlwaysOnTop: ValueBoolean?,
	Brightness: ValueNumber?,
	CanvasSize: Input<Vector2>?,
	ClipsDescendants: ValueBoolean?,
	LightInfluence: ValueNumber?,
	MaxDistance: ValueNumber?,
	PixelsPerStud: ValueNumber?,
	SizingMode: Input<Enum.SurfaceGuiSizingMode>?,
	ToolPunchThroughDistance: ValueNumber?,
	ZOffset: ValueNumber?,
}

export type TextBoxFields = GuiObjectFields & {
	ClearTextOnFocus: ValueBoolean?,
	CursorPosition: ValueNumber?,
	FocusLost: ((boolean, InputObject) -> ())?,
	Focused: (() -> ())?,
	Font: Input<Enum.Font>?,
	FontFace: Input<Font>?,
	LineHeight: ValueNumber?,
	MaxVisibleGraphemes: ValueNumber?,
	MultiLine: ValueBoolean?,
	OpenTypeFeatures: ValueString?,
	PlaceholderColor3: Input<Color3>?,
	PlaceholderText: ValueString?,
	ReturnPressedFromOnScreenKeyboard: (() -> ())?,
	RichText: ValueBoolean?,
	SelectionStart: ValueNumber?,
	ShowNativeInput: ValueBoolean?,
	Text: ValueString?,
	TextColor3: Input<Color3>?,
	TextDirection: Input<Enum.TextDirection>?,
	TextEditable: ValueBoolean?,
	TextScaled: ValueBoolean?,
	TextSize: ValueNumber?,
	TextStrokeColor3: Input<Color3>?,
	TextStrokeTransparency: ValueNumber?,
	TextTransparency: ValueNumber?,
	TextTruncate: Input<Enum.TextTruncate>?,
	TextWrapped: ValueBoolean?,
	TextXAlignment: Input<Enum.TextXAlignment>?,
	TextYAlignment: Input<Enum.TextYAlignment>?,
}

export type TextButtonFields = GuiButtonFields & {
	Font: Input<Enum.Font>?,
	FontFace: Input<Font>?,
	LineHeight: ValueNumber?,
	MaxVisibleGraphemes: ValueNumber?,
	OpenTypeFeatures: ValueString?,
	RichText: ValueBoolean?,
	Text: ValueString?,
	TextColor3: Input<Color3>?,
	TextDirection: Input<Enum.TextDirection>?,
	TextScaled: ValueBoolean?,
	TextSize: ValueNumber?,
	TextStrokeColor3: Input<Color3>?,
	TextStrokeTransparency: ValueNumber?,
	TextTransparency: ValueNumber?,
	TextTruncate: Input<Enum.TextTruncate>?,
	TextWrapped: ValueBoolean?,
	TextXAlignment: Input<Enum.TextXAlignment>?,
	TextYAlignment: Input<Enum.TextYAlignment>?,
}

export type TextLabelFields = GuiObjectFields & {
	Font: Input<Enum.Font>?,
	FontFace: Input<Font>?,
	LineHeight: ValueNumber?,
	MaxVisibleGraphemes: ValueNumber?,
	OpenTypeFeatures: ValueString?,
	RichText: ValueBoolean?,
	Text: ValueString?,
	TextColor3: Input<Color3>?,
	TextDirection: Input<Enum.TextDirection>?,
	TextScaled: ValueBoolean?,
	TextSize: ValueNumber?,
	TextStrokeColor3: Input<Color3>?,
	TextStrokeTransparency: ValueNumber?,
	TextTransparency: ValueNumber?,
	TextTruncate: Input<Enum.TextTruncate>?,
	TextWrapped: ValueBoolean?,
	TextXAlignment: Input<Enum.TextXAlignment>?,
	TextYAlignment: Input<Enum.TextYAlignment>?,
}

export type UIAspectRatioConstraintFields = InstanceFields & {
	AspectRatio: ValueNumber?,
	AspectType: Input<Enum.AspectType>?,
	DominantAxis: Input<Enum.DominantAxis>?,
}

export type UICornerFields = InstanceFields & {
	BottomLeftRadius: Input<UDim>?,
	BottomRightRadius: Input<UDim>?,
	CornerRadius: Input<UDim>?,
	TopLeftRadius: Input<UDim>?,
	TopRightRadius: Input<UDim>?,
}

export type UIDragDetectorFields = InstanceFields & {
	ActivatedCursorIcon: ValueString?,
	ActivatedCursorIconContent: Input<Content>?,
	BoundingBehavior: Input<Enum.UIDragDetectorBoundingBehavior>?,
	BoundingUI: (ValueGuiBase2dOptional | StaticValue)?,
	CursorIcon: ValueString?,
	CursorIconContent: Input<Content>?,
	DragAxis: Input<Vector2>?,
	DragContinue: ((Vector2) -> ())?,
	DragEnd: ((Vector2) -> ())?,
	DragRelativity: Input<Enum.UIDragDetectorDragRelativity>?,
	DragRotation: ValueNumber?,
	DragSpace: Input<Enum.UIDragDetectorDragSpace>?,
	DragStart: ((Vector2) -> ())?,
	DragStyle: Input<Enum.UIDragDetectorDragStyle>?,
	DragUDim2: Input<UDim2>?,
	Enabled: ValueBoolean?,
	MaxDragAngle: ValueNumber?,
	MaxDragTranslation: Input<UDim2>?,
	MinDragAngle: ValueNumber?,
	MinDragTranslation: Input<UDim2>?,
	ReferenceUIInstance: (ValueGuiObjectOptional | StaticValue)?,
	ResponseStyle: Input<Enum.UIDragDetectorResponseStyle>?,
	SelectionModeDragSpeed: Input<UDim2>?,
	SelectionModeRotateSpeed: ValueNumber?,
	UIDragSpeedAxisMapping: Input<Enum.UIDragSpeedAxisMapping>?,
}

export type UIFlexItemFields = InstanceFields & {
	FlexMode: Input<Enum.UIFlexMode>?,
	GrowRatio: ValueNumber?,
	ItemLineAlignment: Input<Enum.ItemLineAlignment>?,
	ShrinkRatio: ValueNumber?,
}

export type UIGradientFields = InstanceFields & {
	Color: Input<ColorSequence>?,
	Enabled: ValueBoolean?,
	Offset: Input<Vector2>?,
	Rotation: ValueNumber?,
	Scale: ValueNumber?,
	TileMode: Input<Enum.GradientTileMode>?,
	Transparency: Input<NumberSequence>?,
	Type: Input<Enum.GradientType>?,
}

export type UIGridStyleLayoutFields = InstanceFields & {
	FillDirection: Input<Enum.FillDirection>?,
	HorizontalAlignment: Input<Enum.HorizontalAlignment>?,
	SortOrder: Input<Enum.SortOrder>?,
	VerticalAlignment: Input<Enum.VerticalAlignment>?,
}
export type UIGridLayoutFields = UIGridStyleLayoutFields & {
	CellPadding: Input<UDim2>?,
	CellSize: Input<UDim2>?,
	FillDirectionMaxCells: ValueNumber?,
	StartCorner: Input<Enum.StartCorner>?,
}

export type UIListLayoutFields = UIGridStyleLayoutFields & {
	HorizontalFlex: Input<Enum.UIFlexAlignment>?,
	ItemLineAlignment: Input<Enum.ItemLineAlignment>?,
	Padding: Input<UDim>?,
	VerticalFlex: Input<Enum.UIFlexAlignment>?,
	Wraps: ValueBoolean?,
}

export type UIPaddingFields = InstanceFields & {
	PaddingBottom: Input<UDim>?,
	PaddingLeft: Input<UDim>?,
	PaddingRight: Input<UDim>?,
	PaddingTop: Input<UDim>?,
}

export type UIPageLayoutFields = UIGridStyleLayoutFields & {
	Animated: ValueBoolean?,
	Circular: ValueBoolean?,
	EasingDirection: Input<Enum.EasingDirection>?,
	EasingStyle: Input<Enum.EasingStyle>?,
	GamepadInputEnabled: ValueBoolean?,
	Padding: Input<UDim>?,
	PageEnter: ((Instance) -> ())?,
	PageLeave: ((Instance) -> ())?,
	ScrollWheelInputEnabled: ValueBoolean?,
	Stopped: ((Instance) -> ())?,
	TouchInputEnabled: ValueBoolean?,
	TweenTime: ValueNumber?,
}

export type UIScaleFields = InstanceFields & {
	Scale: ValueNumber?,
}

export type UIShadowFields = InstanceFields & {
	BlurRadius: Input<UDim>?,
	Color: Input<Color3>?,
	Enabled: ValueBoolean?,
	Inset: ValueBoolean?,
	Mode: Input<Enum.ApplyShadowMode>?,
	Offset: Input<UDim2>?,
	ShowBehindParent: ValueBoolean?,
	Spread: Input<UDim2>?,
	Transparency: ValueNumber?,
	ZIndex: ValueNumber?,
}

export type UISizeConstraintFields = InstanceFields & {
	MaxSize: Input<Vector2>?,
	MinSize: Input<Vector2>?,
}

export type UIStrokeFields = InstanceFields & {
	ApplyStrokeMode: Input<Enum.ApplyStrokeMode>?,
	BorderOffset: Input<UDim>?,
	BorderStrokePosition: Input<Enum.BorderStrokePosition>?,
	Color: Input<Color3>?,
	Enabled: ValueBoolean?,
	LineJoinMode: Input<Enum.LineJoinMode>?,
	StrokeSizingMode: Input<Enum.StrokeSizingMode>?,
	Thickness: ValueNumber?,
	Transparency: ValueNumber?,
	ZIndex: ValueNumber?,
}

export type UITextSizeConstraintFields = InstanceFields & {
	MaxTextSize: ValueNumber?,
	MinTextSize: ValueNumber?,
}

export type ViewportFrameFields = GuiObjectFields & {
	Ambient: Input<Color3>?,
	CurrentCamera: (ValueCameraOptional | StaticValue)?,
	ImageColor3: Input<Color3>?,
	ImageTransparency: ValueNumber?,
	LightColor: Input<Color3>?,
	LightDirection: Input<Vector3>?,
}

export type WeldFields = InstanceFields & {
	C0: Input<CFrame>?,
	C1: Input<CFrame>?,
	Enabled: ValueBoolean?,
	Part0: (ValueBasePartOptional | StaticValue)?,
	Part1: (ValueBasePartOptional | StaticValue)?,
}

export type WorldModelFields = ModelFields & {
	UseWorkspaceCollisionGroups: ValueBoolean?,
}

type Natives = Classes<{
	BillboardGui: Root<"BillboardGui", BillboardGui> & BillboardGuiFields,
	BindableFunction: Root<"BindableFunction", BindableFunction> & InstanceFields,
	Camera: Root<"Camera", Camera> & CameraFields,
	GuiObject: Root<"GuiObject", GuiObject> & GuiObjectFields,
	CanvasGroup: Root<"CanvasGroup", CanvasGroup> & CanvasGroupFields,
	ClickDetector: Root<"ClickDetector", ClickDetector> & ClickDetectorFields,
	DragDetector: Root<"DragDetector", DragDetector> & DragDetectorFields,
	Folder: Root<"Folder", Folder> & InstanceFields,
	Frame: Root<"Frame", Frame> & FrameFields,
	GetTextBoundsParams: Root<"GetTextBoundsParams", GetTextBoundsParams> & GetTextBoundsParamsFields,
	GuiButton: Root<"GuiButton", GuiButton> & GuiButtonFields,
	HapticEffect: Root<"HapticEffect", HapticEffect> & HapticEffectFields,
	Highlight: Root<"Highlight", Highlight> & HighlightFields,
	ImageButton: Root<"ImageButton", ImageButton> & ImageButtonFields,
	ImageLabel: Root<"ImageLabel", ImageLabel> & ImageLabelFields,
	InputAction: Root<"InputAction", InputAction> & InputActionFields,
	InputBinding: Root<"InputBinding", InputBinding> & InputBindingFields,
	InputContext: Root<"InputContext", InputContext> & InputContextFields,
	Model: Root<"Model", Model> & ModelFields,
	Part: Root<"Part", Part> & PartFields,
	Path2D: Root<"Path2D", Path2D> & Path2DFields,
	PointLight: Root<"PointLight", PointLight> & PointLightFields,
	ScreenGui: Root<"ScreenGui", ScreenGui> & ScreenGuiFields,
	ScrollingFrame: Root<"ScrollingFrame", ScrollingFrame> & ScrollingFrameFields,
	Sound: Root<"Sound", Sound> & SoundFields,
	StringValue: Root<"StringValue", StringValue> & StringValueFields,
	StyleLink: Root<"StyleLink", StyleLink> & StyleLinkFields,
	StyleRule: Root<"StyleRule", StyleRule> & StyleRuleFields,
	StyleSheet: Root<"StyleSheet", StyleSheet> & StyleBaseFields,
	SurfaceGui: Root<"SurfaceGui", SurfaceGui> & SurfaceGuiFields,
	TextBox: Root<"TextBox", TextBox> & TextBoxFields,
	TextButton: Root<"TextButton", TextButton> & TextButtonFields,
	TextLabel: Root<"TextLabel", TextLabel> & TextLabelFields,
	UIAspectRatioConstraint: Root<"UIAspectRatioConstraint", UIAspectRatioConstraint> & UIAspectRatioConstraintFields,
	UICorner: Root<"UICorner", UICorner> & UICornerFields,
	UIDragDetector: Root<"UIDragDetector", UIDragDetector> & UIDragDetectorFields,
	UIFlexItem: Root<"UIFlexItem", UIFlexItem> & UIFlexItemFields,
	UIGradient: Root<"UIGradient", UIGradient> & UIGradientFields,
	UIGridLayout: Root<"UIGridLayout", UIGridLayout> & UIGridLayoutFields,
	UIListLayout: Root<"UIListLayout", UIListLayout> & UIListLayoutFields,
	UIPadding: Root<"UIPadding", UIPadding> & UIPaddingFields,
	UIPageLayout: Root<"UIPageLayout", UIPageLayout> & UIPageLayoutFields,
	UIScale: Root<"UIScale", UIScale> & UIScaleFields,
	UIShadow: Root<"UIShadow", UIShadow> & UIShadowFields,
	UISizeConstraint: Root<"UISizeConstraint", UISizeConstraint> & UISizeConstraintFields,
	UIStroke: Root<"UIStroke", UIStroke> & UIStrokeFields,
	UITextSizeConstraint: Root<"UITextSizeConstraint", UITextSizeConstraint> & UITextSizeConstraintFields,
	ViewportFrame: Root<"ViewportFrame", ViewportFrame> & ViewportFrameFields,
	WedgePart: Root<"WedgePart", WedgePart> & FormFactorPartFields,
	Weld: Root<"Weld", Weld> & WeldFields,
	WorldModel: Root<"WorldModel", WorldModel> & WorldModelFields,
}>
export type BillboardGuiNativeProps = index<Natives, "BillboardGuiNativeProps">
export type BillboardGuiProps = index<Natives, "BillboardGuiProps">
export type BindableFunctionNativeProps = index<Natives, "BindableFunctionNativeProps">
export type BindableFunctionProps = index<Natives, "BindableFunctionProps">
export type CameraNativeProps = index<Natives, "CameraNativeProps">
export type CameraProps = index<Natives, "CameraProps">
export type CanvasGroupNativeProps = index<Natives, "CanvasGroupNativeProps">
export type CanvasGroupProps = index<Natives, "CanvasGroupProps">
export type ClickDetectorNativeProps = index<Natives, "ClickDetectorNativeProps">
export type ClickDetectorProps = index<Natives, "ClickDetectorProps">
export type DragDetectorNativeProps = index<Natives, "DragDetectorNativeProps">
export type DragDetectorProps = index<Natives, "DragDetectorProps">
export type FolderNativeProps = index<Natives, "FolderNativeProps">
export type FolderProps = index<Natives, "FolderProps">
export type FrameNativeProps = index<Natives, "FrameNativeProps">
export type FrameProps = index<Natives, "FrameProps">
export type GetTextBoundsParamsNativeProps = index<Natives, "GetTextBoundsParamsNativeProps">
export type GetTextBoundsParamsProps = index<Natives, "GetTextBoundsParamsProps">
export type GuiButtonNativeProps = index<Natives, "GuiButtonNativeProps">
export type GuiButtonProps = index<Natives, "GuiButtonProps">
export type GuiObjectNativeProps = index<Natives, "GuiObjectNativeProps">
export type GuiObjectProps = index<Natives, "GuiObjectProps">
export type HapticEffectNativeProps = index<Natives, "HapticEffectNativeProps">
export type HapticEffectProps = index<Natives, "HapticEffectProps">
export type HighlightNativeProps = index<Natives, "HighlightNativeProps">
export type HighlightProps = index<Natives, "HighlightProps">
export type ImageButtonNativeProps = index<Natives, "ImageButtonNativeProps">
export type ImageButtonProps = index<Natives, "ImageButtonProps">
export type ImageLabelNativeProps = index<Natives, "ImageLabelNativeProps">
export type ImageLabelProps = index<Natives, "ImageLabelProps">
export type InputActionNativeProps = index<Natives, "InputActionNativeProps">
export type InputActionProps = index<Natives, "InputActionProps">
export type InputBindingNativeProps = index<Natives, "InputBindingNativeProps">
export type InputBindingProps = index<Natives, "InputBindingProps">
export type InputContextNativeProps = index<Natives, "InputContextNativeProps">
export type InputContextProps = index<Natives, "InputContextProps">
export type ModelNativeProps = index<Natives, "ModelNativeProps">
export type ModelProps = index<Natives, "ModelProps">
export type PartNativeProps = index<Natives, "PartNativeProps">
export type PartProps = index<Natives, "PartProps">
export type Path2DNativeProps = index<Natives, "Path2DNativeProps">
export type Path2DProps = index<Natives, "Path2DProps">
export type PointLightNativeProps = index<Natives, "PointLightNativeProps">
export type PointLightProps = index<Natives, "PointLightProps">
export type ScreenGuiNativeProps = index<Natives, "ScreenGuiNativeProps">
export type ScreenGuiProps = index<Natives, "ScreenGuiProps">
export type ScrollingFrameNativeProps = index<Natives, "ScrollingFrameNativeProps">
export type ScrollingFrameProps = index<Natives, "ScrollingFrameProps">
export type SoundNativeProps = index<Natives, "SoundNativeProps">
export type SoundProps = index<Natives, "SoundProps">
export type StringValueNativeProps = index<Natives, "StringValueNativeProps">
export type StringValueProps = index<Natives, "StringValueProps">
export type StyleLinkNativeProps = index<Natives, "StyleLinkNativeProps">
export type StyleLinkProps = index<Natives, "StyleLinkProps">
export type StyleRuleNativeProps = index<Natives, "StyleRuleNativeProps">
export type StyleRuleProps = index<Natives, "StyleRuleProps">
export type StyleSheetNativeProps = index<Natives, "StyleSheetNativeProps">
export type StyleSheetProps = index<Natives, "StyleSheetProps">
export type SurfaceGuiNativeProps = index<Natives, "SurfaceGuiNativeProps">
export type SurfaceGuiProps = index<Natives, "SurfaceGuiProps">
export type TextBoxNativeProps = index<Natives, "TextBoxNativeProps">
export type TextBoxProps = index<Natives, "TextBoxProps">
export type TextButtonNativeProps = index<Natives, "TextButtonNativeProps">
export type TextButtonProps = index<Natives, "TextButtonProps">
export type TextLabelNativeProps = index<Natives, "TextLabelNativeProps">
export type TextLabelProps = index<Natives, "TextLabelProps">
export type UIAspectRatioConstraintNativeProps = index<Natives, "UIAspectRatioConstraintNativeProps">
export type UIAspectRatioConstraintProps = index<Natives, "UIAspectRatioConstraintProps">
export type UICornerNativeProps = index<Natives, "UICornerNativeProps">
export type UICornerProps = index<Natives, "UICornerProps">
export type UIDragDetectorNativeProps = index<Natives, "UIDragDetectorNativeProps">
export type UIDragDetectorProps = index<Natives, "UIDragDetectorProps">
export type UIFlexItemNativeProps = index<Natives, "UIFlexItemNativeProps">
export type UIFlexItemProps = index<Natives, "UIFlexItemProps">
export type UIGradientNativeProps = index<Natives, "UIGradientNativeProps">
export type UIGradientProps = index<Natives, "UIGradientProps">
export type UIGridLayoutNativeProps = index<Natives, "UIGridLayoutNativeProps">
export type UIGridLayoutProps = index<Natives, "UIGridLayoutProps">
export type UIListLayoutNativeProps = index<Natives, "UIListLayoutNativeProps">
export type UIListLayoutProps = index<Natives, "UIListLayoutProps">
export type UIPaddingNativeProps = index<Natives, "UIPaddingNativeProps">
export type UIPaddingProps = index<Natives, "UIPaddingProps">
export type UIPageLayoutNativeProps = index<Natives, "UIPageLayoutNativeProps">
export type UIPageLayoutProps = index<Natives, "UIPageLayoutProps">
export type UIScaleNativeProps = index<Natives, "UIScaleNativeProps">
export type UIScaleProps = index<Natives, "UIScaleProps">
export type UIShadowNativeProps = index<Natives, "UIShadowNativeProps">
export type UIShadowProps = index<Natives, "UIShadowProps">
export type UISizeConstraintNativeProps = index<Natives, "UISizeConstraintNativeProps">
export type UISizeConstraintProps = index<Natives, "UISizeConstraintProps">
export type UIStrokeNativeProps = index<Natives, "UIStrokeNativeProps">
export type UIStrokeProps = index<Natives, "UIStrokeProps">
export type UITextSizeConstraintNativeProps = index<Natives, "UITextSizeConstraintNativeProps">
export type UITextSizeConstraintProps = index<Natives, "UITextSizeConstraintProps">
export type ViewportFrameNativeProps = index<Natives, "ViewportFrameNativeProps">
export type ViewportFrameProps = index<Natives, "ViewportFrameProps">
export type WedgePartNativeProps = index<Natives, "WedgePartNativeProps">
export type WedgePartProps = index<Natives, "WedgePartProps">
export type WeldNativeProps = index<Natives, "WeldNativeProps">
export type WeldProps = index<Natives, "WeldProps">
export type WorldModelNativeProps = index<Natives, "WorldModelNativeProps">
export type WorldModelProps = index<Natives, "WorldModelProps">

export type RobloxTypes = {
	UDim: typeof(UDim),
	UDim2: typeof(UDim2),
	Vector2: typeof(Vector2),
	Vector3: typeof(Vector3),
	Color3: typeof(Color3),
	CFrame: typeof(CFrame),
	RaycastParams: typeof(RaycastParams),
	Enum: typeof(Enum),
	Font: typeof(Font),
	Rect: typeof(Rect),
	ColorSequence: typeof(ColorSequence),
	ColorSequenceKeypoint: typeof(ColorSequenceKeypoint),
	NumberSequence: typeof(NumberSequence),
	NumberSequenceKeypoint: typeof(NumberSequenceKeypoint),
	NumberRange: typeof(NumberRange),
	Path2DControlPoint: typeof(Path2DControlPoint),
	FloatCurveKey: typeof(FloatCurveKey),
	TweenInfo: typeof(TweenInfo),
	BrickColor: typeof(BrickColor)?,
}

export type Observe = {
	AbsoluteCanvasSize: (ScrollingFrame) -> Compose.ReadOnlyValue<Vector2>,
	AbsoluteContentSize: (UIGridStyleLayout) -> Compose.ReadOnlyValue<Vector2>,
	AbsolutePosition: (GuiBase2d) -> Compose.ReadOnlyValue<Vector2>,
	AbsoluteSize: (GuiBase2d) -> Compose.ReadOnlyValue<Vector2>,
	AbsoluteWindowSize: (ScrollingFrame) -> Compose.ReadOnlyValue<Vector2>,
	AnchorPoint: (GuiObject) -> Compose.ReadOnlyValue<Vector2>,
	AutomaticSize: (GuiObject) -> Compose.ReadOnlyValue<Enum.AutomaticSize>,
	BackgroundColor3: (GuiObject) -> Compose.ReadOnlyValue<Color3>,
	BackgroundTransparency: (GuiObject) -> Compose.ReadOnlyValue<number>,
	BorderColor3: (GuiObject) -> Compose.ReadOnlyValue<Color3>,
	BorderSizePixel: (GuiObject) -> Compose.ReadOnlyValue<number>,
	CanvasPosition: (ScrollingFrame) -> Compose.ReadOnlyValue<Vector2>,
	ContentText: (TextBox | TextButton | TextLabel) -> Compose.ReadOnlyValue<string>,
	CornerRadius: (UICorner) -> Compose.ReadOnlyValue<UDim>,
	CurrentPage: (UIPageLayout) -> Compose.ReadOnlyValue<GuiObject>,
	CursorPosition: (TextBox) -> Compose.ReadOnlyValue<number>,
	DisplayImage: (InputBinding) -> Compose.ReadOnlyValue<Content>,
	DisplayName: (InputAction | InputBinding) -> Compose.ReadOnlyValue<string>,
	Enabled: (InputAction | InputContext | LayerCollector) -> Compose.ReadOnlyValue<boolean>,
	FontFace: (TextBox | TextButton | TextLabel) -> Compose.ReadOnlyValue<Font>,
	GamepadCursorEnabled: (GamepadService) -> Compose.ReadOnlyValue<boolean>,
	GamepadEnabled: (UserInputService) -> Compose.ReadOnlyValue<boolean>,
	GuiState: (GuiObject) -> Compose.ReadOnlyValue<Enum.GuiState>,
	Interactable: (GuiObject) -> Compose.ReadOnlyValue<boolean>,
	KeyCode: (InputBinding) -> Compose.ReadOnlyValue<Enum.KeyCode>,
	KeyboardEnabled: (UserInputService) -> Compose.ReadOnlyValue<boolean>,
	LineHeight: (TextBox | TextButton | TextLabel) -> Compose.ReadOnlyValue<number>,
	MouseEnabled: (UserInputService) -> Compose.ReadOnlyValue<boolean>,
	OnScreenKeyboardSize: (UserInputService) -> Compose.ReadOnlyValue<Vector2>,
	OnScreenKeyboardVisible: (UserInputService) -> Compose.ReadOnlyValue<boolean>,
	PaddingBottom: (UIPadding) -> Compose.ReadOnlyValue<UDim>,
	PaddingTop: (UIPadding) -> Compose.ReadOnlyValue<UDim>,
	Parent: (Instance) -> Compose.ReadOnlyValue<Instance?>,
	Position: (GuiObject) -> Compose.ReadOnlyValue<UDim2>,
	PreferredBinding: (InputAction) -> Compose.ReadOnlyValue<InputBinding>,
	PreferredInput: (UserInputService) -> Compose.ReadOnlyValue<Enum.PreferredInput>,
	PreferredTextSize: (GuiService) -> Compose.ReadOnlyValue<Enum.PreferredTextSize>,
	PreferredTransparency: (GuiService) -> Compose.ReadOnlyValue<number>,
	PrimaryModifier: (InputBinding) -> Compose.ReadOnlyValue<Enum.KeyCode>,
	ReducedMotionEnabled: (GuiService) -> Compose.ReadOnlyValue<boolean>,
	RichText: (TextBox | TextButton | TextLabel) -> Compose.ReadOnlyValue<boolean>,
	Scale: (InputBinding | UIScale) -> Compose.ReadOnlyValue<number>,
	SecondaryModifier: (InputBinding) -> Compose.ReadOnlyValue<Enum.KeyCode>,
	SelectedObject: (GuiService) -> Compose.ReadOnlyValue<GuiObject?>,
	Size: (GuiObject) -> Compose.ReadOnlyValue<UDim2>,
	Text: (TextBox | TextButton | TextLabel) -> Compose.ReadOnlyValue<string>,
	TextBounds: (TextBox | TextButton | TextLabel) -> Compose.ReadOnlyValue<Vector2>,
	TextColor3: (TextBox | TextButton | TextLabel) -> Compose.ReadOnlyValue<Color3>,
	TextFits: (TextBox | TextButton | TextLabel) -> Compose.ReadOnlyValue<boolean>,
	TextScaled: (TextBox | TextButton | TextLabel) -> Compose.ReadOnlyValue<boolean>,
	TextSize: (TextBox | TextButton | TextLabel) -> Compose.ReadOnlyValue<number>,
	TextStrokeColor3: (TextBox | TextButton | TextLabel) -> Compose.ReadOnlyValue<Color3>,
	TextStrokeTransparency: (TextBox | TextButton | TextLabel) -> Compose.ReadOnlyValue<number>,
	TextTransparency: (TextBox | TextButton | TextLabel) -> Compose.ReadOnlyValue<number>,
	TextTruncate: (TextBox | TextButton | TextLabel) -> Compose.ReadOnlyValue<Enum.TextTruncate>,
	TextWrapped: (TextBox | TextButton | TextLabel) -> Compose.ReadOnlyValue<boolean>,
	TextXAlignment: (TextBox | TextButton | TextLabel) -> Compose.ReadOnlyValue<Enum.TextXAlignment>,
	TextYAlignment: (TextBox | TextButton | TextLabel) -> Compose.ReadOnlyValue<Enum.TextYAlignment>,
	TopbarInset: (GuiService) -> Compose.ReadOnlyValue<Rect>,
	TouchEnabled: (UserInputService) -> Compose.ReadOnlyValue<boolean>,
	ViewportDisplaySize: (GuiService) -> Compose.ReadOnlyValue<Enum.DisplaySize>,
	ViewportSize: (Camera) -> Compose.ReadOnlyValue<Vector2>,
	Visible: (GuiObject) -> Compose.ReadOnlyValue<boolean>,
	ZIndex: (GuiObject) -> Compose.ReadOnlyValue<number>,
}

export type Host = {
	BillboardGui: NamedConstructor<BillboardGuiNativeProps, BillboardGui>,
	BindableFunction: NamedConstructor<BindableFunctionNativeProps, BindableFunction>,
	Camera: NamedConstructor<CameraNativeProps, Camera>,
	CanvasGroup: NamedConstructor<CanvasGroupNativeProps, CanvasGroup>,
	ClickDetector: NamedConstructor<ClickDetectorNativeProps, ClickDetector>,
	DragDetector: NamedConstructor<DragDetectorNativeProps, DragDetector>,
	Folder: NamedConstructor<FolderNativeProps, Folder>,
	Frame: NamedConstructor<FrameNativeProps, Frame>,
	GetTextBoundsParams: NamedConstructor<GetTextBoundsParamsNativeProps, GetTextBoundsParams>,
	HapticEffect: NamedConstructor<HapticEffectNativeProps, HapticEffect>,
	Highlight: NamedConstructor<HighlightNativeProps, Highlight>,
	ImageButton: NamedConstructor<ImageButtonNativeProps, ImageButton>,
	ImageLabel: NamedConstructor<ImageLabelNativeProps, ImageLabel>,
	InputAction: NamedConstructor<InputActionNativeProps, InputAction>,
	InputBinding: NamedConstructor<InputBindingNativeProps, InputBinding>,
	InputContext: NamedConstructor<InputContextNativeProps, InputContext>,
	Model: NamedConstructor<ModelNativeProps, Model>,
	Part: NamedConstructor<PartNativeProps, Part>,
	Path2D: NamedConstructor<Path2DNativeProps, Path2D>,
	PointLight: NamedConstructor<PointLightNativeProps, PointLight>,
	ScreenGui: NamedConstructor<ScreenGuiNativeProps, ScreenGui>,
	ScrollingFrame: NamedConstructor<ScrollingFrameNativeProps, ScrollingFrame>,
	Sound: NamedConstructor<SoundNativeProps, Sound>,
	StringValue: NamedConstructor<StringValueNativeProps, StringValue>,
	StyleLink: NamedConstructor<StyleLinkNativeProps, StyleLink>,
	StyleRule: NamedConstructor<StyleRuleNativeProps, StyleRule>,
	StyleSheet: NamedConstructor<StyleSheetNativeProps, StyleSheet>,
	SurfaceGui: NamedConstructor<SurfaceGuiNativeProps, SurfaceGui>,
	TextBox: NamedConstructor<TextBoxNativeProps, TextBox>,
	TextButton: NamedConstructor<TextButtonNativeProps, TextButton>,
	TextLabel: NamedConstructor<TextLabelNativeProps, TextLabel>,
	UIAspectRatioConstraint: NamedConstructor<UIAspectRatioConstraintNativeProps, UIAspectRatioConstraint>,
	UICorner: NamedConstructor<UICornerNativeProps, UICorner>,
	UIDragDetector: NamedConstructor<UIDragDetectorNativeProps, UIDragDetector>,
	UIFlexItem: NamedConstructor<UIFlexItemNativeProps, UIFlexItem>,
	UIGradient: NamedConstructor<UIGradientNativeProps, UIGradient>,
	UIGridLayout: NamedConstructor<UIGridLayoutNativeProps, UIGridLayout>,
	UIListLayout: NamedConstructor<UIListLayoutNativeProps, UIListLayout>,
	UIPadding: NamedConstructor<UIPaddingNativeProps, UIPadding>,
	UIPageLayout: NamedConstructor<UIPageLayoutNativeProps, UIPageLayout>,
	UIScale: NamedConstructor<UIScaleNativeProps, UIScale>,
	UIShadow: NamedConstructor<UIShadowNativeProps, UIShadow>,
	UISizeConstraint: NamedConstructor<UISizeConstraintNativeProps, UISizeConstraint>,
	UIStroke: NamedConstructor<UIStrokeNativeProps, UIStroke>,
	UITextSizeConstraint: NamedConstructor<UITextSizeConstraintNativeProps, UITextSizeConstraint>,
	ViewportFrame: NamedConstructor<ViewportFrameNativeProps, ViewportFrame>,
	WedgePart: NamedConstructor<WedgePartNativeProps, WedgePart>,
	Weld: NamedConstructor<WeldNativeProps, Weld>,
	WorldModel: NamedConstructor<WorldModelNativeProps, WorldModel>,
}

export type NamedHost = {
	BillboardGui: NamedConstructor<BillboardGuiNativeProps, BillboardGui>,
	BindableFunction: NamedConstructor<BindableFunctionNativeProps, BindableFunction>,
	Camera: NamedConstructor<CameraNativeProps, Camera>,
	CanvasGroup: NamedConstructor<CanvasGroupNativeProps, CanvasGroup>,
	ClickDetector: NamedConstructor<ClickDetectorNativeProps, ClickDetector>,
	DragDetector: NamedConstructor<DragDetectorNativeProps, DragDetector>,
	Folder: NamedConstructor<FolderNativeProps, Folder>,
	Frame: NamedConstructor<FrameNativeProps, Frame>,
	GetTextBoundsParams: NamedConstructor<GetTextBoundsParamsNativeProps, GetTextBoundsParams>,
	HapticEffect: NamedConstructor<HapticEffectNativeProps, HapticEffect>,
	Highlight: NamedConstructor<HighlightNativeProps, Highlight>,
	ImageButton: NamedConstructor<ImageButtonNativeProps, ImageButton>,
	ImageLabel: NamedConstructor<ImageLabelNativeProps, ImageLabel>,
	InputAction: NamedConstructor<InputActionNativeProps, InputAction>,
	InputBinding: NamedConstructor<InputBindingNativeProps, InputBinding>,
	InputContext: NamedConstructor<InputContextNativeProps, InputContext>,
	Model: NamedConstructor<ModelNativeProps, Model>,
	Part: NamedConstructor<PartNativeProps, Part>,
	Path2D: NamedConstructor<Path2DNativeProps, Path2D>,
	PointLight: NamedConstructor<PointLightNativeProps, PointLight>,
	ScreenGui: NamedConstructor<ScreenGuiNativeProps, ScreenGui>,
	ScrollingFrame: NamedConstructor<ScrollingFrameNativeProps, ScrollingFrame>,
	Sound: NamedConstructor<SoundNativeProps, Sound>,
	StringValue: NamedConstructor<StringValueNativeProps, StringValue>,
	StyleLink: NamedConstructor<StyleLinkNativeProps, StyleLink>,
	StyleRule: NamedConstructor<StyleRuleNativeProps, StyleRule>,
	StyleSheet: NamedConstructor<StyleSheetNativeProps, StyleSheet>,
	SurfaceGui: NamedConstructor<SurfaceGuiNativeProps, SurfaceGui>,
	TextBox: NamedConstructor<TextBoxNativeProps, TextBox>,
	TextButton: NamedConstructor<TextButtonNativeProps, TextButton>,
	TextLabel: NamedConstructor<TextLabelNativeProps, TextLabel>,
	UIAspectRatioConstraint: NamedConstructor<UIAspectRatioConstraintNativeProps, UIAspectRatioConstraint>,
	UICorner: NamedConstructor<UICornerNativeProps, UICorner>,
	UIDragDetector: NamedConstructor<UIDragDetectorNativeProps, UIDragDetector>,
	UIFlexItem: NamedConstructor<UIFlexItemNativeProps, UIFlexItem>,
	UIGradient: NamedConstructor<UIGradientNativeProps, UIGradient>,
	UIGridLayout: NamedConstructor<UIGridLayoutNativeProps, UIGridLayout>,
	UIListLayout: NamedConstructor<UIListLayoutNativeProps, UIListLayout>,
	UIPadding: NamedConstructor<UIPaddingNativeProps, UIPadding>,
	UIPageLayout: NamedConstructor<UIPageLayoutNativeProps, UIPageLayout>,
	UIScale: NamedConstructor<UIScaleNativeProps, UIScale>,
	UIShadow: NamedConstructor<UIShadowNativeProps, UIShadow>,
	UISizeConstraint: NamedConstructor<UISizeConstraintNativeProps, UISizeConstraint>,
	UIStroke: NamedConstructor<UIStrokeNativeProps, UIStroke>,
	UITextSizeConstraint: NamedConstructor<UITextSizeConstraintNativeProps, UITextSizeConstraint>,
	ViewportFrame: NamedConstructor<ViewportFrameNativeProps, ViewportFrame>,
	WedgePart: NamedConstructor<WedgePartNativeProps, WedgePart>,
	Weld: NamedConstructor<WeldNativeProps, Weld>,
	WorldModel: NamedConstructor<WorldModelNativeProps, WorldModel>,
}

return {}
