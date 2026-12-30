--!strict
local Content = require("./content_types")
local Engine = require("./engine_types")

type Forms = Engine.Forms<{
	PaginationSpec: Engine.Root<"PaginationSpec", Frame> & Engine.FrameFields & Content.PaginationOptions,
	StepIndicatorSpec: Engine.Root<"StepIndicatorSpec", Frame> & Engine.FrameFields & Content.StepIndicatorOptions,
	VoteSpec: Engine.Root<"VoteSpec", Frame> & Engine.FrameFields & Content.VoteOptions,
	CardSpec: Engine.Root<"CardSpec", Frame> & Engine.FrameFields & Content.CardOptions,
}>
export type PaginationSpec = index<Forms, "PaginationSpec">
export type PaginationSpecInput = index<Forms, "PaginationSpecInput">
export type StepIndicatorSpec = index<Forms, "StepIndicatorSpec">
export type StepIndicatorSpecInput = index<Forms, "StepIndicatorSpecInput">
export type VoteSpec = index<Forms, "VoteSpec">
export type VoteSpecInput = index<Forms, "VoteSpecInput">
export type CardSpec = index<Forms, "CardSpec">
export type CardSpecInput = index<Forms, "CardSpecInput">

return {}
