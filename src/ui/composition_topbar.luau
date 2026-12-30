--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local layoutKit = require("./layout_kit")
local Region = require("./composition_region")
local regionPresence = require("./region_presence")

type Declared = Region.Declared

local ENGINE_BUTTON = 44
local ENGINE_MARGIN = 2

return function(
	ctx: Types.Context,
	kit: layoutKit.Kit,
	declared: { [Instance]: Declared },
	topbar: Types.Input<boolean>?,
	root: GuiObject,
	regions: { Frame },
	stripRegions: { Frame },
	padding: (ComposeTypes.Use) -> UDim,
	landed: ComposeTypes.Value<{ boolean }>,
	landedZone: Frame?,
	landedTrailing: Frame?,
	landedLeading: Frame?,
	leadsAny: boolean,
	trailsAny: boolean,
	topbarBand: ComposeTypes.ReadOnlyValue<Rect>?,
	stripScale: (ComposeTypes.Use) -> number,
	stripStart: (ComposeTypes.Use, number) -> number,
	stripEnd: (ComposeTypes.Use) -> number
): ((ComposeTypes.Use) -> boolean, ScreenGui)
	local Host, read, Compose, runtime = ctx.Host, ctx.read, ctx.Compose, ctx.runtime
	local E, D, D2 = ctx.types.Enum, ctx.types.UDim, ctx.types.UDim2
	local screen = Compose.cell<<ScreenGui?>>(nil)
	local holder = Compose.cell<<Instance?>>(nil)
	local enabled = Compose.cell(true)
	local owner = assert(Compose.currentOwner())
	local rescope = layoutKit.scope(Compose, owner)
	local function locate()
		if Compose.owner.isDisposed(owner) then
			return
		end
		local host = root:FindFirstAncestorWhichIsA("ScreenGui")
		if not host then
			local surface = root:FindFirstAncestorWhichIsA("SurfaceGui")
			local source = if surface then ctx.overlayHosts[surface] else nil
			if source and source:IsA("ScreenGui") then
				host = source
			end
		end
		rescope(function()
			local sources: { ComposeTypes.ReadOnlyValue<boolean> } = {}
			local at: Instance? = root
			while at and not at:IsA("LayerCollector") do
				if at:IsA("GuiObject") then
					table.insert(sources, ctx.observe.Visible(at))
				end
				at = at.Parent
			end
			if host then
				table.insert(sources, ctx.observe.Enabled(host))
			end
			Compose.watch(function(use: ComposeTypes.Use)
				local shown = true
				for _, source in sources do
					if use(source) == false then
						shown = false
					end
				end
				enabled:set(shown)
			end)
		end)
		screen:set(host)
		holder:set(if host then host.Parent else nil)
	end
	runtime.connect(root, "AncestryChanged", locate)
	locate()
	local band = topbarBand
	local function riding(use: ComposeTypes.Use): boolean
		local rect: Rect? = if band then use(band) else nil
		return read(topbar, use) ~= false and use(holder) ~= nil and rect ~= nil and rect.Width > 0
	end
	local function row(name: string, alignment: Enum.HorizontalAlignment, fields: Types.FrameProps): Frame
		fields.BackgroundTransparency = 1
		fields.BorderSizePixel = 0
		fields[#fields + 1] = Host.UIListLayout {
			FillDirection = E.FillDirection.Horizontal,
			SortOrder = E.SortOrder.LayoutOrder,
			HorizontalAlignment = alignment,
			VerticalAlignment = E.VerticalAlignment.Center,
			Padding = padding,
		}
		return Host.Frame(fields, name)
	end
	local leadingRow = row("Leading", E.HorizontalAlignment.Left, {
		LayoutOrder = 1,
		Size = D2.new(),
		AutomaticSize = E.AutomaticSize.XY,
		Visible = leadsAny,
	})
	local middleRow = row("Middle", E.HorizontalAlignment.Center, {
		LayoutOrder = 2,
		Size = D2.fromScale(0, 1),
		Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill },
	})
	local trailingRow = row("Trailing", E.HorizontalAlignment.Right, {
		LayoutOrder = 3,
		Size = D2.new(),
		AutomaticSize = E.AutomaticSize.XY,
		Visible = trailsAny,
	})
	local topbarZone = row("Topbar", E.HorizontalAlignment.Left, {
		Size = function(use: ComposeTypes.Use): UDim2
			local scale = stripScale(use)
			return D2.fromScale(1 / scale, 1 / scale)
		end,
		Host.UIScale { Scale = stripScale },
		Host.UIPadding {
			PaddingTop = function(use: ComposeTypes.Use): UDim
				local rect: Rect? = if band then use(band) else nil
				local tall = if rect then rect.Height / stripScale(use) else 0
				return D.new(0, math.max(0, tall - (ENGINE_BUTTON + ENGINE_MARGIN) * kit.lengthScale(use)))
			end,
			PaddingBottom = function(use: ComposeTypes.Use): UDim
				return D.new(0, ENGINE_MARGIN * kit.lengthScale(use))
			end,
			PaddingLeft = function(use: ComposeTypes.Use): UDim
				return D.new(0, stripStart(use, stripScale(use)))
			end,
			PaddingRight = function(use: ComposeTypes.Use): UDim
				return D.new(0, stripEnd(use) / stripScale(use))
			end,
		},
		leadingRow,
		middleRow,
		trailingRow,
	})
	for _, region in stripRegions do
		local home = if declared[region].leading
			then leadingRow
			elseif declared[region].trailing then trailingRow
			else middleRow
		local landing = if declared[region].trailing
			then assert(landedTrailing)
			elseif declared[region].leading then assert(landedLeading)
			else assert(landedZone)
		local order = assert(table.find(regions, region))
		runtime.decorate(region, {
			Parent = function(use: ComposeTypes.Use): Instance?
				return if riding(use) and not use(landed)[order] then home else landing
			end,
		})
	end
	local function holdsLanded(landing: Frame?, lane: (Declared) -> boolean)
		if landing == nil then
			return
		end
		runtime.decorate(landing, {
			Visible = function(use: ComposeTypes.Use): boolean
				local rides, down = riding(use), use(landed)
				for _, region in stripRegions do
					local order = assert(table.find(regions, region))
					if lane(declared[region]) and (not rides or down[order]) and use(regionPresence[region]) then
						return true
					end
				end
				return false
			end,
		})
	end
	holdsLanded(landedTrailing, function(entry: Declared): boolean
		return entry.trailing
	end)
	holdsLanded(landedLeading, function(entry: Declared): boolean
		return entry.leading
	end)
	holdsLanded(landedZone, function(entry: Declared): boolean
		return not entry.trailing and not entry.leading
	end)
	local hostSheet = Compose.cell<<StyleSheet?>>(nil)
	Compose.watch(function(use: ComposeTypes.Use)
		local host = use(screen)
		if not host then
			return
		end
		local function follow()
			local link = host:FindFirstChildWhichIsA("StyleLink")
			if link then
				hostSheet:set(link.StyleSheet)
			end
		end
		local watched: { [Instance]: true } = {}
		local follows = Compose.bindOwner(function(child: Instance)
			if child:IsA("StyleLink") then
				if not watched[child] then
					watched[child] = true
					runtime.connect(child, "Changed", follow)
				end
				follow()
			end
		end)
		for _, child in host:GetChildren() do
			follows(child)
		end
		runtime.connect(host, "ChildAdded", follows)
	end)
	local created = Host.ScreenGui "CompositionTopbar" {
		ResetOnSpawn = false,
		ZIndexBehavior = E.ZIndexBehavior.Sibling,
		ScreenInsets = E.ScreenInsets.TopbarSafeInsets,
		DisplayOrder = function(use: ComposeTypes.Use): number
			local host = use(screen)
			return if host then host.DisplayOrder - 1 else 0
		end,
		Enabled = enabled,
		Host.StyleLink { StyleSheet = hostSheet },
		topbarZone,
	}
	Compose.watch(function(use: ComposeTypes.Use)
		local host = use(screen)
		if host then
			ctx.overlayHosts[created] = host
		end
	end)
	runtime.decorate(created, {
		Parent = function(use: ComposeTypes.Use): Instance?
			return if riding(use) then use(holder) else nil
		end,
	})
	return riding, created
end
