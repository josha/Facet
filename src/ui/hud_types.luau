--!strict
local Shared = require("./types")
local Media = require("./media_types")
local Env = require("./environment_types")

export type TimerControls = { completed: Shared.ReadOnlyValue<boolean>? }
export type TimerOptions = {
	ref: ((TextLabel) -> ())?,
	deadline: Shared.ValueNumber?,
	start: Shared.ValueNumber?,
	now: (() -> number)?,
	hours: boolean?,
	textRole: Shared.Input<Media.TextRole>?,
	textAlign: Shared.Input<Media.TextAlign>?,
	direction: ("auto" | "ltr" | "rtl")?,
	onComplete: (() -> ())?,
	controls: TimerControls?,
}
export type TypewriterControls = {
	revealed: Shared.ReadOnlyValue<boolean>?,
	finish: (() -> ())?,
}
export type TypewriterOptions = {
	onRevealed: (() -> ())?,
	controls: TypewriterControls?,
}
export type WorldMarkerEdge = "clamp" | "hide"
export type WorldMarkerOptions = {
	anchor: Shared.ReadOnlyValue<Env.WorldAnchorPoint>,
	edge: Shared.Input<WorldMarkerEdge>?,
	margin: Shared.Input<Shared.Padding>?,
	arrow: Shared.Input<boolean>?,
}
export type StatFormat = "grouped" | "compact" | "integer" | "duration"
export type StatLayout = "stacked" | "inline"
export type StatTier = "primary" | "secondary"
export type StatValue =
	Shared.Input<number | string>
	| Shared.Value<number>
	| Shared.Value<string>
	| Shared.ReadOnlyValue<number>
	| Shared.ReadOnlyValue<string>
export type StatOptions = {
	value: StatValue,
	label: Shared.ValueString?,
	icon: string?,
	format: StatFormat?,
	decimals: number?,
	prefix: Shared.ValueString?,
	suffix: Shared.ValueString?,
	layout: StatLayout?,
	tier: StatTier?,
	surface: ("surface" | "panel" | "pane")?,
	status: Shared.Input<Media.Status?>?,
}

return {}
