--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local Facet = require("../src")
local StandardIcons = require("../examples/standard_icons")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local nativeDrag = require("./lib/native_drag")
	local cells = require("./lib/cells")

	type FrameConstructor = typeof(require("@repo/tools/typecheck/aliases").FrameConstructor)
	type TextBoxConstructor = typeof(require("@repo/tools/typecheck/aliases").TextBoxConstructor)
	type TextLabelConstructor = typeof(require("@repo/tools/typecheck/aliases").TextLabelConstructor)
	type UIScaleConstructor = typeof(require("@repo/tools/typecheck/aliases").UIScaleConstructor)
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureCollectionTypes = require("../src/ui/collection_types")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	local FixtureEnvironmentTypes = require("../src/ui/environment_types")
	local FixtureNavigationTypes = require("../src/ui/navigation_types")
	local FixtureEngineTypes = require("../src/ui/engine_types")
	type Use = FixtureComposeTypes.Use
	type Record = { id: number, label: string }

	local Compose = require("../src/vendor/compose/src/core")

	type OutlineControls = Compose.OrderedCollectionControls<string>

	local setup = require("./lib/collection_setup").setup

	type OutlineRecord = { id: string, label: string?, children: { OutlineRecord }? }

	describe("outline motion", function()
		local case = Cases.bdd(it, "native_outline_motion::outline motion::")
		case("collapses a folder's visible rows as one sweep across a collapsed child folder", function()
			local now = 0
			local engine, runtime, UI, target = setup({
				motionLevel = "normal",
				clock = function()
					return now
				end,
			})
			local expanded = Compose.cell({ folder = true } :: { [string]: boolean })
			local controls: OutlineControls = {}
			local stop = runtime.mount(function()
				local listSpec: FixtureCollectionProps.KeyedOutlineSpec<OutlineRecord, string> = {
					from = {
						{
							id = "folder",
							children = {
								{ id = "sub", children = { { id = "deep" } } },
								{ id = "a" },
								{ id = "b" },
							},
						},
						{ id = "last" },
					} :: { OutlineRecord },
					key = "id",
					children = "children",
					expanded = expanded,
					mode = "all" :: "all",
					itemSize = 80,
					controls = controls,
					render = function(): GuiObject
						return Facet.host(runtime).Frame {
							Size = engine.types.UDim2.new(1, 0, 0, 40),
						}
					end,
				}
				return UI.Outline(listSpec)
			end, target)
			now += 1
			engine.heartbeat:Fire(1)
			expanded:set({})
			local sampled = 0
			for _ = 1, 40 do
				now += 1 / 60
				engine.heartbeat:Fire(1 / 60)
				local partial, last, total = 0, nil, 0
				for _, key in { "sub", "a", "b" } do
					local index = assert(controls.indexOfKey)(key)
					if index then
						local size = assert(controls.placementOf)(index).size
						total += size
						if size > 0 and size < 80 then
							partial += 1
						end
					end
				end
				local lastIndex = assert(controls.indexOfKey)("last")
				if lastIndex then
					last = assert(controls.placementOf)(lastIndex).offset
				end
				expect(partial <= 1):toBe(true)
				expect(last):toBe(80 + total)
				sampled += 1
			end
			expect(sampled):toBe(40)
			expect(assert(controls.placementOf)(assert(assert(controls.indexOfKey)("last"))).offset):toBe(80)
			stop()
			runtime:dispose()
		end)

		case("keeps reorderable rows on their placement while an expansion animates", function()
			local now = 0
			local engine, runtime, UI, target = setup({
				motionLevel = "normal",
				clock = function()
					return now
				end,
			})
			local expanded = Compose.cell({ folder = true } :: { [string]: boolean })
			local controls: OutlineControls = {}
			local stop, node = Nodes.mount(runtime, function()
				local listSpec: FixtureCollectionProps.KeyedOutlineSpec<OutlineRecord, string> = {
					from = {
						{ id = "folder", children = { { id = "a" }, { id = "b" }, { id = "c" } } },
						{ id = "last" },
					} :: { OutlineRecord },
					key = "id",
					children = "children",
					expanded = expanded,
					mode = "all" :: "all",
					itemSize = 80,
					reorderable = true,
					onReorder = function() end,
					controls = controls,
					render = function(): GuiObject
						return Facet.host(runtime).Frame {
							Size = engine.types.UDim2.new(1, 0, 0, 40),
						}
					end,
				}
				return UI.Outline(listSpec)
			end, target, "ScrollingFrame")
			now += 1
			engine.heartbeat:Fire(1)
			expanded:set({})
			for _ = 1, 40 do
				now += 1 / 60
				engine.heartbeat:Fire(1 / 60)
				local row = Nodes.as(node:FindFirstChild("last", true), "Frame")
				local placed = assert(controls.placementOf)(assert(assert(controls.indexOfKey)("last"))).offset
				expect(math.abs(row.Position.Y.Offset - placed) < 1):toBe(true)
			end
			stop()
			runtime:dispose()
		end)
	end)
end
