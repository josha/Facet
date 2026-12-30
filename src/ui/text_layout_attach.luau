--!strict
local dataModel = require("./ambient")
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local core = require("./text_layout")
local Layout = require("./text_layout_types")
local floors = require("./text_layout_floor")
local textChanges = require("./text_changes")

type MeasuredLayout = Layout.MeasuredLayout

local geometryQueue = core.geometryQueue
local resize = core.resize
local refreshMetrics = core.refreshMetrics
local invalidate = core.invalidate
local styleChanged = core.styleChanged
local handleChanged = core.handleChanged
local checkStale = core.checkStale
local refloor, releaseFloor = floors.refloor, floors.releaseFloor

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

type Plan = { stable: boolean?, watchPadding: boolean?, lazy: boolean?, warm: boolean? }

type Idle = {
	ctx: Shared.Context,
	label: TextLabel | TextButton,
	plan: Plan,
	owner: ComposeTypes.Owner?,
	face: Font?,
	points: number?,
	stop: (() -> ())?,
	styled: RBXScriptConnection?,
	pending: RBXScriptConnection?,
	refreshing: boolean?,
	text: string?,
	laidOut: (() -> ())?,
}

local plans: { [number]: Plan } = {}

local function planOf(stable: boolean?, watchPadding: boolean?, lazy: boolean?, warm: boolean?): Plan
	local key = (if stable then 1 else 0)
		+ (if watchPadding then 2 else 0)
		+ (if lazy then 4 else 0)
		+ (if warm then 8 else 0)
	local plan = plans[key]
	if plan == nil then
		plan = { stable = stable, watchPadding = watchPadding, lazy = lazy, warm = warm }
		plans[key] = plan
	end
	return plan
end

local attach: (Shared.Context, TextLabel | TextButton, Plan) -> ()

local function reattach(ctx: Shared.Context, label: TextLabel | TextButton, plan: Plan, owner: ComposeTypes.Owner?)
	if owner ~= nil then
		ctx.Compose.withOwner(owner, function()
			attach(ctx, label, plan)
		end)
	else
		attach(ctx, label, plan)
	end
end

local function attachFixed(ctx: Shared.Context, label: TextLabel | TextButton, plan: Plan)
	local NONE = ctx.types.Enum.AutomaticSize.None
	local owner = ctx.Compose.currentOwner()
	local detach: (() -> ())? = nil
	local connection: RBXScriptConnection
	connection = label:GetPropertyChangedSignal("AutomaticSize"):Connect(function()
		if label.AutomaticSize ~= NONE then
			connection:Disconnect()
			local stop: (() -> ())? = detach
			if stop ~= nil then
				detach = nil
				stop()
			end
			reattach(ctx, label, plan, owner)
		end
	end)
	detach = ctx.Compose.cleanup(function()
		connection:Disconnect()
	end)
end

local function clearPending(self: Idle)
	local pending = self.pending
	if pending then
		pending:Disconnect()
		self.pending = nil
	end
end

local function reflowIdle(self: Idle, metrics: boolean?)
	local label, E = self.label, self.ctx.types.Enum
	local mode = label.AutomaticSize
	if self.stop == nil or self.refreshing or mode == E.AutomaticSize.None then
		return
	end
	self.refreshing = true
	if metrics then
		resize(label, E, mode, self.face, self.points)
	else
		resize(label, E, mode)
	end
	self.refreshing = false
end

local function refreshIdle(self: Idle)
	local label = self.label
	local face: Font = label:GetStyled("FontFace")
	local points: number = label:GetStyled("TextSize")
	local faceMoved, sizeMoved = self.face ~= face, self.points ~= points
	self.face, self.points = face, points
	if not (faceMoved or sizeMoved) or label.AutomaticSize == self.ctx.types.Enum.AutomaticSize.None then
		return
	end
	if (faceMoved and face ~= label.FontFace) or (sizeMoved and points ~= label.TextSize) then
		reflowIdle(self)
	end
	local frames = self.ctx.config.services.RunService
	if self.pending == nil and frames then
		local function apply()
			clearPending(self)
			reflowIdle(self, true)
		end
		self.pending = if frames.PreRender then frames.PreRender:Connect(apply) else frames.Heartbeat:Connect(apply)
	end
end

local function idleChanged(self: Idle, property: string)
	if self.refreshing then
		return
	end
	if property == "FontFace" or property == "TextSize" then
		refreshIdle(self)
	elseif
		(property == "AutomaticSize" or property == "Size" or property == "TextWrapped")
		and needsMeasurement(self.ctx, self.label)
	then
		local detach = self.stop
		if detach then
			detach()
		end
		reattach(self.ctx, self.label, self.plan, self.owner)
	end
end

local function attachIdle(ctx: Shared.Context, label: TextLabel | TextButton, plan: Plan)
	local self: Idle = {
		ctx = ctx,
		label = label,
		plan = plan,
		owner = ctx.Compose.currentOwner(),
	}
	self.stop = textChanges(ctx, label, function(property: string)
		idleChanged(self, property)
	end, function()
		self.stop = nil
		clearPending(self)
	end)
end

local function releaseLazy(self: Idle)
	local stop, styled = self.stop, self.styled
	if stop then
		self.stop = nil
		stop()
	end
	if styled then
		self.styled = nil
		styled:Disconnect()
	end
end

local function startLazy(self: Idle, property: string?)
	if self.refreshing then
		return
	end
	local ctx, label, plan = self.ctx, self.label, self.plan
	if property == nil then
		if
			label:GetStyled("TextWrapped") ~= true
			and label:GetStyled("FontFace") == self.face
			and label:GetStyled("TextSize") == self.points
		then
			return
		end
	elseif
		property == "AbsoluteSize"
		or property == "TextBounds"
		or property == "AutomaticSize"
		or property == "Size"
	then
		self.refreshing = true
		local overflow = isLazyOverflow(label, ctx.types.Enum)
		self.refreshing = false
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
	releaseLazy(self)
	ctx.Compose.withOwner(assert(self.owner), function()
		attachMeasuredLayout(
			ctx,
			label,
			plan.stable,
			plan.watchPadding,
			property ~= "Text",
			plan.warm,
			self.text,
			self.face,
			self.points
		)
	end)
end

local function lazyChanged(self: Idle, property: string)
	if property ~= "AbsoluteSize" and property ~= "TextBounds" then
		startLazy(self, property)
		return
	end
	local schedule = self.laidOut
	if schedule == nil then
		local ctx = self.ctx
		schedule = ctx.Compose.withOwner(assert(self.owner), function(): () -> ()
			return ctx.afterLayout(function()
				if self.stop then
					startLazy(self, "AbsoluteSize")
				end
			end)
		end)
		self.laidOut = schedule
	end
	assert(schedule)()
end

local function attachLazy(ctx: Shared.Context, label: TextLabel | TextButton, plan: Plan): boolean
	local face: Font = label:GetStyled("FontFace")
	local size: number = label:GetStyled("TextSize")
	if face ~= label.FontFace or size ~= label.TextSize then
		return false
	end
	local self: Idle = {
		ctx = ctx,
		label = label,
		plan = plan,
		owner = assert(ctx.Compose.currentOwner()),
		face = face,
		points = size,
		text = label.Text,
	}
	self.stop = textChanges(ctx, label, function(property: string)
		lazyChanged(self, property)
	end)
	self.styled = label.StyledPropertiesChanged:Connect(function(...: string)
		local property: string? = ...
		startLazy(self, property)
	end)
	ctx.Compose.cleanup(function()
		releaseLazy(self)
	end)
	if isLazyOverflow(label, ctx.types.Enum) then
		startLazy(self, "AbsoluteSize")
	end
	return true
end

attach = function(ctx: Shared.Context, label: TextLabel | TextButton, plan: Plan)
	if not needsMeasurement(ctx, label) then
		if label.AutomaticSize == ctx.types.Enum.AutomaticSize.None then
			attachFixed(ctx, label, plan)
		else
			attachIdle(ctx, label, plan)
		end
		return
	end
	if
		plan.lazy
		and not plan.warm
		and ctx.config.services.TextService
		and label:GetStyled("TextWrapped") ~= true
		and attachLazy(ctx, label, plan)
	then
		return
	end
	attachMeasuredLayout(ctx, label, plan.stable, plan.watchPadding, plan.lazy, plan.warm)
end

return function(
	ctx: Shared.Context,
	label: TextLabel | TextButton,
	stable: boolean?,
	watchPadding: boolean?,
	lazy: boolean?,
	warm: boolean?
)
	attach(ctx, label, planOf(stable, watchPadding, lazy, warm))
end
