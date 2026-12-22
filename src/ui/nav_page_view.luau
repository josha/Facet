--!strict
local ControlTypes = require("./control_types")
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local reducedMotion = require("./motion").reduced
local NavigationProps = require("./navigation_props")
local CollectionProps = require("./collection_props")
local pageLayers = require("./nav_page_layers")
local contacts = require("./input_contacts")
local settling = require("./settle")

return function(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	surfaces: Nav.Surfaces,
	layers: pageLayers.PageLayers
): ()
	local Host, Compose, runtime = ctx.Host, ctx.Compose, ctx.runtime
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	local checkedSelection = layers.checkedSelection
	local readNumber = ctx.read<<number?>>
	UI.PageView = ctx.construct("PageView", function(spec: NavigationProps.PageViewSpec): Frame
		assert(
			spec.indicatorPlacement == nil
				or spec.indicatorPlacement == "footer"
				or spec.indicatorPlacement == "overlay",
			"PageView.indicatorPlacement must be footer or overlay"
		)
		assert(
			spec.indicatorInset == nil or type(spec.indicatorInset) == "boolean",
			"PageView.indicatorInset must be a boolean"
		)
		local overlayIndicators = spec.indicatorPlacement == "overlay"
		local reservesStrip = overlayIndicators and spec.indicators ~= false and spec.indicatorInset ~= false
		local strip = Compose.cell(0)
		local byId = checkedSelection(spec.selection, spec.pages, "PageView")
		local indexById: { [string]: number } = {}
		for index, page in spec.pages do
			indexById[page.id] = index
		end
		local footerHeight = Compose.cell(0)
		local pageNodes: { [string]: Frame } = {}
		local bodies: { [string]: Instance } = {}
		local rooms: { [string]: Frame } = {}
		local reduced = reducedMotion(ctx)
		local hugs = spec.AutomaticSize == E.AutomaticSize.Y or spec.AutomaticSize == E.AutomaticSize.XY
		local tallest = Compose.cell(0)
		local heights: { ComposeTypes.ReadOnlyValue<Vector2> } = {}
		for index, page in spec.pages do
			local content = page.content
			local body = if type(content) == "function" then content() else content
			if hugs and body:IsA("GuiObject") then
				table.insert(heights, ctx.observe.AbsoluteSize(body))
			end
			local room = if reservesStrip
				then Host.Frame "IndicatorInset" {
					BackgroundTransparency = 1,
					ClipsDescendants = true,
					Size = function(use: ComposeTypes.Use): UDim2
						return D2.new(1, 0, 1, -use(strip))
					end,
					body,
				}
				else nil
			local node = Host.Frame(page.id)({
				BackgroundTransparency = 1,
				Size = D2.fromScale(1, 1),
				LayoutOrder = index,
				room or body,
			})
			pageNodes[page.id] = node
			bodies[page.id] = body
			rooms[page.id] = room or node
		end
		local width = Compose.cell(1)
		local effectiveInput = ctx.effectiveInput()
		local function nativeScroll(use: ComposeTypes.Use): boolean
			return effectiveInput(use) == "Touch" or ctx.read(spec.scrollWheel, use) == true
		end
		local function Page(current: ComposeTypes.ReadOnlyValue<Nav.Tab>): GuiObject
			return assert(pageNodes[current:peek().id])
		end
		local pageSpec: CollectionProps.KeyedCollectionSpec<Nav.Tab, string> = {
			from = spec.pages,
			key = function(page: Nav.Tab): string
				return page.id
			end,
			render = Page,
			mode = "all",
			direction = "horizontal",
			itemSize = width,
			gap = 0,
			Active = nativeScroll,
			ScrollingEnabled = nativeScroll,
			ScrollBarThickness = 0,
			Selectable = true,
			ElasticBehavior = E.ElasticBehavior.Never,
			BackgroundTransparency = 1,
			Size = function(use: ComposeTypes.Use)
				return if hugs then D2.new(1, 0, 0, use(tallest)) else D2.new(1, 0, 1, -use(footerHeight))
			end,
			ClipsDescendants = true,
		}
		local pages = UI.VirtualList(pageSpec, "Pages")
		local held = Compose.cell(false)
		local target: number? = nil
		local paused = if spec.autoAdvanceSeconds ~= nil then Compose.cell(false) else nil
		local hovering = false
		local cooling = false
		local later = runtime.scheduler()
		local parent = ctx.observe.Parent(pages)
		local available = surfaces.available(pages)
		local gui = surfaces.service("GuiService")
		local focusPending = false
		local unit = ctx.layoutUnit(pages)
		local size = ctx.observe.AbsoluteWindowSize(pages)
		local canvasSize = ctx.observe.AbsoluteCanvasSize(pages)
		local function pageOffset(index: number, box: Vector2, canvas: Vector2): number
			local offset = D2.fromOffset((index - 1) * width:peek(), 0).X.Offset * unit:peek()
			return math.clamp(offset, 0, math.max(0, canvas.X - box.X))
		end
		local function nearestPage(at: number, box: Vector2): number
			return math.clamp(math.floor(at / box.X + 0.5) + 1, 1, #spec.pages)
		end
		local initialized = Compose.cell(false)
		local snapTarget = 0
		local snapping = false
		local glide = settling(ctx, function()
			return snapTarget
		end, ctx.motionSpring("control"))
		local frames = assert(runtime.host.frames)
		local startIndex, previous, previousTime, velocity = 1, 0, frames.now(), 0
		local function stopSnap()
			snapping = false
			glide.halt()
		end
		Compose.watch(function(use: ComposeTypes.Use)
			local offset = use(glide.value)
			if snapping then
				pages:ResetScrollVelocity()
				pages.CanvasPosition = V2.new(offset or snapTarget, 0)
				if offset == nil then
					snapping = false
				end
			end
		end)
		contacts(ctx, pages, function()
			later.cancel("wheel")
			stopSnap()
			target = nil
			held:set(true)
			UI.scrollTo(pages, pages.CanvasPosition, { animated = false })
			pages:ResetScrollVelocity()
			local box = size:peek()
			startIndex = if box.X > 0
				then nearestPage(pages.CanvasPosition.X, box)
				else indexById[spec.selection:peek()]
			previous, previousTime, velocity = pages.CanvasPosition.X, frames.now(), 0
			later.cancel("resume")
			cooling = false
			if paused then
				paused:set(true)
			end
		end, function(cancelled)
			local box, canvas = size:peek(), canvasSize:peek()
			if initialized:peek() and box.X > 0 then
				local at = pages.CanvasPosition.X
				local speed = pages:GetScrollVelocity().X
				if speed == 0 and frames.now() - previousTime <= ctx.metric("motion.fling.projection") then
					speed = velocity
				end
				local distance = at - pageOffset(startIndex, box, canvas)
				local direction = if not cancelled
						and math.abs(speed) >= ctx.metric("motion.fling.bounceSpeed")
					then math.sign(speed)
					elseif not cancelled and math.abs(distance) > box.X / 2 then math.sign(distance)
					else 0
				local index = math.clamp(startIndex + direction, 1, #spec.pages)
				snapTarget = pageOffset(index, box, canvas)
				target = snapTarget
				pages:ResetScrollVelocity()
				snapping = true
				if not glide.launch(at, 0, ctx.motionSpring("control")) then
					snapping = false
					pages.CanvasPosition = V2.new(snapTarget, 0)
				end
			end
			cooling = true
			held:set(false)
			later.replace("resume", ctx.metric("motion.durations.scrollReveal"), function()
				cooling = false
				if paused then
					paused:set(hovering or held:peek())
				end
			end)
		end)
		local wasAvailable, lastWidth, lastScale = false, 0, 0
		Compose.watch(function(use: ComposeTypes.Use)
			local box = use(size)
			local id = use(spec.selection)
			assert(byId[id], "PageView.selection must name a declared page")
			local scale = use(unit)
			if box.X > 0 then
				width:set(D2.fromOffset(box.X / math.max(scale, 0.001), 0).X.Offset)
			end
			if box.X <= 0 or not use(parent) or not use(available) then
				wasAvailable = false
				initialized:set(false)
				return
			end
			local resized = lastWidth ~= box.X or lastScale ~= scale
			local canvas = use(canvasSize)
			local expected = width:peek() * #spec.pages * scale
			local tolerance = #spec.pages * scale + 0.5
			if math.abs(canvas.X - expected) > tolerance then
				initialized:set(false)
				return
			end
			stopSnap()
			later.cancel("wheel")
			target = pageOffset(indexById[id], box, canvas)
			if gui and surfaces.within(ctx.selection.get(), pages) then
				focusPending = true
			end
			initialized:set(true)
			if
				not UI.scrollTo(
					pages,
					V2.new(target, 0),
					{ animated = wasAvailable and not resized and not reduced(use) }
				)
			then
				target = nil
			end
			wasAvailable, lastWidth, lastScale = true, box.X, scale
		end)
		local position = ctx.observe.CanvasPosition(pages)
		Compose.watch(function(use: ComposeTypes.Use)
			local at = use(position).X
			if held:peek() then
				local now = frames.now()
				if now > previousTime then
					velocity = (at - previous) / (now - previousTime)
				end
				previous, previousTime = at, now
			end
			local box = use(size)
			if not held:peek() and not target and not snapping and initialized:peek() and box.X > 0 then
				local index = nearestPage(at, box)
				local boundary = pageOffset(index, box, canvasSize:peek())
				if math.abs(at - boundary) >= 0.5 then
					later.replace("wheel", ctx.metric("motion.durations.scrollReveal"), function()
						snapTarget, target, snapping = boundary, boundary, true
						pages:ResetScrollVelocity()
						if not glide.launch(pages.CanvasPosition.X, 0) then
							snapping = false
							pages.CanvasPosition = V2.new(boundary, 0)
						end
					end)
				end
			end
			if
				not use(initialized)
				or not use(available)
				or use(held)
				or box.X <= 0
				or (target and math.abs(at - target) > 0.5)
			then
				return
			end
			target = nil
			local index = nearestPage(at, box)
			if math.abs(at - pageOffset(index, box, use(canvasSize))) < 0.5 then
				local id = spec.pages[index].id
				if spec.selection:peek() ~= id then
					spec.selection:set(id)
				end
				local page = pageNodes[id]
				local selected = if gui then ctx.selection.get() else nil
				if gui and ((focusPending and selected == nil) or surfaces.within(selected, pages)) then
					focusPending = false
					if not surfaces.within(selected, page) then
						local nextControl: GuiObject? = nil
						for _, node in page:GetChildren() do
							nextControl = surfaces.firstSelectable(node)
							if nextControl then
								break
							end
						end
						if nextControl == nil then
							page.Selectable = true
							nextControl = page
						end
						ctx.selection.set(nextControl)
					end
				end
			end
		end)
		if paused then
			local interaction = paused
			local focused = if gui then ctx.selection.observe() else nil
			runtime.connect(pages, "MouseEnter", function()
				hovering = true
				interaction:set(true)
			end)
			runtime.connect(pages, "MouseLeave", function()
				hovering = false
				interaction:set(held:peek() or cooling)
			end)
			Compose.watch(function(use: ComposeTypes.Use)
				local seconds = readNumber(spec.autoAdvanceSeconds, use)
				local id = use(spec.selection)
				local held = use(interaction)
				local selected = if focused then use(focused) else nil
				later.cancel("advance")
				if seconds == nil then
					return
				end
				assert(seconds > 0 and seconds < math.huge, "PageView.autoAdvanceSeconds must be finite and positive")
				if held or (selected and surfaces.within(selected, pages)) or #spec.pages < 2 then
					return
				end
				later.replace("advance", seconds, function()
					spec.selection:set(spec.pages[indexById[id] % #spec.pages + 1].id)
				end)
			end)
		end
		local function step(amount: number): ()
			local at = math.clamp(indexById[spec.selection:peek()] + amount, 1, #spec.pages)
			spec.selection:set(spec.pages[at].id)
		end
		if gui and ctx.action then
			local selectedObject = ctx.selection.observe()
			local function inside(use: ComposeTypes.Use): boolean
				return surfaces.within(use(selectedObject), pages)
			end
			ctx.action(pages, "PageForward", { E.KeyCode.Right, E.KeyCode.DPadRight }, inside, function()
				step(1)
			end, { priority = 1500, capture = true })
			ctx.action(pages, "PageBack", { E.KeyCode.Left, E.KeyCode.DPadLeft }, inside, function()
				step(-1)
			end, { priority = 1500, capture = true })
		end
		local footer: { Types.Child } = {}
		local indicatorRow: GuiObject? = nil
		if spec.summary ~= false then
			table.insert(
				footer,
				ctx.text({
					Name = "Summary",
					Text = function(use: ComposeTypes.Use)
						return ctx.phrase(
							"Facet.PageOf",
							"Page {current} of {count}",
							{ current = indexById[use(spec.selection)], count = #spec.pages },
							use
						)
					end,
					AutomaticSize = E.AutomaticSize.XY,
				})
			)
		end
		if spec.indicators ~= false then
			local dots: { ComposeTypes.Child } = {}
			for index, page in spec.pages do
				local id = page.id
				local dot = UI.Button(id)({
					name = function(use: ComposeTypes.Use): string
						return ctx.phrase(
							"Facet.PageOf",
							"Page {current} of {count}",
							{ current = index, count = #spec.pages },
							use
						)
					end,
					LayoutOrder = index,
					Size = D2.fromOffset(if overlayIndicators then 24 else 44, 44),
					target = if overlayIndicators then "inline" else "hit",
					AutomaticSize = E.AutomaticSize.None,
					BackgroundTransparency = 1,
					selected = function(use: ComposeTypes.Use): boolean
						return use(spec.selection) == id
					end,
					onActivate = function()
						spec.selection:set(id)
					end,
				})
				dot:AddTag("facet-page-indicator")
				runtime.mount(function()
					return ctx.styled(
						Host.Frame "Dot" {
							AnchorPoint = V2.new(0.5, 0.5),
							Position = D2.fromScale(0.5, 0.5),
							Size = D2.fromOffset(8, 8),
							BorderSizePixel = 0,
							Host.UICorner { CornerRadius = ctx.round },
						},
						"page-dot"
					)
				end, dot)
				table.insert(dots, dot)
			end
			local rowProps: Types.FrameProps = { Name = "Indicators" }
			if overlayIndicators then
				rowProps.AnchorPoint = V2.new(0.5, 1)
				rowProps.Position = function(use: ComposeTypes.Use): UDim2
					return if hugs then D2.new(0.5, 0, 0, use(tallest)) else D2.new(0.5, 0, 1, -use(footerHeight))
				end
				rowProps.ZIndex = 2
			end
			local row = ctx.row(dots, rowProps)
			assert(row:FindFirstChildWhichIsA("UIListLayout")).Padding = ctx.types.UDim.new(0, 0)
			if overlayIndicators then
				indicatorRow = row
				if reservesStrip then
					local rowSize, rowUnit = ctx.observe.AbsoluteSize(row), ctx.layoutUnit(row)
					Compose.watch(function(use: ComposeTypes.Use)
						strip:set(math.ceil(use(rowSize).Y / math.max(use(rowUnit), 0.001) - 1e-3))
					end)
				end
			else
				table.insert(footer, row)
			end
		end
		if spec.controls ~= false then
			table.insert(
				footer,
				ctx.row({
					UI.Button "Previous" {
						label = "Previous",
						enabled = function(use: ComposeTypes.Use)
							return indexById[use(spec.selection)] > 1
						end,
						onActivate = function()
							step(-1)
						end,
					},
					UI.Button "Next" {
						label = "Next",
						enabled = function(use: ComposeTypes.Use)
							return indexById[use(spec.selection)] < #spec.pages
						end,
						onActivate = function()
							step(1)
						end,
					},
				})
			)
		end
		local column = ctx.column(footer, {
			Name = "Footer",
			Position = function(use: ComposeTypes.Use)
				return if hugs then D2.fromOffset(0, use(tallest)) else D2.new(0, 0, 1, -use(footerHeight))
			end,
			Size = function(use: ComposeTypes.Use)
				return D2.new(1, 0, 0, use(footerHeight))
			end,
			AutomaticSize = E.AutomaticSize.None,
		})
		local footerLayout = assert(column:FindFirstChildWhichIsA("UIListLayout"))
		footerLayout.HorizontalAlignment = E.HorizontalAlignment.Center
		if #footer > 0 then
			local measured = ctx.observe.AbsoluteContentSize(footerLayout)
			Compose.watch(function(use: ComposeTypes.Use)
				footerHeight:set(math.ceil(use(measured).Y / math.max(use(unit), 0.001) - 1e-3))
			end)
		end
		local defaults: Types.FrameProps = {
			Name = "PageView",
			BackgroundTransparency = 1,
			Size = D2.fromScale(1, 1),
			pages,
			column,
		}
		if indicatorRow then
			defaults[#defaults + 1] = indicatorRow
		end
		local root = Host.Frame(ctx.props(spec, {
			"pages",
			"selection",
			"indicators",
			"indicatorPlacement",
			"indicatorInset",
			"summary",
			"controls",
			"autoAdvanceSeconds",
			"scrollWheel",
		}, defaults))
		if hugs then
			local unit = ctx.layoutUnit(root)
			Compose.watch(function(use: ComposeTypes.Use)
				local most = 0
				for _, height in heights do
					most = math.max(most, use(height).Y)
				end
				tallest:set(math.ceil(most / use(unit) - 1e-3) + use(strip))
			end)
		end
		if not hugs then
			for id, body in bodies do
				if not body:IsA("ScrollingFrame") then
					continue
				end
				local roomSize, bodySize = ctx.observe.AbsoluteSize(rooms[id]), ctx.observe.Size(body)
				local authored, written = body.Size, body.Size
				Compose.watch(function(use: ComposeTypes.Use)
					local current = use(bodySize)
					if current ~= written then
						authored = current
					end
					local room = use(roomSize).Y / math.max(use(unit), 0.001)
					local height = authored.Y.Scale * room + authored.Y.Offset
					written = if room > 0 and height > room + 0.5
						then D2.new(authored.X.Scale, authored.X.Offset, 0, room)
						else authored
					if body.Size ~= written then
						body.Size = written
					end
				end)
			end
		end
		local cutWarned: { [string]: boolean } = {}
		for _, page in spec.pages do
			local id, body = page.id, bodies[page.id]
			if not body:IsA("GuiObject") or body:IsA("ScrollingFrame") then
				continue
			end
			local roomSize, bodySize = ctx.observe.AbsoluteSize(rooms[id]), ctx.observe.AbsoluteSize(body)
			local layout = body:FindFirstChildWhichIsA("UIGridStyleLayout")
			local content = if layout then ctx.observe.AbsoluteContentSize(layout) else nil
			local key = `cut:{id}`
			Compose.watch(function(use: ComposeTypes.Use)
				local scale = math.max(use(unit), 0.001)
				local area = use(roomSize).Y
				local needed = use(bodySize).Y
				if content then
					local padding = body:FindFirstChildWhichIsA("UIPadding")
					local inset = if padding then padding.PaddingTop.Offset + padding.PaddingBottom.Offset else 0
					needed = math.max(needed, use(content).Y + inset * scale)
				end
				if cutWarned[id] or area <= 0 or needed <= area + 1 then
					later.cancel(key)
					return
				end
				later.replace(key, 1, function()
					cutWarned[id] = true
					warn(
						`Facet PageView '{root.Name}': page '{id}' needs {math.ceil(needed / scale)} of height but has {math.floor(
							area / scale
						)}, so its lower part is cut off. Give the PageView more height, set AutomaticSize = Y, or shorten the page`
					)
				end)
			end)
		end
		return root
	end)
end
