--!strict
local Effects = require("./effect_types")
local Engine = require("./engine_types")

type Forms = Engine.Forms<{
	FlashProps: Engine.Root<"FlashProps", Frame> & Engine.FrameFields & Effects.FlashOptions,
}>
export type FlashProps = index<Forms, "FlashProps">
export type FlashPropsInput = index<Forms, "FlashPropsInput">

return {}
