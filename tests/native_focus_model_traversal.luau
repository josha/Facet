--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local Facet = require("../src")
	local context = require("../src/ui/context")
	local selection = require("../src/ui/selection")
	local engineLib = require("./lib/native_engine")
	local setup = require("./native_focus_model_fixtures").setup

	describe("traversalWrap (DK-3)", function()
		it("traversalWrap = false stops Tab at the last control and Shift+Tab at the first", {
			id = "native_focus_model::traversalWrap (DK-3)::traversalWrap = false stops Tab at the last control and Shift+Tab at the first",
			run = function()
				local w = setup(function(UI)
					local page = UI.Screen "Page" {
						UI.Button "A" { label = "A" },
						UI.Button "B" { label = "B" },
					}
					UI.responder(page, { passive = false, traversalWrap = false })
					return page
				end)
				w.tab()
				w.tab()
				expect((w.selected())):toBe("B")
				w.tab()
				expect((w.selected())):toBe("B")
				w.tab(true)
				expect((w.selected())):toBe("A")
				w.tab(true)
				expect((w.selected())):toBe("A")
				w.stop()
			end,
		})
	end)

	describe("keyboardNavigation = false", function()
		local case = Cases.bdd(it, "native_focus_model::keyboardNavigation = false::")
		case("binds no Tab and no Space; Return still activates", function()
			local w = setup(function(UI)
				return UI.Screen "Page" { UI.Button "A" { label = "A" } }
			end, { keyboardNavigation = false })
			w.gui.SelectedObject = Nodes.as(w.find("A"), "TextButton")
			expect(Nodes.as(w.find("FacetTraversal", w.parent), "InputContext").Enabled):toBe(false)
			expect((w.activateKeys())):toEqual({ "Return" })
			w.stop()
		end)
		case("true (and the default) binds Tab, and Space next to Return on a selected Button", function()
			local options: { Facet.ControlOptions } = { {}, { keyboardNavigation = true } }
			for _, options in options do
				local w = setup(function(UI)
					return UI.Screen "Page" { UI.Button "A" { label = "A" } }
				end, options)
				expect(Nodes.as(w.find("FacetTraversal", w.parent), "InputContext").Enabled):toBe(true)
				w.gui.SelectedObject = Nodes.as(w.find("A"), "TextButton")
				expect((w.activateKeys())):toEqual({ "Return", "Space" })
				w.stop()
			end
		end)
	end)

	describe("tracked nodes", function()
		it("a tracked node leaves the focus registry when its owner ends", {
			id = "native_focus_model::tracked nodes::a tracked node leaves the focus registry when its owner ends",
			run = function()
				local engine = engineLib.new()
				local runtime = Facet.Roblox.createRuntime(engine)
				local gui, input = engine.new("GuiService"), engine.new("UserInputService")
				local parent = engine.new("Folder")
				local screen, button = engine.new("ScreenGui"), engine.new("TextButton")
				button.Name = "Kept"
				button.Parent = screen
				screen.Parent = parent
				local anchor = engine.new("Folder")
				local ctx = context(Facet.Compose, runtime, {
					types = engine.types,
					guiService = gui,
					inputParent = parent,
					services = { GuiService = gui, UserInputService = input },
				})
				local tracked = selection(ctx)
				local function track(node: Instance): () -> ()
					local stop = runtime.mount(function()
						tracked.track(node)
						return {}
					end, parent)
					return stop
				end
				local function enter(): string
					gui.SelectedObject = nil
					local action =
						Nodes.as(Nodes.find(assert(parent:FindFirstChild("FacetEntry")), "Enter"), "InputAction")
					Nodes.fire(action.StateChanged, engine.types.Vector2.new(0, 1))
					return if gui.SelectedObject then gui.SelectedObject.Name else "nil"
				end
				local stopAnchor, stopButton = track(anchor), track(button)
				expect((enter())):toBe("Kept")
				stopButton()
				expect(button.Parent):toBe(screen)
				expect((enter())):toBe("nil")
				stopAnchor()
				runtime:dispose()
			end,
		})
	end)
end
