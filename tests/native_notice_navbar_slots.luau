--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local Compose = require("../src/vendor/compose/src/core")
	local Types = require("../src/ui/types")
	local overlay = require("./lib/overlay_world")
	local function mount(
		build: (FacetControls, RobloxHost) -> Compose.Child,
		options: Types.Config?,
		setup: overlay.Setup?
	)
		return overlay.new(function(UI: FacetControls, Host: RobloxHost, engine, gui)
			return Host.Frame { Name = "Page", build(UI, Host) }
		end, options, setup)
	end

	describe("native NavBar: the slot form", function()
		local scenario = Cases.bdd(it, "native_notice_navbar::native NavBar: the slot form::")
		scenario("Back fires by pointer, touch, keyboard and gamepad", function()
			local backs = 0
			local w = mount(function(UI: FacetControls)
				return UI.NavBar "Top" {
					title = "Tracks",
					backLabel = "Back",
					onBack = function()
						backs += 1
					end,
				}
			end)
			local back = w.get("Back", "TextButton")
			Nodes.fire(back.Activated)
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
			Nodes.fire(back.Activated)
			w.gui.SelectedObject = back
			expect(w.gui.SelectedObject):toBeNil()
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.KeyboardAndMouse)
			w.gui.SelectedObject = back
			Nodes.fire(w.action("Activate").Pressed)
			expect(backs):toBe(3)
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
			w.gui.SelectedObject = back
			Nodes.fire(w.action("Activate").Pressed)
			expect(backs):toBe(4)
			expect(Nodes.find(back, "LeadingIcon") ~= nil):toBe(true)
			w.stop()
		end)

		scenario("keeps its row form while an ancestor transition zoom is in flight", function()
			local w = mount(function(UI: FacetControls, Host: RobloxHost)
				return UI.NavBar "Top" {
					title = "Shop",
					trailing = Host.Frame { Name = "Tools", UI.Button "Close" { label = "Close" } },
				}
			end)
			local bar = w.get("Top", "Frame")
			local layout = assert(bar:FindFirstChildWhichIsA("UIListLayout"))
			w.engine.environment.poke(w.get("TitleMeasure", "TextLabel"), "TextBounds", w.Vector2.new(70, 24))
			w.size(w.get("Trailing", "ScrollingFrame"), 40, 40)
			w.size(bar, 300, 40)
			expect(layout.FillDirection):toBe(w.Enum.FillDirection.Horizontal)
			local page = w.get("Page", "Frame")
			page:SetAttribute("FacetTransitionZoom", 0.8)
			w.size(bar, 90, 40)
			expect(layout.FillDirection):toBe(w.Enum.FillDirection.Horizontal)
			page:SetAttribute("FacetTransitionZoom", 1)
			w.size(bar, 91, 40)
			expect(layout.FillDirection):toBe(w.Enum.FillDirection.Vertical)
			w.stop()
		end)

		scenario("shows Back while a boolean onBack cell is true and writes false", function()
			local onBack = Compose.cell(false)
			local w = mount(function(UI: FacetControls, Host: RobloxHost)
				return UI.NavBar "Top" {
					title = "Shop",
					backLabel = "Parts",
					onBack = onBack,
					trailing = Host.Frame { Name = "Tools", UI.Button "Close" { label = "Close" } },
				}
			end)
			local back, gap = w.get("Back", "TextButton"), w.get("BackGap", "Frame")
			local layout = assert(w.get("Top", "Frame"):FindFirstChildWhichIsA("UIListLayout"))
			expect(back.Visible or gap.Visible):toBe(false)
			w.engine.environment.poke(w.get("TitleMeasure", "TextLabel"), "TextBounds", w.Vector2.new(70, 24))
			w.size(back, 200, 24)
			w.size(w.get("Trailing", "ScrollingFrame"), 40, 40)
			w.size(w.get("Top", "Frame"), 300, 40)
			expect(layout.FillDirection):toBe(w.Enum.FillDirection.Horizontal)
			onBack:set(true)
			expect(back.Visible and gap.Visible):toBe(true)
			expect(layout.FillDirection):toBe(w.Enum.FillDirection.Vertical)
			Nodes.fire(back.Activated)
			expect((onBack:peek())):toBe(false)
			expect(back.Visible or gap.Visible):toBe(false)
			expect(layout.FillDirection):toBe(w.Enum.FillDirection.Horizontal)
			w.stop()
			local readOnly = Compose.formula(function(): boolean
				return true
			end)
			local readOnlyBar = mount(function(UI: FacetControls)
				return UI.NavBar { onBack = readOnly }
			end)
			local accepted = pcall(function()
				Nodes.fire(readOnlyBar.get("Back", "TextButton").Activated)
			end)
			expect(accepted):toBe(false)
			readOnlyBar.stop()
		end)

		scenario(
			"a new bar keeps one row while its filling title row is still laid out, so it never flashes",
			function()
				local w = mount(function(UI: FacetControls, Host: RobloxHost)
					return UI.NavBar "Top" {
						title = "Garage",
						trailing = Host.Frame { Name = "Tools", UI.Button "Edit" { label = "Edit" } },
					}
				end)
				local layout = assert(w.get("Top", "Frame"):FindFirstChildWhichIsA("UIListLayout"))
				w.engine.environment.poke(w.get("TitleMeasure", "TextLabel"), "TextBounds", w.Vector2.new(70, 24))
				w.size(w.get("Trailing", "ScrollingFrame"), 40, 40)
				w.size(w.get("Primary", "Frame"), 640, 24)
				w.size(w.get("Center", "Frame"), 0, 0)
				w.size(w.get("Top", "Frame"), 688, 40)
				expect(layout.FillDirection):toBe(w.Enum.FillDirection.Horizontal)
				w.stop()
			end
		)

		scenario("UI.NavBar refuses a trailing array and a non-GuiObject slot", function()
			for index, bad in
				{
					{ trailing = "array" },
					{ leading = "text" },
					{ center = 4 },
					{ onBack = "go" },
					{ titleWidth = 100 },
				}
			do
				local ok = pcall(function()
					mount(function(UI: FacetControls)
						local built: { [string]: unknown } = {}
						Nodes.merge(built, bad)
						if built.trailing == "array" then
							built.trailing = { UI.Button { label = "A" }, UI.Button { label = "B" } }
						end
						return Nodes.invoke(UI.NavBar, built)
					end).stop()
				end)
				expect(`case {index}: {ok}`):toBe(`case {index}: false`)
			end
		end)
	end)
end
