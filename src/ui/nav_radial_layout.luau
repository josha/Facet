--!strict
local ThemeTypes = require("./theme_types")
local geometry = require("./nav_radial_geometry")
local Types = require("./types")
local Radial = require("./radial_types")
local RadialProps = require("./radial_props")
local ComposeTypes = require("../vendor/compose/src/core")
local MenuTypes = require("./nav_radial_menu")
local Motion = require("./motion")

export type Arrangement<V> = {
	viewport: ComposeTypes.Value<Vector2>,
	origin: ComposeTypes.Value<Vector2>,
	launcher: Instance?,
	anchorSize: ComposeTypes.ReadOnlyValue<Vector2>?,
	centerTarget: ComposeTypes.Value<Vector2>,
	following: ComposeTypes.Value<boolean>,
	center: ComposeTypes.Value<Vector2>,
	captionPadding: (use: ComposeTypes.Use) -> number,
	wordWidths: ComposeTypes.Value<{ [string]: number }>,

	captionWidths: ComposeTypes.Value<{ [string]: number }>,
	layout: ComposeTypes.Value<Radial.Layout<V>>,
	sectors: ComposeTypes.Value<{ Radial.Sector<V> }>,
	fallback: ComposeTypes.Value<boolean>,
}

return function<V>(ctx: Types.Context, menu: MenuTypes.Menu<V>, root: Frame): Arrangement<V>
	local Compose, runtime, read = ctx.Compose, ctx.runtime, ctx.read
	local readAnchor = read<<Radial.Anchor?>>
	local readItems = read<<{ Radial.RadialItem<V> }>>
	local readText = read<<string?>>
	local readClearance = read<<number?>>
	local sectorsFor = geometry.sectors<<V>>
	local typeOf: (unknown) -> string = runtime.host.typeNameOf or typeof
	local V2 = ctx.types.Vector2
	local spec: RadialProps.RadialMenuSpec<V> = menu.spec
	local session = menu.session
	local corner: boolean = menu.corner
	local ringWidth: (use: ComposeTypes.Use?) -> number? = menu.ringWidth
	local follow: string = menu.follow
	local reduced: (use: ComposeTypes.Use?) -> boolean = menu.reduced
	local glyphOnly: (item: Radial.RadialItemBase<V>) -> boolean = menu.glyphOnly
	local appearance: string = menu.appearance
	local contentFit: Radial.ContentFit = menu.contentFit
	local gestureSelection: string = menu.gestureSelection
	local interacting: ComposeTypes.Value<boolean> = menu.interacting
	local path: ComposeTypes.Value<{ string }> = menu.path
	local candidate: ComposeTypes.Value<string?> = menu.candidate
	local parent = ctx.config.overlayParent or root:FindFirstAncestorWhichIsA("LayerCollector")
	local layer: GuiBase2d? = nil
	if parent then
		assert(parent:IsA("GuiBase2d"), "RadialMenu overlay parent must be a GuiBase2d")
		layer = parent
	end
	local measured = layer ~= nil and layer.AbsoluteSize.X > 0 and layer.AbsoluteSize.Y > 0
	local viewport = Compose.cell(if layer and measured then layer.AbsoluteSize else V2.new(640, 480))
	local origin = Compose.cell(if layer and measured then layer.AbsolutePosition else V2.zero)
	local anchor = readAnchor(spec.anchor)
	local launcher = if anchor == nil then root:FindFirstChild("Launcher") else nil
	local focal = anchor or launcher
	local nativeAnchor = focal ~= nil and typeOf(focal) == "Instance"
	local anchorPosition = if nativeAnchor then ctx.observe.AbsolutePosition(focal :: GuiObject) else nil
	local anchorSize = if nativeAnchor then ctx.observe.AbsoluteSize(focal :: GuiObject) else nil
	local shelves: { { position: ComposeTypes.ReadOnlyValue<Vector2>, size: ComposeTypes.ReadOnlyValue<Vector2> } } = {}
	local shelf = if nativeAnchor and not corner then (focal :: Instance).Parent else nil
	while shelf and shelf ~= layer and shelf:IsA("GuiObject") do
		table.insert(shelves, {
			position = ctx.observe.AbsolutePosition(shelf),
			size = ctx.observe.AbsoluteSize(shelf),
		})
		shelf = shelf.Parent
	end
	local rawInner = Compose.formula(function(use: ComposeTypes.Use): number
		local clearance = readClearance(spec.clearance, use)
		local inner = math.max(24, if type(clearance) == "number" then clearance else 40)
		local focal = readAnchor(spec.anchor, use)
		if typeOf(focal) ~= "Instance" and type(focal) == "table" then
			local margin = focal.clearance
			if type(margin) == "number" then
				inner = math.max(inner, margin)
			end
		end
		if anchorSize then
			local extent = use(anchorSize)
			inner = math.max(inner, math.max(extent.X, extent.Y) / 2)
		end
		return inner
	end)
	local rawCenter = Compose.formula(function(use: ComposeTypes.Use)
		local size = use(viewport)
		local live = readAnchor(spec.anchor, use)
		local preset = spec.preset or "donut"
		local at = V2.new(
			if string.find(preset, "left") then 16 elseif string.find(preset, "right") then size.X - 16 else size.X / 2,
			if string.find(preset, "top") then 16 elseif string.find(preset, "bottom") then size.Y - 16 else size.Y / 2
		)
		if anchorPosition and anchorSize and (launcher == nil or use(anchorSize).X > 0) then
			at = use(anchorPosition) + use(anchorSize) / 2 - use(origin)
		elseif typeOf(live) ~= "Instance" and type(live) == "table" and live.x and live.y then
			at = V2.new(live.x, live.y) - use(origin)
		end
		local _, sweep = geometry.arc(preset)
		if sweep < 360 then
			return at
		end
		local reach = use(rawInner) + (ringWidth(use) or 44)
		return V2.new(
			math.clamp(at.X, reach + 12, math.max(reach + 12, size.X - reach - 12)),
			math.clamp(at.Y, reach + 20, math.max(reach + 20, size.Y - reach - 20))
		)
	end)
	local centerTarget = Compose.cell(rawCenter:peek())
	local innerTarget = Compose.cell(rawInner:peek())
	Compose.watch(function(use: ComposeTypes.Use)
		local at, inner = use(rawCenter), use(rawInner)
		if follow ~= "fixed" and (follow == "always" or not use(interacting)) then
			centerTarget:set(at)
			innerTarget:set(inner)
		end
	end)
	local frozenCenter = Compose.cell(centerTarget:peek())
	local centerSpring = ctx.motionSpring("quick")
	local movingCenter = Motion.forValue(ctx, ctx.types.Vector2.zero).spring(function(use: ComposeTypes.Use)
		return use(centerTarget)
	end, { period = centerSpring.period, damping = centerSpring.damping })
	local following = Compose.cell(false)
	local center = Compose.formula(function(use: ComposeTypes.Use)
		if use(interacting) and follow ~= "always" then
			return use(frozenCenter)
		end
		return if reduced(use) or not use(following) then use(centerTarget) else use(movingCenter)
	end)
	session.freezeCenter = function()
		frozenCenter:set(center:peek())
	end
	local function captionPadding(use: ComposeTypes.Use): number
		local package = read<<ThemeTypes.ReadOnlyThemePackage?>>(ctx.config.theme, use)
		local skin = package and package.chrome and package.chrome.control
		local insets = skin and skin.contentInsets
		return 2 * ctx.controlSize(nil, "paddingX", use)
			+ (if insets then insets.left or 0 else 0)
			+ (if insets then insets.right or 0 else 0)
	end

	local wordWidths: ComposeTypes.Value<{ [string]: number }> = Compose.cell({})
	local captionWidths: ComposeTypes.Value<{ [string]: number }> = Compose.cell({})
	Compose.watch(function(use: ComposeTypes.Use)
		local captions: { [string]: boolean } = {}
		local function visit(items: { Radial.RadialItem<V> }, prefix: string)
			for _, item in items do
				local key = prefix .. "/" .. item.id
				captions[key] = true
				if item.children then
					visit(readItems(item.children, use), if prefix == "" then item.id else key)
				end
			end
		end
		visit(readItems(spec.items, use), "")
		local retained: { [string]: number } = {}
		local changed = false
		for key, width in wordWidths:peek() do
			if captions[key] then
				retained[key] = width
			else
				changed = true
			end
		end
		if changed then
			wordWidths:set(retained)
		end
		local measuredRetained: { [string]: number } = {}
		local measuredChanged = false
		for key, width in captionWidths:peek() do
			if captions[key] then
				measuredRetained[key] = width
			else
				measuredChanged = true
			end
		end
		if measuredChanged then
			captionWidths:set(measuredRetained)
		end
	end)
	local function solve(use: ComposeTypes.Use, flatten: boolean): Radial.Layout<V>
		local size, at, inner = use(viewport), use(centerTarget), use(innerTarget)
		local start, sweep = geometry.arc(spec.preset or "donut")
		local room = if sweep == 360
			then math.min(at.X - 12, size.X - at.X - 12, at.Y - 20, size.Y - at.Y - 20)
			else math.min(size.X - 28, size.Y - 28)
		local minimum = ctx.metric("targetSizes.minimum", use)
		for _, space in shelves do
			local position, extent = use(space.position) - use(origin), use(space.size)
			local fit = math.min(
				at.X - position.X,
				position.X + extent.X - at.X,
				at.Y - position.Y,
				position.Y + extent.Y - at.Y
			)
			if fit >= inner + minimum then
				room = math.min(room, fit)
				break
			end
		end
		local radius = math.max(inner + 1, math.min(240, room))
		local band = math.max(minimum, radius - inner)
		local floor = math.min(band, math.max(minimum, ringWidth(use) or 0))
		local items = readItems(spec.items, use)
		local prefix: { string } = {}
		local levels: { { Radial.Sector<V> } } = {}
		local ring = inner
		local padding = ctx.metric("space.s", use)
		local textSize = ctx.metric("typography.control.size", use)
		local iconSize = ctx.controlSize(nil, "iconSize", use)
		local measuredCaptions = use(captionWidths)

		local function estimate(item: Radial.RadialItemBase<V>, key: string?): (number, number)
			if glyphOnly(item) then
				return iconSize, iconSize
			end
			local measured = if key then measuredCaptions[key] else nil
			if measured and measured > 0 then
				return measured + captionPadding(use), textSize
			end
			local label = readText(item.label, use) or ""
			return (utf8.len(label) or #label) * textSize * 0.6 + captionPadding(use), textSize
		end
		local navigation, expansion = spec.navigation or "replace", spec.expansion or "fan"
		local currentStart, currentSweep = start, sweep
		local replaced = 0
		local function append(): { Radial.Sector<V> }
			local shown: { Radial.RadialItem<V> } = {}
			local seen: { [string]: boolean } = {}
			for _, item in items do
				assert(type(item.id) == "string" and not seen[item.id], "RadialMenu items require unique ids per level")
				seen[item.id] = true
				assert(not (item.checked and item.selected), "RadialMenu state items require checked or selected")
				assert(
					not ((item.checked or item.selected) and (item.children or item.onSelect)),
					"RadialMenu state items use onChange"
				)
				if read(item.hidden, use) ~= true then
					table.insert(shown, item)
				end
			end
			if spec.center and spec.center ~= "back" and not corner and #prefix == #use(path) then
				local freeSlot: Radial.CompassSlot? = nil
				if #prefix == 0 and spec.distribution == "compass" then
					local slots: { [string]: boolean } = {}
					for _, item in shown do
						if item.slot then
							slots[item.slot] = true
						end
					end
					local compassSlots: { Radial.CompassSlot } = { "SW", "S", "SE", "NW", "W", "E", "NE", "N" }
					for _, slot in compassSlots do
						if not slots[slot] then
							freeSlot = slot
							break
						end
					end
				end
				local navigationItem: Radial.RadialAction<V> = {
					id = "$navigation",
					label = if #prefix > 0 then "Back" else "Close",
					icon = if #prefix > 0 then "chevron.leading" else "close",
					labelStyle = "icon",
					slot = freeSlot,
				}
				if #prefix == 0 and spec.distribution == "compass" then
					if freeSlot then
						table.insert(shown, navigationItem)
					end
				else
					table.insert(shown, navigationItem)
				end
			end
			local ri = ring
			local distribution = if #prefix == 0 then spec.distribution or "even" else "even"
			local levelStart = currentStart
			local last = shown[#shown]
			if last and last.id == "$navigation" and distribution == "even" and currentSweep == 360 then
				levelStart = 225 - (#shown - 1) * 360 / #shown
			end
			local levelBand = band
			do
				local extent, target = 0, 0
				for _, probe in sectorsFor(shown, levelStart, currentSweep, distribution, ri, ri + 1) do
					local width, height = estimate(probe.item, table.concat(prefix, "/") .. "/" .. probe.item.id)
					local ux, uy = math.sin(math.rad(probe.angle)), -math.cos(math.rad(probe.angle))
					local hw, hh = width / 2 + padding, height / 2 + padding
					local middle = ri + math.abs(hw * ux) + math.abs(hh * uy)
					for _, dx in { -hw, hw } do
						for _, dy in { -hh, hh } do
							local x, y = middle * ux + dx, middle * uy + dy
							extent = math.max(extent, math.sqrt(x * x + y * y) - ri)
						end
					end
					local chord = 2 * math.sin(math.rad(math.min(probe.span, 180) / 2)) * 0.86
					target = math.max(target, 2 * (math.max(minimum, width, height) / chord - ri))
				end
				local wanted = 2 * math.ceil(math.max(extent, target) / 2)
				levelBand = math.clamp(math.max(wanted, replaced), floor, band)

				for _ = 1, 24 do
					if levelBand >= band or appearance ~= "wedges" or contentFit == "none" then
						break
					end
					local short = false
					for _, probe in sectorsFor(shown, levelStart, currentSweep, distribution, ri, ri + levelBand) do
						local item = probe.item
						if not glyphOnly(item) then
							local width, height = estimate(item, table.concat(prefix, "/") .. "/" .. probe.item.id)
							local bounds = geometry.labelBounds(probe, height)
							if bounds.w < width or bounds.h < height then
								short = true
								break
							end
						end
					end
					if not short then
						break
					end
					levelBand = math.min(band, levelBand + 8)
				end
			end
			ring = ri + levelBand + 4
			local sectors: { Radial.Sector<V> } =
				sectorsFor(shown, levelStart, currentSweep, distribution, ri, ri + levelBand)
			local iconUses: { [string]: number } = {}
			for _, item in shown do
				local icon = item.icon or (item.compactLabel and item.compactLabel.icon)
				if type(icon) == "string" then
					iconUses[icon] = (iconUses[icon] or 0) + 1
				end
			end
			for _, sector in sectors do
				sector.path = table.clone(prefix)
				sector.key = table.concat(prefix, "/") .. "/" .. sector.id
				local icon = sector.item.icon or (sector.item.compactLabel and sector.item.compactLabel.icon)
				sector.sharedIcon = type(icon) == "string" and (iconUses[icon] or 0) > 1
			end
			table.insert(levels, sectors)
			return sectors
		end
		local current = append()
		for _, id in use(path) do
			local parent: Radial.Sector<V>?
			for sectorIndex = 1, #current do
				local sector = current[sectorIndex]
				if sector.id == id and read(sector.item.enabled, use) ~= false then
					parent = sector
					break
				end
			end
			if not parent or not parent.item.children then
				break
			end
			navigation = if flatten then "replace" else parent.item.navigation or navigation
			expansion = parent.item.expansion or expansion
			table.insert(prefix, id)
			items = readItems(parent.item.children, use)
			replaced = if navigation == "replace" then parent.outer - parent.inner else 0
			if navigation == "replace" then
				levels, ring = {}, inner
				currentStart, currentSweep = start, sweep
			elseif expansion == "fan" then
				currentSweep = math.min(sweep, math.max(parent.span, #items * 32))
				currentStart = parent.angle - currentSweep / 2
				if sweep < 360 then
					currentStart = math.clamp(currentStart, start, start + sweep - currentSweep)
				end
			else
				currentStart, currentSweep = start, sweep
			end
			current = append()
		end
		local result: { Radial.Sector<V> } = {}
		local list = room < inner + band or band < minimum
		for levelIndex = 1, #levels do
			local level = levels[levelIndex]
			for sectorIndex = 1, #level do
				local sector = level[sectorIndex]
				list = list or sector.size < 44 or sector.outer > room
				if
					appearance == "wedges"
					and (not sector.item.icon or sector.sharedIcon == true)
					and not glyphOnly(sector.item)
					and contentFit ~= "none"
				then
					local width, height = estimate(sector.item, sector.key)
					local bounds = geometry.labelBounds(sector, height)
					local captionReady = (measuredCaptions[sector.key] or 0) > 0
					list = list or room - inner < width or (captionReady and (bounds.w < width or bounds.h < height))
				elseif
					appearance == "buttons"
					and (not sector.item.icon or sector.sharedIcon == true)
					and not glyphOnly(sector.item)
				then
					local width = estimate(sector.item, sector.key)
					list = list or (sector.inner + sector.outer) / 2 + math.max(44, sector.size, width) / 2 > room
				end
				table.insert(result, sector)
			end
		end
		list = list and gestureSelection ~= "direction"
		if list then
			result = {}
			for _, sector in current do
				if sector.id ~= "$navigation" then
					table.insert(result, sector)
				end
			end
		end
		for index, sector in result do
			sector.index, sector.list = index, list
		end
		return { sectors = result, list = list, inner = inner, path = prefix }
	end
	local layout = Compose.formula(function(use: ComposeTypes.Use): Radial.Layout<V>
		local stacked = solve(use, false)
		if not stacked.list or #use(path) == 0 then
			return stacked
		end
		local flat = solve(use, true)
		return if flat.list then stacked else flat
	end)
	local sectors = Compose.formula(function(use: ComposeTypes.Use)
		return use(layout).sectors
	end)
	local fallback = Compose.formula(function(use: ComposeTypes.Use)
		return use(layout).list
	end)
	session.candidateSector = function(): Radial.Sector<V>?
		local entries = sectors:peek()
		for sectorIndex = 1, #entries do
			local sector = entries[sectorIndex]
			if sector.key == candidate:peek() then
				return sector
			end
		end
		return nil
	end
	return {
		viewport = viewport,
		origin = origin,
		launcher = launcher,
		anchorSize = anchorSize,
		centerTarget = centerTarget,
		following = following,
		center = center,
		captionPadding = captionPadding,
		wordWidths = wordWidths,
		captionWidths = captionWidths,
		layout = layout,
		sectors = sectors,
		fallback = fallback,
	}
end
