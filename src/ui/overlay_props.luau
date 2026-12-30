--!strict
local Engine = require("./engine_types")
local Overlay = require("./overlay_types")

type Forms = Engine.Forms<{
	DialogSpec: Engine.Root<"DialogSpec", Frame> & Engine.FrameFields & Overlay.DialogOptions,
	PopoverSpec: Engine.Root<"PopoverSpec", Frame> & Engine.FrameFields & Overlay.PopoverOptions,
	NoticeSpec: Engine.Root<"NoticeSpec", Frame> & Engine.FrameFields & Overlay.NoticeOptions,
	NoticeSpecInput: { read actions: { read [number]: Overlay.Action }? },
	NavBarSpec: Engine.Root<"NavBarSpec", Frame> & Engine.FrameFields & Overlay.NavBarOptions,
	ToastSpec: Engine.Root<"ToastSpec", Frame> & Engine.FrameFields & Overlay.ToastOptions,
}>
export type DialogSpec = index<Forms, "DialogSpec">
export type DialogSpecInput = index<Forms, "DialogSpecInput">
export type PopoverSpec = index<Forms, "PopoverSpec">
export type PopoverSpecInput = index<Forms, "PopoverSpecInput">
export type NoticeSpec = index<Forms, "NoticeSpec">
export type NoticeSpecInput = index<Forms, "NoticeSpecInput">
export type NavBarSpec = index<Forms, "NavBarSpec">
export type NavBarSpecInput = index<Forms, "NavBarSpecInput">
export type ToastSpec = index<Forms, "ToastSpec">
export type ToastSpecInput = index<Forms, "ToastSpecInput">

return {}
