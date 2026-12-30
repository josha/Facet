--!strict
local Engine = require("./engine_types")
local ZoomTravel = require("./zoom_travel_types")

type Forms =
	Engine.Forms<{
		ZoomViewProps: Engine.Root<"ZoomViewProps", ScrollingFrame> & Engine.ScrollingFrameFields & ZoomTravel.ZoomViewOptions,
		TravelProps: Engine.Root<"TravelProps", Frame> & Engine.FrameFields & ZoomTravel.TravelOptions,
	}>
export type ZoomViewProps = index<Forms, "ZoomViewProps">
export type ZoomViewPropsInput = index<Forms, "ZoomViewPropsInput">
export type TravelProps = index<Forms, "TravelProps">
export type TravelPropsInput = index<Forms, "TravelPropsInput">

return {}
