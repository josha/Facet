--!strict
local Engine = require("./engine_types")
local Hud = require("./hud_types")
local Media = require("./media_types")

type Forms = Engine.Forms<{
	TimerProps: Engine.Leaf<"TimerProps"> & Engine.TextLabelFields & Hud.TimerOptions,
	StatProps: Engine.Root<"StatProps", Frame> & Engine.FrameFields & Hud.StatOptions,
	WorldMarkerProps: Engine.Root<"WorldMarkerProps", Frame> & Engine.FrameFields & Hud.WorldMarkerOptions,
	TypewriterProps: Engine.Leaf<"TypewriterProps"> & Engine.TextLabelFields & Media.TextOptions & Hud.TypewriterOptions,
}>
export type TimerProps = index<Forms, "TimerProps">
export type TimerPropsInput = index<Forms, "TimerPropsInput">
export type StatProps = index<Forms, "StatProps">
export type StatPropsInput = index<Forms, "StatPropsInput">
export type WorldMarkerProps = index<Forms, "WorldMarkerProps">
export type WorldMarkerPropsInput = index<Forms, "WorldMarkerPropsInput">
export type TypewriterProps = index<Forms, "TypewriterProps">
export type TypewriterPropsInput = index<Forms, "TypewriterPropsInput">

return {}
