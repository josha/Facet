--!strict
local ComposeCore = require("../src/vendor/compose/src/core")
type Value<T> = ComposeCore.Value<T>
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local Facet = require("../src")
	type ExampleContext = typeof(require("@repo/examples/types").Context)
	local Compose = require("./native_gallery_fixtures").Compose
	local nativeContext = require("./native_gallery_fixtures").nativeContext
	local find = require("./native_gallery_fixtures").find

	describe("native gallery", function()
		require("./native_gallery_sipworks")(verifyHarness)
		require("./native_gallery_action_controls")(verifyHarness)
	end)

	describe("Lab container editing", function()
		it("changes the model on every container page and restores deleted selections with Undo", {
			id = "native_gallery::Lab container editing::changes the model on every container page and restores deleted selections with Undo",
			run = function()
				local build = require("../examples/facet-lab/src/collection_editing")
				for _, kind in { "Table", "VirtualList", "VirtualGrid" } do
					local ctx, engine, target = nativeContext()
					type EditingRow = { id: string, name: string, kind: string, parent: string? }
					local values: { [string]: unknown } = {}
					local function cell<T>(name: string, initial: T): Value<T>
						return Nodes.fixtures().cachedCell(values, name, function()
							return Compose.cell(initial)
						end)
					end
					local scope: ExampleContext = ctx
					local runtime: Facet.Runtime = ctx.runtime
					local stop, root = Nodes.mount(runtime, function(): Instance
						return build({
							UI = ctx.UI,
							Compose = Compose,
							Facet = Facet,
							Host = ctx.Host,
							types = ctx.types,
							ctx = ctx,
							cell = cell,
							log = function()
								return function() end
							end,
						}, kind)
					end, target, "Frame")
					local function press(name: string)
						Nodes.fire(Nodes.as(find(root, name), "TextButton").Activated, nil, 1)
					end
					local none: { EditingRow } = {}
					local rows = cell("editingRows", none)
					local noneSelected: { [string]: boolean } = {}
					local selection = cell("editingSelection", noneSelected)
					press("NewItem")
					expect(#rows:peek()):toBe(7)
					selection:set({ ["1"] = true, ["3"] = true })
					press("DeleteSelected")
					expect(#rows:peek()):toBe(5)
					expect(selection:peek()["1"]):toBeNil()
					press("UndoEdit")
					expect(#rows:peek()):toBe(7)
					expect(selection:peek()["3"]):toBe(true)
					cell("editingEnabled", true):set(false)
					press("DeleteSelected")
					expect(#rows:peek()):toBe(7)
					stop()
					ctx.runtime:dispose()
				end
			end,
		})
	end)
end
