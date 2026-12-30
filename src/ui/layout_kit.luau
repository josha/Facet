--!strict
--!native
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local Theme = require("./theme_types")
local themeDistance = require("./theme_distance")
local adaptive = require("./adaptive")
local themeSupport = require("./theme_support")
local Kits = require("./layout_kit_types")
local attachLift = require("./layout_kit_lift")
local createChildren = require("./layout_kit_children")

export type Place = Kits.Place
export type Room = Kits.Room
export type TouchArea = Kits.TouchArea
export type Kit = Kits.Kit

local plain = Kits.plain

local function asNode(value: unknown): Instance?
	if typeof(value) == "Instance" then
		return value
	end
	if type(value) == "table" and type((value :: { IsA: unknown? }).IsA) == "function" then
		return (value :: unknown) :: Instance
	end
	return nil
end
local function asSource(value: unknown): Shared.Input<Instance?>
	return value :: Shared.Input<Instance?>
end
local function asDirective(value: unknown): (ComposeTypes.MountPoint) -> unknown
	return value :: (ComposeTypes.MountPoint) -> unknown
end

local layoutKit = {}

function layoutKit.of(ctx: Shared.Context): Kit
	return (assert(ctx.layoutKit :: Kit?, "Facet layout requires a controls context"))
end

function layoutKit.scope(Compose: Shared.ComposeModule, owner: ComposeTypes.Owner): (body: (() -> ())?) -> ()
	local current: ComposeTypes.Owner? = nil
	return function(body: (() -> ())?)
		if current then
			Compose.owner.dispose(current)
			current = nil
		end
		if body then
			local child = Compose.owner.createChild(owner)
			current = child
			Compose.withOwner(child, body)
		end
	end
end

function layoutKit.attach(ctx: Shared.Context): Kit
	local Host, read, types, config, Compose, runtime =
		ctx.Host, ctx.read, ctx.types, ctx.config, ctx.Compose, ctx.runtime
	local Enum = types.Enum
	local kit = {} :: Kit
	local live = ctx.live
	local function derive<T>(compute: (ComposeTypes.Use?) -> T, ...: unknown): Shared.Input<T>
		for index = 1, select("#", ...) do
			if live((select(index, ...))) then
				return function(use: ComposeTypes.Use): T
					return compute(use)
				end
			end
		end
		return compute(nil)
	end
	local distant: ((ComposeTypes.Use?) -> boolean)? = nil
	function kit.lengthScale(use: ComposeTypes.Use?): number
		local package = ctx.read<<Theme.ReadOnlyThemePackage?>>(ctx.config.theme, use)
		if package == nil then
			local far = distant or ctx.tenFoot()
			distant = far
			return if far(use) then adaptive.TEN_FOOT_SCALE else 1
		end
		return themeDistance.metricScale(package)
	end
	function kit.literal(value: unknown): boolean
		return not live(value)
	end
	function kit.spacing(value: Shared.Input<Shared.Space>?, use: ComposeTypes.Use?, literal: boolean?): number
		local authored = if literal == nil then not live(value) else literal
		local step = read(value, use)
		if step == nil then
			return 0
		end
		if type(step) == "number" then
			assert(step >= 0 and step < math.huge, "Facet spacing must be a finite number of pixels, 0 or more")
			return if authored then step * kit.lengthScale(use) else step
		end
		assert(type(step) == "string", "Facet spacing must be a number or a spacing step")
		local package: Theme.ReadOnlyThemePackage? = read<<Theme.ReadOnlyThemePackage?>>(config.theme, use)
		local space: { [string]: number } = if package and type(package.metrics.space) == "table"
			then package.metrics.space
			else ctx.neutralMetrics(use).space
		local pixels: number? = space[step] or ctx.neutralMetrics(use).space[step]
		assert(
			type(pixels) == "number",
			`Facet spacing step "{step}" is not in the theme; use xs, s, m, l, xl or a number`
		)
		return pixels
	end
	local function gapValue(value: Shared.Input<Shared.Space>?): Shared.Input<UDim>
		local authored = not live(value)
		return derive(function(use)
			local step = read(value, use)
			if type(step) == "number" and step < 0 then
				assert(step > -math.huge, "Facet gap must be a finite number of pixels")
				local factor = if authored then kit.lengthScale(use) else 1
				return types.UDim.new(0, math.floor(step * factor + 0.5))
			end
			return types.UDim.new(0, kit.spacing(value, use))
		end, value, if read(value) ~= nil then config.theme else nil)
	end
	function kit.insets(
		padding: Shared.Input<Shared.Padding>?,
		room: ComposeTypes.ReadOnlyValue<Room>?,
		pixels: boolean?
	): UIPadding?
		if padding == nil then
			return nil
		end
		local authored = pixels ~= true and not live(padding)
		local function side(name: "top" | "right" | "bottom" | "left"): Shared.Input<UDim>
			local function pick(use: ComposeTypes.Use?): Shared.Space?
				local value = read<<Shared.Padding?>>(padding, use)
				return if type(value) == "table" then value[name] else value
			end
			return derive(function(use)
				local value: unknown = pick(use)
				local insets = if room and use then use(room) elseif room then room:peek() else nil
				local extra = if insets == nil
					then 0
					elseif name == "top" then insets.top
					elseif name == "right" then insets.right
					elseif name == "bottom" then insets.bottom
					else insets.left
				if typeof(value) == "UDim" then
					local given = value
					return if extra > 0 then types.UDim.new(given.Scale, given.Offset + extra) else given
				end
				return types.UDim.new(0, kit.spacing(value :: Shared.Space?, use, authored) + extra)
			end, padding, if pick(nil) ~= nil then config.theme else nil, room)
		end
		return Host.UIPadding {
			PaddingTop = side("top"),
			PaddingRight = side("right"),
			PaddingBottom = side("bottom"),
			PaddingLeft = side("left"),
		}
	end
	local function valid(value: unknown, names: { [string]: boolean }): boolean
		return type(value) == "string" and names[value] == true
	end
	local extents = { fill = true, hug = true }
	local function checked(value: Shared.Extent): Shared.Extent
		if type(value) == "number" and value == value then
			return math.max(value, 0)
		end
		assert(
			valid(value, extents),
			`Facet width and height must be fill, hug or a number of pixels, got {tostring(value)}`
		)
		return value
	end
	function kit.extent(
		box: Shared.Box,
		width: Shared.Extent,
		height: Shared.Extent
	): (Shared.Input<UDim2>, Shared.Input<Enum.AutomaticSize>)
		local function resolve(use: ComposeTypes.Use?): (Shared.Extent, Shared.Extent)
			local w = read<<Shared.Extent?>>(box.width, use)
			local h = read<<Shared.Extent?>>(box.height, use)
			return checked(if w == nil then width else w), checked(if h == nil then height else h)
		end
		local function scale(value: Shared.Extent): number
			return if value == "fill" then 1 else 0
		end
		local function offset(value: Shared.Extent, factor: number): number
			if type(value) ~= "number" then
				return 0
			end
			return if factor == 1 then value else math.floor(value * factor + 0.5)
		end
		local wideAuthored, tallAuthored = not live(box.width), not live(box.height)
		return derive(function(use)
			local w: Shared.Extent, h: Shared.Extent = resolve(use)
			local factor = kit.lengthScale(use)
			return types.UDim2.new(
				scale(w),
				offset(w, if wideAuthored then factor else 1),
				scale(h),
				offset(h, if tallAuthored then factor else 1)
			)
		end, box.width, box.height, ctx.config.theme),
			derive(function(use)
				local w: Shared.Extent, h: Shared.Extent = resolve(use)
				local wide, tall = w == "hug", h == "hug"
				return if wide and tall
					then Enum.AutomaticSize.XY
					elseif wide then Enum.AutomaticSize.X
					elseif tall then Enum.AutomaticSize.Y
					else Enum.AutomaticSize.None
			end, box.width, box.height)
	end
	function kit.trimAutomatic(
		automatic: Shared.Input<Enum.AutomaticSize>,
		authored: unknown,
		box: Shared.Box
	): Shared.Input<Enum.AutomaticSize>
		if authored == nil then
			return automatic
		end
		local function resolve(use: ComposeTypes.Use?): Enum.AutomaticSize
			local base = read<<Enum.AutomaticSize>>(automatic, use)
			local size = read<<unknown>>(authored, use)
			if typeof(size) ~= "UDim2" then
				return base
			end
			local keepX = (base == Enum.AutomaticSize.X or base == Enum.AutomaticSize.XY)
				and (box.width ~= nil or (size.X.Scale == 0 and size.X.Offset == 0))
			local keepY = (base == Enum.AutomaticSize.Y or base == Enum.AutomaticSize.XY)
				and (box.height ~= nil or (size.Y.Scale == 0 and size.Y.Offset == 0))
			return if keepX and keepY
				then Enum.AutomaticSize.XY
				elseif keepX then Enum.AutomaticSize.X
				elseif keepY then Enum.AutomaticSize.Y
				else Enum.AutomaticSize.None
		end
		return if live(automatic) or live(authored) then resolve else resolve(nil)
	end
	local function edge<T>(value: Shared.Align | Shared.Distribute, start: T, center: T, finish: T): T
		return if value == "center" then center elseif value == "end" then finish else start
	end
	function kit.list(
		flow: Shared.Flow,
		vertical: Shared.Input<boolean>,
		matched: boolean?,
		padding: Shared.Input<UDim>?
	): UIListLayout
		local function column(use: ComposeTypes.Use?): boolean
			return read(vertical, use) == true
		end
		local steady = not live(vertical)
		local function uses(onColumn: unknown, onRow: unknown): boolean
			if steady then
				return if column(nil) then onColumn ~= nil else onRow ~= nil
			end
			return onColumn ~= nil or onRow ~= nil
		end
		local native: Shared.UIListLayoutProps = {
			FillDirection = derive(function(use)
				return if column(use) then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal
			end, vertical),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}
		if flow.gap ~= nil then
			native.Padding = padding or gapValue(flow.gap)
		end
		if flow.wrap ~= nil then
			native.Wraps = flow.wrap
		end
		local H, V = Enum.HorizontalAlignment, Enum.VerticalAlignment
		local function align(use: ComposeTypes.Use?): Shared.Align
			local value = read<<Shared.Align?>>(flow.align, use)
			assert(
				value == nil or valid(value, { start = true, center = true, ["end"] = true, stretch = true }),
				"Facet align must be start, center, end or stretch"
			)
			return if value == nil then "start" else value
		end
		local spread = {
			spaceBetween = Enum.UIFlexAlignment.SpaceBetween,
			spaceAround = Enum.UIFlexAlignment.SpaceAround,
			spaceEvenly = Enum.UIFlexAlignment.SpaceEvenly,
		}
		local function distribute(use: ComposeTypes.Use?): Shared.Distribute
			local value = read<<Shared.Distribute?>>(flow.distribute, use)
			assert(
				value == nil
					or valid(value, { start = true, center = true, ["end"] = true })
					or valid(value, { spaceBetween = true, spaceAround = true, spaceEvenly = true }),
				"Facet distribute must be start, center, end, spaceBetween, spaceAround or spaceEvenly"
			)
			return if value == nil then "start" else value
		end
		if uses(flow.align, flow.distribute) then
			native.HorizontalAlignment = derive(function(use)
				return edge(if column(use) then align(use) else distribute(use), H.Left, H.Center, H.Right)
			end, vertical, flow.align, flow.distribute)
		end
		if uses(flow.distribute, flow.align) then
			native.VerticalAlignment = derive(function(use)
				return edge(if column(use) then distribute(use) else align(use), V.Top, V.Center, V.Bottom)
			end, vertical, flow.align, flow.distribute)
		end
		local cross = if not matched
				and flow.align ~= nil
				and (live(flow.align) or align(nil) == "stretch")
			then flow.align
			else nil
		local main = if flow.distribute ~= nil and (live(flow.distribute) or spread[distribute(nil)])
			then flow.distribute
			else nil
		if cross ~= nil then
			native.ItemLineAlignment = derive(function(use)
				return if align(use) == "stretch"
					then Enum.ItemLineAlignment.Stretch
					else Enum.ItemLineAlignment.Automatic
			end, flow.align)
		end
		local function flex(use: ComposeTypes.Use?, stretching: boolean): Enum.UIFlexAlignment
			if stretching then
				return if cross ~= nil and align(use) == "stretch"
					then Enum.UIFlexAlignment.Fill
					else Enum.UIFlexAlignment.None
			end
			return if main ~= nil
				then spread[distribute(use)] or Enum.UIFlexAlignment.None
				else Enum.UIFlexAlignment.None
		end
		if uses(cross, main) then
			native.HorizontalFlex = derive(function(use)
				return flex(use, column(use))
			end, vertical, cross, main)
		end
		if uses(main, cross) then
			native.VerticalFlex = derive(function(use)
				return flex(use, not column(use))
			end, vertical, cross, main)
		end
		return Host.UIListLayout(native)
	end

	local children = createChildren(ctx, asNode, asSource, asDirective)
	kit.reactiveChild, kit.ordered = children.reactive, children.ordered
	function kit.assemble<P>(
		native: P,
		properties: unknown?,
		helpers: { Instance? },
		children: Shared.ChildList,
		place: ((GuiObject, number) -> ())?
	): P
		local fields = (native :: unknown) :: { [unknown]: unknown }
		for index = 1, #helpers do
			local helper = helpers[index]
			if helper then
				fields[#fields + 1] = helper
			end
		end
		for key, value in (properties or {}) :: { [unknown]: unknown } do
			if type(key) == "number" then
				fields[#fields + 1] = value
			else
				fields[key] = value
			end
		end
		for _, child in kit.ordered(children, place) do
			fields[#fields + 1] = child
		end
		return native
	end

	kit.plain = plain
	local liftWrapped = attachLift(ctx, kit)
	function kit.stack(
		children: Shared.ChildList,
		properties: Shared.FrameNativeProps?,
		flow: Shared.Flow,
		vertical: Shared.Input<boolean>,
		width: Shared.Extent?,
		height: Shared.Extent?,
		surfaced: boolean?
	): Frame
		local size, automatic = kit.extent(flow, width or "hug", height or "hug")
		local native: Shared.FrameNativeProps = {
			BorderSizePixel = 0,
			Size = size,
			AutomaticSize = automatic,
		}
		local room: ComposeTypes.Value<Room>? = if flow.padding ~= nil
			then Compose.cell({ top = 0, right = 0, bottom = 0, left = 0 })
			else nil
		local column = if live(vertical) then nil else read(vertical) == true
		local across: unknown = if column == nil
			then false
			elseif column then read(flow.width) or width
			else read(flow.height) or height
		local matched = (flow.align == "stretch" or live(flow.align))
			and (across == nil or across == "hug")
			and not live(if column then flow.width else flow.height)
		local function lifted(use: ComposeTypes.Use?): boolean
			return themeSupport.plateReach(read<<Theme.ReadOnlyThemePackage?>>(config.theme, use)) > 0
		end
		local between: ComposeTypes.Value<Room>? = if flow.gap ~= nil and lifted()
			then Compose.cell({ top = 0, right = 0, bottom = 0, left = 0 })
			else nil
		local frame: Frame? = nil
		local padding: Shared.Input<UDim>? = nil
		if flow.gap ~= nil and (between ~= nil or live(config.theme)) then
			local gap = gapValue(flow.gap)
			local owner = Compose.currentOwner()
			padding = function(use: ComposeTypes.Use): UDim
				local base = read<<UDim>>(gap, use)
				if (base.Offset <= 0 and base.Scale <= 0) or not lifted(use) then
					return base
				end
				local existing = between
				local cell: ComposeTypes.Value<Room>
				if existing ~= nil then
					cell = existing
				else
					local host = frame
					if host == nil then
						return base
					end
					local scope = owner
					if scope == nil then
						return base
					end
					local made: ComposeTypes.Value<Room> = Compose.cell({ top = 0, right = 0, bottom = 0, left = 0 })
					Compose.withOwner(scope, function()
						kit.shadowRoom(host, made, true)
					end)
					between = made
					cell = made
				end
				local held: Room = use(cell)
				local extra = if read(vertical, use) == true then held.top + held.bottom else held.left + held.right
				return types.UDim.new(base.Scale, base.Offset + extra)
			end
		end
		local list = kit.list(flow, vertical, matched, padding)
		local built = Host.Frame(kit.assemble(native, properties, { list, kit.insets(flow.padding, room) }, children))
		frame = built
		if room then
			kit.shadowRoom(built, room)
		end
		if between then
			kit.shadowRoom(built, between, true)
		end
		if matched then
			kit.match(built, column == true, function(use: ComposeTypes.Use?): boolean
				return read(flow.align, use) == "stretch"
			end)
		end
		if flow.wrap ~= nil and flow.wrap ~= false then
			liftWrapped(built, list, flow, vertical, room)
		end
		return kit.plain(built, properties, surfaced)
	end
	function kit.shadowRoom(frame: GuiObject, room: ComposeTypes.Value<Room>, hard: boolean?)
		require("./layout_kit_shadow")(ctx, frame, room, hard)
	end
	local clear: ((GuiObject, ComposeTypes.Value<number>, ComposeTypes.Value<{ TouchArea }>?) -> ())? = nil
	function kit.touchClearance(
		frame: GuiObject,
		clearance: ComposeTypes.Value<number>,
		areas: ComposeTypes.Value<{ TouchArea }>?
	)
		local run = clear or require("./layout_kit_touch")(ctx, layoutKit.scope)
		clear = run
		run(frame, clearance, areas)
	end
	local topbar: Kits.Topbar? = nil
	local function topbarKit(): Kits.Topbar
		local loaded = topbar or require("./layout_kit_topbar")(ctx)
		topbar = loaded
		return loaded
	end
	function kit.screenTop(layer: GuiBase2d): ComposeTypes.ReadOnlyValue<number>
		return topbarKit().screenTop(layer)
	end
	function kit.underTopbar(frame: GuiObject, under: ComposeTypes.Value<number>)
		topbarKit().underTopbar(frame, under)
	end
	ctx.layoutKit = kit
	return kit
end

return layoutKit
