--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local ControlTypes = require("./control_types")
local ThemeTypes = require("./theme_types")
local Engine = require("./engine_types")
local Overlay = require("./overlay_types")

export type Component = () -> ComposeTypes.Child
export type AppOptions = {
	types: Types.RobloxTypes?,
	services: Types.Services?,
	guiService: GuiService?,
	userInputService: UserInputService?,
	inputParent: Instance?,
	overlayParent: Instance?,
	toastParent: Types.Input<GuiBase2d?>?,
	toastMaxVisible: number?,
	toastQueueCapacity: number?,
	toastPaused: Types.Input<boolean>?,
	touchReservations: Types.Input<{ Types.TouchReservation }>?,
	controlSize: Types.Input<Types.ControlSize?>?,
	theme: Types.Input<ThemeTypes.ReadOnlyThemePackage>?,
	icons: Types.Input<{ [string]: ThemeTypes.IconEntry }>?,
	motionLevel: (Types.Input<Types.MotionLevel> | Types.Input<Types.MotionLevel?>)?,
	environment: Types.EnvironmentPreview?,
	keyboardNavigation: boolean?,
	escapeNavigation: boolean?,
	stickPress: Types.Input<boolean>?,
	translator: Types.Input<Translator?>?,
	pressHaptic: (HapticEffect | Types.HapticKind)?,
	onError: ((unknown) -> ())?,
	strictBuild: boolean?,
	runtime: Types.Runtime?,
	parent: Instance?,
	name: string?,
	screen: Engine.ScreenGuiNativeProps?,
	sheet: ThemeTypes.ThemeOptions?,
	focusRing: boolean?,
	buttonGuides: Types.Input<boolean>?,
	suspendGameplay: boolean?,
}
export type AnchoredOptions = {
	source: Overlay.PopoverSource,
	edge: Overlay.Edge?,
	align: Overlay.Align?,
	gap: number?,
	crossOffset: number?,
	tail: boolean?,
	maxWidth: number?,
	maxHeight: number?,
	modal: boolean?,
	cancelPolicy: ("dismiss" | "none")?,
	onDismiss: ((Overlay.PopoverDismissReason) -> ())?,
}
export type ToastOptions = {
	isPresented: Types.ValueBoolean?,
	onPresentedChange: ((boolean, Overlay.ToastDismissReason?) -> ())?,
	key: string?,
	priority: number?,
	duration: number?,
	readFloor: number?,
	reading: Types.Input<Overlay.ToastReading>?,
	position: ("top" | "bottom")?,
	width: ("fill" | "hug")?,
	fade: boolean?,
	onDismiss: ((Overlay.ToastDismissReason) -> ())?,
}
export type ToastSpec = ToastOptions & {
	message: Types.ValueString?,
	title: Types.ValueString?,
	text: Types.ValueString?,
	icon: string?,
	status: string?,
	severity: string?,
	edge: ("top" | "bottom")?,
	action: Overlay.ToastAction?,
	closeButton: boolean?,
}
export type ToastInput = ((ControlTypes.Controls) -> Instance) | string | ToastSpec
export type Toast = { id: number, dismiss: () -> boolean }
export type MountOptions = { parent: Instance?, name: string?, screen: { [string]: unknown }? }
export type App = {
	runtime: Types.Runtime,
	UI: ControlTypes.Controls,
	mount: (component: Component, target: (Instance | MountOptions)?) -> (() -> (), ScreenGui),
	sheet: () -> StyleSheet,
	specimen: (parent: Instance?) -> (() -> (), ScreenGui),
	refusal: (control: string, spec: unknown) -> string?,
	construct: (control: string, spec: unknown) -> Instance,
	controlNames: () -> { string },
	prewarm: (names: { string }) -> () -> (),
	presentAnchored: (
		component: (ControlTypes.Controls) -> Instance,
		options: AnchoredOptions
	) -> (() -> (), ScreenGui),
	presentToast: (component: ToastInput, options: ToastOptions?) -> Toast,
	dispose: () -> (),
}

return {}
