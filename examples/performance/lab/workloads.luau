--!strict
type DatasetModule = typeof(require("./dataset"))

type Context = typeof(require("@repo/examples/performance/lab/workload_types").Context)
type Signal = { Fire: (Signal, ...unknown) -> () }
local function fire(signal: unknown, ...: unknown)
	local native = (signal :: unknown) :: Signal
	native:Fire(...)
end
local motion = require("./motion_workloads")
type Row = typeof(require("@repo/examples/performance/lab/workload_types").Row)

local workloads = {}
workloads.VERSION = "native-perf-workloads/2"
workloads.ORDER = {
	"hud-binding-storm",
	"settings-churn",
	"scroll-focus-traversal",
	"collection-mutation",
	"animation-interruption",
	"locale-textsize-change",
	"async-image-burst",
	"shadow-storm",
	"virtual-list-scroll",
	"native-scroll-drag",
	"dense-hud",
	"stylesheet-state-churn",
	"async-image-grid",
	"screen-lifecycle-churn",
	"theme-swap-flat",
	"theme-swap-metrics",
	"dense-motion",
	"control-motion",
	"theme-swap-assets",
	"lab-dense-scroll",
	"lab-collection-churn",
	"adaptive-navigation-images",
	"navigation-customization",
	"alert-present-dismiss",
	"picker-menu-open-close",
	"picker-segmented-textsize",
	"radial-menu-open-close",
}
local datasets: { [string]: string } = {
	["hud-binding-storm"] = "HUD Text and Button; 50 unbatched speed writes per iteration",
	["settings-churn"] = "Base HUD plus six-row settings mount and unmount per iteration",
	["scroll-focus-traversal"] = "16 native selectable Buttons; 16 native selection changes per iteration",
	["collection-mutation"] = "Table with 8 keyed rows and 2 columns; replace one row and toggle selection",
	["animation-interruption"] = "One percentage Text; six explicit .35 interpolation writes and runtime frames",
	["locale-textsize-change"] = "8 stable Menu item labels; locale en-us/de-de and preferred text scale1/1.3",
	["async-image-burst"] = "12 plain ImageLabels; replace12keys and complete4modeled loads, count stale/dropped",
	["shadow-storm"] = "100 unchanged rounded shadowed controls; native runtime settle, Engine paint unmeasured",
	["virtual-list-scroll"] = "2000 rows with Image, 2 TextLabels and Toggle; scroll 61 px per iteration",
	["native-scroll-drag"] = "30 UIDragDetector rows; scroll and six-step drag per iteration",
	["dense-hud"] = "8 readouts, ProgressView, 12 keyed markers and 4 Buttons; 24 writes and activation",
	["stylesheet-state-churn"] = "40 Toggles; one-hot rotation changes two controls, then40 native tag reads",
	["async-image-grid"] = "12 AsyncImages; release and rebuild owner with fresh asset keys",
	["screen-lifecycle-churn"] = "Slider, Stepper, Picker, ProgressView, Label and 12 Toggles mounted then removed",
	["theme-swap-flat"] = "Four control fixture; switch equal-metric palette StyleSheets",
	["theme-swap-metrics"] = "Four control fixture; switch 24px and 44px metric StyleSheets",
	["dense-motion"] = "24 springs, four-beat timeline and a 600-row windowed collection reordered",
	["control-motion"] = "30 rows with staggered presence motion, disclosure, invalid input and button motion",
	["theme-swap-assets"] = "Four control fixture; switch flat and image-decorated theme StyleSheets",
	["lab-dense-scroll"] = "Shared seed1 dataset: 2000 async image/two-text/toggle/stepper/open rows with durable models; scroll61px",
	["lab-collection-churn"] = "Shared seed1 dataset: 800 durable async image/two-text/toggle/stepper/open rows; insert/remove/reorder each iteration",
	["adaptive-navigation-images"] = "24 framed image/subtitle Buttons in retained Garage page; native focus and placement round trip",
	["navigation-customization"] = "24 framed image buttons in a 3-destination TabView; reorder tab declarations",
	["alert-present-dismiss"] = "Three-action Alert over a base button; present and dismiss",
	["picker-menu-open-close"] = "Six-option menu Picker; open and close",
	["picker-segmented-textsize"] = "Easy/Normal/Hard Picker, title18 and note14; preferred text scale1/1.3",
	["radial-menu-open-close"] = "Six-action radial menu; open and close",
}
workloads.DATASETS = datasets

local function createStandard(ctx: Context, name: string, dataset: DatasetModule)
	assert(workloads.DATASETS[name], `unknown performance workload {name}`)
	local rendering = require("./workload_view")(ctx, name, dataset)
	local runtime, Host, types = ctx.runtime, ctx.Host, ctx.types
	local Compose = rendering.setup.Compose
	local D2 = rendering.setup.D2
	local V2 = rendering.setup.V2
	local E = rendering.setup.E
	local Toggle = rendering.setup.Toggle
	local state = rendering.setup.state
	local stack = rendering.setup.stack
	local images = rendering.setup.images
	local presentedSurface = rendering.setup.presentedSurface
	local lifecycle = rendering.setup.lifecycle
	function state.step(): { [string]: number }?
		state.n += 1
		local phases: { [string]: number }?
		if name == "hud-binding-storm" then
			local speed = assert(state.speed)
			for index = 1, 50 do
				speed:set(state.n * 50 + index)
			end
		elseif name == "settings-churn" or name == "screen-lifecycle-churn" or name == "async-image-grid" then
			if state.close then
				state.close()
				state.close = nil
			end
			local stop = runtime.mount(function()
				if name == "screen-lifecycle-churn" then
					return lifecycle()
				elseif name == "async-image-grid" then
					return images()
				end
				local children: { Instance } = {}
				for index = 1, 6 do
					table.insert(
						children,
						Host.Frame {
							Size = D2.new(1, 0, 0, 40),
							Host.UIListLayout {
								FillDirection = E.FillDirection.Horizontal,
								Padding = types.UDim.new(0, 8),
							},
							Host.TextLabel {
								Text = `Setting {index}`,
								Size = D2.fromOffset(0, 24),
								BackgroundTransparency = 1,
								TextXAlignment = E.TextXAlignment.Left,
								TextTruncate = E.TextTruncate.AtEnd,
								Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill },
							},
							Toggle { label = `Toggle {index}`, value = Compose.cell(index % 2 == 0) },
						}
					)
				end
				return stack(children)
			end, assert(state.anchor))
			if name == "async-image-grid" then
				state.close = stop
			else
				stop()
			end
		elseif name == "virtual-list-scroll" or name == "lab-dense-scroll" or name == "native-scroll-drag" then
			local increment = if name == "native-scroll-drag" then 37 else 61
			local scroll = (state.scroll or 0) + increment
			local maximum = if name == "native-scroll-drag"
				then 600
				elseif name == "virtual-list-scroll" then 2000 * 56 - 400
				else #state.rows:peek() * ((ctx.rowSize or 56) + 4) - math.max(120, ctx.viewport.h - 80)
			if name == "native-scroll-drag" then
				scroll %= maximum
			elseif scroll > maximum then
				scroll = 0
			end
			state.scroll = scroll
			state.list.CanvasPosition = V2.new(0, state.scroll)
			if name == "native-scroll-drag" and ctx.engine then
				fire(state.controls[1].DragStart, V2.new(10, 10))
				for index = 1, 6 do
					fire(state.controls[1].DragContinue, V2.new(10 + index * 30, 10 + index * 12))
				end
				fire(state.controls[1].DragEnd, V2.new(210, 90))
			end
		elseif name == "lab-collection-churn" or name == "collection-mutation" then
			local items = table.clone(state.rows:peek())
			if name == "collection-mutation" then
				local item: Row = { id = `r{state.n + #items}`, name = `Racer {state.n + #items}` }
				items[((state.n - 1) % #items) + 1] = item
				state.nextSelectionKey = item.id
			elseif name == "lab-collection-churn" then
				local item: Row = {
					id = `ins{state.n}`,
					name = `Inserted {state.n}`,
					detail = "inserted during churn",
					team = "Ember",
					imageKey = dataset.IMAGE_KEYS[(state.n % #dataset.IMAGE_KEYS) + 1],
					value = 0.5,
					enabled = true,
					rank = math.max(1, math.floor(#items * 0.25)),
				}
				table.insert(items, math.max(1, math.floor(#items * 0.25)), item)
				table.remove(items, math.max(1, math.floor(#items * 0.6)))
				local at = math.max(1, (state.n * 7) % #items)
				table.insert(items, math.max(1, ((state.n * 7) % #items) + 3), assert(table.remove(items, at)))
			end
			state.rows:set(items)
			if state.nextSelectionKey then
				local key = state.nextSelectionKey
				assert(state.collectionSelection):update(function(previous)
					local next = table.clone(previous)
					local entries = (next :: unknown) :: { [string]: boolean? }
					entries[key] = if next[key] then nil else true
					return next
				end)
			end
		elseif name == "async-image-burst" then
			local inflight = assert(state.inflight)
			for index, source in state.images do
				if inflight[index] then
					state.async.stale += 1
					state.async.dropped += 1
				end
				local content = `rbxassetid://{state.n * 100 + index}`
				source:set(content)
				inflight[index] = content
			end
			for index = 1, 4 do
				inflight[index] = nil
				state.async.completed += 1
			end
		elseif name == "animation-interruption" then
			local target = if state.n % 2 == 0 then 1 else 0
			for _ = 1, 6 do
				state.current = assert(state.current) + (target - assert(state.current)) * 0.35
				assert(state.value):set(state.current)
				if ctx.frame then
					assert(ctx.frame)()
				end
			end
		elseif name == "locale-textsize-change" or name == "picker-segmented-textsize" then
			assert(state.expanded):set(state.n % 2 == 1)
			assert(state.textSize):set(if state.n % 2 == 1 then 1.3 else 1)
			if name == "locale-textsize-change" then
				assert(state.locale):set(if state.n % 2 == 0 then "en-us" else "de-de")
			end
		elseif
			name == "alert-present-dismiss"
			or name == "picker-menu-open-close"
			or name == "radial-menu-open-close"
		then
			state.presented:set(true)
			local ticks = if name == "radial-menu-open-close" then 2 else 1
			if ctx.frame then
				for _ = 1, ticks do
					assert(ctx.frame)()
				end
			end
			local surface = presentedSurface()
			if surface then
				state.opens += 1
				if state.surfaceItems == 0 then
					for _, node in surface:GetDescendants() do
						if assert(state.surface).items[node.Name] then
							state.surfaceItems += 1
						end
					end
				end
			end
			state.presented:set(false)
			if ctx.frame then
				for _ = 1, ticks do
					assert(ctx.frame)()
				end
			end
			if surface and presentedSurface() == nil then
				state.closes += 1
			end
		elseif name == "adaptive-navigation-images" then
			local started = os.clock()
			if ctx.frame then
				assert(ctx.frame)()
			end
			phases = { idle = os.clock() - started }
			started = os.clock()
			local card = state.nodes[state.n % 2 + 1]
			if ctx.engine then
				if state.focused then
					fire(state.focused.SelectionLost)
				end
				fire(card.SelectionGained)
			else
				game:GetService("GuiService").SelectedObject = card
			end
			state.focused = card
			if ctx.frame then
				assert(ctx.frame)()
			end
			assert(phases).focus = os.clock() - started
			started = os.clock()
			assert(state.placement):set("sidebar")
			if ctx.frame then
				assert(ctx.frame)()
			end
			assert(state.placement):set("topBar")
			if ctx.frame then
				assert(ctx.frame)()
				assert(ctx.frame)()
			end
			assert(phases).navigation = os.clock() - started
			assert(state.contentBuilds == 1, "navigation chrome rebuilt retained inventory")
		elseif name == "navigation-customization" then
			local started = os.clock()
			assert(state.customization):set({
				order = if state.n % 2 == 1 then { "race", "garage", "settings" } else { "garage", "race", "settings" },
			})
			assert(state.contentBuilds == 1, "customization rebuilt retained inventory")
			phases = { customization = os.clock() - started }
		elseif string.sub(name, 1, 11) == "theme-swap-" then
			assert(state.palette):set(assert(state.packages)[state.n % 2 + 1])
			if ctx.themeNames and state.themeName then
				state.themeName:set(ctx.themeNames[state.n % 2 + 1])
			end
		elseif name == "scroll-focus-traversal" then
			for _, node in state.nodes do
				if ctx.engine then
					if state.focused then
						fire(state.focused.SelectionLost)
					end
					fire(node.SelectionGained)
					state.focused = node
					state.focusMoves = (state.focusMoves or 0) + 1
				else
					game:GetService("GuiService").SelectedObject = node
				end
			end
		elseif name == "stylesheet-state-churn" then
			local selected = state.n % 40 + 1
			for index, value in state.observed do
				value:set(index == selected)
			end
			state.tagCount = 0
			for _, node in state.nodes do
				state.tagCount = assert(state.tagCount) + #node:GetTags()
			end
		elseif name ~= "shadow-storm" then
			for index, value in state.observed do
				if name == "dense-hud" then
					for offset = 0, 2 do
						value:set(state.n * 10 + index + offset)
					end
				else
					value:set(state.n % 2)
				end
			end
			if state.progress then
				state.progress:set((state.n % 100) / 100)
			end
			if name == "dense-hud" then
				local started = os.clock()
				if ctx.engine then
					fire(state.nodes[1].Activated)
				else
					assert(state.activate)()
				end
				assert(
					assert(state.boostText).Text == `Boost x{assert(state.boosts):peek()}`,
					"native activation did not reach text"
				)
				phases = { inputToVisible = os.clock() - started }
			end
		end
		local requests = state.requests
		if requests then
			for _ = 1, math.min(4, #requests) do
				local request = assert(table.remove(requests, 1))
				request.completed = true
				request.resolve(request.content)
				if request.cancelled then
					state.async.stale += 1
				else
					state.async.completed += 1
				end
			end
		end
		if
			ctx.frame
			and name ~= "animation-interruption"
			and name ~= "adaptive-navigation-images"
			and name ~= "navigation-customization"
			and name ~= "alert-present-dismiss"
			and name ~= "picker-menu-open-close"
			and name ~= "radial-menu-open-close"
		then
			assert(ctx.frame)()
		end
		return phases
	end
	return state
end
type Workload =
	typeof(motion.create(require("@repo/examples/performance/lab/workload_types").Context, "", nil))
	| typeof(createStandard(require("@repo/examples/performance/lab/workload_types").Context, "", require("./dataset")))
function workloads.create(ctx: Context, name: string, dataset: DatasetModule): Workload
	if name == "dense-motion" or name == "control-motion" then
		return motion.create(ctx, name, dataset)
	end
	return createStandard(ctx, name, dataset)
end
return workloads
