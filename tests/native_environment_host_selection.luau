--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	local nativeDrag = require("./lib/native_drag")
	local pointerInput = require("./lib/pointer_input")
	local Facet = require("../src")
	local Roblox = require("./lib/native_engine").types
	local EnvironmentTypes = require("../src/ui/environment_types")
	local world = require("./native_environment_fixtures").world
	local owned = require("./native_environment_fixtures").owned

	verifyHarness:suite("host selection seam", function()
		local case = Cases.harness(verifyHarness, "native_environment::host selection seam::")
		local function section(new: (string) -> unknown, parent: Instance): (Frame, { TextButton }, TextButton)
			local screen = Nodes.as(new("ScreenGui"), "ScreenGui")
			screen.Parent = parent
			local function button(name: string, into: Instance): TextButton
				local node = Nodes.as(new("TextButton"), "TextButton")
				node.Name = name
				node.Selectable = true
				node.Parent = into
				return node
			end
			local outline, detail = Nodes.as(new("Frame"), "Frame"), Nodes.as(new("Frame"), "Frame")
			outline.Parent, detail.Parent = screen, screen
			local rows = { button("Row1", outline), button("Row2", outline), button("Row3", outline) }
			return outline, rows, button("Field", detail)
		end
		case("moves gamepad focus through SelectedCoreObject for a section mounted under CoreGui", function()
			local w = world(nil, nil, { robloxScript = true })
			local outline, rows, field = section(w.engine.new, w.engine.new("CoreGui"))
			local stop = owned(w.runtime, function()
				w.UI.focusSection(outline)
			end)
			Nodes.double(w.gui).SelectedCoreObject = rows[1]
			Nodes.double(w.gui).SelectedCoreObject = rows[3]
			Nodes.double(w.gui).SelectedCoreObject = field
			Nodes.double(w.gui).SelectedCoreObject = rows[1]
			Verify.expect(Nodes.double(w.gui).SelectedCoreObject):toBe(rows[3])
			Verify.expect(w.gui.SelectedObject):toBe(nil)
			stop()
			w.stop()
		end)
		case("keeps a PlayerGui section on SelectedObject when the script can also reach SelectedCoreObject", function()
			local w = world(nil, nil, { robloxScript = true })
			local outline, rows, field = section(w.engine.new, w.engine.new("PlayerGui"))
			local stop = owned(w.runtime, function()
				w.UI.focusSection(outline)
			end)
			w.gui.SelectedObject = rows[1]
			w.gui.SelectedObject = rows[3]
			w.gui.SelectedObject = field
			w.gui.SelectedObject = rows[1]
			Verify.expect(w.gui.SelectedObject):toBe(rows[3])
			Verify.expect(Nodes.double(w.gui).SelectedCoreObject):toBe(nil)
			stop()
			w.stop()
		end)
		case("falls back to SelectedObject under CoreGui when the script cannot reach SelectedCoreObject", function()
			local w = world()
			local outline, rows, field = section(w.engine.new, w.engine.new("CoreGui"))
			local stop = owned(w.runtime, function()
				w.UI.focusSection(outline)
			end)
			w.gui.SelectedObject = rows[1]
			w.gui.SelectedObject = rows[3]
			w.gui.SelectedObject = field
			w.gui.SelectedObject = rows[1]
			Verify.expect(w.gui.SelectedObject):toBe(rows[3])
			stop()
			w.stop()
		end)
	end)

	verifyHarness:suite("draggable and dropTarget", function()
		require("./native_environment_touch_coordinates")(verifyHarness)
		require("./native_environment_tap_drag")(verifyHarness)
	end)

	verifyHarness:suite("focusSection focusOnAppear / returnFocus (restored from 0.11)", function()
		local case = Cases.harness(
			verifyHarness,
			"native_environment::focusSection focusOnAppear / returnFocus (restored from 0.11)::"
		)
		type SectionOptions = EnvironmentTypes.FocusSectionOptions
		local function scene()
			local w = world()
			local screen = w.engine.new("ScreenGui")
			local function button(name: string, parent: Frame)
				local node = w.engine.new("TextButton")
				node.Name = name
				node.Selectable = true
				node.Parent = parent
				return node
			end
			w.engine.environment.fakeOn(w.gui, "Select", function(_, parent: ScreenGui)
				for _, node in parent:GetDescendants() do
					if node:IsA("GuiObject") and node.Selectable then
						w.gui.SelectedObject = node
						return
					end
				end
			end)
			local list = w.engine.new("Frame")
			list.Parent = screen
			local rows = { button("Row1", list), button("Row2", list), button("Row3", list) }
			local detail = w.engine.new("Frame")
			detail.Name = "Detail"
			button("Back", detail)
			button("Save", detail)
			local function open(options: SectionOptions?): () -> ()
				return owned(w.runtime, function()
					detail.Parent = screen
					w.UI.focusSection(detail, options)
				end)
			end
			return w, rows, detail, open, screen
		end

		case("focusOnAppear = true lands the selection on the branch's first stop", function()
			local w, rows, detail, open = scene()
			w.gui.SelectedObject = rows[2]
			open({ focusOnAppear = true })
			Verify.expect(w.gui.SelectedObject):toBe(detail:FindFirstChild("Back"))
			w.stop()
		end)

		case("focusOnAppear names a descendant", function()
			local w, rows, detail, open = scene()
			w.gui.SelectedObject = rows[1]
			open({ focusOnAppear = "Save" })
			Verify.expect(w.gui.SelectedObject):toBe(detail:FindFirstChild("Save"))
			w.stop()
		end)

		case("a branch that mounts before it is parented claims when it arrives", function()
			local w, rows, detail = scene()
			w.gui.SelectedObject = rows[1]
			local stop = owned(w.runtime, function()
				w.UI.focusSection(detail, { focusOnAppear = true })
			end)
			Verify.expect(w.gui.SelectedObject):toBe(rows[1])
			detail.Parent = assert(rows[1].Parent).Parent
			Verify.expect(w.gui.SelectedObject):toBe(detail:FindFirstChild("Back"))
			stop()
			w.stop()
		end)

		case("does not take the selection from a pointer or touch player", function()
			local w, _, _, open = scene()
			open({ focusOnAppear = true, returnFocus = true })()
			Verify.expect(w.gui.SelectedObject):toBeNil()
			w.stop()
		end)

		case("returnFocus puts the selection back on what held it before the claim", function()
			local w, rows, detail, open = scene()
			w.gui.SelectedObject = rows[3]
			local close = open({ focusOnAppear = "Save", returnFocus = true })
			Verify.expect(w.gui.SelectedObject):toBe(detail:FindFirstChild("Save"))
			detail.Parent = nil
			close()
			Verify.expect(w.gui.SelectedObject):toBe(rows[3])
			w.stop()
		end)

		case("returns the selection when the engine reselects as the branch leaves, before its owner ends", function()
			local w, rows, detail, open = scene()
			w.gui.SelectedObject = rows[3]
			local close = open({ focusOnAppear = "Save", returnFocus = true })
			detail.Parent = nil
			w.gui.SelectedObject = rows[1]
			Verify.expect(w.gui.SelectedObject):toBe(rows[3])
			close()
			Verify.expect(w.gui.SelectedObject):toBe(rows[3])
			w.stop()
		end)

		case("leaves a selection the player moved outside the branch alone", function()
			local w, rows, _, open = scene()
			w.gui.SelectedObject = rows[3]
			local close = open({ focusOnAppear = true, returnFocus = true })
			w.gui.SelectedObject = rows[1]
			close()
			Verify.expect(w.gui.SelectedObject):toBe(rows[1])
			w.stop()
		end)

		case("skips an opener beneath a hidden panel when returning focus", function()
			local w, rows, detail, open, screen = scene()
			local panel = w.engine.new("Frame")
			panel.Parent = screen
			rows[3].Parent = panel
			w.gui.SelectedObject = rows[3]
			local close = open({ focusOnAppear = true, returnFocus = true })
			panel.Visible = false
			w.gui.SelectedObject = nil
			detail.Parent = nil
			close()
			Verify.expect(w.gui.SelectedObject):toBe(rows[1])
			w.stop()
		end)

		case("returns to an available stop when the opener is no longer selectable", function()
			local w, rows, detail, open = scene()
			w.gui.SelectedObject = rows[3]
			local close = open({ focusOnAppear = true, returnFocus = true })
			Verify.expect(w.gui.SelectedObject):toBe(detail:FindFirstChild("Back"))
			rows[3].Selectable = false
			w.gui.SelectedObject = nil
			detail.Parent = nil
			close()
			Verify.expect(w.gui.SelectedObject):toBe(rows[1])
			w.stop()
		end)

		case("a remembered target that is gone falls through to the screen rather than blanking", function()
			local w, rows, detail, open = scene()
			w.gui.SelectedObject = rows[3]
			local close = open({ focusOnAppear = true, returnFocus = true })
			rows[3].Parent = nil
			w.gui.SelectedObject = nil
			detail.Parent = nil
			close()
			Verify.expect(w.gui.SelectedObject):toBe(rows[1])
			w.stop()
		end)

		case("refuses a misspelled option", function()
			local w, _, detail = scene()
			local ok, err = pcall(function()
				owned(w.runtime, function()
					w.UI.focusSection(detail, { focusOnApear = true })
				end)
			end)
			Verify.expect(ok):toBe(false)
			Verify.expect(string.find(tostring(err), "focusOnApear", 1, true) ~= nil):toBe(true)
			w.stop()
		end)
	end)

	verifyHarness:suite("focus ring: the engine draws the theme's focus look", function()
		require("./native_environment_subscriptions")(verifyHarness)
		require("./native_environment_selection_scrolling")(verifyHarness)
	end)

	verifyHarness:suite("theme specimen", function()
		verifyHarness:case("an app mounts a specimen of its theme and removes it", {
			id = "native_environment::theme specimen::an app mounts a specimen of its theme and removes it",
			run = function()
				local engine = require("./lib/native_engine").new()
				local gui, input = engine.new("GuiService"), engine.new("UserInputService")
				engine.environment.fakeOn(input, "GetFocusedTextBox", function()
					return nil
				end)
				local playerGui = engine.new("PlayerGui")
				local app = Facet.app({
					runtime = Facet.Roblox.createRuntime(engine),
					types = engine.types,
					parent = playerGui,
					guiService = gui,
					services = { GuiService = gui, UserInputService = input },
				})
				local stop, screen = app.specimen()
				local sheet = Nodes.as(screen:FindFirstChild("Specimen", true), "Frame")
				Verify.expect(sheet ~= nil):toBe(true)
				local plates: { string } = {}
				for _, plate in Nodes.as(sheet:FindFirstChild("Plates"), "Frame"):GetChildren() do
					if plate:IsA("Frame") and plate:HasTag("facet-panel") then
						table.insert(plates, plate.Name)
					end
				end
				table.sort(plates)
				Verify.expect(plates):toEqual({ "Actions", "Records", "Type" })
				local roles: { [string]: boolean } = {}
				for _, node in sheet:GetDescendants() do
					for _, role in { "title", "heading", "numeral", "strong", "label", "caption" } do
						if node:HasTag("facet-type-" .. role) then
							roles[role] = true
						end
					end
				end
				Verify.expect(roles):toEqual({
					title = true,
					heading = true,
					numeral = true,
					strong = true,
					label = true,
					caption = true,
				})
				stop()
				Verify.expect(screen.Parent):toBe(nil)
				app.dispose()
			end,
		})
	end)

	verifyHarness:suite("failed drop feedback", function()
		verifyHarness:case(
			"returns a rejected preview through shared travel, skips motion when reduced, and cleans up on unmount",
			{
				id = "native_environment::failed drop feedback::returns a rejected preview through shared travel, skips motion when reduced, and cleans up on unmount",
				run = function()
					local w = world()
					local screen = w.engine.new("ScreenGui")
					local stop, source = Nodes.mount(w.runtime, function()
						local node = w.UI.Button { label = "Asset" }
						w.UI.draggable(node, { payload = "asset" })
						return node
					end, screen, "TextButton")
					w.engine.environment.poke(
						FixtureRoblox.assertInstance(source),
						"AbsolutePosition",
						Roblox.Vector2.new(20, 30)
					)
					w.engine.environment.poke(
						FixtureRoblox.assertInstance(source),
						"AbsoluteSize",
						Roblox.Vector2.new(80, 40)
					)
					local function fail()
						local press = pointerInput.object(w.engine, {
							UserInputType = w.Enum.UserInputType.MouseButton1,
							Position = Roblox.Vector3.new(28, 60, 0),
						})
						nativeDrag.press(source, press)
						nativeDrag.move(w.input, {
							UserInputType = w.Enum.UserInputType.MouseMovement,
							Position = Roblox.Vector3.new(300, 400, 0),
						})
						press.Position, press.UserInputState =
							Roblox.Vector3.new(300, 400, 0), w.Enum.UserInputState.End
						nativeDrag.finish(w.input, press)
					end
					fail()
					local returningGhost = Nodes.as(assert(screen:FindFirstChild("DragGhost")), "GuiObject")
					local previous = returningGhost.Position
					Verify.expect(returningGhost.Parent):toBe(screen)
					for _ = 1, 60 do
						w.engine.heartbeat:Fire(1 / 120)
						if returningGhost.Parent then
							Verify.expect(returningGhost.Position.X.Offset <= previous.X.Offset):toBe(true)
							Verify.expect(returningGhost.Position.Y.Offset <= previous.Y.Offset):toBe(true)
							previous = returningGhost.Position
						end
					end
					Verify.expect(previous):toBe(Roblox.UDim2.fromOffset(28, 60))
					Verify.expect(screen:FindFirstChild("DragGhost")):toBe(nil)
					local dropped = 0
					local stopTarget, destination = Nodes.mount(w.runtime, function()
						local node = Facet.host(w.runtime).Frame {}
						w.UI.dropTarget(node, {
							onDrop = function()
								dropped += 1
							end,
						})
						return node
					end, screen, "Frame")
					w.engine.environment.poke(destination, "AbsolutePosition", Roblox.Vector2.new(280, 380))
					w.engine.environment.poke(destination, "AbsoluteSize", Roblox.Vector2.new(80, 80))
					fail()
					Verify.expect(dropped):toBe(1)
					local acceptedGhost = Nodes.as(assert(screen:FindFirstChild("DragGhost")), "GuiObject")
					local scale = assert(acceptedGhost:FindFirstChildWhichIsA("UIScale"))
					local previousScale = scale.Scale
					for _ = 1, 60 do
						w.engine.heartbeat:Fire(1 / 120)
						Verify.expect(scale.Scale <= previousScale and scale.Scale >= 0):toBe(true)
						previousScale = scale.Scale
					end
					Verify.expect(scale.Scale):toBe(0)
					Verify.expect(screen:FindFirstChild("DragGhost")):toBe(nil)
					stopTarget()
					w.engine.environment.poke(w.gui, "ReducedMotionEnabled", true)
					fail()
					Verify.expect((screen:FindFirstChild("DragGhost"))):toBe(nil)
					w.engine.environment.poke(w.gui, "ReducedMotionEnabled", false)
					fail()
					stop()
					Verify.expect((screen:FindFirstChild("DragGhost"))):toBe(nil)
					w.stop()
				end,
			}
		)
	end)
end
