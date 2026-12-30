--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local layoutKit = require("./layout_kit")
local resolver = require("./composition_resolve")
local frameKit = require("./composition_frame")
local regionControl = require("./composition_region")
local solve = require("./composition_solver")
local claims = require("./composition_claims")
local ControlTypes = require("./control_types")
local LayoutProps = require("./layout_props")
local presentationReadiness = require("./presentation_readiness")
local preparation = require("./preparation")

local COMPOSITION_KEYS = table.freeze({ "gap", "padding", "topbar", "rows", "passive" })

type Declared = regionControl.Declared

local ENGINE_BAND = 58
local FRACTION = frameKit.FRACTION
local loadedTopbar: typeof(require("./composition_topbar"))? = nil
local loadedHidden: typeof(require("./composition_hidden"))? = nil

local function sameAreas(a: { resolver.Area }, b: { resolver.Area }): boolean
	if #a ~= #b then
		return false
	end
	for index, area in a do
		local other = b[index]
		if area.left ~= other.left or area.right ~= other.right or area.reach ~= other.reach then
			return false
		end
	end
	return true
end

local function tell(message: string)
	warn(message)
end

return function(ctx: Types.Context, UI: ControlTypes.Controls)
	local Host, read, Compose, runtime = ctx.Host, ctx.read, ctx.Compose, ctx.runtime
	local readPadding = read<<Types.Padding>>
	local readOverscan = read<<Types.OverscanInsets?>>
	local kit = layoutKit.of(ctx)
	local E, D, D2, V2 = ctx.types.Enum, ctx.types.UDim, ctx.types.UDim2, ctx.types.Vector2
	local declared: { [Instance]: Declared } = setmetatable({}, { __mode = "ks" })
	local function mark(name: string, label: string?, icon: string?, region: string): Instance
		return UI.Badge(name)({ label = label, icon = icon, name = label or region })
	end
	local function moreMark(name: string, fields: Types.FrameProps): Frame
		fields.Size = D2.fromOffset(28, 20)
		fields[#fields + 1] = Host.UICorner { CornerRadius = ctx.round }
		fields[#fields + 1] = ctx.icon("more", {
			AnchorPoint = V2.new(0.5, 0.5),
			Position = D2.fromScale(0.5, 0.5),
			Size = D2.fromOffset(16, 16),
		})
		return ctx.styled(Host.Frame(fields, name), "badge")
	end
	regionControl(ctx, UI, kit, declared, mark, moreMark)

	local titles: { [string]: string } = {}
	local function titled(zone: string): string
		local title = titles[zone]
		if title == nil then
			title = string.upper(string.sub(zone, 1, 1)) .. string.sub(zone, 2)
			titles[zone] = title
		end
		return title
	end
	local function gapOf(gap: Types.Input<Types.Space>): (ComposeTypes.Use) -> UDim
		return function(use: ComposeTypes.Use): UDim
			return D.new(0, kit.spacing(gap, use))
		end
	end

	UI.Composition = ctx.construct("Composition", function(spec: LayoutProps.CompositionProps): Frame
		local properties: Types.FrameProps = ctx.props(spec, COMPOSITION_KEYS)
		local regions: { Frame } = {}
		local helpers: { Instance } = {}
		for index = 1, #properties do
			local child = properties[index] :: GuiObject
			if declared[child] then
				table.insert(regions, child :: Frame)
			else
				assert(
					type(child) == "table" or typeof(child) == "Instance",
					"Facet Composition children must be UI.Region nodes. Put Compose.show inside a stable Region form, not around the Region."
				)
				assert(
					type(child.IsA) == "function" and child:IsA("UIFlexItem"),
					"Facet Composition children must be UI.Region nodes or a UIFlexItem. Put Compose.show inside a stable Region form, not around the Region."
				)
				table.insert(helpers, child)
			end
			properties[index] = nil
		end
		for _, helper in helpers do
			properties[#properties + 1] = helper
		end
		local gap: Types.Input<Types.Space> = if spec.gap == nil then "s" else spec.gap
		local base: Types.Input<Types.Padding> = if spec.padding == nil then "s" else spec.padding
		local literalPadding = kit.literal(base)
		local under = Compose.cell(0)
		local touch = Compose.cell(0)
		local touchAreas: ComposeTypes.Value<{ resolver.Area }> = Compose.cell({}, sameAreas)
		local direct = Compose.cell(false)
		local nested: ComposeTypes.Value<{ [string]: number }?> = Compose.cell(nil :: { [string]: number }?)
		local topGap = Compose.cell<<number?>>(nil)
		local distant = ctx.tenFoot()
		local overscan = ctx.config.environment and ctx.config.environment.overscanInsets
		properties.BorderSizePixel = 0
		local hostClearance = Compose.cell(0)
		properties.Size = if properties.Size == nil
			then function(use: ComposeTypes.Use): UDim2
				return D2.new(1, 0, 1, use(hostClearance))
			end
			else properties.Size
		properties[#properties + 1] = kit.insets(function(use: ComposeTypes.Use): Types.Padding
			local value = readPadding(base, use)
			local sides: Types.Sides = if type(value) == "table"
				then value
				else { top = value, right = value, bottom = value, left = value }
			local margins = readOverscan(overscan, use)
			local framed = use(direct)
			local within = if framed then nil else use(nested)
			local function side(name: "top" | "right" | "bottom" | "left", pixels: number): UDim
				if within then
					return D.new(0, pixels + within[name])
				end
				if framed and type(margins) == "table" then
					return D.new(0, pixels + frameKit.marginOf(margins, name))
				end
				return D.new(if framed and margins == nil and distant(use) then FRACTION[name] else 0, pixels)
			end
			local function top(pixels: number): UDim
				local clear = use(topGap)
				return if clear
					then D.new(0, pixels + math.max(clear, use(under)))
					else side("top", pixels + use(under))
			end
			return (
				{
					top = top(kit.spacing(sides.top, use, literalPadding)),
					right = side("right", kit.spacing(sides.right, use, literalPadding)),
					bottom = side("bottom", kit.spacing(sides.bottom, use, literalPadding)),
					left = side("left", kit.spacing(sides.left, use, literalPadding)),
				} :: unknown
			) :: Types.Padding
		end)
		local members: { [string]: { Frame } } = {}
		local stripRegions: { Frame } = {}
		local actionRegions: { Frame } = {}
		for order, region in regions do
			local zone = declared[region].zone
			region.LayoutOrder = order
			local home = if zone == "topbar" then "top" else zone
			if zone == "action" then
				table.insert(actionRegions, region)
				members.bottom = members.bottom or {}
				members.bottomRight = members.bottomRight or {}
			else
				members[home] = members[home] or {}
			end
			if zone == "topbar" then
				table.insert(stripRegions, region)
			elseif zone ~= "action" then
				table.insert(members[home], region)
			end
		end
		local leadsAny, trailsAny = false, false
		for _, region in stripRegions do
			leadsAny = leadsAny or declared[region].leading
			trailsAny = trailsAny or declared[region].trailing
		end
		local stripLanes = 1 + (if leadsAny then 1 else 0) + (if trailsAny then 1 else 0)
		local bandEdges = Compose.cell({ left = 0, right = 0 }, function(a, b): boolean
			return a.left == b.left and a.right == b.right
		end)
		local function stripEnd(use: ComposeTypes.Use): number
			local value = readPadding(base, use)
			local right: Types.Space? = if type(value) == "table" then value.right else value
			return math.max(kit.spacing(gap, use), kit.spacing(right, use, literalPadding) + use(bandEdges).right)
		end
		local function stripStart(use: ComposeTypes.Use, scale: number): number
			local clear, start = use(bandEdges).left, kit.spacing(gap, use)
			if clear <= 0 then
				return start
			end
			local value = readPadding(base, use)
			local left: Types.Space? = if type(value) == "table" then value.left else value
			return math.max(start, (clear + kit.spacing(left, use, literalPadding)) / scale)
		end
		local function landingFrame(name: string, alignment: Enum.HorizontalAlignment): Frame
			return Host.Frame(name)({
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				LayoutOrder = 0,
				Size = D2.new(),
				AutomaticSize = E.AutomaticSize.XY,
				Host.UIListLayout {
					SortOrder = E.SortOrder.LayoutOrder,
					HorizontalAlignment = alignment,
					Padding = gapOf(gap),
				},
			})
		end
		local landedZone: Frame? = nil
		local landedTrailing: Frame? = nil
		local landedLeading: Frame? = nil
		if #stripRegions > 0 then
			landedZone = landingFrame("Landed", E.HorizontalAlignment.Center)
			for _, region in stripRegions do
				if declared[region].trailing and landedTrailing == nil then
					landedTrailing = landingFrame("LandedTrailing", E.HorizontalAlignment.Right)
					members.topRight = members.topRight or {}
				end
				if declared[region].leading and landedLeading == nil then
					landedLeading = landingFrame("LandedLeading", E.HorizontalAlignment.Left)
					members.topLeft = members.topLeft or {}
				end
			end
		end
		local zones: { [string]: Frame } = {}
		local placed: { Frame } = {}
		local resting: resolver.Shift = { top = 0, bottom = 0, hang = 0, leanTop = 0, leanBottom = 0, lift = {} }
		local shift: ComposeTypes.Value<resolver.Shift> = Compose.cell(resting)
		local rows: ComposeTypes.Value<resolver.Rows> = Compose.cell({ top = 0, bottom = 0 })
		local extents: { [string]: ComposeTypes.Value<Vector2> } = {}
		for zone, children in members do
			local cell = resolver.CELLS[zone]
			local title = titled(zone)
			local settled: ComposeTypes.Value<Vector2> = Compose.cell(V2.zero)
			local landing = if zone == "top"
				then landedZone
				elseif zone == "topRight" then landedTrailing
				elseif zone == "topLeft" then landedLeading
				else nil
			extents[title] = settled
			local frame = frameKit.zoneFrame(
				ctx,
				title,
				cell[1],
				cell[2],
				gapOf(gap),
				if landing then { landing, table.unpack(children) } else children,
				shift,
				rows,
				settled
			)
			zones[zone] = frame
			table.insert(placed, frame)
		end
		local shelf = Host.Frame "Dropped" { BackgroundTransparency = 1, BorderSizePixel = 0, Size = D2.new() }
		local safe = Host.Frame "Zones" {
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = D2.fromScale(1, 1),
			shelf,
			table.unpack(placed),
		}
		properties[#properties + 1] = safe
		for _, region in regions do
			local entry = declared[region]
			if entry.mayDrop or entry.reveal then
				local absent = Compose.selector(entry.form)(0)
				Compose.watch(function(use: ComposeTypes.Use)
					local home = if use(absent) then shelf else region
					for _, form in entry.frames do
						if form.Parent ~= home then
							form.Parent = home
						end
					end
				end)
			end
		end
		local unfitDetails = Host.StringValue { Name = "FacetUnfitDetails", Value = "" }
		properties[#properties + 1] = unfitDetails
		local hiddenDetails = Host.StringValue { Name = "FacetHiddenDetails", Value = "" }
		properties[#properties + 1] = hiddenDetails
		local frames = ctx.config.services.RunService
		local known, inStudio = pcall(function(): boolean
			return assert(frames):IsStudio()
		end)
		local studio = known and inStudio
		local preparing = frames ~= nil and frames.PreRender ~= nil and runtime.host.frames ~= nil
		local root = kit.plain(
			if preparing
				then ctx.fade((properties :: unknown) :: Types.CanvasGroupProps, false, false)
				else Host.Frame(properties),
			spec
		)
		local function placed()
			local parent: Instance? = root.Parent
			direct:set(if parent then parent:IsA("LayerCollector") else false)
		end
		placed()
		runtime.connect(root, "AncestryChanged", placed)
		if preparing then
			ctx.fadeTo(root, 1)
			preparation.begin(ctx, root)
			local roots: { GuiObject } = {}
			for _, region in regions do
				table.insert(roots, region)
			end
			local ready = presentationReadiness(ctx, roots)
			Compose.watch(function(use: ComposeTypes.Use)
				if use(ready) then
					ctx.fadeTo(root, 0)
					preparation.finish(ctx, root)
				end
			end)
		end
		kit.underTopbar(root, under)
		kit.touchClearance(root, touch, touchAreas)
		frameKit.track(ctx, kit, root, #stripRegions > 0, distant, overscan, hostClearance, topGap, bandEdges, nested)
		local riding: (ComposeTypes.Use) -> boolean = function()
			return false
		end
		local landed: ComposeTypes.Value<{ boolean }> = Compose.cell({})
		local stripGui: ScreenGui? = nil
		local topbarBand = if #stripRegions > 0 and ctx.config.guiService
			then ctx.observe.TopbarInset(ctx.config.guiService)
			else nil
		local function barScale(use: ComposeTypes.Use): number
			local rect: Rect? = if topbarBand then use(topbarBand) else nil
			return if rect and rect.Height > 0 then rect.Height / ENGINE_BAND else 1
		end
		local function stripScale(use: ComposeTypes.Use): number
			return barScale(use) / kit.lengthScale(use)
		end
		if #stripRegions > 0 then
			local mountTopbar = loadedTopbar or require("./composition_topbar")
			loadedTopbar = mountTopbar
			riding, stripGui = mountTopbar(
				ctx,
				kit,
				declared,
				spec.topbar,
				root,
				regions,
				stripRegions,
				gapOf(gap),
				landed,
				landedZone,
				landedTrailing,
				landedLeading,
				leadsAny,
				trailsAny,
				topbarBand,
				stripScale,
				stripStart,
				stripEnd
			)
		end
		local safeUnit = ctx.layoutUnit(safe)
		local floor = ctx.hitFloor()
		local safeSize = ctx.observe.AbsoluteSize(safe)
		local actionZone = Compose.formula(function(use: ComposeTypes.Use): resolver.Zone
			local size = use(safeSize) / use(safeUnit)
			return if size.Y > size.X then "bottom" else "bottomRight"
		end)
		for _, region in actionRegions do
			runtime.decorate(region, {
				Parent = function(use: ComposeTypes.Use): Instance?
					return zones[use(actionZone)]
				end,
			})
		end
		for zone, own in members do
			local children = table.clone(own)
			if zone == "bottom" or zone == "bottomRight" then
				table.move(actionRegions, 1, #actionRegions, #children + 1, children)
			end
			local revealing = false
			for _, region in children do
				revealing = revealing or declared[region].reveal ~= nil
			end
			if revealing then
				local mountHidden = loadedHidden or require("./composition_hidden")
				loadedHidden = mountHidden
				mountHidden(
					ctx,
					UI,
					kit,
					declared,
					zone,
					children,
					zones,
					safe,
					safeUnit,
					safeSize,
					floor,
					shift,
					actionZone,
					gap,
					gapOf(gap),
					mark,
					moreMark
				)
			end
		end
		local later = runtime.scheduler()
		local placement = solve(
			ctx,
			kit,
			declared,
			regions,
			spec,
			root,
			gap,
			titled,
			studio,
			distant,
			safe,
			safeUnit,
			safeSize,
			actionZone,
			touchAreas,
			shift,
			rows,
			landed,
			extents,
			unfitDetails,
			hiddenDetails,
			later,
			riding,
			stripGui,
			stripLanes,
			topbarBand,
			stripScale,
			stripStart,
			stripEnd,
			tell
		)
		claims(ctx, root, regions, placement, later, tell)
		assert(spec.passive == nil or type(spec.passive) == "boolean", "Facet Composition passive must be a boolean")
		if spec.passive ~= false then
			local options: Types.ResponderOptions =
				{ passive = true, gameplayGuard = false, engageOnPress = false, resignOnActivate = true }
			ctx.responder(root, options)
			if stripGui then
				ctx.responder(stripGui, options)
			end
		end
		return root
	end)
end
