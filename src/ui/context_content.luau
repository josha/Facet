--!strict
local dataModel = require("./ambient")
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local Theme = require("./theme_types")
local standardIcons = require("./icons")
local iconStrokes = require("./icon_strokes")
local layoutKit = require("./layout_kit")
local sizeFloor = require("./size_floor")
local textMeasure = require("./text_measure")
local textChanges = require("./text_changes")
local support = require("./theme_support")
local NATIVE_KEYS = table.freeze({ "ref" })
local STYLED: ComposeTypes.ObserveOptions = { styled = true }

type Glyph = { read text: string?, read codepoint: number?, read font: (Font | Theme.FontSpec)? }
type Drawn = string | Glyph
type Parts = { free: boolean?, height: ComposeTypes.ReadOnlyValue<number>? }

type MeasuredLayout = {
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

local geometryQueue: { [MeasuredLayout]: number } = {}
local geometryStop: (() -> ())? = nil
local geometryFrame = 0

local refloor: (MeasuredLayout) -> ()
local checkStale: (MeasuredLayout) -> ()

local function markTextChanged(self: MeasuredLayout)
	if not self.textChanged then
		self.textChanged = true
		if self.hasFloorHost then
			refloor(self)
		end
	end
end

local function runFloor(self: MeasuredLayout)
	local applyFloor = self.floorApply
	if applyFloor ~= nil then
		applyFloor()
	end
end

local function setBounds(self: MeasuredLayout, glyph: Vector2)
	self.lastBounds = glyph
	local bounds = self.bounds
	if bounds ~= nil then
		bounds:set(glyph)
	end
end

local function isWrapped(self: MeasuredLayout): boolean
	if self.wrapped == nil then
		self.wrapped = self.label:GetStyled("TextWrapped") == true
	end
	return self.wrapped == true
end

local function textStyle(self: MeasuredLayout): textMeasure.Style
	local style = self.styling
	if style then
		return style
	end
	local label = self.label
	local face = assert(self.previousFace)
	local size = assert(self.previousSize)
	local wrapped = isWrapped(self)
	local truncate: Enum.TextTruncate = label:GetStyled("TextTruncate")
	local lineHeight: number = label:GetStyled("LineHeight")
	local rich = label.RichText
	local measured: textMeasure.Style = {
		face = face,
		size = size,
		rich = rich,
		wrapped = wrapped,
		truncate = truncate,
		lineHeight = lineHeight,
		key = `{face.Family}|{face.Weight.Name}|{face.Style.Name}|{size}|{rich}|{self.snapMode.Name}|{wrapped}|{truncate}|{lineHeight}`,
	}
	self.styling = measured
	return measured
end

local function measuredFloor(self: MeasuredLayout): boolean
	return self.ctx.config.services.TextService ~= nil and self.floor ~= nil
end

local function resize(
	label: TextLabel | TextButton,
	E: typeof(Enum),
	automatic: Enum.AutomaticSize,
	face: Font?,
	points: number?
)
	local resetFace, resetSize = face ~= nil and label.FontFace ~= face, points ~= nil and label.TextSize ~= points
	if face ~= nil and resetFace then
		label.FontFace = face
	end
	if points ~= nil and resetSize then
		label.TextSize = points
	end
	label.AutomaticSize = E.AutomaticSize.None
	label.AutomaticSize = automatic
	if resetFace then
		label:ResetPropertyToDefault("FontFace")
	end
	if resetSize then
		label:ResetPropertyToDefault("TextSize")
	end
end

local function reflow(self: MeasuredLayout, metrics: boolean?)
	local automatic = self.snapMode
	local E = self.ctx.types.Enum
	if automatic ~= E.AutomaticSize.None and not self.held then
		self.refreshing = true
		local style = textStyle(self)
		if metrics then
			resize(self.label, E, automatic, style.face, style.size)
		else
			resize(self.label, E, automatic)
		end
		self.refreshing = false
	end
end

local function deferReflow(self: MeasuredLayout)
	local frames = self.ctx.config.services.RunService
	if
		self.pending == nil
		and frames
		and self.alive
		and not self.refreshing
		and self.snapMode ~= self.ctx.types.Enum.AutomaticSize.None
	then
		local function nextFrame()
			local connection = self.pending
			if connection then
				connection:Disconnect()
				self.pending = nil
			end
			reflow(self, true)
		end
		self.pending = if frames.PreRender
			then frames.PreRender:Connect(nextFrame)
			else frames.Heartbeat:Connect(nextFrame)
	end
end

local function refreshMetrics(self: MeasuredLayout, knownFace: Font?, knownPoints: number?)
	local label = self.label
	local face: Font = knownFace or label:GetStyled("FontFace")
	local points: number = knownPoints or label:GetStyled("TextSize")
	local changed = self.previousFace ~= nil or self.previousSize ~= nil
	local faceMoved, sizeMoved = face ~= self.previousFace, points ~= self.previousSize
	self.previousFace, self.previousSize = face, points
	if self.alive and (face ~= label.FontFace or points ~= label.TextSize) then
		markTextChanged(self)
	end
	if self.alive and changed and (faceMoved or sizeMoved) then
		if (faceMoved and face ~= label.FontFace) or (sizeMoved and points ~= label.TextSize) then
			reflow(self)
		end
		deferReflow(self)
	end
end

local function ensureRevision(self: MeasuredLayout): ComposeTypes.Value<number>
	local cell = self.revision
	if cell ~= nil then
		return cell
	end
	local created = self.ctx.Compose.cell(self.revisionNumber or 0)
	self.revision = created
	return created
end

local function ensureBounds(self: MeasuredLayout): ComposeTypes.Value<Vector2>
	local cell = self.bounds
	if cell ~= nil then
		return cell
	end
	local created = self.ctx.Compose.cell(self.lastBounds)
	self.bounds = created
	return created
end

local function sampleGeometry(self: MeasuredLayout)
	if self.alive then
		local label = self.label
		if self.sizeMoved then
			self.box = label.AbsoluteSize
		end
		if self.boundsMoved then
			self.sampledBounds = label.TextBounds
		end
		self.sizeMoved, self.boundsMoved = false, false
	end
end

local function applyGeometry(self: MeasuredLayout)
	if self.alive then
		local glyph = self.sampledBounds
		self.sampledBounds = nil
		if glyph then
			setBounds(self, glyph)
		end
		if self.warm then
			markTextChanged(self)
		end
		checkStale(self)
	end
end

local function flushGeometry()
	geometryFrame += 1
	local settled: { MeasuredLayout } = {}
	for entry, frame in geometryQueue do
		if frame < geometryFrame - 1 then
			table.insert(settled, entry)
		end
	end
	for _, entry in settled do
		geometryQueue[entry] = nil
		sampleGeometry(entry)
	end
	for _, entry in settled do
		applyGeometry(entry)
	end
	if next(geometryQueue) == nil and geometryStop then
		local stop = geometryStop
		geometryStop = nil
		stop()
	end
end

local function geometryChanged(self: MeasuredLayout, property: string)
	local frames = self.ctx.runtime.host.frames
	if not self.framed or frames == nil then
		if property == "AbsoluteSize" then
			self.box = self.label.AbsoluteSize
		else
			setBounds(self, self.label.TextBounds)
		end
		if self.warm then
			markTextChanged(self)
		end
		checkStale(self)
		return
	end
	if property == "AbsoluteSize" then
		self.sizeMoved = true
	else
		self.boundsMoved = true
	end
	geometryQueue[self] = geometryFrame
	if geometryStop == nil then
		geometryStop = frames.onFrame(flushGeometry)
	end
end

local function invalidate(self: MeasuredLayout, metrics: boolean?, knownFace: Font?, knownPoints: number?)
	if not self.refreshing then
		self.styling, self.wrapped = nil, nil
		if metrics == true then
			refreshMetrics(self, knownFace, knownPoints)
		end
		local nextRevision = (self.revisionNumber or 0) + 1
		self.revisionNumber = nextRevision
		local revision = self.revision
		if revision ~= nil then
			revision:set(nextRevision)
		end
		if self.hasFloorHost then
			refloor(self)
		end
		runFloor(self)
		checkStale(self)
	end
end

local function styleChanged(self: MeasuredLayout)
	if self.refreshing then
		return
	end
	local label = self.label
	local face: Font = label:GetStyled("FontFace")
	local points: number = label:GetStyled("TextSize")
	local prior = self.styling
	if
		prior ~= nil
		and face == self.previousFace
		and points == self.previousSize
		and self.wrapped == nil
		and label:GetStyled("TextWrapped") == prior.wrapped
		and label:GetStyled("TextTruncate") == prior.truncate
		and label:GetStyled("LineHeight") == prior.lineHeight
		and label:GetStyled("RichText") == prior.rich
	then
		return
	end
	invalidate(self, true, face, points)
end

local function handleChanged(self: MeasuredLayout, property: string)
	if property == "Text" then
		local label = self.label
		self.priorText, self.currentText = self.currentText, label.Text
		markTextChanged(self)
		runFloor(self)
		if not measuredFloor(self) and self.previousSize ~= nil and label.TextSize ~= self.previousSize then
			deferReflow(self)
		end
	elseif property == "AbsoluteSize" or property == "TextBounds" then
		geometryChanged(self, property)
	elseif property == "FontFace" or property == "TextSize" then
		styleChanged(self)
	elseif property == "AutomaticSize" then
		if
			not self.refreshing
			and not (self.held and self.label.AutomaticSize == self.ctx.types.Enum.AutomaticSize.None)
		then
			self.held = nil
			self.snapMode = self.label.AutomaticSize
			invalidate(self)
		end
	elseif property == "Size" then
		self.snapSize = self.label.Size
		invalidate(self)
	elseif
		property == "TextWrapped"
		or property == "TextTruncate"
		or property == "LineHeight"
		or property == "RichText"
	then
		invalidate(self)
	end
end

local function flexed(self: MeasuredLayout): boolean
	local parent = self.label.Parent
	local layout = if parent then parent:FindFirstChildWhichIsA("UIListLayout") else nil
	local flex = self.label:FindFirstChildWhichIsA("UIFlexItem")
	return layout ~= nil
		and flex ~= nil
		and layout.FillDirection == self.ctx.types.Enum.FillDirection.Horizontal
		and flex.FlexMode ~= self.ctx.types.Enum.UIFlexMode.None
end

local function whole(self: MeasuredLayout): boolean
	local E = self.ctx.types.Enum
	return self.snapMode == E.AutomaticSize.Y and textStyle(self).truncate == E.TextTruncate.None
end

local function holds(self: MeasuredLayout): boolean
	return whole(self) and flexed(self)
end

local function miswrapped(self: MeasuredLayout): boolean
	local expected, unit = self.wrappedText, self.wrappedUnit
	if expected == nil or unit == nil or not whole(self) then
		return false
	end
	local glyph = self.label.TextBounds
	local scale, slack = unit():peek(), textStyle(self).size / 2
	local seen, tall = glyph / scale, self.label.AbsoluteSize.Y / scale
	if tall - (self.wrappedBox or tall) > slack then
		return true
	end
	return flexed(self)
		or (glyph.Y > 0 and (math.abs(seen.Y - expected.Y) > slack or math.abs(seen.X - expected.X) > slack))
end

local function floorOf(self: MeasuredLayout, height: number): number
	return if self.held then height else math.max(0, height - (self.wrappedInset or 0))
end

local function holdHeight(self: MeasuredLayout, held: boolean)
	if (self.held == true) == held then
		return
	end
	local E = self.ctx.types.Enum
	self.held = held
	self.refreshing = true
	runFloor(self)
	self.label.AutomaticSize = if held then E.AutomaticSize.None else self.snapMode
	self.refreshing = false
end

checkStale = function(self: MeasuredLayout)
	local glyph, mode, box = self.lastBounds, self.snapMode, self.box
	local E = self.ctx.types.Enum
	local freeX = mode == E.AutomaticSize.X or mode == E.AutomaticSize.XY
	local freeY = mode == E.AutomaticSize.Y or mode == E.AutomaticSize.XY
	local measured = measuredFloor(self)
	local label = self.label
	local remeasure = self.remeasure
	if remeasure and self.kind == "free" and freeX and glyph.X > 0 and not label.TextFits then
		local attempt = `{glyph.X},{textStyle(self).key},{self.currentText}`
		if attempt ~= self.clippedAttempt then
			self.clippedAttempt = attempt
			remeasure()
		end
	end
	if self.wrappedText ~= nil and miswrapped(self) then
		holdHeight(self, true)
		return
	end
	local stale = (measured or self.ctx.config.services.TextService ~= nil)
		and freeX
		and glyph.X > 0
		and glyph.Y > 0
		and glyph.X <= box.X
		and glyph.Y <= box.Y
		and not label.TextFits
	if
		box.X > 0
		and box.Y > 0
		and (stale or (not measured and ((freeX and glyph.X > box.X) or (freeY and glyph.Y > box.Y))))
	then
		local attempt = `{box.X},{box.Y},{glyph.X},{glyph.Y},{mode.Value},{label.Text}`
		if attempt == self.staleAttempt then
			return
		end
		self.staleAttempt = attempt
		if not measured and self.ctx.config.services.TextService ~= nil then
			markTextChanged(self)
		end
		deferReflow(self)
	end
end

local settling: { [MeasuredLayout]: boolean } = {}
local settlePending, settleRunning = false, false

local function settleWrapped()
	local widths: { [MeasuredLayout]: number } = {}
	for entry in settling do
		if entry.alive then
			widths[entry] = entry.label.AbsoluteSize.X
		end
	end
	table.clear(settling)
	settlePending, settleRunning = false, true
	for entry, width in widths do
		local rewidth = entry.rewidth
		if rewidth then
			rewidth(width)
		end
	end
	settleRunning = false
	local wrong: { MeasuredLayout } = {}
	for entry in widths do
		if entry.alive and miswrapped(entry) then
			table.insert(wrong, entry)
		end
	end
	for _, entry in wrong do
		holdHeight(entry, true)
	end
end

local function settleLater(self: MeasuredLayout)
	if settleRunning then
		return
	end
	settling[self] = true
	if task == nil then
		settleWrapped()
	elseif not settlePending then
		settlePending = true
		task.defer(settleWrapped)
	end
end

local function buildWrapped(
	self: MeasuredLayout,
	wrappedHeight: ComposeTypes.Value<number>,
	unit: () -> ComposeTypes.ReadOnlyValue<number>
)
	local ctx, label = self.ctx, self.label
	local Compose, runtime, E = ctx.Compose, ctx.runtime, ctx.types.Enum
	local services = ctx.config.services
	local serial, last = 0, ""
	local active = true
	local release: (() -> ())? = nil
	local prepare = textMeasure.prepare(ctx)
	local function finish()
		if release then
			release()
			release = nil
		end
	end
	local function clear()
		serial += 1
		last = ""
		wrappedHeight:set(0)
		self.wrappedText = nil
		runFloor(self)
		holdHeight(self, false)
		finish()
	end
	local words = runtime.observe(label, "Text", if self.framed then { frame = true } else nil)
	local wrappedSize = runtime.observe(label, "AbsoluteSize", if self.framed then { frame = true } else nil)
	local seen, wanted = 0, false
	Compose.cleanup(function()
		active = false
		self.rewidth = nil
		settling[self] = nil
		finish()
	end)
	local function run(width: number, text: string)
		seen = width
		local wide = width / unit():peek()
		local padding = label:FindFirstChildWhichIsA("UIPadding")
		if padding then
			local left: UDim = padding:GetStyled("PaddingLeft")
			local right: UDim = padding:GetStyled("PaddingRight")
			wide -= left.Offset + right.Offset + wide * (left.Scale + right.Scale)
		end
		local style = textStyle(self)
		local font, points, spacing = style.face, style.size, style.lineHeight
		if wide <= 0 or text == "" then
			clear()
			return
		end
		local key = `{wide}|{text}|{points}|{spacing}|{font.Family}|{font.Weight.Name}|{font.Style.Name}`
		if key == last then
			return
		end
		last = key
		serial += 1
		local ticket = serial
		finish()
		release = textMeasure.hold(label)
		local request, recycle = prepare(text, style.rich, font, points, wide)
		local service = assert(services.TextService)
		local function measure()
			local ok, measured = pcall(function()
				return service:GetTextBoundsAsync(request)
			end)
			recycle()
			if ok and active and self.alive and ticket == serial and measured.Y > 0 then
				local lineCount = math.max(1, math.round(measured.Y / points))
				local inset = label:FindFirstChildWhichIsA("UIPadding")
				local vertical = 0
				if inset then
					local top: UDim = inset:GetStyled("PaddingTop")
					local bottom: UDim = inset:GetStyled("PaddingBottom")
					vertical = top.Offset + bottom.Offset
				end
				local height = measured.Y + math.ceil((lineCount - 1) * points * (math.max(spacing, 1) - 1)) + vertical
				local shrinking = height < wrappedHeight:peek()
				self.wrappedText = ctx.types.Vector2.new(measured.X, height - vertical)
				self.wrappedBox, self.wrappedInset = height, vertical
				wrappedHeight:set(height)
				self.wrappedUnit = unit
				runFloor(self)
				if shrinking and self.held then
					holdHeight(self, false)
					deferReflow(self)
				elseif if self.framed then holds(self) else miswrapped(self) then
					holdHeight(self, true)
				elseif shrinking then
					deferReflow(self)
				end
				if self.framed then
					settleLater(self)
				end
			end
			if ticket == serial then
				finish()
			end
		end
		if task and task.spawn then
			task.spawn(measure)
		else
			measure()
		end
	end
	self.rewidth = function(width: number)
		local text = words:peek()
		if type(text) == "string" and wanted then
			run(if width > 0 then width else seen, text)
		end
	end
	Compose.watch(function(use: ComposeTypes.Use)
		use(ensureRevision(self))
		local mode = self.snapMode
		if not isWrapped(self) or not (mode == E.AutomaticSize.Y or mode == E.AutomaticSize.XY) then
			wanted = false
			clear()
			return
		end
		local size = use(wrappedSize)
		assert(typeof(size) == "Vector2")
		use(unit())
		local text = use(words)
		assert(type(text) == "string")
		seen = size.X
		wanted = true
		if self.framed then
			settleLater(self)
		else
			run(size.X, text)
		end
	end)
end

local function buildFloor(
	self: MeasuredLayout,
	parts: ComposeTypes.ReadOnlyValue<Parts>,
	unitOf: (() -> ComposeTypes.ReadOnlyValue<number>) -> ()
)
	local ctx, label = self.ctx, self.label
	local Compose, types, Host = ctx.Compose, ctx.types, ctx.Host
	local E, services = types.Enum, ctx.config.services
	local unitProbe: ComposeTypes.ReadOnlyValue<number>? = nil
	local makeProbe = Compose.bindOwner(function()
		unitProbe = ctx.layoutUnit(label, "TextBoundsUnit")
	end)
	local function unit(): ComposeTypes.ReadOnlyValue<number>
		if unitProbe == nil then
			makeProbe()
		end
		return assert(unitProbe)
	end
	unitOf(unit)
	local read = if services.TextService
		then textMeasure.inline(ctx, label, self.stable, function()
			return textStyle(self)
		end, function()
			runFloor(self)
		end)
		else nil
	if read and self.stable and self.priorText ~= nil and self.priorText ~= self.currentText then
		read(self.priorText)
	end
	local constraint = Host.UISizeConstraint "TextBoundsFloor" {}
	local appliedMinimum, appliedMaximum = constraint.MinSize, constraint.MaxSize
	local lowX, lowY, highX, highY = appliedMinimum.X, appliedMinimum.Y, appliedMaximum.X, appliedMaximum.Y
	local appliedBounds: Vector2?, appliedRevision = nil, -1
	local widest, tallest, metrics = 0, 0, ""
	local previousText, updated = self.currentText, false
	local previousLength = utf8.len(previousText) or #previousText
	local lastX, lastY = 0, 0
	local insetX, insetY, shareX, shareY = 0, 0, 1, 1
	local AUTO_X, AUTO_Y, AUTO_XY = E.AutomaticSize.X, E.AutomaticSize.Y, E.AutomaticSize.XY
	local TRUNCATE_NONE = E.TextTruncate.None
	local sizeSeen: UDim2? = nil
	local offsetX: number?, offsetY: number? = nil, nil
	local modeSeen: Enum.AutomaticSize? = nil
	local modeX, modeY = false, false
	local function readInsets()
		insetX, insetY, shareX, shareY = 0, 0, 1, 1
		local padding = self.cachedPadding
		local host: Instance = label
		if padding ~= nil and padding.Parent ~= host then
			padding = label:FindFirstChildWhichIsA("UIPadding")
			self.cachedPadding = padding
		end
		if padding then
			local left: UDim = padding:GetStyled("PaddingLeft")
			local right: UDim = padding:GetStyled("PaddingRight")
			local top: UDim = padding:GetStyled("PaddingTop")
			local bottom: UDim = padding:GetStyled("PaddingBottom")
			insetX, insetY = left.Offset + right.Offset, top.Offset + bottom.Offset
			shareX = math.max(1 - left.Scale - right.Scale, 0.000001)
			shareY = math.max(1 - top.Scale - bottom.Scale, 0.000001)
		end
	end
	local function apply(use: ComposeTypes.Use?)
		if use then
			use(ensureRevision(self))
		end
		local freePart: boolean?
		local wrappedHeight: ComposeTypes.ReadOnlyValue<number>?
		if use == nil and self.kind == "free" then
			freePart = true
		else
			local current = (if use then use(parts) else parts:peek())
			freePart, wrappedHeight = current.free, current.height
		end
		if freePart == nil and wrappedHeight == nil then
			return
		end
		local currentText = self.currentText
		local nativeBounds = if read and freePart then read(currentText) else nil
		local mode, authoredSize = self.snapMode, self.snapSize
		local measured = nativeBounds or (if use then use(ensureBounds(self)) else self.lastBounds)
		local rev = self.revisionNumber or 0
		if nativeBounds and rawequal(measured, appliedBounds) and rev == appliedRevision then
			return
		end
		if self.cachedPadding ~= nil or appliedRevision ~= rev then
			readInsets()
		end
		appliedBounds, appliedRevision = nativeBounds, rev
		local scale = if nativeBounds then 1 else (if use then use(unit()) else unit():peek())
		local measuredX, measuredY = measured.X, measured.Y
		local glyphX, glyphY = measuredX / scale, measuredY / scale
		local style = self.styling or textStyle(self)
		local free = not style.wrapped and style.truncate == TRUNCATE_NONE
		if not rawequal(mode, modeSeen) then
			modeSeen = mode
			modeX, modeY = mode == AUTO_X or mode == AUTO_XY, mode == AUTO_Y or mode == AUTO_XY
		end
		local freeX, freeY = modeX and free, modeY and free
		freeY = freeY and (nativeBounds == nil or style.lineHeight == 1)
		local known = glyphX < math.huge
		freeX, freeY = freeX and known, freeY and known
		local x, y =
			if nativeBounds then glyphX else math.ceil(glyphX), if nativeBounds then glyphY else math.ceil(glyphY)
		if self.stable and nativeBounds == nil then
			local key = style.key
			if key ~= metrics then
				widest, tallest, metrics = 0, 0, key
				lastX, lastY = 0, 0
				updated = false
			end
			if previousText ~= currentText then
				local length = utf8.len(currentText) or #currentText
				if length == previousLength then
					widest, tallest = math.max(widest, lastX), math.max(tallest, lastY)
				else
					widest, tallest = 0, 0
				end
				previousText, previousLength, updated = currentText, length, true
			end
			if not updated then
				widest, tallest = 0, 0
			end
			lastX, lastY = x, y
			if freeX then
				x = math.max(widest, x)
			end
			if freeY then
				y = math.max(tallest, y)
			end
		end
		x, y = (x + insetX) / shareX, (y + insetY) / shareY
		if sizeSeen ~= authoredSize then
			local width, height = authoredSize.X, authoredSize.Y
			sizeSeen = authoredSize
			offsetX = if width.Scale == 0 then width.Offset else nil
			offsetY = if height.Scale == 0 then height.Offset else nil
		end
		local maximumX = if freeX and glyphX > 0 and offsetX ~= nil then math.max(x, offsetX) else math.huge
		local maximumY = if freeY and glyphY > 0 and offsetY ~= nil then math.max(y, offsetY) else math.huge
		local minimumX = if freeX then x else 0
		local minimumY = if freeY
			then y
			elseif wrappedHeight then floorOf(self, if use then use(wrappedHeight) else wrappedHeight:peek())
			else 0
		local sameHigh = highX == maximumX and highY == maximumY
		local maximum = if sameHigh
			then appliedMaximum
			elseif maximumX == measuredX and maximumY == measuredY then measured
			else types.Vector2.new(maximumX, maximumY)
		local sameLow = lowX == minimumX and lowY == minimumY
		local minimum = if sameLow
			then appliedMinimum
			elseif maximumX == minimumX and maximumY == minimumY then maximum
			elseif minimumX == measuredX and minimumY == measuredY then measured
			else types.Vector2.new(minimumX, minimumY)
		if maximumX >= lowX and maximumY >= lowY then
			if not sameHigh then
				constraint.MaxSize = maximum
			end
			if not sameLow then
				constraint.MinSize = minimum
			end
		else
			constraint.MinSize = minimum
			if not sameHigh then
				constraint.MaxSize = maximum
			end
		end
		appliedMinimum, appliedMaximum = minimum, maximum
		lowX, lowY, highX, highY = minimumX, minimumY, maximumX, maximumY
	end
	if services.TextService then
		self.floorApply = apply
		self.remeasure = function()
			if read then
				read(self.currentText, true)
				apply(nil)
			end
		end
		Compose.cleanup(function()
			self.floorApply, self.remeasure = nil, nil
		end)
		apply(nil)
	else
		Compose.watch(apply)
	end
	self.floor = constraint
	constraint.Parent = label
	Compose.cleanup(function()
		if self.floor == constraint then
			self.floor = nil
		end
		constraint:Destroy()
	end)
end

local function buildBorrowed(self: MeasuredLayout, height: ComposeTypes.Value<number>)
	local ctx, label = self.ctx, self.label
	local floor = sizeFloor.of(label, ctx.Compose.cell)
	local unit = ctx.layoutUnit(label, "TextBoundsUnit")
	self.floorApply = function()
		floor.y:set(floorOf(self, height:peek()))
	end
	ctx.Compose.cleanup(function()
		self.floorApply = nil
		floor.y:set(0)
	end)
	buildWrapped(self, height, function()
		return unit
	end)
end

local function ownFloor(self: MeasuredLayout, body: (ComposeTypes.Owner) -> ()): ComposeTypes.RootScope
	local Compose, runtime = self.ctx.Compose, self.ctx.runtime
	local owner = self.floorOwner
	if owner ~= nil then
		return Compose.withOwner(owner, function(): ComposeTypes.RootScope
			return Compose.createRootOwner(body, runtime.reactor)
		end)
	end
	return Compose.createRootOwner(body, runtime.reactor)
end

local function releaseFloor(self: MeasuredLayout)
	local measuring, current = self.inner, self.scope
	self.inner, self.scope = nil, nil
	if measuring then
		measuring.dispose()
	end
	if current then
		current.dispose()
	end
end

refloor = function(self: MeasuredLayout)
	local next: string? = nil
	local borrowed = self.overridden == true and self.label:FindFirstChild("TargetFloor") ~= nil
	if self.alive and (borrowed or not self.overridden) then
		local E = self.ctx.types.Enum
		local measuring = self.ctx.config.services.TextService ~= nil
		local mode = self.snapMode
		local freeX = mode == E.AutomaticSize.X or mode == E.AutomaticSize.XY
		local freeY = mode == E.AutomaticSize.Y or mode == E.AutomaticSize.XY
		local retained = self.floor ~= nil and mode == E.AutomaticSize.None
		if measuring and isWrapped(self) and (freeY or retained) then
			next = if borrowed then "borrowed" else "wrapped"
		elseif
			not borrowed
			and (self.textChanged or not measuring)
			and (freeX or (freeY and self.snapSize.X.Scale == 0) or retained)
			and not isWrapped(self)
			and textStyle(self).truncate == E.TextTruncate.None
		then
			next = "free"
		end
	end
	if next == self.kind then
		return
	end
	local borrowing = self.kind == "borrowed" or next == "borrowed"
	self.kind = next
	if next == nil or borrowing then
		releaseFloor(self)
		local parts = self.parts
		if parts ~= nil then
			parts:set({})
		end
		if next == nil then
			return
		end
	end
	if next == "borrowed" then
		self.scope = ownFloor(self, function()
			buildBorrowed(self, self.ctx.Compose.cell(0))
		end)
		return
	end
	if self.inner then
		local measuring = self.inner
		self.inner = nil
		measuring.dispose()
	end
	local Compose = self.ctx.Compose
	local partsCell = self.parts
	if partsCell == nil then
		local initial: Parts = if next == "free" then { free = true } else {}
		partsCell = Compose.cell(initial)
		self.parts = partsCell
	end
	local heldParts: ComposeTypes.Value<Parts> = assert(partsCell)
	if self.scope == nil then
		heldParts:set(if next == "free" then { free = true } else {})
		self.scope = ownFloor(self, function()
			buildFloor(self, heldParts, function(probe: () -> ComposeTypes.ReadOnlyValue<number>)
				self.unit = probe
			end)
		end)
	end
	if next == "wrapped" then
		self.inner = ownFloor(self, function()
			local height = Compose.cell(0)
			buildWrapped(self, height, assert(self.unit))
			heldParts:set({ height = height })
			runFloor(self)
		end)
	elseif not heldParts:peek().free then
		heldParts:set({ free = true })
		runFloor(self)
	end
end

local function attachMeasuredLayout(
	ctx: Shared.Context,
	label: TextLabel | TextButton,
	stable: boolean?,
	watchPadding: boolean?,
	lazy: boolean?,
	warm: boolean?,
	priorText: string?,
	previousFace: Font?,
	previousSize: number?
)
	local Compose, runtime = ctx.Compose, ctx.runtime
	local framed = ctx.config.services.RunService ~= nil and dataModel() ~= nil
	local currentText = label.Text
	local limit = label:FindFirstChildWhichIsA("UISizeConstraint")
	local borrows = limit ~= nil and limit.Name == "TargetFloor"
	local hasFloorHost = limit == nil or borrows
	local self: MeasuredLayout = {
		ctx = ctx,
		label = label,
		snapMode = label.AutomaticSize,
		snapSize = label.Size,
		alive = true,
		box = label.AbsoluteSize,
		lastBounds = label.TextBounds,
		currentText = currentText,
	}
	if stable then
		self.stable = true
	end
	if warm then
		self.warm = true
	end
	if previousFace ~= nil then
		self.previousFace = previousFace
	end
	if previousSize ~= nil then
		self.previousSize = previousSize
	end
	if (not lazy) or (warm == true and not framed) then
		self.textChanged = true
	end
	if framed then
		self.framed = true
	end
	if priorText ~= nil and priorText ~= currentText then
		self.priorText = priorText
	end
	local initialPadding = label:FindFirstChildWhichIsA("UIPadding")
	if initialPadding ~= nil then
		self.cachedPadding = initialPadding
	end
	if hasFloorHost then
		self.hasFloorHost = true
		self.overridden = borrows
		self.floorOwner = Compose.currentOwner()
	end
	local styled = label.StyledPropertiesChanged:Connect(function()
		styleChanged(self)
	end)
	local changed = textChanges(ctx, label, function(property: string)
		handleChanged(self, property)
	end)
	refreshMetrics(self)
	if watchPadding then
		local function invalidatePadding()
			invalidate(self)
		end
		local function observePadding(child: Instance)
			if child:IsA("UIPadding") then
				self.cachedPadding = child
				runtime.connect(child, "StyledPropertiesChanged", invalidatePadding)
				runtime.connect(child, "Changed", invalidatePadding)
				invalidate(self)
			end
		end
		for _, child in label:GetChildren() do
			observePadding(child)
		end
		runtime.connect(label, "ChildAdded", observePadding)
		runtime.connect(label, "ChildRemoved", function(child: Instance)
			if child:IsA("UIPadding") then
				if self.cachedPadding == child then
					self.cachedPadding = nil
				end
				invalidate(self)
			end
		end)
	end
	checkStale(self)
	local added: RBXScriptConnection? = nil
	local removed: RBXScriptConnection? = nil
	if hasFloorHost then
		added = label.ChildAdded:Connect(function(child: Instance)
			if child:IsA("UIPadding") then
				self.cachedPadding = child
			elseif child ~= self.floor and child:IsA("UISizeConstraint") and not self.overridden then
				self.overridden = true
				refloor(self)
				removed = removed
					or label.ChildRemoved:Connect(function(gone: Instance)
						if gone:IsA("UISizeConstraint") and label:FindFirstChildWhichIsA("UISizeConstraint") == nil then
							self.overridden = false
							refloor(self)
						end
					end)
			end
		end)
		refloor(self)
	end
	Compose.cleanup(function()
		self.alive = false
		geometryQueue[self] = nil
		styled:Disconnect()
		changed()
		if added then
			added:Disconnect()
			if removed then
				removed:Disconnect()
			end
			releaseFloor(self)
		end
		local pending = self.pending
		if pending then
			pending:Disconnect()
			self.pending = nil
		end
	end)
end

local function needsMeasurement(ctx: Shared.Context, label: TextLabel | TextButton): boolean
	local mode, size = label.AutomaticSize, label.Size
	local E = ctx.types.Enum
	if mode == E.AutomaticSize.None then
		return false
	end
	return mode ~= E.AutomaticSize.Y or size.X.Scale == 0 or label:GetStyled("TextWrapped") == true
end

local function isLazyOverflow(label: TextLabel | TextButton, E: typeof(Enum)): boolean
	local mode, glyph, box = label.AutomaticSize, label.TextBounds, label.AbsoluteSize
	local freeX = mode == E.AutomaticSize.X or mode == E.AutomaticSize.XY
	local freeY = mode == E.AutomaticSize.Y or mode == E.AutomaticSize.XY
	local stale = freeX and glyph.X > 0 and glyph.Y > 0 and glyph.X <= box.X and glyph.Y <= box.Y and not label.TextFits
	return box.X > 0 and box.Y > 0 and (stale or (freeX and glyph.X > box.X) or (freeY and glyph.Y > box.Y))
end

local function attachLayout(
	ctx: Shared.Context,
	label: TextLabel | TextButton,
	stable: boolean?,
	watchPadding: boolean?,
	lazy: boolean?,
	warm: boolean?
)
	if not needsMeasurement(ctx, label) then
		local E = ctx.types.Enum
		local owner = ctx.Compose.currentOwner()
		local function reattach()
			if owner ~= nil then
				ctx.Compose.withOwner(owner, function()
					attachLayout(ctx, label, stable, watchPadding, lazy, warm)
				end)
			else
				attachLayout(ctx, label, stable, watchPadding, lazy, warm)
			end
		end
		if label.AutomaticSize == E.AutomaticSize.None then
			local connection: RBXScriptConnection? = nil
			local held: { detach: (() -> ())? } = { detach = nil }
			local function releaseNone()
				if connection ~= nil then
					connection:Disconnect()
					connection = nil
				end
			end
			connection = label:GetPropertyChangedSignal("AutomaticSize"):Connect(function()
				if label.AutomaticSize ~= E.AutomaticSize.None then
					releaseNone()
					local stop = held.detach
					if stop ~= nil then
						held.detach = nil
						stop()
					end
					reattach()
				end
			end)
			held.detach = ctx.Compose.cleanup(releaseNone)
			return
		end
		local face: Font = label:GetStyled("FontFace")
		local points: number = label:GetStyled("TextSize")
		local pending: RBXScriptConnection? = nil
		local refreshing, alive = false, true
		local function clearPending()
			if pending then
				pending:Disconnect()
				pending = nil
			end
		end
		local function reflow(metrics: boolean?)
			local mode = label.AutomaticSize
			if not alive or refreshing or mode == E.AutomaticSize.None then
				return
			end
			refreshing = true
			if metrics then
				resize(label, E, mode, face, points)
			else
				resize(label, E, mode)
			end
			refreshing = false
		end
		local function refreshMetrics()
			local nextFace: Font = label:GetStyled("FontFace")
			local nextSize: number = label:GetStyled("TextSize")
			local faceMoved, sizeMoved = face ~= nextFace, points ~= nextSize
			face, points = nextFace, nextSize
			if not (faceMoved or sizeMoved) or label.AutomaticSize == E.AutomaticSize.None then
				return
			end
			if (faceMoved and face ~= label.FontFace) or (sizeMoved and points ~= label.TextSize) then
				reflow()
			end
			local frames = ctx.config.services.RunService
			if pending == nil and frames then
				local function apply()
					clearPending()
					reflow(true)
				end
				pending = if frames.PreRender then frames.PreRender:Connect(apply) else frames.Heartbeat:Connect(apply)
			end
		end
		local stop: (() -> ())? = nil
		stop = textChanges(ctx, label, function(property: string)
			if refreshing then
				return
			end
			if property == "FontFace" or property == "TextSize" then
				refreshMetrics()
			end
			if
				(property == "AutomaticSize" or property == "Size" or property == "TextWrapped")
				and needsMeasurement(ctx, label)
			then
				clearPending()
				local detach = stop
				stop = nil
				if detach then
					detach()
				end
				reattach()
			end
		end, function()
			alive = false
			clearPending()
		end)
		return
	end
	if lazy and not warm and ctx.config.services.TextService and label:GetStyled("TextWrapped") ~= true then
		local face: Font = label:GetStyled("FontFace")
		local size: number = label:GetStyled("TextSize")
		if face == label.FontFace and size == label.TextSize then
			local Compose, E = ctx.Compose, ctx.types.Enum
			local owner = assert(Compose.currentOwner())
			local text = label.Text
			local changed: (() -> ())?, styled: RBXScriptConnection?
			local checking = false
			local function release()
				if changed then
					changed()
					changed = nil
				end
				if styled then
					styled:Disconnect()
					styled = nil
				end
			end
			local function start(...: string)
				local property: string? = ...
				if checking then
					return
				end
				if property == nil then
					if
						label:GetStyled("TextWrapped") ~= true
						and label:GetStyled("FontFace") == face
						and label:GetStyled("TextSize") == size
					then
						return
					end
				elseif
					property == "AbsoluteSize"
					or property == "TextBounds"
					or property == "AutomaticSize"
					or property == "Size"
				then
					checking = true
					local overflow = isLazyOverflow(label, E)
					checking = false
					if not overflow and label:GetStyled("TextWrapped") ~= true then
						return
					end
				elseif
					property ~= "Text"
					and property ~= "FontFace"
					and property ~= "TextSize"
					and property ~= "TextWrapped"
					and property ~= "TextTruncate"
					and property ~= "LineHeight"
					and property ~= "RichText"
				then
					return
				end
				release()
				Compose.withOwner(owner, function()
					attachMeasuredLayout(ctx, label, stable, watchPadding, property ~= "Text", warm, text, face, size)
				end)
			end
			local laidOut: (() -> ())? = nil
			changed = textChanges(ctx, label, function(property: string)
				if property == "AbsoluteSize" or property == "TextBounds" then
					local schedule = laidOut
					if schedule == nil then
						schedule = Compose.withOwner(owner, function(): () -> ()
							return ctx.afterLayout(function()
								if changed then
									start("AbsoluteSize")
								end
							end)
						end)
						laidOut = schedule
					end
					assert(schedule)()
				else
					start(property)
				end
			end)
			styled = label.StyledPropertiesChanged:Connect(start)
			Compose.cleanup(release)
			if isLazyOverflow(label, E) then
				start("AbsoluteSize")
			end
			return
		end
	end
	attachMeasuredLayout(ctx, label, stable, watchPadding, lazy, warm)
end

return function(
	ctx: Shared.Context,
	config: Shared.Config,
	services: Shared.Services,
	themes: Theme.Themes,
	live: (unknown) -> boolean
)
	local Compose, runtime, types, Host = ctx.Compose, ctx.runtime, ctx.types, ctx.Host
	local Enum = types.Enum
	local function textDefaultsFor(size: UDim2): Shared.TextLabelNativeProps
		return {
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			Size = size,
			AutomaticSize = Enum.AutomaticSize.Y,
			TextXAlignment = Enum.TextXAlignment.Left,
		}
	end
	local textDefaults = textDefaultsFor(types.UDim2.fromScale(1, 0))
	local huggingDefaults = textDefaultsFor(types.UDim2.fromOffset(0, 0))
	local ROLE_PREFIX = "facet-type-"
	local roleTags: { [string]: string } = {}
	for _, roleName in themes.TYPE_ROLES do
		roleTags[roleName] = ROLE_PREFIX .. roleName
	end
	local function applyRole(node: Instance, value: Shared.TextRole?)
		local name = value or "body"
		local wanted = roleTags[name]
		assert(wanted ~= nil, `Facet text: unknown type role {name}`)
		for _, tag in node:GetTags() do
			if tag ~= wanted and string.sub(tag, 1, #ROLE_PREFIX) == ROLE_PREFIX then
				node:RemoveTag(tag)
			end
		end
		if not node:HasTag(wanted) then
			node:AddTag(wanted)
		end
		if game == nil then
			support.noteTag(runtime, wanted)
		end
	end
	function ctx.textRole(node: Instance, role: Shared.Input<Shared.TextRole>?)
		if Compose.isValue(role) or type(role) == "function" then
			Compose.watch(function(use: ComposeTypes.Use)
				applyRole(node, ctx.read<<Shared.TextRole?>>(role, use))
			end)
		else
			applyRole(node, role :: Shared.TextRole?)
		end
	end
	local layout = layoutKit.attach(ctx)
	function ctx.textLayout(label: TextLabel | TextButton, stable: boolean?, watchPadding: boolean?, lazy: boolean?)
		attachLayout(ctx, label, stable, watchPadding, lazy)
	end
	function ctx.padding(horizontal: number, vertical: number): UIPadding
		local sides: Shared.Sides = { top = vertical, right = horizontal, bottom = vertical, left = horizontal }
		return assert(layout.insets(sides, nil, true))
	end
	function ctx.round(use: ComposeTypes.Use?, ...: UDim?): UDim
		local radius = ...
		return if ctx.metric("radii.pill", use) > 0 then radius or types.UDim.new(1, 0) else types.UDim.new(0, 0)
	end
	function ctx.corner(radius: number?): UICorner
		if radius == nil then
			return Host.UICorner {}
		end
		return Host.UICorner {
			CornerRadius = function(use: ComposeTypes.Use): UDim
				return ctx.round(use, types.UDim.new(0, radius))
			end,
		}
	end
	type SharedUnit = { value: ComposeTypes.ReadOnlyValue<number>, users: number, dispose: () -> () }
	local units: { [GuiBase2d]: { [string]: SharedUnit } } = {}
	function ctx.layoutUnit(parent: GuiBase2d, name: string?): ComposeTypes.ReadOnlyValue<number>
		local key = name or "LayoutUnit"
		local named = units[parent]
		if named == nil then
			named = {}
			units[parent] = named
		end
		local shared = named[key]
		if shared == nil then
			local value: ComposeTypes.ReadOnlyValue<number>
			local scope = Compose.createRootOwner(function()
				local probe = Host.Frame(key)({ Size = types.UDim2.fromOffset(100, 1), Visible = false })
				if parent:IsA("ScrollingFrame") or parent:FindFirstChildWhichIsA("UIGridLayout") then
					local container = Host.Folder(key .. "Container")({ probe })
					container.Parent = parent
				else
					probe.Parent = parent
				end
				local size = ctx.observe.AbsoluteSize(probe)
				value = Compose.formula(function(use: ComposeTypes.Use): number
					local unit = use(size).X / 100
					return if unit > 0 then unit else 1
				end)
			end, runtime.reactor)
			shared = { value = value, users = 0, dispose = scope.dispose }
			named[key] = shared
		end
		local held = assert(shared)
		held.users += 1
		Compose.cleanup(function()
			held.users -= 1
			if held.users > 0 then
				return
			end
			if named[key] == held then
				named[key] = nil
				if next(named) == nil and units[parent] == named then
					units[parent] = nil
				end
			end
			held.dispose()
		end)
		return held.value
	end
	function ctx.layoutSize(
		node: GuiBase2d,
		unit: ComposeTypes.ReadOnlyValue<number>?
	): ComposeTypes.ReadOnlyValue<Vector2>
		local size, unit = ctx.observe.AbsoluteSize(node), unit or ctx.layoutUnit(node)
		return Compose.formula(function(use: ComposeTypes.Use): Vector2
			return use(size) / use(unit)
		end)
	end
	function ctx.layoutBounds(
		label: TextLabel | TextButton | TextBox,
		unit: ComposeTypes.ReadOnlyValue<number>?
	): ComposeTypes.ReadOnlyValue<Vector2>
		local bounds, unit = ctx.observe.TextBounds(label), unit or ctx.layoutUnit(label)
		return Compose.formula(function(use: ComposeTypes.Use): Vector2
			return use(bounds) / use(unit)
		end)
	end
	function ctx.text(
		properties: Shared.TextLabelNativeProps?,
		stable: boolean?,
		role: Shared.Input<Shared.TextRole>?
	): TextLabel
		local given: Shared.TextLabelNativeProps = properties or {}
		assert(
			role == nil or given.TextSize == nil,
			"Facet text: pick the size with a type role or with a pixel TextSize, not both"
		)
		local automatic = given.AutomaticSize
		local defaults = if automatic == nil or automatic == Enum.AutomaticSize.Y then textDefaults else huggingDefaults
		local native = ctx.props<<Shared.TextLabelNativeProps>>(given, NATIVE_KEYS, defaults)
		local bound = Compose.isValue(native.Text) or type(native.Text) == "function"
		local label = ctx.styled(Host.TextLabel(native), "Text")
		if given.TextSize == nil then
			if Compose.isValue(role) or type(role) == "function" then
				ctx.textRole(label, role)
			else
				local name = if type(role) == "string" then role else "body"
				local wanted = roleTags[name]
				assert(wanted ~= nil, `Facet text: unknown type role {name}`)
				label:AddTag(wanted)
				if game == nil then
					support.noteTag(runtime, wanted)
				end
			end
		end

		attachLayout(ctx, label, stable, nil, true, bound)

		return label
	end
	function ctx.clampLines(label: TextLabel, lines: number, authored: boolean?)
		local constraint = Host.UISizeConstraint { Name = "LineClamp" }
		local inset = label:FindFirstChildWhichIsA("UIPadding")
		local size, line, vertical, appliedHeight = 0, 0, 0, -1
		local function apply()
			local height = math.ceil(lines * size * line) + vertical
			if height ~= appliedHeight then
				appliedHeight = height
				constraint.MaxSize = types.Vector2.new(math.huge, height)
			end
		end
		local function update()
			local styledSize = label:GetStyled("TextSize")
			local styledLine = label:GetStyled("LineHeight")
			if type(styledSize) ~= "number" or type(styledLine) ~= "number" then
				return
			end
			inset = inset or label:FindFirstChildWhichIsA("UIPadding")
			size, line = styledSize, styledLine
			vertical = if inset then inset.PaddingTop.Offset + inset.PaddingBottom.Offset else 0
			apply()
		end
		update()
		constraint.Parent = label
		local connections = { label.StyledPropertiesChanged:Connect(update) }
		if authored then
			table.insert(
				connections,
				label:GetPropertyChangedSignal("TextSize"):Connect(function()
					size = label:GetStyled("TextSize")
					apply()
				end)
			)
			table.insert(connections, label:GetPropertyChangedSignal("LineHeight"):Connect(update))
			if inset then
				table.insert(connections, inset:GetPropertyChangedSignal("PaddingTop"):Connect(update))
				table.insert(connections, inset:GetPropertyChangedSignal("PaddingBottom"):Connect(update))
			end
		end
		Compose.cleanup(function()
			for _, connection in connections do
				connection:Disconnect()
			end
			constraint:Destroy()
		end)
	end
	function ctx.row(children: Shared.ChildList, properties: Shared.FrameNativeProps?): Frame
		return layout.stack(children, properties, { gap = 8 }, false)
	end
	function ctx.column(children: Shared.ChildList, properties: Shared.FrameNativeProps?): Frame
		return layout.stack(children, properties, { gap = 8 }, true)
	end
	function ctx.listRow(parts: Shared.ListRow): (Frame, Shared.Input<UDim2>, (GuiObject) -> ())
		for _, caption in parts.captions do
			if caption.Name == "Description" then
				caption:AddTag("facet-secondary")
			end
			if caption:IsA("TextLabel") then
				caption.Size = types.UDim2.fromScale(1, 0)
				caption.AutomaticSize = Enum.AutomaticSize.Y
				caption.TextWrapped = true
			end
		end
		local columns: { ComposeTypes.Child } = table.clone(parts.leading or {})
		table.insert(
			columns,
			ctx.column(parts.captions, {
				Name = "Captions",
				Size = types.UDim2.new(0, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				Host.UIFlexItem { FlexMode = Enum.UIFlexMode.Fill },
			})
		)
		table.move(parts.trailing or {}, 1, #(parts.trailing or {}), #columns + 1, columns)
		local content = ctx.row(columns, {
			Name = "Content",
			ZIndex = 1,
			Size = types.UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			AnchorPoint = if parts.described then types.Vector2.zero else types.Vector2.new(0, 0.5),
			Position = types.UDim2.fromScale(0, if parts.described then 0 else 0.5),
		})
		assert(content:FindFirstChildWhichIsA("UIListLayout")).VerticalAlignment = Enum.VerticalAlignment.Center
		for _, child in parts.trailing or {} do
			if typeof(child) == "Instance" and child:IsA("TextLabel") then
				child.TextWrapped = true
				child.TextTruncate = Enum.TextTruncate.None
				local room = ctx.layoutSize(content)
				runtime.mount(function()
					return Host.UISizeConstraint "TrailingBounds" {
						MaxSize = function(use: ComposeTypes.Use): Vector2
							local width = use(room).X
							return types.Vector2.new(if width > 0 then width / 2 else math.huge, math.huge)
						end,
					}
				end, child)
			end
		end
		local rung: Shared.Input<Shared.ControlSize?>? = parts.controlSize
		local function height(use: ComposeTypes.Use?): UDim2
			return types.UDim2.new(1, 0, 0, ctx.controlSize(rung, "height", use))
		end
		local size = if live(config.theme) or live(rung) then height else height()
		return content,
			size,
			function(node: GuiObject)
				node:AddTag("facet-list-row")
				local captions = content:FindFirstChild("Captions")
				assert(captions and captions:IsA("GuiObject"))
				local wraps = node.AutomaticSize
				local function hug()
					local parent = node.Parent
					local automatic = if parent and parent:IsA("GuiObject") then parent.AutomaticSize else nil
					local hugging = automatic == Enum.AutomaticSize.X or automatic == Enum.AutomaticSize.XY
					local across = if hugging then Enum.AutomaticSize.XY else Enum.AutomaticSize.Y
					node.AutomaticSize = if hugging then Enum.AutomaticSize.XY else wraps
					content.AutomaticSize, captions.AutomaticSize = across, across
					for _, caption in parts.captions do
						if caption:IsA("TextLabel") then
							caption.Size = types.UDim2.fromScale(if hugging then 0 else 1, 0)
							caption.AutomaticSize = across
						end
					end
				end
				runtime.connect(node, "AncestryChanged", hug)
				hug()
				local function tagRung(use: ComposeTypes.Use?)
					local current = ctx.read(rung, use)
					for _, name in { "xsmall", "compact", "regular", "large" } do
						if current == name then
							node:AddTag("facet-size-" .. name)
						elseif node:HasTag("facet-size-" .. name) then
							node:RemoveTag("facet-size-" .. name)
						end
					end
				end
				if live(rung) then
					Compose.watch(tagRung)
				else
					tagRung()
				end
			end
	end
	local function registry(use: ComposeTypes.Use?): Theme.IconRegistry
		local package: Theme.IconRegistry = ctx.read<<Theme.ReadOnlyThemePackage?>>(config.theme, use) or {}
		local overrides = ctx.read<<{ [string]: Theme.IconEntry }?>>(config.icons, use)
		if overrides then
			package = { icons = overrides, assets = package.assets }
		end
		return package
	end
	function ctx.iconShows(name: string): boolean
		if name == "" then
			return false
		end
		return string.match(name, "^rbx") ~= nil
			or themes.resolveIcon(registry(), name, "default") ~= nil
			or standardIcons.textGlyph(name)
	end
	function ctx.iconVaries(name: Shared.Input<Theme.ResolvedIcon?>?): boolean
		if name == nil then
			return false
		end
		if live(name) or live(config.theme) or live(config.icons) then
			return true
		end
		local requested = ctx.read<<Theme.ResolvedIcon?>>(name)
		if type(requested) ~= "string" or requested == "" or string.match(requested, "^rbx") then
			return false
		end
		local package = registry()
		local resting = themes.resolveIcon(package, requested, "default")
		return themes.resolveIcon(package, requested, "hover") ~= resting
			or themes.resolveIcon(package, requested, "pressed") ~= resting
			or themes.resolveIcon(package, requested, "selected") ~= resting
			or themes.resolveIcon(package, requested, "disabled") ~= resting
	end
	local function glyphText(glyph: Glyph): string
		local text = glyph.text
		if text ~= nil then
			return text
		end
		local point = glyph.codepoint
		assert(
			type(point) == "number" and point % 1 == 0 and point >= 0 and point <= 0x10FFFF,
			`Facet icon glyph codepoint {tostring(point)} must be an integer from 0 to 0x10FFFF`
		)
		return utf8.char(point)
	end
	local function glyphFace(glyph: Glyph): Font
		if glyph.text ~= nil then
			return support.font(types, {})
		end
		local font = glyph.font
		assert(font ~= nil, "Facet icon glyph requires a font")
		return support.font(types, font)
	end
	local function glyphLabel(icon: ImageLabel, glyph: (ComposeTypes.Use?) -> Glyph, changing: boolean): TextLabel
		local box = runtime.observe(icon, "Size")
		local measured = ctx.observe.AbsoluteSize(icon)
		local ink = runtime.observe(icon, "ImageColor3", STYLED)
		local fade = runtime.observe(icon, "ImageTransparency", STYLED)
		local native: Shared.TextLabelProps = {
			Name = "Glyph",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = types.UDim2.fromScale(1, 1),
			AutoLocalize = false,
			TextScaled = false,
			TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextColor3 = function(use: ComposeTypes.Use): Color3
				local color = use(ink)
				assert(typeof(color) == "Color3")
				return color
			end,
			TextTransparency = function(use: ComposeTypes.Use): number
				local amount = use(fade)
				assert(type(amount) == "number")
				return amount
			end,
			Text = if changing
				then function(use: ComposeTypes.Use): string
					return glyphText(glyph(use))
				end
				else glyphText(glyph()),
			FontFace = if changing
				then function(use: ComposeTypes.Use): Font
					return glyphFace(glyph(use))
				end
				else glyphFace(glyph()),
			TextSize = function(use: ComposeTypes.Use): number
				local size = use(box)
				assert(typeof(size) == "UDim2")
				local authored = math.min(size.X.Offset, size.Y.Offset)
				if authored > 0 then
					return authored
				end
				local area = use(measured)
				return math.max(0, math.round(math.min(area.X, area.Y)))
			end,
		}
		return ctx.styled(Host.TextLabel(native), "icon-glyph")
	end
	local function armGlyph(icon: ImageLabel, resolved: (ComposeTypes.Use?) -> Drawn?)
		local last: Glyph? = nil
		local function current(use: ComposeTypes.Use?): Glyph
			local found = resolved(use)
			if type(found) == "table" then
				last = found
			end
			return assert(last)
		end
		runtime.mountFragment(function()
			return {
				Compose.show(function(use: ComposeTypes.Use): boolean
					return type(resolved(use)) == "table"
				end, function()
					return glyphLabel(icon, current, true)
				end),
			}
		end, icon)
	end
	local strokePoints: { [iconStrokes.Stroke]: { Path2DControlPoint } } = {}
	local function pointsOf(stroke: iconStrokes.Stroke): { Path2DControlPoint }
		local cached = strokePoints[stroke]
		if cached then
			return cached
		end
		local points: { Path2DControlPoint } = {}
		for _, point in stroke.points do
			table.insert(
				points,
				types.Path2DControlPoint.new(
					types.UDim2.fromScale(point[1], point[2]),
					types.UDim2.new(),
					types.UDim2.new()
				)
			)
		end
		strokePoints[stroke] = points
		return points
	end
	local prototypes: { [iconStrokes.Stroke]: Path2D } = {}
	local function strokeThickness(icon: ImageLabel): number
		local size = icon.Size
		return math.max(1, math.min(size.X.Offset, size.Y.Offset) / 12)
	end
	local function strokePath(icon: ImageLabel, stroke: iconStrokes.Stroke, thickness: number): Path2D
		local prototype = prototypes[stroke]
		local path: Path2D
		if prototype and prototype.Parent ~= nil then
			path = prototype:Clone()
		else
			path = ctx.styled(Host.Path2D({ Name = "Stroke", Closed = stroke.closed }), "icon-stroke")
			path:SetControlPoints(pointsOf(stroke))
			prototypes[stroke] = path
		end
		path.Thickness = thickness
		path.Parent = icon
		return path
	end
	local function strokePaths(icon: ImageLabel, strokes: { iconStrokes.Stroke })
		local thickness = strokeThickness(icon)
		for _, stroke in strokes do
			strokePath(icon, stroke, thickness)
		end
	end
	local function strokesFor(requested: Theme.ResolvedIcon?): { iconStrokes.Stroke }?
		if type(requested) ~= "string" or not standardIcons.registered(requested) then
			return nil
		end
		return iconStrokes[requested] or iconStrokes[string.match(requested, "^(.+)%.fill$") or requested]
	end
	local function armStrokes(icon: ImageLabel, unsupplied: (ComposeTypes.Use?) -> Theme.ResolvedIcon?)
		local paths: { Path2D } = {}
		local owner = assert(Compose.currentOwner())
		Compose.watch(function(use: ComposeTypes.Use)
			local strokes = strokesFor(unsupplied(use)) or {}
			local thickness = strokeThickness(icon)
			for index, stroke in strokes do
				local path = paths[index]
				if path then
					path.Closed = stroke.closed
					path:SetControlPoints(pointsOf(stroke))
				else
					paths[index] = Compose.withOwner(owner, function(): Path2D
						return strokePath(icon, stroke, thickness)
					end)
				end
			end
			for index = #paths, #strokes + 1, -1 do
				paths[index]:Destroy()
				paths[index] = nil
			end
		end)
		Compose.cleanup(function()
			for _, path in paths do
				path:Destroy()
			end
		end)
	end
	function ctx.icon(
		name: Shared.Input<Theme.ResolvedIcon?>,
		properties: Shared.ImageLabelNativeProps?,
		state: Shared.Input<Theme.SkinState>?
	): ImageLabel
		local function resolve(use: ComposeTypes.Use?, skin: Theme.SkinState?): Drawn?
			local requested = ctx.read<<Theme.ResolvedIcon?>>(name, use)
			if requested == nil or requested == "" then
				return nil
			end
			if type(requested) ~= "string" then
				return requested
			end
			if string.match(requested, "^rbx") then
				return requested
			end
			local icon = themes.resolveIcon(registry(use), requested, skin)
			if icon == nil and standardIcons.registered(requested) then
				return nil
			end
			if icon == nil and standardIcons.textGlyph(requested) then
				return { text = requested }
			end
			assert(
				icon ~= nil,
				`Facet icon '{requested}' is not a theme icon name, an rbx asset, an emoji or a short symbol; see Icons.names`
			)
			return icon
		end
		local function resolved(use: ComposeTypes.Use?): Drawn?
			return resolve(use, ctx.read<<Theme.SkinState?>>(state, use))
		end
		local changing = live(name) or live(config.theme) or live(config.icons) or live(state)
		local owner = if changing then Compose.currentOwner() else nil
		local icon: ImageLabel? = nil
		local armed = false
		local stroked = false
		local function unsupplied(use: ComposeTypes.Use?): Theme.ResolvedIcon?
			return if resolved(use) == nil then ctx.read<<Theme.ResolvedIcon?>>(name, use) else nil
		end
		local function image(use: ComposeTypes.Use?): string
			local found = resolved(use)
			if type(found) == "string" then
				return found
			end
			if
				found == nil
				and not stroked
				and icon
				and owner
				and strokesFor(ctx.read<<Theme.ResolvedIcon?>>(name, use))
			then
				stroked = true
				local node = icon
				Compose.withOwner(owner, function()
					armStrokes(node, unsupplied)
				end)
			end
			if found ~= nil and not armed and icon and owner then
				armed = true
				local node = icon
				Compose.withOwner(owner, function()
					armGlyph(node, resolved)
				end)
			end
			return ""
		end
		local initial = if changing then nil else resolved()
		local native: Shared.ImageLabelProps = {
			Image = if changing then image else (if type(initial) == "string" then initial else ""),
			BackgroundTransparency = 1,
		}
		local function iconSize(use: ComposeTypes.Use?): UDim2
			local size = ctx.controlSize(config.controlSize, "iconSize", use)
			return types.UDim2.fromOffset(size, size)
		end
		local function resample(use: ComposeTypes.Use?): Enum.ResamplerMode
			local package = ctx.read<<Theme.ReadOnlyThemePackage?>>(config.theme, use)
			return if package and package.identity.rendering == "pixel"
				then Enum.ResamplerMode.Pixelated
				else Enum.ResamplerMode.Default
		end
		local themeLive = live(config.theme)
		native.Size = if themeLive or live(config.controlSize) then iconSize else iconSize()
		if themeLive then
			native.ResampleMode = resample
		elseif resample() ~= Enum.ResamplerMode.Default then
			native.ResampleMode = resample()
		end
		local made = ctx.styled(Host.ImageLabel(ctx.props(properties or {}, NATIVE_KEYS, native)), "Icon")
		icon = made
		if type(initial) == "table" then
			local glyph = initial
			runtime.mount(function()
				return glyphLabel(made, function()
					return glyph
				end, false)
			end, made)
		elseif changing and type(resolved()) == "table" then
			armed = true
			armGlyph(made, resolved)
		elseif changing and resolved() == nil and strokesFor(ctx.read<<Theme.ResolvedIcon?>>(name)) then
			stroked = true
			armStrokes(made, unsupplied)
		elseif not changing and initial == nil then
			local strokes = strokesFor(ctx.read<<Theme.ResolvedIcon?>>(name))
			if strokes then
				strokePaths(made, strokes)
			end
		end
		return made
	end
end
