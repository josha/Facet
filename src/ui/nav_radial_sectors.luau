--!strict
local geometry = require("./nav_radial_geometry")
local layoutKit = require("./layout_kit")
local Types = require("./types")
local Radial = require("./radial_types")
local Navigation = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local MenuTypes = require("./nav_radial_menu")
local ArrangementTypes = require("./nav_radial_layout")
local createSector = require("./nav_radial_sector")
local Paint = require("./nav_radial_sector_paint")

export type Paint<V> = {
	enter: () -> (),
	transparency: (use: ComposeTypes.Use) -> number,
	buttons: { [string]: TextButton },
	iconic: (use: ComposeTypes.Use, live: Radial.Sector<V>) -> boolean,
	focus: ComposeTypes.FocusScope<string>,
	gui: GuiService?,
	panel: ScrollingFrame,
	listWidth: ComposeTypes.ReadOnlyValue<number>,
	listHeaderHeight: ComposeTypes.Value<number>,
	listHeader: Frame,
	headerHeight: (ComposeTypes.Use) -> number,
}

local REVEAL_FRAMES = 10

return function<V>(
	ctx: Types.Context,
	UI: MenuTypes.Controls,
	surfaces: Navigation.Surfaces,
	lists: layoutKit.Kit,
	menu: MenuTypes.Menu<V>,
	arrangement: ArrangementTypes.Arrangement<V>,
	layoutUnit: ComposeTypes.ReadOnlyValue<number>,
	phase: Navigation.PresencePhase?
): Paint<V>
	local Host, Compose, runtime, read = ctx.Host, ctx.Compose, ctx.runtime, ctx.read
	local E, D2 = ctx.types.Enum, ctx.types.UDim2
	local spec = menu.spec
	local reduced = menu.reduced
	local following = arrangement.following
	local captionPadding, wordWidths, sectors, fallback =
		arrangement.captionPadding, arrangement.wordWidths, arrangement.sectors, arrangement.fallback
	local entry = runtime.timeline({ duration = ctx.metric("motion.radial.enter") })
	Compose.watch(function(use: ComposeTypes.Use)
		use(arrangement.centerTarget)
		if entry.completed:peek() then
			following:set(true)
		end
	end)
	local spreadFrom = ctx.metric("motion.materialize.radialSpread")
	local fading = runtime.tween(function(use: ComposeTypes.Use)
		return if phase and use(phase.exiting) then 1 else 0
	end, { seconds = ctx.metric("motion.radial.exit") })
	local function spread(use: ComposeTypes.Use): number
		if reduced(use) then
			return 1
		end
		local present = ctx.motionEase("present", use)
		local shown = present(use(entry.progress)) * (1 - present(use(fading)))
		return spreadFrom + (1 - spreadFrom) * shown
	end
	local function transparency(use: ComposeTypes.Use): number
		if reduced(use) then
			return 0
		end
		return math.max(1 - use(entry.progress), use(fading))
	end
	local buttons: { [string]: TextButton } = {}
	local fittedWidths: ComposeTypes.Value<{ [string]: number }> = Compose.cell({})
	local function iconSide(use: ComposeTypes.Use): number
		return if spec.iconSize ~= nil
			then read<<number>>(spec.iconSize, use)
			else ctx.controlSize(nil, "iconSize", use)
	end
	local function iconic(use: ComposeTypes.Use, live: Radial.Sector<V>): boolean
		if live.list then
			return false
		end
		if menu.glyphOnly(live.item) then
			return true
		end
		local item = live.item
		local icon = item.icon ~= nil or (item.compactLabel ~= nil and item.compactLabel.icon ~= nil)
		if not icon or live.sharedIcon == true then
			return false
		end
		local padding = captionPadding(use)
		local button = buttons[live.key]
		local inset = button and button:FindFirstChildWhichIsA("UIPadding")
		if inset then
			local left: UDim = inset:GetStyled("PaddingLeft")
			local right: UDim = inset:GetStyled("PaddingRight")
			padding = left.Offset + right.Offset
		end
		local width = math.min(geometry.labelBounds(live, 40).w, use(fittedWidths)[live.key] or math.huge)
		return (use(wordWidths)[live.key] or 0) + padding > width
	end
	local focus = Compose.createFocusScope({
		from = sectors,
		key = function(sector: Radial.Sector<V>)
			return sector.key
		end,
		disabled = function(sector: Radial.Sector<V>)
			return read(sector.item.enabled) == false
		end,
		position = function(sector: Radial.Sector<V>)
			return if sector.list then 0 else sector.x, if sector.list then sector.index * 48 else sector.y
		end,
		autoFocus = false,
	})
	local selectingInput = surfaces.selecting()
	Compose.watch(function(use: ComposeTypes.Use)
		if selectingInput(use) and use(focus.current) == nil and #use(sectors) > 0 then
			focus.first()
		end
	end)
	local gui = surfaces.service("GuiService")
	local listHeaderHeight = Compose.cell(0)
	local function headerHeight(use: ComposeTypes.Use): number
		return math.max(
			ctx.metric("targetSizes.minimum", use),
			menu.painted(use),
			math.ceil(use(listHeaderHeight)) + ctx.metric("space.s", use)
		)
	end
	local listHeader = Host.Frame "ListHeader" {
		BackgroundTransparency = 1,
		LayoutOrder = -1,
		Size = function(use: ComposeTypes.Use): UDim2
			return if use(fallback) then D2.new(1, 0, 0, headerHeight(use)) else D2.fromScale(1, 1)
		end,
	}
	local listWidth = Compose.formula(function(use: ComposeTypes.Use): number
		local width = ctx.metric("controls.popup.panelWidth", use)
		local words = use(wordWidths)
		for _, sector in use(sectors) do
			local item = sector.item
			local icon = item.icon or (item.compactLabel and item.compactLabel.icon)
			local content = (words[sector.key] or 0)
				+ captionPadding(use)
				+ (if icon then ctx.controlSize(nil, "iconSize", use) + ctx.metric("space.s", use) else 0)
			width = math.max(width, content + 2 * ctx.metric("space.m", use) + 8)
		end
		return math.min(width, math.max(0, use(arrangement.viewport).X - 32))
	end)
	local frames = ctx.runtime.host.frames
	local measureDeadline = Compose.cell(frames == nil or ctx.config.services.TextService == nil)
	if frames and not measureDeadline:peek() then
		Compose.watch(function(use: ComposeTypes.Use)
			if not use(fallback) or measureDeadline:peek() then
				return
			end
			local count = 0
			local stop: () -> ()
			stop = frames.onFrame(function()
				count += 1
				if count >= REVEAL_FRAMES then
					stop()
					measureDeadline:set(true)
				end
			end)
			Compose.cleanup(stop)
		end)
	end
	local renderSector = createSector(ctx, UI, surfaces, menu, arrangement, layoutUnit, {
		playback = entry,
		spread = spread,
		transparency = transparency,
		buttons = buttons,
		fittedWidths = fittedWidths,
		iconSide = iconSide,
		iconic = iconic,
		focus = focus,
	})
	local attributes: Types.Attributes = {
		Presentation = function(use: ComposeTypes.Use)
			return if use(fallback) then "list" else "radial"
		end,
	}
	local panelProps: Types.ScrollingFrameNativeProps = {
		Name = "RadialPanel",
		BackgroundTransparency = function(use: ComposeTypes.Use)
			return if use(fallback) then 0 else 1
		end,
		Size = function(use: ComposeTypes.Use)
			if not use(fallback) then
				return D2.fromScale(1, 1)
			end
			local height = headerHeight(use) + #use(sectors) * 48 + 16
			return D2.fromOffset(use(listWidth), math.min(height, math.max(0, use(arrangement.viewport).Y - 32)))
		end,
		Position = function(use: ComposeTypes.Use)
			return if use(fallback) then D2.new(0.5, -use(listWidth) / 2, 0, 16) else D2.fromOffset(0, 0)
		end,
		Active = function(use: ComposeTypes.Use)
			return use(fallback) or not spec.centerPassThrough
		end,
		Interactable = menu.opened,
		Selectable = false,
		CanvasSize = D2.fromOffset(0, 0),
		AutomaticCanvasSize = function(use: ComposeTypes.Use)
			return if use(fallback) then E.AutomaticSize.Y else E.AutomaticSize.None
		end,
		ScrollingEnabled = fallback,
		ClipsDescendants = fallback,
		ScrollBarThickness = function(use: ComposeTypes.Use)
			return if use(fallback) then 6 else 0
		end,
		Attributes = attributes,
		Visible = function(use: ComposeTypes.Use): boolean
			if not use(fallback) or use(measureDeadline) then
				return true
			end
			local words = use(wordWidths)
			for _, sector in use(sectors) do
				local label = ctx.read<<string>>(sector.item.label, use)
				if label ~= "" and words[sector.key] == nil then
					return false
				end
			end
			return true
		end,
		listHeader,
		Compose.show(fallback, function()
			return Compose.fragment(function()
				return { lists.list({ gap = 4 }, true), ctx.padding(8, 8) }
			end)
		end),
		Compose.keyed({
			from = function(use: ComposeTypes.Use)
				local entries: { string } = {}
				local function visit(items: { Radial.RadialItem<V> }, prefix: string)
					for _, item in items do
						local key = prefix .. "/" .. item.id
						table.insert(entries, key)
						if item.children then
							visit(
								read<<{ Radial.RadialItem<V> }>>(item.children, use),
								if prefix == "" then item.id else key
							)
						end
					end
					if spec.center and spec.center ~= "back" and not menu.corner then
						table.insert(entries, prefix .. "/$navigation")
					end
				end
				visit(read<<{ Radial.RadialItem<V> }>>(spec.items, use), "")
				return entries
			end,
			render = function(key: ComposeTypes.ReadOnlyValue<string>)
				return renderSector(key)
			end,
		}),
	}
	local panel = Host.ScrollingFrame(panelProps)
	Compose.watch(function(use: ComposeTypes.Use)
		Paint.setTag(panel, "facet-panel", use(fallback))
	end)
	return {
		enter = function()
			entry:restart()
			if read(selectingInput) then
				focus.first()
			end
		end,
		transparency = transparency,
		buttons = buttons,
		iconic = iconic,
		focus = focus,
		gui = gui,
		panel = panel,
		listWidth = listWidth,
		listHeaderHeight = listHeaderHeight,
		listHeader = listHeader,
		headerHeight = headerHeight,
	}
end
