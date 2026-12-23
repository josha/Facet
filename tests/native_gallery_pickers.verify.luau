--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type ExampleContext = typeof(require("@repo/examples/types").Context)

	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local Compose: ComposeModule = Facet.Compose
	local expect = Verify.expect

	type Screen = { read screen: () -> Instance, read dispose: (() -> ())? }
	local function scenario<G>(definition: { read build: (ExampleContext) -> G & Screen })
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local guiService = engine.new("GuiService")
		local input = engine.new("UserInputService")
		engine.environment.fakeOn(input, "GetFocusedTextBox", function()
			return nil
		end)
		local ctx = Nodes.context {
			Facet = Facet,
			Compose = Compose,
			runtime = runtime,
			Host = Facet.host(runtime),
			types = engine.types,
			viewport = Compose.cell({ width = 1280, height = 720 }),
			inputTarget = engine.new("Folder"),
			worldTarget = engine.new("Folder"),
			guiService = guiService,
			runService = Nodes.service({ Heartbeat = engine.heartbeat }, "RunService"),
			UI = Facet.controls(runtime, {
				types = engine.types,
				guiService = guiService,
				services = { GuiService = guiService, UserInputService = input },
			}),
		}
		local build, built = Nodes.capture(definition.build)
		local target = engine.new("ScreenGui")
		local stop, node = Nodes.mount(runtime, function()
			local result = build(ctx)
			if result.dispose then
				Compose.cleanup(result.dispose)
			end
			return result.screen()
		end, target, "Frame")
		return { built = built(), node = node, stop = stop, engine = engine, runtime = runtime, target = target }
	end

	local find = Nodes.find

	verifyHarness:suite("native gallery pickers and fields", function()
		verifyHarness:case(
			"the Writing tab shows the field chrome, units, arithmetic, scrub, read-only and line-count fields",
			{
				id = "native_gallery_pickers::native gallery pickers and fields::the Writing tab shows the field chrome, units, arithmetic, scrub, read-only and line-count fields",
				run = function()
					local s = scenario(require("../examples/gallery/scenarios/text_controls"))
					local steps = s.built.steps
					local named = steps.nameError()
					expect(`{named.error} {named.errorMark} {named.trailing}`):toBe("That name is taken. true true")
					expect(Nodes.as(find(Nodes.as(find(s.node, "Handle"), "Frame"), "Title"), "TextLabel").Text):toBe(
						"Display name *"
					)
					Nodes.fire(
						Nodes.as(find(Nodes.as(find(s.node, "Handle"), "Frame"), "Paste"), "TextButton").Activated
					)
					expect(s.built.report().handle):toBe("Ada Lovelace")
					expect(s.built.report().pasted):toBe(1)
					local lines = steps.briefLines()
					expect(lines.before ~= nil and lines.before == lines.after):toBe(true)
					local fee = steps.stepFee()
					expect(`{fee.value} {fee.draft} {fee.committed} {fee.buttons}`):toBe("8 8.00 8 (submit) true")
					local join = Nodes.as(find(Nodes.as(find(s.node, "JoinCode"), "Frame"), "Field"), "TextBox")
					expect(join.TextEditable):toBe(false)
					expect(join.Selectable):toBe(true)
					local speed = Nodes.as(find(Nodes.as(find(s.node, "Speed"), "Frame"), "Field"), "TextBox")
					expect((speed:GetAttribute("selectOnFocus"))):toBe("all")
					local laps = Nodes.as(find(s.node, "Laps"), "Frame")
					Nodes.fire(Nodes.as(find(laps, "Increment"), "TextButton").Activated)
					expect(s.built.report().laps):toBe(4)
					expect((Nodes.as(find(laps, "Increment"), "TextButton"):HasTag("facet-stepper-button"))):toBe(true)
					steps.disable()
					expect(Nodes.as(find(laps, "Increment"), "TextButton").Interactable):toBe(false)
					expect(
						Nodes.as(find(Nodes.as(find(s.node, "Handle"), "Frame"), "Label"), "TextButton").Interactable
					):toBe(false)
					s.stop()
					expect(#s.target:GetChildren()):toBe(0)
				end,
			}
		)

		verifyHarness:case("the Buttons tab's race tags select at rest and are removed in edit mode", {
			id = "native_gallery_pickers::native gallery pickers and fields::the Buttons tab's race tags select at rest and are removed in edit mode",
			run = function()
				local s = scenario(require("../examples/gallery/scenarios/action_controls"))
				local tokens = Nodes.as(find(s.node, "Tokens"), "ScrollingFrame")
				local first = Nodes.as(find(tokens, "Token"), "TextButton")
				Nodes.fire(first.Activated)
				expect(assert(s.built.report()).tokenCount):toBe(3)
				expect((first:HasTag("facet-selected"))):toBe(true)
				expect(Nodes.as(find(first, "Remove"), "TextLabel").Visible):toBe(false)
				Nodes.fire(Nodes.as(find(s.node, "EditTags"), "TextButton").Activated)
				expect(assert(s.built.report()).editingTags):toBe(true)
				expect(Nodes.as(find(first, "Remove"), "TextLabel").Visible):toBe(true)
				Nodes.fire(first.Activated)
				expect(assert(s.built.report()).tokenCount):toBe(2)
				s.stop()
			end,
		})

		verifyHarness:case("the Choices tab shows the driver field, the race cards and the stroked lap strip", {
			id = "native_gallery_pickers::native gallery pickers and fields::the Choices tab shows the driver field, the race cards and the stroked lap strip",
			run = function()
				local s = scenario(require("../examples/gallery/scenarios/selection_controls"))
				local driver = Nodes.as(find(s.node, "Driver"), "Frame")
				expect(Nodes.as(find(driver, "Label"), "TextLabel").Text):toBe("Driver *")
				expect(Nodes.as(find(driver, "Validation"), "TextLabel").Text):toBe(
					"Who takes the wheel for this race."
				)
				expect(s.built.steps.driverError().error):toBe("Pick a driver to continue.")
				expect(Nodes.as(find(driver, "Validation"), "TextLabel").Text):toBe("Pick a driver to continue.")
				expect(Nodes.as(find(driver, "MessageMark"), "ImageLabel").Visible):toBe(true)
				expect(Nodes.as(find(driver, "Trigger"), "TextButton").Text):toBe("Cy")
				local mode = Nodes.as(find(s.node, "Mode"), "Frame")
				Nodes.fire(Nodes.as(find(mode, "Card-sprint"), "TextButton").Activated)
				expect(s.built.report().mode):toBeNil()
				Nodes.fire(Nodes.as(find(mode, "Card-endurance"), "TextButton").Activated)
				expect(s.built.report().mode):toBe("endurance")
				local laps = Nodes.as(find(s.node, "Laps"), "ScrollingFrame")
				expect((laps:HasTag("facet-segmented-stroke"))):toBe(true)
				expect(Nodes.as(find(laps, "Corners"), "UICorner").CornerRadius.Scale):toBe(1)
				Nodes.fire(Nodes.as(find(laps, "10"), "TextButton").Activated)
				expect(s.built.report().laps):toBe("10")
				Nodes.fire(Nodes.as(find(driver, "Trigger"), "TextButton").Activated)
				local headings = {}
				for _, node in s.target:GetDescendants() do
					if node.Name == "SectionTitle" then
						table.insert(headings, Nodes.as(node, "TextLabel").Text)
					end
				end
				table.sort(headings)
				expect((table.concat(headings, " "))):toBe("Crew Rivals")
				s.stop()
			end,
		})
		verifyHarness:case("the Pickers tab commits colours and dates, and a refused proposal never paints", {
			id = "native_gallery_pickers::native gallery pickers and fields::the Pickers tab commits colours and dates, and a refused proposal never paints",
			run = function()
				local s = scenario(require("../examples/gallery/scenarios/pickers"))
				local function hex(c: Color3): string
					return string.format(
						"#%02X%02X%02X",
						math.floor(c.R * 255 + 0.5),
						math.floor(c.G * 255 + 0.5),
						math.floor(c.B * 255 + 0.5)
					)
				end
				local function cells(): { GuiButton }
					local out: { GuiButton } = {}
					for _, child in Nodes.as(find(s.target, "Swatches"), "Frame"):GetChildren() do
						if child:IsA("GuiButton") then
							table.insert(out, child)
						end
					end
					table.sort(out, function(a: GuiButton, b: GuiButton)
						return a.LayoutOrder < b.LayoutOrder
					end)
					return out
				end
				for _, name in { "Accent", "Body", "Trim", "Livery", "Fog", "RaceDay", "Starts", "Window" } do
					expect(`{name} {find(s.node, name) ~= nil}`):toBe(`{name} true`)
				end
				expect((find(Nodes.as(find(s.node, "Accent"), "Frame"), "Well"))):toBeNil()
				expect((find(Nodes.as(find(s.node, "Fog"), "Frame"), "Well"))):toBeNil()
				local kartBody = assert(Nodes.as(find(s.node, "Pickers"), "Frame"):FindFirstChild("Body"))
				expect(Nodes.as(find(kartBody, "Title"), "TextLabel").Text):toBe("Kart body")
				expect(Nodes.as(find(s.node, "Committed"), "TextLabel").Text):toBe("Committed: nothing yet")
				local trim = Nodes.as(find(s.node, "Trim"), "Frame")
				local well = Nodes.as(find(trim, "Well"), "TextButton")
				expect((well:GetAttribute("label"))):toBe("#FFC400")
				Nodes.fire(well.Activated)
				local team = cells()
				expect(`{#team} {team[#team].Name}`):toBe("5 Save")
				local page = Nodes.as(find(s.node, "Pickers"), "Frame")
				expect(Nodes.as(find(s.node, "Wells"), "Frame").Parent):toBe(page)
				expect(Nodes.as(find(s.node, "Committed"), "TextLabel").Parent):toBe(page)
				expect(assert(page:FindFirstChildWhichIsA("UIListLayout")).FillDirection):toBe(
					s.engine.types.Enum.FillDirection.Vertical
				)
				Nodes.fire(team[4].Activated)
				expect(s.built.report().trim):toBe("#00AA8C")
				expect(Nodes.as(find(s.node, "Committed"), "TextLabel").Text):toBe("Committed: #00AA8C")
				expect((hex(Nodes.as(find(well, "Swatch"), "Frame").BackgroundColor3))):toBe("#00AA8C")
				expect(s.built.steps.refuse().refuse):toBe(true)
				Nodes.fire(cells()[2].Activated)
				expect(s.built.report().trim):toBe("#00AA8C")
				expect((hex(Nodes.as(find(well, "Swatch"), "Frame").BackgroundColor3))):toBe("#00AA8C")
				expect(s.built.report().raceDay):toBe("10/04/2026")
				expect(find(Nodes.as(find(s.node, "RaceDay"), "Frame"), "Field") ~= nil):toBe(true)
				s.stop()
				expect(#s.target:GetChildren()):toBe(0)
			end,
		})
		verifyHarness:case("the Pickers tab window applies a preset only on Apply, and a refusal changes nothing", {
			id = "native_gallery_pickers::native gallery pickers and fields::the Pickers tab window applies a preset only on Apply, and a refusal changes nothing",
			run = function()
				local s = scenario(require("../examples/gallery/scenarios/pickers"))
				local function calendar()
					return find(Nodes.as(find(s.target, "CalendarModal"), "Frame"), "Calendar")
				end
				local window = Nodes.as(find(s.node, "Window"), "Frame")
				expect(Nodes.as(find(window, "Entry"), "TextBox").PlaceholderText):toBe("Choose a start and an end")
				Nodes.fire(Nodes.as(find(Nodes.as(find(window, "Field"), "Frame"), "Open"), "TextButton").Activated)
				Nodes.fire(Nodes.as(find(Nodes.as(calendar(), "Frame"), "Preset-week"), "TextButton").Activated)
				expect(Nodes.as(find(s.node, "Committed"), "TextLabel").Text):toBe("Committed: nothing yet")
				expect((window:GetAttribute("text"))):toBe("09/21/2026 – 09/27/2026")
				Nodes.fire(Nodes.as(find(Nodes.as(calendar(), "Frame"), "Apply"), "TextButton").Activated)
				expect(Nodes.as(find(s.node, "Committed"), "TextLabel").Text):toBe(
					"Committed: 09/21/2026 – 09/27/2026"
				)
				expect(s.built.steps.refuse().refuse):toBe(true)
				local raceDay = Nodes.as(find(s.node, "RaceDay"), "Frame")
				Nodes.fire(Nodes.as(find(Nodes.as(find(raceDay, "Field"), "Frame"), "Open"), "TextButton").Activated)
				Nodes.fire(
					Nodes.as(
						find(
							Nodes.as(
								find(Nodes.as(find(Nodes.as(calendar(), "Frame"), "Pane1"), "Frame"), "Days"),
								"Frame"
							),
							"D20"
						),
						"TextButton"
					).Activated
				)
				expect((raceDay:GetAttribute("text"))):toBe("10/04/2026")
				expect(s.built.report().raceDay):toBe("10/04/2026")
				expect(Nodes.as(find(s.node, "Committed"), "TextLabel").Text):toBe(
					"Committed: 09/21/2026 – 09/27/2026"
				)
				Nodes.fire(Nodes.as(find(Nodes.as(find(raceDay, "Field"), "Frame"), "Open"), "TextButton").Activated)
				Nodes.fire(Nodes.as(find(Nodes.as(calendar(), "Frame"), "Year"), "TextButton").Activated)
				local years = {}
				for _, row in Nodes.as(find(s.target, "MenuRows"), "Frame"):GetChildren() do
					if tonumber(row.Name) then
						table.insert(years, tonumber(row.Name))
					end
				end
				table.sort(years)
				expect((table.concat(years, " "))):toBe("2026 2027")
				s.stop()
			end,
		})
	end)
end
