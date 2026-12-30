--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")

export type PresencePhase = { exiting: ComposeTypes.ReadOnlyValue<boolean> }
export type MotionTiming = { enter: number, exit: number }
export type Appearance = (ComposeTypes.Use?) -> number
export type Presence = { opacity: Appearance, travel: Appearance }
export type PopoverOptions = {
	geometry: { Size: Types.Input<UDim2>?, AutomaticSize: Types.Input<Enum.AutomaticSize>? }?,
	from: number?,
	pinned: boolean?,
	rested: ComposeTypes.ReadOnlyValue<boolean>?,
	size: ComposeTypes.ReadOnlyValue<Vector2>?,
	rise: ((ComposeTypes.Use) -> number?)?,
}
export type ModalOptions = {
	exiting: ComposeTypes.ReadOnlyValue<boolean>?,
	appearance: Appearance?,
	Name: string?,
	ZIndex: number?,
	priority: number?,
	initialFocus: string?,
	entry: (() -> GuiObject?)?,
	backgroundTransparency: Types.ValueNumber?,
	outsideDismiss: Types.ValueBoolean?,
	outsideMargin: number?,
	canDismiss: Types.ValueBoolean?,
	onOutside: (() -> ())?,
	keepsGameplay: boolean?,
}
export type OverlayOptions = {
	parent: (() -> GuiBase2d?)?,
	presence: ComposeTypes.PresenceOptions?,
	motion: MotionTiming?,
	identity: ((ComposeTypes.Use) -> number)?,
	failure: ((unknown) -> Instance)?,
}
export type PanelSkin = {
	fullPanelArtFade: boolean?,
	padding: (UIPadding | false)?,
	reserve: ((string, ComposeTypes.Use) -> number)?,
	title: Types.ValueString?,
	onCaption: ((boolean) -> ())?,
}
export type Attach = (Instance, Types.ChildList) -> ()
export type Surfaces = {
	parent: (Instance) -> GuiBase2d?,
	service: (("GuiService") -> GuiService?) & (("UserInputService") -> UserInputService?),
	within: (Instance?, Instance) -> boolean,
	keep: (...unknown) -> (),
	entries: { [Instance]: (ComposeTypes.Use?) -> string? },
	firstSelectable: (Instance, string?, ((Instance) -> boolean)?) -> GuiObject?,
	displayed: (Instance) -> boolean,
	preference: () -> (ComposeTypes.Use) -> number,
	selecting: () -> (ComposeTypes.Use) -> boolean,
	attach: Attach,
	available: (GuiObject) -> ComposeTypes.ReadOnlyValue<boolean>,
	centered: (GuiObject, number) -> GuiObject,
	skin: (GuiObject, string?, PanelSkin?) -> GuiObject,
	inset: (number, string, string?, ComposeTypes.Use?) -> number,
	modal: (() -> GuiObject, (string?) -> (), ModalOptions?) -> Frame,
	overlay: (GuiObject, Types.ValueBoolean, (PresencePhase?) -> Instance, OverlayOptions?) -> Types.Child,
	appearance: (PresencePhase?, MotionTiming, ComposeTypes.ReadOnlyValue<boolean>?) -> Presence,
	popover: (
		GuiObject,
		Appearance,
		(ComposeTypes.Use) -> (Vector2, Vector2),
		PopoverOptions?
	) -> (ComposeTypes.Use) -> number,
	atRest: (
		Appearance,
		ComposeTypes.Value<boolean>,
		{ GuiObject },
		((ComposeTypes.Use) -> string)?
	) -> ({ ComposeTypes.ReadOnlyValue<Vector2> }, ComposeTypes.ReadOnlyValue<boolean>),
}
return {}
