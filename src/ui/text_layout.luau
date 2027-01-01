--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Layout = require("./text_layout_types")
local textMeasure = require("./text_measure")

type MeasuredLayout = Layout.MeasuredLayout

local links: { refloor: (MeasuredLayout) -> () } = {
	refloor = function() end,
}

local geometryQueue: { [MeasuredLayout]: number } = {}
local geometryStop: (() -> ())? = nil
local geometryFrame = 0

local checkStale: (MeasuredLayout) -> ()

local function markTextChanged(self: MeasuredLayout)
	if not self.textChanged then
		self.textChanged = true
		if self.hasFloorHost then
			links.refloor(self)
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
			links.refloor(self)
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

local holders: { [Instance]: MeasuredLayout } = setmetatable({}, { __mode = "kv" })

local function holdsMode(label: Instance, mode: Enum.AutomaticSize): boolean
	local layout = holders[label]
	return layout ~= nil and layout.alive and layout.held == true and layout.snapMode == mode
end

local function holdHeight(self: MeasuredLayout, held: boolean)
	if (self.held == true) == held then
		return
	end
	local E = self.ctx.types.Enum
	self.held = held
	holders[self.label] = if held then self else nil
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
	if self.held and not whole(self) then
		holdHeight(self, false)
	end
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

return {
	links = links,
	geometryQueue = geometryQueue,
	settling = settling,
	runFloor = runFloor,
	isWrapped = isWrapped,
	textStyle = textStyle,
	resize = resize,
	deferReflow = deferReflow,
	refreshMetrics = refreshMetrics,
	ensureRevision = ensureRevision,
	ensureBounds = ensureBounds,
	invalidate = invalidate,
	styleChanged = styleChanged,
	handleChanged = handleChanged,
	holds = holds,
	miswrapped = miswrapped,
	floorOf = floorOf,
	holdsMode = holdsMode,
	holdHeight = holdHeight,
	checkStale = checkStale,
	settleLater = settleLater,
}
