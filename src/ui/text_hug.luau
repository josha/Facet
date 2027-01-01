--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local textChanges = require("./text_changes")
local textMeasure = require("./text_measure")
local textFit = require("./text_fit")
local textLayout = require("./text_layout")

local LOOSE_MEASURE = 320

export type Options = { canFit: boolean, wraps: boolean, placed: boolean, aligned: boolean }

type Wrap = {
	owner: ComposeTypes.Owner?,
	parentWatch: RBXScriptConnection?,
	watched: Instance?,
	cleaned: boolean?,
	bend: UIFlexItem?,
	natural: ComposeTypes.ReadOnlyValue<Vector2>?,
}

type Hug = {
	label: TextLabel,
	owner: ComposeTypes.Owner?,
	canFit: boolean,
	wraps: boolean,
	placed: boolean,
	aligned: boolean,
	size: UDim2,
	mode: Enum.AutomaticSize,
	active: boolean,
	scaled: boolean,
	filling: boolean,
	wrap: Wrap?,
	stop: (() -> ())?,
	schedule: (() -> ())?,
	settled: string?,
}

local function unwatchParent(wrap: Wrap)
	local watch = wrap.parentWatch
	if watch ~= nil then
		watch:Disconnect()
		wrap.parentWatch = nil
	end
	wrap.watched = nil
end

return function(ctx: Types.Context): (label: TextLabel, options: Options) -> ()
	local Compose, Host = ctx.Compose, ctx.Host
	local E, D2 = ctx.types.Enum, ctx.types.UDim2
	local ZERO_SIZE, FILL_WIDTH = D2.fromOffset(0, 0), D2.fromScale(1, 0)
	local AUTO_X, AUTO_Y, AUTO_XY = E.AutomaticSize.X, E.AutomaticSize.Y, E.AutomaticSize.XY
	local HORIZONTAL, VERTICAL = E.FillDirection.Horizontal, E.FillDirection.Vertical
	local hug: (Hug) -> ()

	local function within<T>(owner: ComposeTypes.Owner?, body: () -> T): T
		return if owner ~= nil then Compose.withOwner(owner, body) else body()
	end

	local function wrapOwner(self: Hug, wrap: Wrap): ComposeTypes.Owner?
		if wrap.owner == nil and self.owner ~= nil then
			wrap.owner = Compose.owner.createChild(self.owner)
		end
		return wrap.owner
	end

	local function fitTo(self: Hug, scale: number)
		textFit.apply(self.label, scale, function(): UIScale
			return within(self.owner, function(): UIScale
				return Host.UIScale { Name = "TextFit" }
			end)
		end)
	end

	local function followWrapping(self: Hug)
		local wrap = self.wrap
		if not self.wraps or self.label.TextWrapped == (wrap ~= nil) then
			return
		end
		if wrap == nil then
			self.wrap = {}
			if self.scaled then
				self.scaled, self.settled = false, nil
				fitTo(self, 1)
			end
			return
		end
		self.wrap = nil
		unwatchParent(wrap)
		if wrap.bend then
			wrap.bend.Parent = nil
		end
		if wrap.owner then
			Compose.owner.dispose(wrap.owner)
		end
	end

	local function evaluateFit(self: Hug)
		local label = self.label
		if not self.filling or label.Parent == nil then
			return
		end
		local fits, scaled = label.TextFits, self.scaled
		if fits and not scaled then
			return
		end
		local own = if scaled then textFit.current(label) else 1
		if (fits and own >= 1) or textFit.eligible(ctx, label) == nil then
			return
		end
		local chain = textFit.chainScale(label.Parent)
		local room = label.AbsoluteSize.X / chain
		local key = `{math.round(room)}|{label.Text}|{label.FontFace.Family}|{label.TextSize}`
		if fits and key == self.settled then
			return
		end
		self.settled = key
		local width = label.TextBounds.X / (chain * math.max(own, 1e-3))
		if width <= 0 then
			return
		end
		local inset = label:FindFirstChildWhichIsA("UIPadding")
		if inset then
			width += inset.PaddingLeft.Offset + inset.PaddingRight.Offset
		end
		fitTo(self, textFit.target(ctx, label, room, width))
		local scale = textFit.current(label)
		self.scaled = scale < 1
		if self.filling and label.Size == self.size then
			self.size = if scale == 1 then FILL_WIDTH else D2.fromScale(1 / scale, 0)
			label.Size = self.size
		end
	end

	local function watchParent(self: Hug, wrap: Wrap, parent: Instance)
		unwatchParent(wrap)
		wrap.watched = parent
		local owner = wrapOwner(self, wrap)
		if not wrap.cleaned and owner ~= nil then
			wrap.cleaned = true
			Compose.withOwner(owner, function()
				Compose.cleanup(function()
					unwatchParent(wrap)
				end)
			end)
		end
		wrap.parentWatch = parent:GetPropertyChangedSignal("Parent"):Connect(function()
			if parent.Parent ~= nil and self.label.Parent == parent then
				hug(self)
			end
		end)
	end

	local function bendIn(self: Hug, wrap: Wrap, bends: boolean, own: boolean, attached: boolean)
		if bends and not own then
			local item = wrap.bend
			if item == nil then
				item = within(wrapOwner(self, wrap), function(): UIFlexItem
					return Host.UIFlexItem { Name = "Bend", FlexMode = E.UIFlexMode.Shrink }
				end)
				wrap.bend = item
			end
			assert(item).Parent = self.label
		elseif not bends and attached and wrap.bend then
			wrap.bend.Parent = nil
		end
	end

	local function measureLoose(self: Hug, wrap: Wrap): number
		local owner = wrapOwner(self, wrap)
		if wrap.natural == nil and owner ~= nil then
			Compose.withOwner(owner, function()
				local bounds = textMeasure.natural(ctx, self.label)
				local primed = false
				wrap.natural = bounds
				Compose.watch(function(use: ComposeTypes.Use)
					use(bounds)
					if primed then
						hug(self)
					end
					primed = true
				end)
			end)
		end
		local natural = wrap.natural
		return if natural then natural:peek().X else math.huge
	end

	hug = function(self: Hug)
		if not self.active then
			return
		end
		local label = self.label
		if
			label.Size ~= self.size
			or (label.AutomaticSize ~= self.mode and not textLayout.holdsMode(label, self.mode))
		then
			self.active = false
			local stop = self.stop
			if not self.canFit and stop then
				self.stop = nil
				stop()
			end
			return
		end
		followWrapping(self)
		local wrap = self.wrap
		local parent = label.Parent
		local automatic = if parent and parent:IsA("GuiObject") then parent.AutomaticSize else nil
		local frame = automatic ~= nil
		local hugsX = automatic == AUTO_X or automatic == AUTO_XY
		local list = if parent then parent:FindFirstChildWhichIsA("UIListLayout") else nil
		local across = list ~= nil and list.FillDirection == HORIZONTAL
		local row, line = false, math.huge
		if wrap then
			if frame and hugsX and parent ~= nil then
				if parent ~= wrap.watched then
					watchParent(self, wrap, parent)
				end
			elseif wrap.parentWatch ~= nil then
				unwatchParent(wrap)
			end
			local stretched = false
			if frame and hugsX and parent ~= nil then
				local grandparent = parent.Parent
				local grandList = if grandparent then grandparent:FindFirstChildWhichIsA("UIListLayout") else nil
				stretched = grandList ~= nil
					and grandList.FillDirection == VERTICAL
					and grandList.HorizontalFlex == E.UIFlexAlignment.Fill
			end
			row = not stretched and (automatic == AUTO_X or (automatic == AUTO_XY and across))
			local bend = wrap.bend
			local own = bend ~= nil and bend.Parent == label
			local bends = across and not row and (own or label:FindFirstChildWhichIsA("UIFlexItem") == nil)
			bendIn(self, wrap, bends, own, parent ~= nil)
			row = row or bends
			if frame and hugsX and not stretched then
				line = measureLoose(self, wrap)
			end
		else
			row = parent ~= nil
				and (
					not frame
					or across
					or hugsX
					or (list == nil and (self.placed or label:GetAttribute("FacetPlaced") == true))
				)
		end
		local size, mode
		if line < math.huge then
			size, mode = D2.fromOffset(math.min(math.ceil(line) + 1, LOOSE_MEASURE), 0), AUTO_Y
		elseif row then
			size, mode = ZERO_SIZE, AUTO_XY
		else
			size, mode = if self.scaled then D2.fromScale(1 / textFit.current(label), 0) else FILL_WIDTH, AUTO_Y
		end
		local resized, remoded = self.size ~= size, self.mode ~= mode
		self.size, self.mode, self.filling = size, mode, not row and line == math.huge
		if resized then
			label.Size = size
		end
		if remoded then
			label.AutomaticSize = mode
		end
		if wrap == nil and not self.aligned and list ~= nil and not across then
			local horizontal = list.HorizontalAlignment
			local align = if horizontal == E.HorizontalAlignment.Center
				then E.TextXAlignment.Center
				elseif horizontal == E.HorizontalAlignment.Right then E.TextXAlignment.Right
				else E.TextXAlignment.Left
			if label.TextXAlignment ~= align then
				label.TextXAlignment = align
			end
		end
	end

	local function changed(self: Hug, property: string)
		if property == "Parent" or property == "TextWrapped" then
			hug(self)
		elseif
			property ~= "TextFits"
			and property ~= "TextBounds"
			and property ~= "AbsoluteSize"
			and property ~= "AutomaticSize"
		then
			return
		end
		if self.canFit and self.filling and self.wrap == nil then
			local run = self.schedule
			if run == nil then
				run = within(self.owner, function(): () -> ()
					return ctx.afterLayout(function()
						evaluateFit(self)
					end)
				end)
				self.schedule = run
			end
			assert(run)()
		end
	end

	return function(label: TextLabel, options: Options)
		local self: Hug = {
			label = label,
			owner = Compose.currentOwner(),
			canFit = options.canFit,
			wraps = options.wraps,
			placed = options.placed,
			aligned = options.aligned,
			size = label.Size,
			mode = label.AutomaticSize,
			active = true,
			scaled = false,
			filling = true,
		}
		self.stop = textChanges(ctx, label, function(property: string)
			changed(self, property)
		end)
		if label.Parent ~= nil then
			hug(self)
		end
	end
end
