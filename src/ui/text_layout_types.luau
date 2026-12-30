--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local textMeasure = require("./text_measure")

export type Parts = { free: boolean?, height: ComposeTypes.ReadOnlyValue<number>? }

export type MeasuredLayout = {
	ctx: Shared.Context,
	label: TextLabel | TextButton,
	stable: boolean?,
	warm: boolean?,
	snapMode: Enum.AutomaticSize,
	snapSize: UDim2,
	wrapped: boolean?,
	styling: textMeasure.Style?,
	previousFace: Font?,
	previousSize: number?,
	pending: RBXScriptConnection?,
	floor: UISizeConstraint?,
	alive: boolean,
	refreshing: boolean?,
	textChanged: boolean?,
	framed: boolean?,
	revision: ComposeTypes.Value<number>?,
	revisionNumber: number?,
	box: Vector2,
	lastBounds: Vector2,
	bounds: ComposeTypes.Value<Vector2>?,
	sizeMoved: boolean?,
	boundsMoved: boolean?,
	sampledBounds: Vector2?,
	currentText: string,
	priorText: string?,
	cachedPadding: UIPadding?,
	staleAttempt: string?,
	clippedAttempt: string?,
	remeasure: (() -> ())?,
	floorApply: ((ComposeTypes.Use?) -> ())?,
	overridden: boolean?,
	wrappedText: Vector2?,
	wrappedBox: number?,
	wrappedInset: number?,
	rewidth: ((number) -> ())?,
	held: boolean?,
	wrappedUnit: (() -> ComposeTypes.ReadOnlyValue<number>)?,
	hasFloorHost: boolean?,
	kind: string?,
	scope: { dispose: () -> () }?,
	inner: { dispose: () -> () }?,
	parts: ComposeTypes.Value<Parts>?,
	unit: (() -> ComposeTypes.ReadOnlyValue<number>)?,
	floorOwner: ComposeTypes.Owner?,
}

return nil
