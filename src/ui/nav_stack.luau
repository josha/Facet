--!strict
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local motion = require("./motion")
local reducedMotion = motion.reduced
local ControlTypes = require("./control_types")
local NavigationProps = require("./navigation_props")
local pageLayers = require("./nav_page_layers")
local presentationReadiness = require("./presentation_readiness")
local glass = require("./glass")
local bindFocus = require("./nav_stack_focus")
local stackChrome = require("./nav_stack_chrome")
local preparation = require("./preparation")

local STACK_KEYS = table.freeze({ "path", "root", "destinations", "backLabel", "chrome", "transition" })

local loadedGameplay: typeof(require("./nav_stack_gameplay"))? = nil

return function(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	surfaces: Nav.Surfaces,
	layers: pageLayers.PageLayers
): ()
	local Host, Compose, runtime, read = ctx.Host, ctx.Compose, ctx.runtime, ctx.read
	local E, D2 = ctx.types.Enum, ctx.types.UDim2
	local content, checkTransition, layer = layers.content, layers.checkTransition, layers.layer
	local navigationDepth = 0
	local function navigationStack<P>(spec: NavigationProps.NavigationStackSpec<P>): Frame
		local pushSpring = ctx.motionSpring("move")
		local parallax = ctx.metric("motion.distances.parallax")
		local dim = ctx.metric("motion.distances.dim")
		assert(
			type(spec.path) == "table" and spec.path.set and spec.root and spec.destinations,
			"NavigationStack requires path, root and destinations"
		)
		checkTransition(spec.transition)
		local gui = surfaces.service("GuiService")
		local selectedObject = if gui then ctx.selection.observe() else Compose.cell<<GuiObject?>>(nil)
		local depth = navigationDepth
		local rootEntry: Nav.NavigationEntry<P> = { id = "@root" }
		local errorText = Compose.cell<<string?>>(nil)
		local accepted = { rootEntry }
		local reduce = reducedMotion(ctx)
		local level = motion.level(ctx)
		local timing: Nav.Transition? = if type(spec.transition) == "table" then spec.transition else nil
		local animated = spec.transition == nil
		local function validate(path: { Nav.NavigationEntry<P> }): { Nav.NavigationEntry<P> }
			assert(type(path) == "table", "NavigationStack.path must contain an array")
			local list = { rootEntry }
			for _, entry in path do
				assert(
					type(entry) == "table" and type(entry.id) == "string" and spec.destinations[entry.id],
					"NavigationStack path has an undeclared destination"
				)
				table.insert(list, entry)
			end
			return list
		end
		validate(spec.path:peek())
		local entries = Compose.formula(function(use: ComposeTypes.Use)
			local ok, list = pcall(validate, use(spec.path))
			if ok then
				accepted = list
				errorText:set(nil)
			else
				errorText:set(tostring(list))
			end
			return accepted
		end)
		type Departure = { entry: Nav.NavigationEntry<P>, behind: boolean }
		local leaving = Compose.cell<<Departure?>>(nil)
		local root: Frame
		local transfer: bindFocus.Transfer = { handoff = false, changedFrom = nil }
		local function rootOf(): Frame
			return root
		end
		if gui or animated or timing then
			local shownList = entries:peek()
			Compose.watch(function(use: ComposeTypes.Use)
				local list = use(entries)
				local former = shownList
				shownList = list
				local top = former[#former]
				if top ~= list[#list] and gui and root and surfaces.within(ctx.selection.get(), root) then
					transfer.handoff = true
					root:SetAttribute("FacetSelectionOwner", true)
					ctx.selection.set(nil)
				end
				if top ~= list[#list] and gui then
					transfer.changedFrom = { selected = ctx.selection.get() }
				end
				local departing = leaving:peek()
				if table.find(list, top) == nil and (animated or timing ~= nil) and level() ~= "none" then
					leaving:set({ entry = top, behind = animated and table.find(former, list[#list]) == nil })
				elseif departing and table.find(list, departing.entry) then
					leaving:set(nil)
				elseif departing and animated and table.find(former, list[#list]) == nil then
					leaving:set({ entry = departing.entry, behind = true })
				end
			end)
		end
		local displayed: ComposeTypes.ReadOnlyValue<{ Nav.NavigationEntry<P> }> = if spec.transition == false
			then entries
			else Compose.formula(function(use: ComposeTypes.Use)
				local list = use(entries)
				local departing = use(leaving)
				if departing == nil or table.find(list, departing.entry) then
					return list
				end
				local result = table.clone(list)
				table.insert(result, if departing.behind then #result else #result + 1, departing.entry)
				return result
			end)
		local offsets: ComposeTypes.Value<{ [Nav.NavigationEntry<P>]: (ComposeTypes.Use?) -> number }> =
			Compose.cell({})
		local stackReady = false
		local function pop()
			local path = table.clone(spec.path:peek())
			local front = path[#path]
			local destination = if front then spec.destinations[front.id] else nil
			if destination and destination.onBack and destination.onBack(front) == false then
				return
			end
			if #path > 0 then
				table.remove(path)
				spec.path:set(path)
			end
		end
		local function frontOffset(use: ComposeTypes.Use): (number, boolean)
			local list = use(displayed)
			local measure = use(offsets)[list[#list]]
			return if measure then measure(use) else 0, measure ~= nil
		end
		local backdrop = Compose.cell<<Color3?>>(nil)
		local moving = if spec.transition == false
			then Compose.cell(false)
			else Compose.formula(function(use: ComposeTypes.Use): boolean
				return frontOffset(use) > 0 or use(leaving) ~= nil
			end)
		Compose.watch(function(use: ComposeTypes.Use)
			if not use(moving) then
				return
			end
			local at: Instance? = root and root.Parent
			while at do
				if at:IsA("GuiObject") and at:GetStyled("BackgroundTransparency") < 1 then
					backdrop:set(at:GetStyled("BackgroundColor3"))
					return
				end
				at = at.Parent
			end
			backdrop:set(nil)
		end)
		root = Host.Frame(ctx.props(spec, STACK_KEYS, {
			Name = "NavigationStack",
			BackgroundTransparency = 1,
			Size = D2.fromScale(1, 1),
			ClipsDescendants = function(use: ComposeTypes.Use): boolean
				return use(moving) and not (root and glass.fills(root))
			end,
			Compose.LayerStack {
				from = displayed,
				retention = "all",
				render = function(
					current: ComposeTypes.ReadOnlyValue<Nav.NavigationEntry<P>>,
					state: ComposeTypes.ReadOnlyValue<ComposeTypes.LayerStackState>
				): Instance
					local entry = current:peek()
					local destination = if entry == rootEntry then spec.root else spec.destinations[entry.id]
					local titled = entry ~= rootEntry or (destination.title ~= nil and destination.title ~= "")
					local function chromeVisible(use: ComposeTypes.Use?): boolean
						local policy = read(destination.chrome, use) or read(spec.chrome, use)
						assert(
							policy == nil or policy == "automatic" or policy == "hidden",
							"Invalid NavigationStack.chrome"
						)
						return titled and policy ~= "hidden"
					end
					local function chrome(use: ComposeTypes.Use?): number
						return if chromeVisible(use) then ctx.metric("targetSizes.minimum", use) else 0
					end
					local role = Compose.formula(function(use: ComposeTypes.Use): string
						if spec.transition == false then
							return if use(state).top then "top" else "covered"
						end
						local list = use(entries)
						local at = table.find(list, entry)
						return if at == nil then "exiting" elseif at == #list then "top" else "covered"
					end)
					local entering = Compose.cell(stackReady and animated and not reduce())
					local frames = ctx.config.services.RunService
					local prepares = runtime.host.frames ~= nil and frames ~= nil and frames.PreRender ~= nil
					local prepared = Compose.cell(not prepares)
					local function target(use: ComposeTypes.Use): number
						return if use(role) == "exiting" or use(entering) and not reduce(use) then 1 else 0
					end
					local travel: ComposeTypes.ReadOnlyValue<number> = if animated
						then runtime.spring(target, {
							period = pushSpring.period,
							damping = pushSpring.damping,
							tolerance = 1e-3,
							reducedMotion = function(use: ComposeTypes.Use): boolean
								return reduce(use)
							end,
						})
						else Compose.cell(0)
					local fading = Compose.cell(stackReady and animated and level() == "limited")
					local arrival = if animated
						then runtime.tween(function(use: ComposeTypes.Use): number
							return if use(fading) then 0 else 1
						end, { seconds = ctx.metric("motion.reducedFade"), ease = ctx.motionEase("fade") })
						else Compose.cell(1)
					local function offset(use: ComposeTypes.Use?): number
						if not animated or reduce(use) then
							return if ctx.readSource(role, use) == "exiting" then 1 else 0
						end
						return ctx.readSource(travel, use)
					end
					if spec.transition ~= false then
						local registered = table.clone(offsets:peek())
						registered[entry] = offset
						offsets:set(registered)
						Compose.cleanup(function()
							local remaining = table.clone(offsets:peek())
							remaining[entry] = nil
							offsets:set(remaining)
						end)
					end
					local function placement(use: ComposeTypes.Use): (string, number)
						local list = use(displayed)
						local at = table.find(list, entry)
						if at == #list then
							return "front", offset(use)
						end
						if at == #list - 1 then
							local above = use(offsets)[list[#list]]
							local moved = if above then above(use) else 0
							if moved > 0 or use(role) == "top" then
								return "beneath", moved
							end
						end
						return "rest", 0
					end
					local function reveal(use: ComposeTypes.Use): number
						local place, moved = placement(use)
						return if place == "beneath" then moved + parallax * (1 - moved) else 1
					end
					local navigationBar = stackChrome.bar(
						ctx,
						UI,
						entry ~= rootEntry,
						destination.title,
						spec.backLabel,
						chrome,
						chromeVisible,
						pop
					)
					local destinationFrame = Host.Frame "Destination" {
						BackgroundTransparency = 1,
						Position = function(use: ComposeTypes.Use)
							return D2.fromOffset(0, chrome(use))
						end,
						Size = function(use: ComposeTypes.Use)
							return D2.new(1, 0, 1, -chrome(use))
						end,
						Compose.boundary(function()
							navigationDepth += 1
							local ok, built =
								pcall(content, destination.content, if entry == rootEntry then nil else entry)
							navigationDepth -= 1
							if not ok then
								error(built, 0)
							end
							return built
						end, function(failure)
							errorText:set(tostring(failure))
							local report: ((unknown) -> ())? = ctx.config.onError
							if report then
								report(failure)
							else
								warn(
									`Facet NavigationStack: the "{entry.id}" page failed to build: {tostring(failure)}`
								)
							end
							return ctx.text({
								Name = "DestinationError",
								Text = "This page could not be displayed.",
								TextWrapped = true,
								AutomaticSize = E.AutomaticSize.XY,
							})
						end),
					}
					local panel: GuiObject
					if timing then
						panel = layer(
							{
								Name = entry.id,
								BackgroundTransparency = 1,
								Size = D2.fromScale(1, 1),
								Visible = function(use: ComposeTypes.Use)
									return use(state).top
								end,
								navigationBar,
								destinationFrame,
							},
							Compose.formula(function(use: ComposeTypes.Use): ComposeTypes.LayerStackState
								local value = table.clone(use(state))
								value.top = use(role) == "top"
								return value
							end),
							timing,
							function()
								local departure = leaving:peek()
								if departure and departure.entry == entry then
									leaving:set(nil)
								end
							end,
							not stackReady
						)
					elseif spec.transition == false then
						local panelProps: Types.FrameNativeProps = {
							Name = entry.id,
							BackgroundTransparency = 1,
							Size = D2.fromScale(1, 1),
							Visible = function(use: ComposeTypes.Use): boolean
								return use(prepared) and use(role) == "top"
							end,
							Interactable = function(use: ComposeTypes.Use): boolean
								return use(prepared) and use(role) == "top"
							end,
							navigationBar,
							destinationFrame,
						}
						panel = Host.Frame(panelProps)
					else
						panel = ctx.fade({
							Name = entry.id,
							GroupTransparency = function(use: ComposeTypes.Use)
								return if not use(prepared)
									then 1
									elseif level(use) == "limited" then 1 - use(arrival)
									else 0
							end,
							BackgroundTransparency = function(use: ComposeTypes.Use)
								return if use(moving)
										and use(backdrop) ~= nil
										and placement(use) ~= "rest"
									then 0
									else 1
							end,
							BackgroundColor3 = function(use: ComposeTypes.Use)
								return use(backdrop) or ctx.types.Color3.new(0, 0, 0)
							end,
							BorderSizePixel = 0,
							Size = D2.fromScale(1, 1),
							Position = function(use: ComposeTypes.Use)
								local place, moved = placement(use)
								return if place == "front"
									then D2.fromScale(moved, 0)
									elseif place == "beneath" then D2.fromScale(-parallax * (1 - moved), 0)
									else D2.fromScale(0, 0)
							end,
							ClipsDescendants = function(use: ComposeTypes.Use)
								return reveal(use) < 1
							end,
							Visible = function(use: ComposeTypes.Use)
								local place = placement(use)
								return place == "beneath" or place == "front" and use(role) ~= "covered"
							end,
							Interactable = function(use: ComposeTypes.Use)
								return use(prepared) and use(role) == "top"
							end,
							Host.Frame "Page" {
								BackgroundTransparency = 1,
								Size = D2.fromScale(1, 1),
								navigationBar,
								destinationFrame,
							},
							Compose.show(function(use: ComposeTypes.Use)
								return placement(use) == "beneath"
							end, function()
								return Host.Frame "Dim" {
									BackgroundColor3 = ctx.types.Color3.new(0, 0, 0),
									BorderSizePixel = 0,
									Size = D2.fromScale(1, 1),
									ZIndex = 10,
									Interactable = false,
									BackgroundTransparency = function(use: ComposeTypes.Use)
										local _, moved = placement(use)
										return 1 - dim * (1 - moved)
									end,
								}
							end),
						})
					end
					if prepares and not timing then
						preparation.begin(ctx, panel)
						local ready = presentationReadiness(ctx, { destinationFrame, navigationBar })
						Compose.watch(function(use: ComposeTypes.Use)
							if use(ready) then
								prepared:set(true)
								preparation.finish(ctx, panel)
								entering:set(false)
								fading:set(false)
							end
						end)
					else
						entering:set(false)
						fading:set(false)
					end
					if spec.transition ~= false then
						Compose.watch(function(use: ComposeTypes.Use)
							if not use(moving) then
								return
							end
							if gui and surfaces.within(ctx.selection.get(), panel) then
								transfer.handoff = true
								root:SetAttribute("FacetSelectionOwner", true)
								ctx.selection.set(nil)
							end
							local departure = use(leaving)
							if
								timing == nil
								and use(role) == "exiting"
								and departure ~= nil
								and departure.entry == entry
							then
								local front, measured = frontOffset(use)
								local complete = if departure.behind then measured and front <= 0 else offset(use) >= 1
								if complete then
									leaving:set(nil)
								end
							end
						end)
					end
					if gui then
						bindFocus(
							ctx,
							surfaces,
							gui,
							rootOf,
							transfer,
							panel,
							destinationFrame,
							destination,
							state,
							role,
							moving,
							selectedObject
						)
					end
					surfaces.keep(destination.content)
					return panel
				end,
			},
		}))
		stackReady = true
		stackChrome.back(ctx, surfaces, layers, spec, root, depth, selectedObject, moving, pop)
		Compose.watch(function(use: ComposeTypes.Use)
			root:SetAttribute("FacetError", use(errorText))
		end)
		if ctx.config.suspendGameplay then
			local suspend = loadedGameplay or require("./nav_stack_gameplay")
			loadedGameplay = suspend
			suspend(ctx, root, spec.path)
		end
		return root
	end

	UI.NavigationStack = ctx.construct("NavigationStack", navigationStack)
end
