--!strict
--!native
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local extentMatch = require("./extent_match")
local sizeFloor = require("./size_floor")
local Theme = require("./theme_types")
local themeDistance = require("./theme_distance")
local adaptive = require("./adaptive")
local gameplayHold = require("./gameplay_hold")
local multiTouch = require("./multi_touch")
local themeSupport = require("./theme_support")

export type Place = (GuiObject, number) -> ()
export type Room = { top: number, right: number, bottom: number, left: number }
export type TouchArea = { left: number, right: number, reach: number }

type PlainProps = {
	read BackgroundTransparency: unknown?,
	read BackgroundColor3: unknown?,
	read BorderSizePixel: unknown?,
}

local function plain<N>(node: N & Instance, properties: PlainProps?, surfaced: boolean?): N & Instance
	if properties == nil or properties.BackgroundTransparency == nil then
		node:AddTag("facet-layout")
		if surfaced ~= true and (properties == nil or properties.BackgroundColor3 == nil) and node:IsA("GuiObject") then
			node.BackgroundTransparency = 1
			if properties == nil or properties.BorderSizePixel == nil then
				node.BorderSizePixel = 0
			end
		end
	end
	return node
end

export type Kit = {
	spacing: (Shared.Input<Shared.Space>?, ComposeTypes.Use?, boolean?) -> number,
	insets: (Shared.Input<Shared.Padding>?, ComposeTypes.ReadOnlyValue<Room>?, boolean?) -> UIPadding?,
	shadowRoom: (GuiObject, ComposeTypes.Value<Room>, boolean?) -> (),
	extent: (Shared.Box, Shared.Extent, Shared.Extent) -> (Shared.Input<UDim2>, Shared.Input<Enum.AutomaticSize>),
	trimAutomatic: (Shared.Input<Enum.AutomaticSize>, unknown, Shared.Box) -> Shared.Input<Enum.AutomaticSize>,
	lengthScale: (ComposeTypes.Use?) -> number,
	literal: (unknown) -> boolean,
	list: (Shared.Flow, Shared.Input<boolean>, boolean?, Shared.Input<UDim>?) -> UIListLayout,
	underTopbar: (GuiObject, ComposeTypes.Value<number>) -> (),
	screenTop: (GuiBase2d) -> ComposeTypes.ReadOnlyValue<number>,
	touchClearance: (GuiObject, ComposeTypes.Value<number>, ComposeTypes.Value<{ TouchArea }>?) -> (),
	ordered: (Shared.ChildList, Place?) -> { ComposeTypes.Child },
	assemble: <P>(P, unknown?, { Instance? }, Shared.ChildList, Place?) -> P,
	plain: typeof(plain),
	stack: (
		Shared.ChildList,
		Shared.FrameNativeProps?,
		Shared.Flow,
		Shared.Input<boolean>,
		Shared.Extent?,
		Shared.Extent?,
		boolean?
	) -> Frame,
	liftTarget: (GuiObject) -> GuiObject,
	intrinsic: (GuiObject, boolean, number) -> number,
	rigid: (GuiObject, number) -> number,
	natural: (GuiObject, number, (TextLabel | TextButton | TextBox) -> number) -> number,
	hold: (GuiObject) -> (number, boolean) -> boolean,
	lifter: (GuiObject, "x" | "y", "self"?) -> (number) -> boolean,
	follow: (GuiObject, "x" | "y", (ComposeTypes.Use?) -> number) -> () -> boolean,
	match: (Frame, boolean, (ComposeTypes.Use?) -> boolean) -> (),
	frameless: () -> boolean,
	nextFrame: (() -> ()) -> () -> (),
}

local STICK_REACH = 1.5

local function wrapScale(stack: Frame): number
	local scale = 1
	local at: Instance? = stack
	while at and not at:IsA("LayerCollector") do
		if at:IsA("GuiObject") then
			local transform = at:FindFirstChildWhichIsA("UIScale")
			if transform then
				scale *= transform.Scale
			end
		end
		at = at.Parent
	end
	return if scale > 0 then scale else 1
end

local layoutKit = {}

function layoutKit.of(ctx: Shared.Context): Kit
	return (assert(ctx.layoutKit :: Kit?, "Facet layout requires a controls context"))
end

function layoutKit.attach(ctx: Shared.Context): Kit
	local Host, read, types, config, Compose, runtime =
		ctx.Host, ctx.read, ctx.types, ctx.config, ctx.Compose, ctx.runtime
	local Enum = types.Enum
	local kit = {} :: Kit
	local function live(value: unknown): boolean
		return Compose.isValue(value) or type(value) == "function"
	end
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
	function kit.shadowRoom(frame: GuiObject, room: ComposeTypes.Value<Room>, hard: boolean?)
		local function measure()
			local top, right, bottom, left = 0, 0, 0, 0
			for _, child in frame:GetChildren() do
				if child:IsA("GuiObject") and child.Visible then
					for _, item in child:GetChildren() do
						if item:IsA("UIShadow") and item.Enabled then
							local shadow = item
							local blur = if hard then 0 else shadow.BlurRadius.Offset
							local ox, oy = shadow.Offset.X.Offset, shadow.Offset.Y.Offset
							local sx, sy = shadow.Spread.X.Offset, shadow.Spread.Y.Offset
							top = math.max(top, -oy + sy + blur)
							bottom = math.max(bottom, oy + sy + blur)
							left = math.max(left, -ox + sx + blur)
							right = math.max(right, ox + sx + blur)
						end
					end
				end
			end
			local now = room:peek()
			if now.top ~= top or now.right ~= right or now.bottom ~= bottom or now.left ~= left then
				room:set({ top = top, right = right, bottom = bottom, left = left })
			end
		end
		local owner = assert(Compose.currentOwner(), "Facet stack shadow room needs an owner")
		local function connect(node: Instance, event: string, handler: (...unknown) -> ()): () -> ()
			return Compose.withOwner(owner, function(): () -> ()
				return runtime.connect(node, event, handler)
			end)
		end
		local stops: { [Instance]: { () -> () } } = {}
		local function forget(item: Instance)
			local list = stops[item]
			if list then
				for _, stop in list do
					stop()
				end
			end
			stops[item] = nil
		end
		local function watchShadow(item: Instance)
			if item:IsA("UIShadow") and stops[item] == nil then
				stops[item] = { connect(item, "Changed", measure) }
			end
		end
		local function watchChild(child: Instance)
			if not child:IsA("GuiObject") or stops[child] ~= nil then
				return
			end
			stops[child] = {
				connect(child, "Changed", function(property: unknown)
					if property == "Visible" then
						measure()
					end
				end),
				connect(child, "ChildAdded", function(added: unknown)
					local item = added :: Instance
					if item:IsA("UIShadow") then
						watchShadow(item)
						measure()
					end
				end),
				connect(child, "ChildRemoved", function(removed: unknown)
					local item = removed :: Instance
					if item:IsA("UIShadow") then
						forget(item)
						measure()
					end
				end),
			}
			for _, item in child:GetChildren() do
				watchShadow(item)
			end
		end
		for _, child in frame:GetChildren() do
			watchChild(child)
		end
		connect(frame, "ChildAdded", function(added: unknown)
			local child = added :: Instance
			watchChild(child)
			measure()
		end)
		connect(frame, "ChildRemoved", function(removed: unknown)
			local child = removed :: Instance
			if child:IsA("GuiObject") then
				for _, item in child:GetChildren() do
					forget(item)
				end
				forget(child)
				measure()
			end
		end)
		measure()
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

	local SPAN = 65536
	local STEP = 64
	local readInstance = ctx.read<<Instance?>>
	local function isNode(value: unknown): boolean
		if typeof(value) == "Instance" then
			return true
		end
		return type(value) == "table" and type((value :: { IsA: unknown? }).IsA) == "function"
	end
	local function wrapReactiveChild(source: Shared.Input<Instance?>): ComposeTypes.Directive
		return function(mountPoint: ComposeTypes.MountPoint)
			local hostOwner = assert(Compose.currentOwner())
			local branchOwner: ComposeTypes.Owner? = nil
			local current: Instance? = nil
			local function clear()
				if current ~= nil then
					mountPoint.remove(current)
					current = nil
				end
				if branchOwner ~= nil then
					Compose.owner.dispose(branchOwner)
					branchOwner = nil
				end
			end
			Compose.watch(function(use: ComposeTypes.Use)
				clear()
				local nextOwner = Compose.owner.createChild(hostOwner)
				branchOwner = nextOwner
				local nextValue = Compose.withOwner(nextOwner, function()
					return readInstance(source, use)
				end)
				if nextValue ~= nil and isNode(nextValue) then
					current = nextValue
					mountPoint.insert(nextValue)
				end
			end)
			Compose.cleanup(clear)
		end
	end
	local function appendNormalized(list: { unknown }, raw: unknown, depth: number, seen: { [unknown]: boolean }): ()
		if raw == nil or raw == false then
			return
		end
		if type(raw) == "function" or Compose.isValue(raw) or isNode(raw) then
			table.insert(list, raw)
			return
		end
		if type(raw) == "table" then
			if depth > 16 or seen[raw] then
				warn("Facet: ignoring deeply nested or cyclic child list in layout container")
				return
			end
			local entries: { [number]: unknown } = {}
			local maxIndex = 0
			local numericCount = 0
			local hasOther = false
			for key, value in raw do
				if type(key) == "number" and key >= 1 and key % 1 == 0 then
					entries[key] = value
					numericCount += 1
					if key > maxIndex then
						maxIndex = key
					end
				else
					hasOther = true
				end
			end
			if hasOther and numericCount == 0 then
				warn("Facet: ignoring non-array table passed as a container child")
				return
			end
			seen[raw] = true
			if numericCount == maxIndex then
				for index = 1, maxIndex do
					appendNormalized(list, entries[index], depth + 1, seen)
				end
			else
				local order: { number } = {}
				for key in entries do
					table.insert(order, key)
				end
				table.sort(order)
				for _, index in order do
					appendNormalized(list, entries[index], depth + 1, seen)
				end
			end
			seen[raw] = nil
			return
		end
		warn(
			`Facet: ignoring invalid container child of type '{typeof(raw)}' (expected GuiObject, Instance, or reactive child)`
		)
	end
	function kit.ordered(children: Shared.ChildList, place: ((GuiObject, number) -> ())?): { ComposeTypes.Child }
		local needsNormalize = false
		local spaced = false
		for _, child in children do
			local reactive = Compose.isValue(child)
			if type(child) == "function" or reactive then
				spaced = true
			elseif not isNode(child) then
				needsNormalize = true
				break
			end
		end
		local items: { read [number]: unknown } = children
		if needsNormalize then
			local flat: { unknown } = {}
			local seen: { [unknown]: boolean } = {}
			local maxIndex = 0
			local numericCount = 0
			for key in children do
				if type(key) == "number" and key >= 1 and key % 1 == 0 then
					numericCount += 1
					if key > maxIndex then
						maxIndex = key
					end
				end
			end
			if numericCount == maxIndex then
				for index = 1, maxIndex do
					appendNormalized(flat, children[index], 1, seen)
				end
			else
				local order: { number } = {}
				for key in children do
					if type(key) == "number" and key >= 1 and key % 1 == 0 then
						table.insert(order, key)
					end
				end
				table.sort(order)
				for _, index in order do
					appendNormalized(flat, children[index], 1, seen)
				end
			end
			items = flat
			spaced = false
			for _, child in flat do
				if type(child) == "function" or Compose.isValue(child) then
					spaced = true
					break
				end
			end
		end
		local result: { ComposeTypes.Child } = {}
		for index, child in items do
			local base = if spaced then index * SPAN else index
			local reactive = Compose.isValue(child)
			if type(child) == "function" or reactive then
				local directive: ComposeTypes.Directive = if reactive
					then wrapReactiveChild(child :: Shared.Input<Instance?>)
					else child :: ComposeTypes.Directive
				result[#result + 1] = function(mountPoint: ComposeTypes.MountPoint)
					local slot: { Instance } = {}
					local stamped: { [Instance]: number } = {}
					local own: { [Instance]: number } = {}
					local watches: { [Instance]: RBXScriptConnection } = {}
					local valueOwners: { [unknown]: ComposeTypes.Owner } = {}
					local parentOwner = assert(Compose.currentOwner())
					local function stamp(node: Instance, order: number)
						stamped[node] = order
						if node:IsA("GuiObject") and node.LayoutOrder ~= order then
							node.LayoutOrder = order
						end
					end
					local function restamp()
						local step = if next(own) == nil
							then math.clamp(math.floor((SPAN - 1) / (#slot + 1)), 1, STEP)
							else 1
						for at, node in slot do
							if node:IsA("GuiObject") then
								stamp(node, base + (own[node] or at * step))
							end
						end
					end
					local function settle(at: number)
						local node = slot[at]
						if next(own) ~= nil or not node:IsA("GuiObject") then
							restamp()
							return
						end
						local before, after = base, base + SPAN
						for index = at - 1, 1, -1 do
							local order = stamped[slot[index]]
							if order then
								before = order
								break
							end
						end
						for index = at + 1, #slot do
							local order = stamped[slot[index]]
							if order then
								after = order
								break
							end
						end
						if after - before < 2 then
							restamp()
						elseif after == base + SPAN then
							stamp(node, before + math.min(STEP, (after - before) // 2))
						else
							stamp(node, before + (after - before) // 2)
						end
					end
					local function forget(node: Instance)
						local found = table.find(slot, node)
						if found then
							table.remove(slot, found)
						end
						if watches[node] then
							watches[node]:Disconnect()
						end
						watches[node], stamped[node], own[node] = nil, nil, nil
					end
					local function insertInstance(gui: Instance, at: number?)
						local position = at or #slot + 1
						table.insert(slot, position, gui)
						local guiObject: GuiObject? = if gui:IsA("GuiObject") then gui else nil
						if guiObject ~= nil then
							local authored = guiObject.LayoutOrder
							if authored ~= 0 then
								own[guiObject] = authored
							end
							if place then
								place(guiObject, index)
							end
						end
						settle(position)
						if guiObject ~= nil then
							watches[guiObject] = guiObject:GetPropertyChangedSignal("LayoutOrder"):Connect(function()
								local order = guiObject.LayoutOrder
								if order ~= stamped[guiObject] then
									own[guiObject] = order
									restamp()
								end
							end)
						end
						mountPoint.insert(gui, at)
					end
					Compose.cleanup(function()
						for key, subOwner in valueOwners do
							valueOwners[key] = nil
							Compose.owner.dispose(subOwner)
						end
						for node in watches do
							forget(node)
						end
					end)
					local insertedViaMountPoint = false
					local invoke = (directive :: unknown) :: (ComposeTypes.MountPoint) -> unknown
					local returned = invoke({
						parent = mountPoint.parent,
						host = mountPoint.host,
						ordersChildren = true,
						count = mountPoint.count,
						insert = function(node: unknown, at: number?)
							insertedViaMountPoint = true
							if Compose.isValue(node) then
								local subOwner = Compose.owner.createChild(parentOwner)
								valueOwners[node] = subOwner
								local source = node :: Shared.Input<Instance?>
								Compose.withOwner(subOwner, function()
									local branchOwner: ComposeTypes.Owner? = nil
									local current: Instance? = nil
									local function clear()
										if current ~= nil then
											forget(current)
											mountPoint.remove(current)
											current = nil
										end
										if branchOwner ~= nil then
											Compose.owner.dispose(branchOwner)
											branchOwner = nil
										end
									end
									Compose.watch(function(use: ComposeTypes.Use)
										clear()
										local nextOwner = Compose.owner.createChild(subOwner)
										branchOwner = nextOwner
										local nextValue = Compose.withOwner(nextOwner, function()
											return readInstance(source, use)
										end)
										if nextValue ~= nil and isNode(nextValue) then
											current = nextValue
											insertInstance(nextValue, at)
										end
									end)
									Compose.cleanup(clear)
								end)
								return
							end
							if not isNode(node) then
								return
							end
							insertInstance(node :: Instance, at)
						end,
						moveTo = function(node: unknown, at: number)
							if valueOwners[node] ~= nil or not isNode(node) then
								return
							end
							local gui = node :: Instance
							table.remove(slot, assert(table.find(slot, gui)))
							table.insert(slot, at, gui)
							stamped[gui] = nil
							settle(at)
							if mountPoint.ordersChildren then
								mountPoint.moveTo(gui, at)
							end
						end,
						remove = function(node: unknown)
							local subOwner = valueOwners[node]
							if subOwner ~= nil then
								valueOwners[node] = nil
								Compose.owner.dispose(subOwner)
								return
							end
							if not isNode(node) then
								return
							end
							local gui = node :: Instance
							forget(gui)
							mountPoint.remove(gui)
						end,
					})
					if not insertedViaMountPoint and returned ~= nil then
						local normalized: { unknown } = {}
						appendNormalized(normalized, returned, 1, {})
						for _, built in normalized do
							if isNode(built) then
								insertInstance(built :: Instance)
							end
						end
					end
				end
			elseif isNode(child) then
				local childValue: unknown = child
				local inst = childValue :: Instance
				if inst:IsA("GuiObject") then
					inst.LayoutOrder = base
					if place then
						place(inst, index)
					end
				end
				result[#result + 1] = inst
			end
		end
		return result
	end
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
			local content = ctx.observe.AbsoluteContentSize(list)
			local liftX, liftY = kit.lifter(built, "x", "self"), kit.lifter(built, "y", "self")
			Compose.watch(function(use: ComposeTypes.Use)
				local size, scale = use(content), wrapScale(built)
				local inset = if room then use(room) else { top = 0, right = 0, bottom = 0, left = 0 }
				local wraps, vertical = read(flow.wrap, use) == true, read(vertical, use)
				liftX(if wraps and vertical then size.X / scale + inset.left + inset.right else 0)
				liftY(if wraps and not vertical then size.Y / scale + inset.top + inset.bottom else 0)
			end)
		end
		return kit.plain(built, properties, surfaced)
	end
	local PLATES = { "facet-panel", "facet-surface", "facet-pane" }
	local function plated(node: Instance): boolean
		for _, tag in PLATES do
			if node:HasTag(tag) then
				return true
			end
		end
		return false
	end
	function kit.liftTarget(node: GuiObject): GuiObject
		local at = node
		while at:IsA("Frame") and not plated(at) and at:FindFirstChildWhichIsA("UIGridStyleLayout") do
			local only: GuiObject? = nil
			local count = 0
			for _, child in at:GetChildren() do
				if child:IsA("GuiObject") and child.Visible then
					count += 1
					only = child
				end
			end
			if count ~= 1 or only == nil then
				break
			end
			at = assert(only)
		end
		return at
	end
	local mounted = (setmetatable({}, { __mode = "ks" }) :: unknown) :: { [GuiObject]: boolean }
	local FLOORS: { [string]: boolean } = { Lift = true, TargetFloor = true }
	local function floorOf(target: GuiObject, owner: ComposeTypes.Owner): sizeFloor.Floor?
		for _, child in target:GetChildren() do
			if child:IsA("UISizeConstraint") and not FLOORS[child.Name] then
				return nil
			end
		end
		local floor = sizeFloor.of(target, Compose.cell)
		if not mounted[target] and target:FindFirstChild("TargetFloor") == nil then
			mounted[target] = true
			Compose.withOwner(owner, function()
				runtime.mount(function()
					return Host.UISizeConstraint "Lift" {
						MinSize = function(use: ComposeTypes.Use): Vector2
							return types.Vector2.new(use(floor.x), use(floor.y))
						end,
					}
				end, target)
			end)
		end
		return floor
	end
	local function lifted(node: GuiObject, horizontal: boolean): boolean
		local floor = sizeFloor.peek(node)
		return floor ~= nil and (if horizontal then floor.x:peek() else floor.y:peek()) > 0
	end
	local RIGID_PARTS = 128
	local LOOSE_MEASURE = 320
	type Lettered = TextLabel | TextButton | TextBox
	local function rigid(node: GuiObject, scale: number, budget: { number }, line: ((Lettered) -> number)?): number
		if node:HasTag("facet-fixed-width") then
			return node.Size.X.Offset
		end
		local pad = node:FindFirstChildWhichIsA("UIPadding")
		local sides = if pad then pad.PaddingLeft.Offset + pad.PaddingRight.Offset else 0
		if (node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox")) and node.Text ~= "" then
			local cut = node.TextScaled or node.TextTruncate ~= Enum.TextTruncate.None
			if not cut and not node.TextWrapped then
				return node.TextBounds.X / scale + sides
			end
			local natural = if line and not cut then line(node) else 0
			return if natural > 0 then math.min(math.ceil(natural) + 1, LOOSE_MEASURE) + sides else sides
		end
		if node:IsA("ScrollingFrame") and node.ScrollingDirection ~= Enum.ScrollingDirection.Y then
			return 0
		end
		local list = node:FindFirstChildWhichIsA("UIListLayout")
		local along = list ~= nil and list.FillDirection == Enum.FillDirection.Horizontal
		local folds = list ~= nil and along and (list.Wraps or node:HasTag("facet-row-spills"))
		local total, count = 0, 0
		for _, child in node:GetChildren() do
			if budget[1] <= 0 then
				break
			end
			if child:IsA("GuiObject") and child.Visible then
				budget[1] -= 1
				local extent = rigid(child, scale, budget, line)
				if along and not folds then
					total += extent
					count += 1
				else
					total = math.max(total, extent)
				end
			end
		end
		if list and along and not folds and count > 1 then
			total += list.Padding.Offset * (count - 1)
		end
		return total + sides
	end
	function kit.rigid(node: GuiObject, scale: number): number
		return rigid(node, scale, { RIGID_PARTS })
	end
	function kit.natural(node: GuiObject, scale: number, line: (Lettered) -> number): number
		return rigid(node, scale, { RIGID_PARTS }, line)
	end
	function kit.intrinsic(node: GuiObject, horizontal: boolean, scale: number): number
		local function pixels(value: Vector2): number
			return (if horizontal then value.X else value.Y) / scale
		end
		local pad = node:FindFirstChildWhichIsA("UIPadding")
		local sides = if pad == nil
			then 0
			elseif horizontal then pad.PaddingLeft.Offset + pad.PaddingRight.Offset
			else pad.PaddingTop.Offset + pad.PaddingBottom.Offset
		local text = 0
		if (node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox")) and node.Text ~= "" then
			text = pixels(node.TextBounds)
		end
		local list = node:FindFirstChildWhichIsA("UIListLayout")
		local along = list ~= nil and ((list.FillDirection == Enum.FillDirection.Horizontal) == horizontal)
		local stretched = false
		if list and not along then
			local cross = if list.FillDirection == Enum.FillDirection.Vertical
				then list.HorizontalFlex
				else list.VerticalFlex
			stretched = cross ~= Enum.UIFlexAlignment.None or list.ItemLineAlignment == Enum.ItemLineAlignment.Stretch
		end
		local total, count = 0, 0
		for _, child in node:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				local size = child.Size
				local scaled = (if horizontal then size.X.Scale else size.Y.Scale) ~= 0
				local flexed = list ~= nil
					and (stretched or (along and child:FindFirstChildWhichIsA("UIFlexItem") ~= nil))
				local extent = if scaled
						or flexed
						or lifted(child, horizontal)
					then kit.intrinsic(child, horizontal, scale)
					else pixels(child.AbsoluteSize)
				if list and along then
					total += extent
					count += 1
				elseif list then
					total = math.max(total, extent)
				else
					local offset = if horizontal then child.Position.X.Offset else child.Position.Y.Offset
					total = math.max(total, extent + math.max(0, offset))
				end
			end
		end
		if list and along and count > 1 then
			total += list.Padding.Offset * (count - 1)
		end
		local own = if horizontal then node.Size.X.Offset else node.Size.Y.Offset
		return math.max(own, text + sides, total + sides)
	end
	function kit.hold(node: GuiObject): (number, boolean) -> boolean
		local owner = assert(Compose.currentOwner(), "Facet hold needs an owner")
		local held: sizeFloor.Floor? = nil
		Compose.cleanup(function()
			if held then
				held.x:set(0)
			end
		end)
		return function(value: number, squeezed: boolean): boolean
			if Compose.owner.isDisposed(owner) then
				return false
			end
			local floor = held
			if floor == nil then
				if not squeezed or value <= 0 then
					return false
				end
				floor = floorOf(node, owner)
				held = floor
			end
			if floor == nil then
				return false
			end
			if floor.x:peek() ~= value then
				floor.x:set(value)
			end
			return true
		end
	end
	function kit.lifter(source: GuiObject, axis: "x" | "y", placement: "self"?): (number) -> boolean
		local owner = assert(Compose.currentOwner(), "Facet lift needs an owner")
		local target: GuiObject? = nil
		local function apply(node: GuiObject, floor: sizeFloor.Floor, value: number)
			local size = if axis == "x" then floor.x else floor.y
			local changed = value ~= size:peek()
			size:set(value)
			if changed then
				local automatic = node.AutomaticSize
				node.AutomaticSize = Enum.AutomaticSize.None
				node.AutomaticSize = automatic
			end
		end
		local function aimed(value: number): GuiObject?
			if value <= 0 or Compose.owner.isDisposed(owner) then
				return nil
			end
			local aim = if placement == "self" then source else kit.liftTarget(source)
			local automatic = aim.AutomaticSize
			if
				automatic ~= Enum.AutomaticSize.XY
				and automatic ~= (if axis == "x" then Enum.AutomaticSize.X else Enum.AutomaticSize.Y)
			then
				return nil
			end
			return aim
		end
		local function release()
			local held = if target then sizeFloor.peek(target) else nil
			if held and target then
				apply(target, held, 0)
			end
			target = nil
		end
		Compose.cleanup(release)
		return function(value: number): boolean
			local aim = aimed(value)
			local floor = if aim then floorOf(aim, owner) else nil
			if aim ~= target or floor == nil then
				release()
			end
			if aim == nil or floor == nil then
				return false
			end
			target = aim
			apply(aim, floor, value)
			return true
		end
	end
	function kit.follow(source: GuiObject, axis: "x" | "y", value: (ComposeTypes.Use?) -> number): () -> boolean
		local frames = config.services and config.services.RunService
		local owner = assert(Compose.currentOwner(), "Facet lift needs an owner")
		local lift = kit.lifter(source, axis)
		local applied = false
		local pending = false
		local function apply()
			pending = false
			if not Compose.owner.isDisposed(owner) then
				applied = lift(value())
			end
		end
		local function later()
			if pending then
				return
			end
			if frames == nil then
				apply()
				return
			end
			pending = true
			local connection: RBXScriptConnection? = nil
			connection = frames.Heartbeat:Connect(function()
				if connection then
					connection:Disconnect()
				end
				apply()
			end)
		end
		Compose.watch(function(use: ComposeTypes.Use)
			applied = lift(value(use))
		end)
		runtime.connect(source, "DescendantAdded", later)
		runtime.connect(source, "DescendantRemoving", later)
		return function(): boolean
			return applied
		end
	end
	function kit.frameless(): boolean
		return config.services == nil or config.services.RunService == nil
	end
	function kit.nextFrame(callback: () -> ()): () -> ()
		local frames = config.services and config.services.RunService
		if frames == nil then
			callback()
			return function() end
		end
		local connection: RBXScriptConnection? = nil
		connection = frames.Heartbeat:Connect(function()
			if connection then
				connection:Disconnect()
			end
			callback()
		end)
		return function()
			if connection then
				connection:Disconnect()
			end
		end
	end
	function kit.match(frame: Frame, column: boolean, active: (ComposeTypes.Use?) -> boolean)
		local owner = assert(Compose.currentOwner(), "Facet stack matching needs an owner")
		local frames = config.services and config.services.RunService
		local axis: "x" | "y" = if column then "x" else "y"
		local floors = (setmetatable({}, { __mode = "k" }) :: unknown) :: { [GuiObject]: (number) -> boolean }
		local unliftable = (setmetatable({}, { __mode = "ks" }) :: unknown) :: { [GuiObject]: boolean }
		local unit = ctx.layoutUnit(frame, "MatchUnit")
		local function extent(node: GuiObject): number
			local scale = unit:peek()
			return (if column then node.AbsoluteSize.X else node.AbsoluteSize.Y) / (if scale > 0 then scale else 1)
		end
		local state = extentMatch.new()
		local SETTLE_FRAMES = 30
		local settling = 0
		local seen: { [unknown]: number } = {}
		local function check(): boolean
			if Compose.owner.isDisposed(owner) then
				return true
			end
			local members: { unknown } = {}
			local measured: { [unknown]: number } = {}
			local natural: { [unknown]: number } = {}
			local scale = unit:peek()
			local fresh = false
			for _, child in frame:GetChildren() do
				if child:IsA("GuiObject") and child.Visible and floors[child] and not unliftable[child] then
					table.insert(members, child)
					measured[child] = extent(child)
					local own = kit.intrinsic(child, column, if scale > 0 then scale else 1)
					natural[child] = own
					local before = seen[child]
					if before == nil or math.abs(before - own) >= 0.5 then
						fresh = true
					end
				end
			end
			local count = 0
			for key in seen do
				count += 1
				if natural[key] == nil then
					fresh = true
				end
			end
			if count ~= #members then
				fresh = true
			end
			table.clear(seen)
			for key, own in natural do
				seen[key] = own
			end
			local on = active()
			if fresh then
				settling = 0
			end
			if on and settling >= SETTLE_FRAMES then
				return true
			end
			settling += 1
			local mins: { [unknown]: number }, settled = {}, true
			if on then
				mins, settled = extentMatch.step(state, members, measured, natural, if frames then nil else 0)
			end
			for child, lift in floors do
				local member = child.Parent == frame and child.Visible and not unliftable[child]
				local value = if member then mins[child] or 0 else 0
				if not lift(value) and value > 0 then
					unliftable[child] = true
					extentMatch.forget(state, child)
					settling = 0
				elseif value <= 0 and (not member or not on) then
					extentMatch.forget(state, child)
				end
			end
			return settled
		end
		local pending = false
		local function schedule()
			if pending or Compose.owner.isDisposed(owner) then
				return
			end
			if frames == nil then
				check()
				return
			end
			pending = true
			local connection: RBXScriptConnection? = nil
			connection = frames.Heartbeat:Connect(function()
				if connection then
					connection:Disconnect()
				end
				pending = false
				if not check() then
					schedule()
				end
			end)
		end
		local function changed()
			schedule()
		end
		local watched: { [Instance]: { RBXScriptConnection } } = {}
		local function forget(child: Instance)
			local connections = watched[child]
			if connections then
				for _, connection in connections do
					connection:Disconnect()
				end
			end
			watched[child] = nil
			local lift = if child:IsA("GuiObject") then floors[child] else nil
			if lift then
				lift(0)
			end
			if child:IsA("GuiObject") then
				unliftable[child] = nil
			end
			extentMatch.forget(state, child)
			schedule()
		end
		local function watch(child: Instance)
			if watched[child] or not child:IsA("GuiObject") then
				return
			end
			local node = child
			if floors[node] == nil then
				floors[node] = Compose.withOwner(owner, function(): (number) -> boolean
					return kit.lifter(node, axis)
				end)
			end
			watched[child] = {
				node:GetPropertyChangedSignal("AbsoluteSize"):Connect(changed),
				node:GetPropertyChangedSignal("Visible"):Connect(changed),
				node.DescendantAdded:Connect(changed),
				node.DescendantRemoving:Connect(changed),
			}
			schedule()
		end
		for _, child in frame:GetChildren() do
			watch(child)
		end
		runtime.connect(frame, "ChildAdded", watch)
		runtime.connect(frame, "ChildRemoved", forget)
		Compose.watch(function(use: ComposeTypes.Use)
			active(use)
			schedule()
		end)
		Compose.cleanup(function()
			for _, connections in watched do
				for _, connection in connections do
					connection:Disconnect()
				end
			end
			table.clear(watched)
		end)
	end
	function kit.touchClearance(
		frame: GuiObject,
		clearance: ComposeTypes.Value<number>,
		areas: ComposeTypes.Value<{ TouchArea }>?
	)
		local input = config.userInputService
		local before: { [string]: boolean } = {}
		if input == nil then
			return
		end
		local owner = assert(Compose.currentOwner())
		local watching: ComposeTypes.Owner? = nil
		local function locate(excluded: Instance?)
			if Compose.owner.isDisposed(owner) then
				return
			end
			if watching then
				Compose.owner.dispose(watching)
				watching = nil
			end
			clearance:set(0)
			if areas then
				areas:set({})
			end
			local player = frame:FindFirstAncestorWhichIsA("PlayerGui")
			if player == nil or frame:FindFirstAncestorWhichIsA("ScreenGui") == nil then
				return
			end
			local scope = Compose.owner.createChild(owner)
			watching = scope
			Compose.withOwner(scope, function()
				runtime.connect(player, "DescendantAdded", function(node: Instance)
					if node.Name == "TouchGui" or node:FindFirstAncestor("TouchGui") then
						locate()
					end
				end)
				runtime.connect(player, "DescendantRemoving", function(node: Instance)
					if node.Name == "TouchGui" or node:FindFirstAncestor("TouchGui") then
						locate(node)
					end
				end)
				local candidate = player:FindFirstChild("TouchGui")
				local touchGui = if candidate
						and candidate ~= excluded
						and candidate:IsA("ScreenGui")
					then candidate
					else nil
				if touchGui == nil and config.touchReservations == nil then
					return
				end
				local controls: { GuiObject } = {}
				local stickArt: { [GuiObject]: { GuiObject } } = {}
				local resting: { [GuiObject]: { size: Vector2, tallest: number, top: number } } = {}
				local columns: { [GuiObject]: { size: Vector2, left: number, right: number } } = {}
				for _, node in if touchGui then touchGui:GetDescendants() else {} do
					if excluded and (node == excluded or node:IsDescendantOf(excluded)) then
						continue
					end
					local region = node:FindFirstAncestor("DynamicThumbstickFrame")
					if region and region:IsA("GuiObject") then
						if node:IsA("GuiObject") and not node:IsA("GuiButton") then
							local art = stickArt[region] or {}
							stickArt[region] = art
							table.insert(art, node)
						end
						continue
					end
					if
						node:IsA("GuiButton")
						or (
							node:IsA("GuiObject")
							and (
								node.Name == "ThumbstickFrame"
								or node.Name == "DynamicThumbstickFrame"
								or node.Name == "ThumbpadFrame"
							)
						)
					then
						table.insert(controls, node :: GuiObject)
					end
				end
				local touch = ctx.observe.TouchEnabled(input)
				local fingers = multiTouch.track(ctx)
				local free, lifted = fingers.free, fingers.lifted
				local enabled = if touchGui then ctx.observe.Enabled(touchGui) else nil
				local controlsEnabled = if config.guiService
					then runtime.observe(config.guiService, "TouchControlsEnabled")
					else nil
				local position, size = ctx.observe.AbsolutePosition(frame), ctx.observe.AbsoluteSize(frame)
				local unit = ctx.layoutUnit(frame)
				local holding = gameplayHold.held(ctx)
				Compose.watch(function(use: ComposeTypes.Use)
					local held = use(holding)
					local active = use(touch)
					local nativeActive = active
						and enabled ~= nil
						and (use(enabled) or held)
						and (controlsEnabled == nil or use(controlsEnabled) ~= false or held)
					local at, box, scale = use(position), use(size), use(unit)
					local bottom = 0
					local found: { TouchArea } = {}
					local function reserve(
						start: Vector2,
						bounds: Vector2,
						shown: boolean,
						from: number?,
						near: number?,
						far: number?
					)
						local top = from or start.Y
						local left = math.max(start.X, near or start.X)
						local right = math.min(start.X + bounds.X, far or start.X + bounds.X)
						if
							active
							and shown
							and bounds.X > 0
							and start.Y + bounds.Y > top
							and start.X < at.X + box.X
							and start.X + bounds.X > at.X
							and top < at.Y + box.Y
							and start.Y + bounds.Y > at.Y
						then
							local reach = math.min(box.Y, at.Y + box.Y - top) / scale
							bottom = math.max(bottom, reach)
							table.insert(found, {
								left = (math.max(left, at.X) - at.X) / scale,
								right = (math.min(right, at.X + box.X) - at.X) / scale,
								reach = reach,
							})
						end
					end
					for _, control in controls do
						local start = use(ctx.observe.AbsolutePosition(control))
						local bounds = use(ctx.observe.AbsoluteSize(control))
						local visible = true
						local node: Instance? = control
						while node and node ~= touchGui do
							if node:IsA("GuiObject") and not use(ctx.observe.Visible(node)) then
								visible = false
							end
							node = node.Parent
						end
						local shown = visible
						local key = control:GetFullName()
						if held then
							local kept = before[key]
							shown = if kept == nil then true else kept
						else
							before[key] = visible
						end
						local idle = use(free)
						local settled = idle and use(lifted)
						local tallestNow, topNow, leftNow, rightNow = 0, math.huge, start.X, start.X + bounds.X
						for _, image in stickArt[control] or {} do
							local drawn = use(ctx.observe.AbsoluteSize(image))
							local visible = use(ctx.observe.Visible(image)) or held
							if visible and drawn.Y < bounds.Y / 2 and drawn.Y >= tallestNow then
								local spot = ctx.observe.AbsolutePosition(image)
								local placed = if settled then use(spot) else spot:peek()
								tallestNow = drawn.Y
								topNow = placed.Y
								leftNow, rightNow = placed.X, placed.X + drawn.X
							end
						end
						local sample = resting[control]
						if sample == nil or sample.size ~= bounds or tallestNow > sample.tallest then
							sample = { size = bounds, tallest = tallestNow, top = topNow }
							resting[control] = sample
						end
						local column = columns[control]
						if column and column.size ~= bounds then
							column = nil
						end
						if idle and tallestNow > 0 and (settled or column == nil) then
							column = { size = bounds, left = leftNow, right = rightNow }
							columns[control] = column
						end
						local tallest = sample.tallest
						local from: number? = nil
						if tallest > 0 then
							local rest = start.Y + bounds.Y
							local host = control.Parent
							if host and host:IsA("GuiObject") then
								local hostEnd = use(ctx.observe.AbsolutePosition(host)).Y
									+ use(ctx.observe.AbsoluteSize(host)).Y
								rest = math.min(rest, hostEnd)
							end
							from = math.max(start.Y, math.min(sample.top, rest - tallest * STICK_REACH))
						end
						local travel = tallest * (STICK_REACH - 1)
						local near = if column and tallest > 0 then column.left - travel else nil
						local far = if column and tallest > 0 then column.right + travel else nil
						reserve(start, bounds, shown and nativeActive, from, near, far)
					end
					for _, declaration in read(config.touchReservations, use) or {} do
						local area = read<<(Rect | GuiObject)?>>(declaration, use)
						if typeof(area) == "Rect" then
							reserve(area.Min, area.Max - area.Min, true)
						elseif area then
							local start = use(ctx.observe.AbsolutePosition(area))
							local bounds = use(ctx.observe.AbsoluteSize(area))
							local shown, screen = true, false
							local node: Instance? = area
							while node and node ~= player do
								if node:IsA("GuiObject") and not use(ctx.observe.Visible(node)) then
									shown = false
								elseif node:IsA("ScreenGui") then
									screen = true
									shown = use(ctx.observe.Enabled(node)) and shown
								end
								node = use(ctx.observe.Parent(node))
							end
							reserve(start, bounds, shown and screen and node == player)
						end
					end
					clearance:set(bottom)
					if areas then
						areas:set(found)
					end
				end)
			end)
		end
		runtime.connect(frame, "AncestryChanged", function()
			locate()
		end)
		locate()
	end
	local insetListeners: { [() -> ()]: boolean } = {}
	local insetCount = 0
	local insetY: number? = nil
	local insetPoll: RBXScriptConnection? = nil
	local function readInset(gui: GuiService): number
		local ok, inset = pcall(gui.GetGuiInset, gui)
		return if ok and typeof(inset) == "Vector2" then inset.Y else 0
	end
	local function watchInset(gui: GuiService, listener: () -> ()): number
		if insetY == nil then
			insetY = readInset(gui)
		end
		insetListeners[listener] = true
		insetCount += 1
		local frames = config.services and config.services.RunService
		if frames and insetPoll == nil then
			insetPoll = frames.Heartbeat:Connect(function()
				local now = readInset(gui)
				if now ~= insetY then
					insetY = now
					for notify in insetListeners do
						notify()
					end
				end
			end)
		end
		Compose.cleanup(function()
			if insetListeners[listener] then
				insetListeners[listener] = nil
				insetCount -= 1
				local poll = insetPoll
				if insetCount == 0 and poll then
					insetPoll = nil
					insetY = nil
					poll:Disconnect()
				end
			end
		end)
		return insetY or 0
	end
	function kit.screenTop(layer: GuiBase2d): ComposeTypes.ReadOnlyValue<number>
		local gui = config.guiService
		local down = Compose.cell(0)
		if gui == nil or not layer:IsA("ScreenGui") then
			return down
		end
		local origin = ctx.observe.AbsolutePosition(layer)
		local function measure()
			down:set(math.max(0, origin:peek().Y + readInset(gui)))
		end
		watchInset(gui, measure)
		Compose.watch(function(use: ComposeTypes.Use)
			use(origin)
			measure()
		end)
		return down
	end
	function kit.underTopbar(frame: GuiObject, under: ComposeTypes.Value<number>)
		local gui = config.guiService
		if gui == nil then
			return
		end
		local topbar, position, parent =
			ctx.observe.TopbarInset(gui), ctx.observe.AbsolutePosition(frame), ctx.observe.Parent(frame)
		local bottom: number?, top, onScreen = nil, 0, false
		local function measure()
			local value = if bottom == nil or not onScreen then 0 else math.max(0, bottom - readInset(gui) - top)
			if under:peek() ~= value then
				under:set(value)
			end
		end
		local function locate()
			onScreen = frame:FindFirstAncestorWhichIsA("ScreenGui") ~= nil
			measure()
		end
		watchInset(gui, measure)
		Compose.watch(function(use: ComposeTypes.Use)
			use(parent)
			local band = use(topbar)
			bottom = if typeof(band) == "Rect" then band.Max.Y else nil
			top = use(position).Y
			locate()
		end)
		runtime.connect(frame, "AncestryChanged", locate)
	end
	ctx.layoutKit = kit
	return kit
end

return layoutKit
