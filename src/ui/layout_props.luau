--!strict
local Engine = require("./engine_types")
local Layout = require("./layout_types")

type Forms =
	Engine.Forms<{
		GroupProps: Engine.Root<"GroupProps", CanvasGroup> & Engine.CanvasGroupFields & Layout.GroupOptions,
		StackProps: Engine.Root<"StackProps", Frame> & Engine.FrameFields & Layout.StackOptions,
		ScreenProps: Engine.Root<"ScreenProps", Frame> & Engine.FrameFields & Layout.ScreenOptions,
		ZStackProps: Engine.Root<"ZStackProps", Frame> & Engine.FrameFields & Layout.ZStackOptions,
		ScrollViewProps: Engine.Root<"ScrollViewProps", ScrollingFrame> & Engine.ScrollingFrameFields & Layout.ScrollViewOptions,
		GridProps: Engine.Root<"GridProps", Frame> & Engine.FrameFields & Layout.GridOptions,
		AdaptiveStackProps: Engine.Root<"AdaptiveStackProps", Frame> & Engine.FrameFields & Layout.AdaptiveStackOptions,
		ViewThatFitsProps: Engine.Root<"ViewThatFitsProps", Frame> & Engine.FrameFields & Layout.ViewThatFitsOptions,
		ErrorBoundaryProps: Engine.Root<"ErrorBoundaryProps", Frame> & Engine.FrameFields & Layout.ErrorBoundaryOptions,
		DividerProps: Engine.Root<"DividerProps", Frame> & Engine.FrameFields & Layout.DividerOptions,
		SpacerProps: Engine.Root<"SpacerProps", Frame> & Engine.FrameFields & Layout.SpacerOptions,
		RegionProps: Engine.Root<"RegionProps", Frame> & Engine.FrameFields & Layout.RegionOptions,
		CompositionProps: Engine.Root<"CompositionProps", Frame> & Engine.FrameFields & Layout.CompositionOptions,
	}>
export type GroupProps = index<Forms, "GroupProps">
export type GroupPropsInput = index<Forms, "GroupPropsInput">
export type StackProps = index<Forms, "StackProps">
export type StackPropsInput = index<Forms, "StackPropsInput">
export type ScreenProps = index<Forms, "ScreenProps">
export type ScreenPropsInput = index<Forms, "ScreenPropsInput">
export type ZStackProps = index<Forms, "ZStackProps">
export type ZStackPropsInput = index<Forms, "ZStackPropsInput">
export type ScrollViewProps = index<Forms, "ScrollViewProps">
export type ScrollViewPropsInput = index<Forms, "ScrollViewPropsInput">
export type GridProps = index<Forms, "GridProps">
export type GridPropsInput = index<Forms, "GridPropsInput">
export type AdaptiveStackProps = index<Forms, "AdaptiveStackProps">
export type AdaptiveStackPropsInput = index<Forms, "AdaptiveStackPropsInput">
export type ViewThatFitsProps = index<Forms, "ViewThatFitsProps">
export type ViewThatFitsPropsInput = index<Forms, "ViewThatFitsPropsInput">
export type ErrorBoundaryProps = index<Forms, "ErrorBoundaryProps">
export type ErrorBoundaryPropsInput = index<Forms, "ErrorBoundaryPropsInput">
export type DividerProps = index<Forms, "DividerProps">
export type DividerPropsInput = index<Forms, "DividerPropsInput">
export type SpacerProps = index<Forms, "SpacerProps">
export type SpacerPropsInput = index<Forms, "SpacerPropsInput">
export type RegionProps = index<Forms, "RegionProps">
export type RegionPropsInput = index<Forms, "RegionPropsInput">
export type CompositionProps = index<Forms, "CompositionProps">
export type CompositionPropsInput = index<Forms, "CompositionPropsInput">

return {}
