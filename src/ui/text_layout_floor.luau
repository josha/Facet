--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local core = require("./text_layout")
local Layout = require("./text_layout_types")
local sizeFloor = require("./size_floor")
local textMeasure = require("./text_measure")

type MeasuredLayout = Layout.MeasuredLayout
type Parts = Layout.Parts

local settling = core.settling
local runFloor = core.runFloor
local isWrapped = core.isWrapped
local textStyle = core.textStyle
local deferReflow = core.deferReflow
local ensureRevision = core.ensureRevision
local ensureBounds = core.ensureBounds
local holds = core.holds
local miswrapped = core.miswrapped
local floorOf = core.floorOf
local holdHeight = core.holdHeight
local settleLater = core.settleLater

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
		self.wrappedText, self.wrappedUnit = nil, nil
		self.wrappedBox, self.wrappedInset = nil, nil
		if self.alive then
			holdHeight(self, false)
		end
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
		local key = `{wide}|{style.rich}|{text}|{points}|{spacing}|{font.Family}|{font.Weight.Name}|{font.Style.Name}`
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

local function refloor(self: MeasuredLayout)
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

core.links.refloor = refloor

return { refloor = refloor, releaseFloor = releaseFloor }
