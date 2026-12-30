--!strict
local activation = require("./activation")
local reducedMotion = require("./motion").reduced
local settling = require("./settle")
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local CollectionTypes = require("./collection_types")
local NavigationTypes = require("./navigation_types")
local CollectionProps = require("./collection_props")
local ControlTypes = require("./control_types")
local NavigationProps = require("./navigation_props")
local swipe = require("./collection_row_actions_swipe")
local bindKeys = require("./collection_row_actions_keys")
type RowEdge = CollectionTypes.RowEdge
type RowAction = CollectionTypes.RowAction
local loadedExtras: typeof(require("./collection_row_actions_extras"))? = nil
local function extras(): typeof(require("./collection_row_actions_extras"))
	local loaded = loadedExtras or require("./collection_row_actions_extras")
	loadedExtras = loaded
	return loaded
end
return function(ctx: Types.Context, UI: ControlTypes.Controls): ()
	local Compose, Host, runtime = ctx.Compose, ctx.Host, ctx.runtime
	local read = ctx.read
	local readActions = ctx.read<<{ RowAction }>>
	local readNumber = ctx.read<<number>>
	local readSize = ctx.read<<UDim2>>
	local readSource = ctx.readSource
	local D2, V2, E = ctx.types.UDim2, ctx.types.Vector2, ctx.types.Enum
	local behavior = {
		"content",
		"leading",
		"trailing",
		"actionWidth",
		"actionPlacement",
		"fullSwipe",
		"open",
		"onOpenChange",
		"coordinator",
		"enabled",
		"reducedMotion",
		"onActivate",
		"editing",
		"swipeEnabled",
	}
	UI.RowActions = ctx.construct("RowActions", function(spec: CollectionProps.RowActionsSpec): Frame
		assert(
			spec.actionPlacement == nil or spec.actionPlacement == "trailing" or spec.actionPlacement == "bottom",
			"RowActions.actionPlacement must be trailing or bottom"
		)
		local bottom = spec.actionPlacement == "bottom"
		local leading: Types.Input<{ RowAction }> = spec.leading or {}
		local trailing: Types.Input<{ RowAction }> = spec.trailing or {}
		local content = if type(spec.content) == "function" then spec.content() else spec.content
		assert(typeof(content) == "Instance" or type(content) == "table", "Facet.RowActions requires content")
		local cellEdits = activation.edits(content)
		local open: ComposeTypes.Value<RowEdge?> = spec.open or Compose.cell(nil :: RowEdge?)
		local menuOpen = Compose.cell(false)
		local drag: ComposeTypes.Value<number?> = Compose.cell(nil :: number?)
		local dimensions = Compose.cell(V2.zero)
		local editWidth = Compose.cell(72)
		local measuredActionSize = Compose.cell(V2.zero)
		local actionWidths: ComposeTypes.Value<{ [string]: number }> = Compose.cell({})
		local rowToken = {}
		local departure = runtime.timeline({ duration = ctx.metric("motion.durations.rowDeparture"), autoplay = false })
		local committing: ComposeTypes.Value<{ action: RowAction, edge: RowEdge, from: number }?> =
			Compose.cell(nil :: { action: RowAction, edge: RowEdge, from: number }?)
		local fired = false
		local motionReduced = reducedMotion(ctx)
		local function reduced(use: ComposeTypes.Use?): boolean
			return if spec.reducedMotion == nil then motionReduced(use) else read(spec.reducedMotion, use) == true
		end
		local function actions(edge: string, use: ComposeTypes.Use?): { RowAction }
			return readActions(if edge == "leading" then leading else trailing, use)
		end
		local function bandWidth(edge: string, use: ComposeTypes.Use?): number
			local list = actions(edge, use)
			local iconic = #list > 0
			for _, action in list do
				iconic = iconic and action.icon ~= nil
			end
			local width = readNumber(spec.actionWidth or (if iconic then 64 else 88), use)
			local measuredWidths = readSource(actionWidths, use)
			for _, action in list do
				width = math.max(width, measuredWidths[edge .. ":" .. action.id] or 0)
			end
			return math.min(width * #list, readSource(dimensions, use).X)
		end
		local function fullSwipe(edge: RowEdge): boolean
			local choice = spec.fullSwipe
			return if type(choice) == "table"
				then (if edge == "leading" then choice.leading else choice.trailing) ~= false
				else choice ~= false
		end
		local function setOpen(edge: RowEdge?): ()
			if spec.coordinator and edge then
				spec.coordinator:set(rowToken)
			end
			if spec.onOpenChange then
				spec.onOpenChange(edge)
			elseif type(open.set) == "function" then
				open:set(edge)
			end
		end
		Compose.watch(function(use: ComposeTypes.Use)
			local edge = readSource(open, use)
			if edge ~= nil and #actions(edge, use) == 0 then
				setOpen(nil)
			end
		end)
		if spec.coordinator then
			Compose.watch(function(use: ComposeTypes.Use)
				if readSource(open, use) ~= nil and spec.coordinator:peek() ~= rowToken then
					spec.coordinator:set(rowToken)
				end
			end)
			Compose.watch(function(use: ComposeTypes.Use)
				local active = use(spec.coordinator)
				if active ~= rowToken then
					menuOpen:set(false)
					if readSource(open) ~= nil then
						setOpen(nil)
					end
				end
			end)
			Compose.cleanup(function()
				if spec.coordinator:peek() == rowToken then
					spec.coordinator:set(nil)
				end
			end)
		end
		local offset = Compose.formula(function(use: ComposeTypes.Use)
			local commit = use(committing)
			if commit then
				local fraction = if reduced(use) then 1 else math.min(1, use(departure.progress) / 0.7)
				local target = (if commit.edge == "leading" then 1 else -1) * use(dimensions).X
				return commit.from + (target - commit.from) * fraction
			end
			local live = use(drag)
			if live ~= nil then
				return live
			end
			local edge = use(open)
			return if edge == nil then 0 else bandWidth(edge, use) * (if edge == "leading" then 1 else -1)
		end)
		local shownOffset = offset:peek()
		local rowSettle = settling(
			ctx,
			function(): number
				return shownOffset
			end,
			ctx.motionSpring("snappy"),
			function(): boolean
				return reduced()
			end
		)
		Compose.watch(function(use: ComposeTypes.Use)
			local live = use(offset)
			if use(drag) ~= nil or use(committing) ~= nil then
				shownOffset = live
				return
			end
			if rowSettle.value:peek() == nil and math.abs(live - shownOffset) > 0.5 then
				rowSettle.launch(shownOffset, 0)
			end
			shownOffset = live
		end)
		local function current(): number
			return if drag:peek() ~= nil or reduced() then offset:peek() else (rowSettle.value:peek() or offset:peek())
		end
		local function invoke(action: RowAction): ()
			if action.onActivate then
				action.onActivate()
			end
		end
		local frames = assert(runtime.host.frames)
		local stopSettle: (() -> ())?
		local function haltSettle()
			if stopSettle then
				stopSettle()
				stopSettle = nil
			end
		end
		local function settle(): ()
			if stopSettle then
				return
			end
			stopSettle = frames.onFrame(function()
				haltSettle()
				committing:set(nil)
				fired = false
			end)
		end
		Compose.cleanup(haltSettle)
		local function execute(action: RowAction, edge: string?): ()
			if committing:peek() or read(spec.enabled) == false or read(action.enabled) == false then
				return
			end
			local from = current()
			drag:set(nil)
			menuOpen:set(false)
			setOpen(nil)
			if action.role == "destructive" then
				committing:set({
					action = action,
					edge = (if edge == "leading" then "leading" else "trailing") :: RowEdge,
					from = from,
				})
				if reduced() then
					fired = true
					settle()
					invoke(action)
				else
					departure:restart()
				end
			else
				invoke(action)
			end
		end
		Compose.watch(function(use: ComposeTypes.Use)
			if readSource(open, use) ~= nil and fired then
				fired = false
				committing:set(nil)
			end
		end)
		Compose.watch(function(use: ComposeTypes.Use)
			if use(departure.completed) and not fired then
				local commit = committing:peek()
				if commit then
					fired = true
					settle()
					invoke(commit.action)
				end
			end
		end)
		local function paintedOffset(use: ComposeTypes.Use): number
			return if use(drag) ~= nil
					or use(committing) ~= nil
					or reduced(use)
				then use(offset)
				else (use(rowSettle.value) or use(offset))
		end
		local function armed(edge: RowEdge, use: ComposeTypes.Use): boolean
			local commit = use(committing)
			if commit then
				return commit.edge == edge
			end
			local live = use(drag)
			return live ~= nil
				and fullSwipe(edge)
				and #actions(edge, use) > 0
				and (if edge == "leading" then live > 0 else live < 0)
				and math.abs(live) >= use(dimensions).X * swipe.fullSwipe
		end
		local traysBuilt = Compose.cell(false)
		local trayFilled = Compose.cell(0)
		Compose.watch(function(use: ComposeTypes.Use)
			if
				not traysBuilt:peek()
				and (readSource(open, use) ~= nil or use(drag) ~= nil or use(committing) ~= nil)
			then
				traysBuilt:set(true)
			end
		end)
		local function tray(edge: RowEdge): Frame
			return extras().tray(
				ctx,
				UI,
				spec,
				edge,
				traysBuilt,
				trayFilled,
				actionWidths,
				actions,
				bandWidth,
				paintedOffset,
				armed,
				execute
			)
		end
		local preferred = if ctx.config.userInputService
			then ctx.observe.PreferredInput(ctx.config.userInputService)
			else nil
		local function actionSize(use: ComposeTypes.Use): number
			return if #cellEdits > 0
					and read(spec.enabled, use) ~= false
					and preferred
					and use(preferred) ~= E.PreferredInput.KeyboardAndMouse
				then math.max(44, ctx.controlSize(nil, "height", use))
				else 0
		end
		local function actionWidth(use: ComposeTypes.Use): number
			local size = actionSize(use)
			return if size > 0 then math.max(size, use(measuredActionSize).X) else 0
		end
		local function actionHeight(use: ComposeTypes.Use): number
			local size = actionSize(use)
			return if bottom and size > 0 then math.max(size, use(measuredActionSize).Y) else 0
		end
		local grip, dismissal, attach = swipe.create(
			ctx,
			spec,
			content,
			#cellEdits > 0,
			open,
			menuOpen,
			drag,
			dimensions,
			committing,
			traysBuilt,
			preferred,
			rowSettle,
			actions,
			bandWidth,
			fullSwipe,
			setOpen,
			current,
			execute
		)
		local menuItems = Compose.formula(function(use: ComposeTypes.Use)
			local result: { NavigationTypes.MenuItem<string> } = {}
			local edges: { RowEdge } = { "leading", "trailing" }
			for _, edge in edges do
				for _, action in actions(edge, use) do
					local item: NavigationTypes.MenuCommand = {
						id = edge .. ":" .. action.id,
						label = action.label,
						icon = action.icon,
						role = action.role,
						enabled = action.enabled,
						onSelect = function()
							execute(action, edge)
						end,
					}
					table.insert(result, item)
				end
			end
			return result
		end)
		local root = Host.Frame(ctx.props(spec, behavior, {
			Size = D2.new(1, 0, 0, 44),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Compose.show(traysBuilt, function()
				return tray("leading")
			end),
			Compose.show(traysBuilt, function()
				return tray("trailing")
			end),
			Host.Frame "Content" {
				Visible = function(use: ComposeTypes.Use): boolean
					return use(committing) == nil or (not reduced(use) and use(departure.progress) < 0.7)
				end,
				Size = function(use: ComposeTypes.Use)
					return D2.new(
						1,
						(if read(spec.editing, use) then -use(editWidth) else 0)
							- (if bottom then 0 else actionWidth(use)),
						1,
						-actionHeight(use)
					)
				end,
				BackgroundTransparency = 1,
				Position = function(use: ComposeTypes.Use)
					local gutter = if read(spec.editing, use) then use(editWidth) else 0
					return D2.fromOffset(gutter + paintedOffset(use), 0)
				end,
				Attributes = {
					FacetDragRestX = function(use: ComposeTypes.Use)
						return if read(spec.editing, use) then use(editWidth) else 0
					end,
				} :: Types.Attributes,
				content,
				grip,
				dismissal,
			},
		}))
		local function reveal(): ()
			if
				read(spec.enabled) ~= false
				and committing:peek() == nil
				and ctx.available(root)
				and #menuItems:peek() > 0
			then
				setOpen(nil)
				if spec.coordinator then
					spec.coordinator:set(rowToken)
				end
				menuOpen:set(true)
			end
		end
		local menuSpec: NavigationProps.MenuSpec<string> = {
			trigger = root,
			closeButton = true,
			items = menuItems,
			isPresented = menuOpen,
			triggers = { "secondary" :: "secondary" },
			enabled = function(use: ComposeTypes.Use?): boolean
				return read(spec.enabled, use) ~= false
					and readSource(committing, use) == nil
					and #readSource(menuItems, use) > 0
			end,
			onOpen = function()
				setOpen(nil)
				if spec.coordinator then
					spec.coordinator:set(rowToken)
				end
			end,
		}
		UI.Menu(menuSpec)
		if #cellEdits > 0 then
			extras().cellActions(ctx, UI, spec, root, bottom, actionSize, measuredActionSize, reveal)
		end
		local contentFrame = assert(root:FindFirstChild("Content")) :: Frame
		runtime.decorate(root, {
			Size = function(use: ComposeTypes.Use)
				local size = if spec.Size == nil then D2.new(1, 0, 0, 44) else readSize(spec.Size, use)
				local fraction = if use(committing)
					then (if reduced(use) then 1 else math.clamp((use(departure.progress) - 0.7) / 0.3, 0, 1))
					else 0
				return D2.new(
					size.X.Scale,
					size.X.Offset,
					size.Y.Scale * (1 - fraction),
					size.Y.Offset * (1 - fraction)
				)
			end,
		})
		local measured = ctx.observe.AbsoluteSize(root)
		Compose.watch(function(use: ComposeTypes.Use)
			dimensions:set(use(measured))
		end)
		attach(root, contentFrame, reveal)
		local destructive, delete =
			bindKeys(ctx, spec, root, open, menuOpen, committing, trayFilled, actions, setOpen, execute, reveal)
		if spec.editing then
			extras().deletion(ctx, UI, spec, root, dimensions, editWidth, destructive, delete)
		end

		return ctx.styled(root, "RowActions")
	end)
end
