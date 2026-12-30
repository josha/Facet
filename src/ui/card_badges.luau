--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local Content = require("./content_types")
local ControlTypes = require("./control_types")
local MediaProps = require("./media_props")
local facts = require("./card_facts")

local nonempty = facts.nonempty

return function(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	badges: Content.CardBadges
): (Frame, (ComposeTypes.Use) -> { string })
	local Host, Compose, read = ctx.Host, ctx.Compose, ctx.read
	local E, D2, D = ctx.types.Enum, ctx.types.UDim2, ctx.types.UDim
	local function spaceS(use: ComposeTypes.Use): UDim
		return D.new(0, ctx.metric("space.s", use))
	end
	local layerProps: Types.FrameProps = {
		Name = "Badges",
		BackgroundTransparency = 1,
		Size = D2.fromScale(1, 1),
		ZIndex = 2,
		Host.UIPadding {
			PaddingLeft = spaceS,
			PaddingRight = spaceS,
			PaddingTop = spaceS,
			PaddingBottom = spaceS,
		},
	}
	local widths: { [string]: ComposeTypes.Value<number> } = { Leading = Compose.cell(0), Trailing = Compose.cell(0) }
	local onArt: { [string]: ComposeTypes.Value<boolean> } =
		{ Leading = Compose.cell(true), Trailing = Compose.cell(true) }
	local function corner(name: string, badge: Content.CardBadge?, x: number)
		if badge == nil then
			return
		end
		local label = badge.label
		local last = ""
		local function marked(use: ComposeTypes.Use): boolean
			return badge.name ~= nil and nonempty(read(badge.icon, use))
		end
		local shown = function(use: ComposeTypes.Use): boolean
			return label == nil or nonempty(read(label, use)) or marked(use)
		end
		local props: MediaProps.BadgeProps = {
			label = function(use: ComposeTypes.Use): string?
				local value = read<<string?>>(label, use)
				if type(value) == "string" and nonempty(value) then
					last = value
				elseif marked(use) then
					return nil
				end
				return if label == nil then nil else last
			end,
			status = badge.status,
			icon = badge.icon,
			name = badge.name,
			Visible = onArt[name],
		}
		local holder: Types.FrameNativeProps = {
			Name = name,
			BackgroundTransparency = 1,
			AnchorPoint = ctx.types.Vector2.new(x, 0),
			Position = D2.fromScale(x, 0),
			Size = D2.fromOffset(0, 0),
			AutomaticSize = E.AutomaticSize.XY,
			Compose.show(shown, function()
				local pill = UI.Badge(props)
				pill:AddTag("facet-badge-on-media")
				local size = ctx.observe.AbsoluteSize(pill)
				Compose.watch(function(use: ComposeTypes.Use)
					widths[name]:set(use(size).X)
				end)
				Compose.cleanup(function()
					widths[name]:set(0)
				end)
				return pill
			end),
		}
		layerProps[#layerProps + 1] = Host.Frame(holder)
	end
	corner("Leading", badges.leading, 0)
	corner("Trailing", badges.trailing, 1)
	local trailingLabel = if badges.trailing then badges.trailing.label else nil
	local leadingLabel = if badges.leading then badges.leading.label else nil
	local function moved(use: ComposeTypes.Use): { string }
		local list: { string } = {}
		local function add(name: string, label: Content.Input<string?>?)
			local value = read<<string?>>(label, use)
			if not use(onArt[name]) and type(value) == "string" and nonempty(value) then
				table.insert(list, value)
			end
		end
		add("Trailing", trailingLabel)
		add("Leading", leadingLabel)
		return list
	end
	local badgeArea = Host.Frame(layerProps)
	local area, unit = ctx.observe.AbsoluteSize(badgeArea), ctx.layoutUnit(badgeArea)
	Compose.watch(function(use: ComposeTypes.Use)
		local leading, trailing = use(widths.Leading), use(widths.Trailing)
		local room = use(area).X
		local space = ctx.metric("space.s", use) * use(unit)
		local function alone(width: number): boolean
			return width <= 0 or room <= 0 or width + 2 * space <= room
		end
		local keepsTrailing = alone(trailing)
		onArt.Trailing:set(keepsTrailing)
		onArt.Leading:set(
			if keepsTrailing and trailing > 0
				then leading <= 0 or room <= 0 or leading + trailing + 3 * space <= room
				else alone(leading)
		)
	end)
	return badgeArea, moved
end
