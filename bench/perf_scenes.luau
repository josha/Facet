--!strict
local nativeApp = require("./native_app")
local perf_profiles = require("./perf_profiles")
local perf_runner = require("./perf_runner")
type Reader<T> = { read peek: (self: Reader<T>) -> T }
type Cell<T> = { read peek: (self: Cell<T>) -> T, read set: (self: Cell<T>, value: T) -> () }
type WorkloadContext = typeof(require("@repo/examples/performance/lab/workload_types").Context)
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)
export type Workload = {
	read step: () -> perf_runner.Phases?,
	read build: () -> Instance,
	read afterRun: (() -> ())?,
	read async: perf_runner.AsyncStats?,
	read themeControls: { read [number]: Instance }?,
	read springs: { read [number]: unknown }?,
	read rows: Reader<{ read [number]: { read id: string, read name: string } }>?,
	read status: Reader<{ read retained: number }>?,
	read boosts: Reader<number>?,
	read boostText: TextLabel?,
	read nodes: { read [number]: GuiObject }?,
	read observed: { read [number]: Cell<unknown> }?,
	read images: { read [number]: Reader<string?> }?,
	read requests: { read [number]: unknown }?,
	read close: (() -> ())?,
	read speed: Reader<number>?,
	read value: Reader<number>?,
	read selected: Reader<{ read [string]: boolean }>?,
	read dragMoves: number?,
	read drops: number?,
	read tagCount: number?,
	read opens: number?,
	read closes: number?,
	read settled: number?,
	read settleFrames: number?,
	read surfaceItems: number?,
	read presentation: string?,
	read springsMoving: number?,
	read beatCallbacks: number?,
	read rekeys: number?,
	read flips: number?,
	read pulses: number?,
	read pops: number?,
	read contentBuilds: number?,
	read motionSteps: number?,
	read motionTransactions: number?,
	read staggerHeld: number?,
	read flipsSeen: number?,
	read shakesSeen: number?,
	read popsSeen: number?,
	read beats: number?,
}
export type SceneState = {
	read workload: Workload,
	read target: Folder,
	read engine: engineLib.Engine,
	read dispose: () -> (),
}
local workloads = require("../examples/performance/lab/workloads")
local dataset = require("../examples/performance/lab/dataset")
local rows = require("../examples/performance/lab/rows")
local parchment = require("../examples/themes/fantasy_parchment")
local compactPointer = require("../examples/themes/compact_pointer")
local glossyTouch = require("../examples/themes/glossy_touch")
local ornate = require("../examples/themes/fantasy_ornate")
local styleProperties = require("../tests/lib/style_properties")
local engineLib = require("../tests/lib/native_engine")
local nodes = require("../tests/lib/nodes")
type RuleProperties = styleProperties.Resolved
local sampling: { [string]: { number } } = {
	["virtual-list-scroll"] = { 160, 40 },
	["native-scroll-drag"] = { 160, 40 },
	["dense-hud"] = { 160, 40 },
	["stylesheet-state-churn"] = { 160, 40 },
	["async-image-grid"] = { 600, 30 },
	["screen-lifecycle-churn"] = { 120, 30 },
	["theme-swap-flat"] = { 160, 40 },
	["theme-swap-metrics"] = { 160, 40 },
	["dense-motion"] = { 160, 40 },
	["control-motion"] = { 160, 40 },
	["theme-swap-assets"] = { 160, 40 },
	["lab-dense-scroll"] = { 120, 30 },
	["lab-collection-churn"] = { 600, 25 },
	["adaptive-navigation-images"] = { 120, 20 },
	["navigation-customization"] = { 120, 20 },
	["alert-present-dismiss"] = { 120, 30 },
	["picker-menu-open-close"] = { 120, 30 },
	["picker-segmented-textsize"] = { 120, 30 },
	["radial-menu-open-close"] = { 120, 30 },
}
local requirements: { [string]: string } = {
	["alert-present-dismiss"] = "UI-LIFE-002",
	["collection-mutation"] = "UI-RUNTIME-002",
	["lab-collection-churn"] = "UI-RUNTIME-002",
	["locale-textsize-change"] = "UI-ENV-001",
	["native-scroll-drag"] = "UI-NATIVE-001",
	["picker-segmented-textsize"] = "UI-ENV-001",
	["screen-lifecycle-churn"] = "UI-LIFE-002",
	["scroll-focus-traversal"] = "UI-FOCUS-001",
	["settings-churn"] = "UI-LIFE-002",
	["shadow-storm"] = "UI-STYLE-001",
	["stylesheet-state-churn"] = "UI-STYLE-001",
	["theme-swap-assets"] = "UI-PERF-002",
	["theme-swap-flat"] = "UI-PERF-002",
	["theme-swap-metrics"] = "UI-PERF-002",
	["virtual-list-scroll"] = "UI-RUNTIME-002",
}
local metricProperties = {
	CornerRadius = true,
	FontFace = true,
	LineHeight = true,
	PaddingBottom = true,
	PaddingLeft = true,
	PaddingRight = true,
	PaddingTop = true,
	Size = true,
	TextSize = true,
	Thickness = true,
}
local function ruleSnapshot(root: Instance): { [string]: RuleProperties }
	local rules: { [string]: RuleProperties } = {}
	for _, node in root:GetDescendants() do
		if node:IsA("StyleRule") then
			rules[`{node.Selector}#{node.Priority}`] = styleProperties(node)
		end
	end
	return rules
end
local function imageSnapshot(root: Instance): { [Instance]: string }
	local images: { [Instance]: string } = {}
	for _, node in root:GetDescendants() do
		if (node:IsA("ImageLabel") or node:IsA("ImageButton")) and node.Image ~= "" then
			images[node] = `{node.Image}|{node.Visible}|{node.ImageTransparency}`
		end
	end
	return images
end
local function imageChanges(before: { [Instance]: string }, after: { [Instance]: string }): number
	local changes = 0
	for node, image in after do
		if before[node] ~= image then
			changes += 1
		end
	end
	for node in before do
		if after[node] == nil then
			changes += 1
		end
	end
	return changes
end
local function themeSwap(state: SceneState)
	local before, images = ruleSnapshot(state.target), imageSnapshot(state.target)
	local controls = assert(state.workload.themeControls)
	local first = controls[2]
	state.workload.step()
	local after = ruleSnapshot(state.target)
	local paint, metric, rules = 0, 0, 0
	for key, properties in after do
		rules += 1
		local previous = before[key] or {}
		for property, value in properties do
			if tostring(previous[property]) ~= tostring(value) then
				if metricProperties[property] then
					metric += 1
				else
					paint += 1
				end
			end
		end
	end
	return {
		measured = true,
		basis = "StyleRule property differential and skin image census; Engine geometry is not solved headlessly.",
		rules = rules,
		paintChanges = paint,
		metricChanges = metric,
		imageChanges = imageChanges(images, imageSnapshot(state.target)),
		controlsRetained = controls[2] == first and not nodes.isDestroyed(first),
	}
end
local function segmentedFlip(state: SceneState)
	local function probe()
		local size: number?, segments = nil, 0
		for _, node in state.target:GetDescendants() do
			if
				node:IsA("TextButton")
				and node:HasTag("facet-segment")
				and (node.Text == "Easy" or node.Text == "Normal" or node.Text == "Hard")
			then
				segments += 1
				if node.Text == "Normal" then
					size = node.TextSize
				end
			end
		end
		return size, segments
	end
	local before, segments = probe()
	state.workload.step()
	local after = probe()
	return { segments = segments, textSizeBefore = before, textSizeAfter = after }
end
local scenes = {}
for _, name in workloads.ORDER do
	local counts = sampling[name] or { 240, 60 }
	table.insert(scenes, {
		name = name,
		memoryChurn = name == "settings-churn"
			or name == "collection-mutation"
			or name == "lab-collection-churn"
			or name == "virtual-list-scroll"
			or name == "lab-dense-scroll"
			or name == "stylesheet-state-churn"
			or name == "screen-lifecycle-churn"
			or name == "async-image-grid"
			or name == "alert-present-dismiss"
			or name == "picker-menu-open-close"
			or name == "radial-menu-open-close",
		requirement = requirements[name] or "UI-PERF-001",
		dataset = workloads.DATASETS[name],
		samples = counts[1],
		warmup = counts[2],
		setup = function(profile: perf_profiles.Profile): SceneState
			local world = nativeApp({ viewport = profile.viewport })
			local themePackages: { ThemePackage }? = nil
			local themeNames: { string }? = nil
			if name == "theme-swap-flat" then
				local package = assert((parchment.build(world.Facet.themes)))
				themePackages = { package, package }
				themeNames = { "Daylight", "Candlelight" }
			elseif name == "theme-swap-metrics" then
				themePackages = {
					assert((compactPointer.build(world.Facet.themes))),
					assert((glossyTouch.build(world.Facet.themes))),
				}
			elseif name == "theme-swap-assets" then
				local neutral = world.Facet.themes.define(world.Facet.themes.neutralPackage())
				assert(neutral)
				themePackages = {
					neutral,
					assert((ornate.build(world.Facet.themes))),
				}
			end
			local context: WorkloadContext = {
				Facet = world.Facet,
				runtime = world.runtime,
				Host = world.Host,
				UI = world.UI,
				types = world.types,
				viewport = world.viewport,
				frame = world.frame,
				engine = world.engine,
				target = world.target,
				rowBuilder = rows.build,
				rowSize = rows.estimate(world),
				themePackages = themePackages,
				themeNames = themeNames,
			}
			local mounted: Workload? = nil
			world.runtime.mount(function()
				local workload: Workload = workloads.create(context, name, dataset)
				mounted = workload
				return world.Host.ScreenGui { workload.build() }
			end, world.target)
			if name == "radial-menu-open-close" then
				for _ = 1, 3 do
					world.frame()
				end
			end
			if name == "adaptive-navigation-images" or name == "navigation-customization" then
				world.frame()
			end
			return {
				workload = assert(mounted),
				target = world.target,
				engine = world.engine,
				dispose = world.dispose,
			}
		end,
		run = function(state: SceneState)
			return state.workload.step()
		end,
		afterRun = function(state: SceneState)
			local workloadAfterRun = state.workload.afterRun
			if workloadAfterRun then
				workloadAfterRun()
			end
		end,
		asyncStats = function(state: SceneState)
			return state.workload.async or { completed = 0, stale = 0, dropped = 0 }
		end,
		teardown = function(state: SceneState)
			state.dispose()
		end,
		extras = function(state: SceneState)
			local w = state.workload
			local springs = w.springs
			local logicalRows = w.rows
			local windowStatus = w.status
			local boosts = w.boosts
			local boostText = w.boostText
			return {
				dragMoves = w.dragMoves,
				drops = w.drops,
				tagsPerPass = w.tagCount,
				opens = w.opens,
				closes = w.closes,
				settled = w.settled,
				settleFrames = w.settleFrames,
				surfaceItems = w.surfaceItems,
				presentation = w.presentation,
				springs = if springs then #springs else nil,
				springsMoving = w.springsMoving,
				beatCallbacks = w.beatCallbacks,
				rekeys = w.rekeys,
				flips = w.flips,
				pulses = w.pulses,
				pops = w.pops,
				segmented = if name == "picker-segmented-textsize" then segmentedFlip(state) else nil,
				workloadVersion = workloads.VERSION,
				datasetVersion = dataset.VERSION,
				logicalRows = if logicalRows then #logicalRows:peek() else nil,
				windowedRows = if windowStatus then windowStatus:peek().retained else nil,
				contentBuilds = state.workload.contentBuilds,
				motionSteps = state.workload.motionSteps,
				motionTransactions = state.workload.motionTransactions,
				staggerHeld = state.workload.staggerHeld,
				flipsSeen = state.workload.flipsSeen,
				shakesSeen = state.workload.shakesSeen,
				popsSeen = state.workload.popsSeen,
				beats = state.workload.beats,
				themeSwap = if string.sub(name, 1, 11) == "theme-swap-" then themeSwap(state) else nil,
				geometryMeasured = false,
				activationCount = if boosts then boosts:peek() else nil,
				activationText = if boostText then boostText.Text else nil,
				measurementChange = if name == "shadow-storm"
					then "100 unchanged native shadows and runtime settle. Removed Facet presenter refresh/style_lint have no replacement CPU phase; Engine shadow painting is unmeasured. This is not a shadow rendering speedup."
					else "Compose and control property/event cost only. Roblox layout, text measurement, native selection, StyleSheet resolution and image fetching require Studio/retail evidence.",
			}
		end,
	})
end
return scenes
