--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local FixtureContentTypes = require("../src/ui/content_types")
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")

	local Facet = require("../src")
	local worlds = require("./lib/content_world")
	local Compose: ComposeModule = Facet.Compose

	local SEGMENT: { [string]: string } = { up = "Opt1", down = "Opt2" }

	local function mount(spec: Facet.VoteSpec, extra: ((Facet.Controls) -> { Facet.Child })?)
		return worlds.new(function(UI: FacetControls, Host: RobloxHost)
			local children: { Facet.Child } = { UI.Vote "V"(spec) }
			local additions: { Facet.Child } = if extra then extra(UI) else {}
			for _, node in additions do
				table.insert(children, node)
			end
			return Host.Frame { Name = "Row", table.unpack(children) }
		end)
	end

	local function option(world: worlds.World, side: string, root: string?)
		return world.get(SEGMENT[side], "GuiObject", world.get(root or "V", "Frame"))
	end

	local function painted(world: worlds.World, root: string?): string?
		local chosen: string? = nil
		for side in SEGMENT do
			local node = Nodes.as(option(world, side, root), "TextButton")
			if node:HasTag("facet-segment-current") and node:GetAttribute("selected") == true then
				assert(chosen == nil, "two segments are painted")
				chosen = side
			end
		end
		return chosen
	end

	verifyHarness:suite("native Vote", function()
		verifyHarness:case("accepts, swaps in one change, and proposes none when the chosen side is pressed again", {
			id = "native_vote::native Vote::accepts, swaps in one change, and proposes none when the chosen side is pressed again",
			run = function()
				local value: FixtureComposeTypes.Value<"down" | "none" | "up"> =
					Compose.cell("none" :: "down" | "none" | "up")
				local seen: { string } = {}
				local mounted: worlds.World? = nil
				local world = mount({
					value = value,
					onChange = function(nextValue: "down" | "none" | "up")
						table.insert(seen, `{nextValue}<{value:peek()},{painted(assert(mounted)) or "nil"}>`)
						value:set(nextValue)
					end,
				})
				mounted = world
				Verify.expect((painted(world))):toBeNil()
				Nodes.fire(Nodes.as(option(world, "up"), "TextButton").Activated)
				Verify.expect((painted(world))):toBe("up")
				Nodes.fire(Nodes.as(option(world, "down"), "TextButton").Activated)
				Verify.expect((painted(world))):toBe("down")
				Nodes.fire(Nodes.as(option(world, "down"), "TextButton").Activated)
				Verify.expect((painted(world))):toBeNil()
				Verify.expect((table.concat(seen, " "))):toBe("up<none,nil> down<up,up> none<down,down>")
				world.stop()
			end,
		})

		verifyHarness:case("never paints a refused proposal and never touches the caller's cell", {
			id = "native_vote::native Vote::never paints a refused proposal and never touches the caller's cell",
			run = function()
				local value: FixtureComposeTypes.Value<"down" | "none" | "up"> =
					Compose.cell("up" :: "down" | "none" | "up")
				local asked: { string } = {}
				local world = mount({
					value = value,
					onChange = function(nextValue: "down" | "none" | "up")
						table.insert(asked, nextValue)
					end,
				})
				Nodes.fire(Nodes.as(option(world, "down"), "TextButton").Activated)
				Nodes.fire(Nodes.as(option(world, "up"), "TextButton").Activated)
				Verify.expect((table.concat(asked, ","))):toBe("down,none")
				Verify.expect((value:peek())):toBe("up")
				Verify.expect((painted(world))):toBe("up")
				world.stop()
			end,
		})

		verifyHarness:case("proposes from a selected side through the keyboard Activate action", {
			id = "native_vote::native Vote::proposes from a selected side through the keyboard Activate action",
			run = function()
				local value: FixtureComposeTypes.Value<"down" | "none" | "up"> =
					Compose.cell("none" :: "down" | "none" | "up")
				local world = mount({
					value = value,
					onChange = function(nextValue: "down" | "none" | "up")
						value:set(nextValue)
					end,
				})
				local down = Nodes.as(option(world, "down"), "TextButton")
				Verify.expect(down.Selectable):toBe(true)
				world.gui.SelectedObject = down
				local activate = world.action("Activate")
				Verify.expect(activate ~= nil):toBe(true)
				Nodes.fire(activate.Pressed)
				Verify.expect((value:peek())):toBe("down")
				world.stop()
			end,
		})

		verifyHarness:case("leaves no stale state when a callback removes the vote", {
			id = "native_vote::native Vote::leaves no stale state when a callback removes the vote",
			run = function()
				local show = Compose.cell(true)
				local value: FixtureComposeTypes.Value<"down" | "none" | "up"> =
					Compose.cell("none" :: "down" | "none" | "up")
				local world = worlds.new(function(UI: FacetControls)
					return Compose.show(show, function()
						return UI.Vote "V" {
							value = value,
							onChange = function(nextValue: "down" | "none" | "up")
								value:set(nextValue)
								show:set(false)
							end,
						}
					end)
				end)
				Nodes.fire(world.get("Opt1", "TextButton").Activated)
				Verify.expect((value:peek())):toBe("up")
				Verify.expect((world.find("V"))):toBeNil()
				world.stop()
			end,
		})

		verifyHarness:case("refuses to become interactive without onChange", {
			id = "native_vote::native Vote::refuses to become interactive without onChange",
			run = function()
				local readOnly = Compose.cell(true)
				local controls: FixtureContentTypes.Diagnostics = {}
				local world = mount({ value = "down", readOnly = readOnly, controls = controls })
				readOnly:set(false)
				Verify.expect((world.get("V", "Frame"):GetAttribute("FacetReadOnly"))):toBe(true)
				Verify.expect((Nodes.as(option(world, "down"), "Frame"):IsA("GuiButton"))):toBe(false)
				Verify.expect(#assert(controls.diagnostics)()):toBe(1)
				world.stop()
				Verify.expect(worlds.mountError(function(UI: FacetControls)
					return UI.Vote({ value = "none" } :: never)
				end) ~= nil):toBe(true)
				Verify.expect(worlds.mountError(function(UI: FacetControls)
					return UI.Vote({ value = "sideways", onChange = print } :: never)
				end) ~= nil):toBe(true)
				Verify.expect(worlds.mountError(function(UI: FacetControls)
					return UI.Vote({ value = "none", onChange = print, extra = true } :: never)
				end) ~= nil):toBe(true)
			end,
		})

		verifyHarness:case("repaints the Choices vote only from its caller's value and follows the summary", {
			id = "native_vote::native Vote::repaints the Choices vote only from its caller's value and follows the summary",
			run = function()
				local scenario = require("../examples/gallery/scenarios/selection_controls")
				local world = worlds.new(function(UI: FacetControls, Host: RobloxHost, engine)
					local viewport = Compose.cell({ width = 1000, height = 800 })
					return scenario
						.build(Nodes.context {
							UI = UI,
							Compose = Compose,
							Host = Host,
							types = engine.types,
							viewport = viewport,
							Facet = Facet,
						})
						.screen()
				end)
				local track = world.get("TrackVote", "Frame")
				local summary = world.get("Summary", "TextLabel", track)
				Verify.expect(summary.Text):toBe("98% liked this")
				Nodes.fire(world.get("Opt1", "TextButton", track).Activated)
				Verify.expect(summary.Text):toBe("You and 98% liked this")
				Verify.expect((world.get("Opt1", "TextButton", track):HasTag("facet-segment-current"))):toBe(true)
				local past = world.get("PastVote", "Frame")
				Verify.expect((world.get("Opt2", "Frame", past):IsA("GuiButton"))):toBe(false)
				Verify.expect((world.get("Opt2", "Frame", past):HasTag("facet-segment-current"))):toBe(true)
				world.stop()
			end,
		})
	end)

	return nil
end
