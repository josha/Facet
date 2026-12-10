--!strict
local ControlTypes = require("./control_types")
local Types = require("./types")
local Content = require("./content_types")
local Media = require("./media_types")
local ComposeTypes = require("../vendor/compose/core")

local SEAL_STATUS: Media.Status = "error"

return function(ctx: Types.Context, UI: ControlTypes.Controls): ()
	local Host, Compose, runtime, read = ctx.Host, ctx.Compose, ctx.runtime, ctx.read
	local readValue = read<<Content.BadgeValue?>>
	local readStatus = read<<Media.Status?>>
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	local function clampToLayer(badge: GuiObject)
		local hostCell = Compose.cell<<GuiObject?>>(nil)
		local layerCell = Compose.cell<<LayerCollector?>>(nil)
		local function locate()
			local parent = badge.Parent
			local cornerHost: GuiObject? = if parent and parent:IsA("GuiObject") then parent else nil
			local found = badge:FindFirstAncestorWhichIsA("LayerCollector")
			if hostCell:peek() ~= cornerHost then
				hostCell:set(cornerHost)
			end
			if layerCell:peek() ~= found then
				layerCell:set(found)
			end
		end
		runtime.connect(badge, "AncestryChanged", locate)
		locate()
		local badgeSize = ctx.observe.AbsoluteSize(badge)
		local unit = ctx.layoutUnit(badge)
		local owner = assert(Compose.currentOwner())
		local scope: ComposeTypes.Owner? = nil
		local cornerPos = Compose.cell(V2.zero)
		local layerPos = Compose.cell(V2.zero)
		local layerSize = Compose.cell(V2.zero)
		Compose.watch(function(use: ComposeTypes.Use)
			local cornerHost = use(hostCell)
			local layer = use(layerCell)
			if scope then
				ComposeTypes.owner.dispose(scope)
				scope = nil
			end
			if cornerHost == nil or layer == nil or not layer:IsA("GuiBase2d") then
				cornerPos:set(V2.zero)
				layerPos:set(V2.zero)
				layerSize:set(V2.zero)
				return
			end
			local child = ComposeTypes.owner.createChild(owner)
			scope = child
			Compose.withOwner(child, function()
				local cp = ctx.observe.AbsolutePosition(cornerHost)
				local lp = ctx.observe.AbsolutePosition(layer)
				local ls = ctx.observe.AbsoluteSize(layer)
				Compose.watch(function(innerUse: ComposeTypes.Use)
					cornerPos:set(innerUse(cp))
					layerPos:set(innerUse(lp))
					layerSize:set(innerUse(ls))
				end)
			end)
		end)
		Compose.cleanup(function()
			if scope then
				ComposeTypes.owner.dispose(scope)
				scope = nil
			end
		end)
		runtime.decorate(badge, {
			Position = function(use: ComposeTypes.Use): UDim2
				local bounds = use(layerSize)
				local size = use(badgeSize)
				if bounds.X <= 0 or bounds.Y <= 0 or size.X <= 0 or size.Y <= 0 then
					return D2.fromScale(0, 0)
				end
				local origin = use(layerPos)
				local at = use(cornerPos)
				local scale = math.max(use(unit), 0.001)
				local margin = 2 * scale
				local halfX, halfY = size.X * 0.5, size.Y * 0.5
				local dx, dy = 0, 0
				if at.X + halfX > origin.X + bounds.X - margin then
					dx = (origin.X + bounds.X - margin) - (at.X + halfX)
				elseif at.X - halfX < origin.X + margin then
					dx = (origin.X + margin) - (at.X - halfX)
				end
				if at.Y - halfY < origin.Y + margin then
					dy = (origin.Y + margin) - (at.Y - halfY)
				elseif at.Y + halfY > origin.Y + bounds.Y - margin then
					dy = (origin.Y + bounds.Y - margin) - (at.Y + halfY)
				end
				if dx == 0 and dy == 0 then
					return D2.fromScale(0, 0)
				end
				return D2.fromOffset(math.round(dx / scale), math.round(dy / scale))
			end,
		})
	end
	local function words(value: Content.BadgeValue?): string
		if value == true then
			return "•"
		elseif type(value) == "number" then
			assert(
				value == value and value % 1 == 0 and value >= 0,
				"Facet UI.badged: a count must be a whole number of 0 or more"
			)
			return if value > 99 then "99+" elseif value == 0 then "" else tostring(value)
		elseif type(value) == "string" then
			return value
		end
		assert(value == nil or value == false, "Facet UI.badged: value must be a string, a count, true, false or nil")
		return ""
	end
	UI.badged = function(
		host: GuiObject,
		value: Types.Input<Content.BadgeValue?>,
		options: Content.BadgedOptions?
	): Frame
		assert((host :: Instance?) and host:IsA("GuiObject"), "Facet UI.badged: host must be a GuiObject")
		assert(
			options == nil or type(options) == "table",
			"Facet UI.badged: options must be a table with direction and status"
		)
		local settings: Content.BadgedOptions = options or {}
		for key in (settings :: unknown) :: { [unknown]: unknown } do
			assert(key == "direction" or key == "status", `Facet UI.badged: unknown option '{tostring(key)}'`)
		end
		local direction, status = settings.direction, settings.status
		assert(
			direction == nil or direction == "ltr" or direction == "rtl",
			"Facet UI.badged: direction must be ltr or rtl"
		)
		assert(Compose.currentOwner() ~= nil, "Facet UI.badged: build a badged host inside runtime.mount")
		local function tone(use: ComposeTypes.Use): Media.Status
			local current: Media.Status? = readStatus(status, use)
			return current or SEAL_STATUS
		end
		words(readValue(value))
		local text = function(use: ComposeTypes.Use): string
			return words(readValue(value, use))
		end
		local list = Host.UIListLayout {
			FillDirection = E.FillDirection.Vertical,
			SortOrder = E.SortOrder.LayoutOrder,
		}
		local corner: Frame
		corner = Host.Frame "Corner" {
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = D2.fromOffset(0, 0),
			Position = D2.fromScale(if direction == "rtl" then 0 else 1, 0),
			ZIndex = host.ZIndex + 2,
			Compose.show(function(use: ComposeTypes.Use): boolean
				return readValue(value, use) == true
			end, function()
				local dot = UI.StatusIndicator {
					Name = "CornerDot",
					form = "dot",
					status = tone,
					AnchorPoint = V2.new(0.5, 0.5),
					Position = D2.fromScale(0, 0),
					ZIndex = host.ZIndex + 2,
				}
				clampToLayer(dot)
				return dot
			end),
			Compose.show(function(use: ComposeTypes.Use): boolean
				return readValue(value, use) ~= true and text(use) ~= ""
			end, function()
				local badge = UI.Badge {
					Name = "CornerBadge",
					label = text,
					status = tone,
					AnchorPoint = V2.new(0.5, 0.5),
					Position = D2.fromScale(0, 0),
					ZIndex = host.ZIndex + 2,
				}
				clampToLayer(badge)
				return badge
			end),
		}
		local wrapper = Host.Frame(host.Name .. "+badge")({
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			LayoutOrder = host.LayoutOrder,
			Size = D2.fromOffset(0, 0),
			AutomaticSize = E.AutomaticSize.XY,
			list,
			host,
			Host.Folder "Seal" {
				corner,
			},
		})
		return wrapper
	end
end
