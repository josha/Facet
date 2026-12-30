--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local InputProps = require("../src/ui/input_props")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	local ComposeTypes = require("../src/vendor/compose/src/core")
	type Use = ComposeTypes.Use
	local Compose = require("../src/vendor/compose/src/core")
	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local world = require("./native_inputs_fixtures").world
	local find = require("./native_inputs_fixtures").find
	local scenario = Cases.bdd(it, "native_inputs::native input controls::")

	scenario("limits UTF-8 characters, rejects validation and restores an edit on cancel", function()
		local value, edits, canceled = Compose.cell("old"), 0, 0
		local node, stop = world(function(UI: FacetControls)
			local props: InputProps.TextInputCellProps = {
				value = value,
				maxLength = 3,
				validate = function(text)
					return if text == "bad" then nil else text
				end,
				onChange = function(text)
					value:set(text)
					edits += 1
				end,
				onCancel = function()
					canceled += 1
				end,
			}
			return UI.TextInput(props)
		end)
		Nodes.as(node, "TextBox"):CaptureFocus()
		Nodes.as(node, "TextBox").Text = "é🙂好x"
		expect((value:peek())):toBe("é🙂好")
		expect(Nodes.as(node, "TextBox").Text):toBe("é🙂好")
		Nodes.as(node, "TextBox").Text = "bad"
		expect((value:peek())):toBe("é🙂好")
		expect(Nodes.as(node, "TextBox").Text):toBe("é🙂好")
		expect(edits):toBe(1)
		Nodes.fire(Nodes.as(find(assert(node.Parent), "Cancel"), "InputAction").Pressed)
		expect((value:peek())):toBe("old")
		expect(Nodes.as(node, "TextBox").Text):toBe("old")
		expect(canceled):toBe(1)
		expect((Nodes.as(node, "TextBox"):IsFocused())):toBe(false)
		stop()
	end)

	scenario("commits and formats finite numeric input, clamps out-of-range input and refuses a non-number", function()
		local value, number, invalid = Compose.cell("2"), Compose.cell(2), Compose.cell(false)
		local commits = 0
		local reasons = {}
		local node, stop = world(function(UI: FacetControls)
			local props: InputProps.TextInputNumberCellProps = {
				value = value,
				numericValue = number,
				invalid = invalid,
				presentation = "number",
				min = 1,
				max = 10,
				format = function(n)
					return string.format("%.1f", n)
				end,
				onCommit = function(committed, reason)
					commits += 1
					table.insert(reasons, `{committed}:{reason}`)
				end,
			}
			return UI.TextInput(props)
		end)
		Nodes.as(node, "TextBox"):CaptureFocus()
		Nodes.as(node, "TextBox").Text = "7"
		Nodes.as(node, "TextBox"):ReleaseFocus(true)
		expect((number:peek())):toBe(7)
		expect((value:peek())):toBe("7.0")
		expect(Nodes.as(node, "TextBox").Text):toBe("7.0")
		expect(commits):toBe(1)
		Nodes.as(node, "TextBox"):CaptureFocus()
		Nodes.as(node, "TextBox").Text = "11"
		Nodes.as(node, "TextBox"):ReleaseFocus(true)
		expect((number:peek())):toBe(10)
		expect((value:peek())):toBe("10.0")
		expect((invalid:peek())):toBe(false)
		Nodes.as(node, "TextBox"):CaptureFocus()
		Nodes.as(node, "TextBox").Text = "1e1"
		Nodes.as(node, "TextBox"):ReleaseFocus(true)
		expect((number:peek())):toBe(10)
		expect(commits):toBe(2)
		expect((invalid:peek())):toBe(true)
		expect((table.concat(reasons, " "))):toBe("7:submit 10:clamped")
		stop()
	end)

	scenario("lets a labelled Stepper caption fill its row so steppers in a column align", function()
		local node, stop = world(function(UI: FacetControls)
			local props: InputProps.StepperCellProps = { label = "Blast door", value = Compose.cell(1), max = 3 }
			return UI.Stepper(props)
		end)
		local label = Nodes.as(node:FindFirstChild("Label", true), "TextLabel")
		expect(label.AutomaticSize.Name):toBe("Y")
		expect(assert(label:FindFirstChildWhichIsA("UIFlexItem")).FlexMode.Name):toBe("Fill")
		stop()
	end)

	scenario("steps from the minimum, respects live stepping and gates all activation", function()
		local value, step, enabled = Compose.cell(5), Compose.cell(5), Compose.cell(true)
		local changes = 0
		local node, stop = world(function(UI: FacetControls)
			local props: InputProps.StepperCellProps = {
				value = value,
				min = 5,
				max = 25,
				step = step,
				enabled = enabled,
				onChange = function(nextValue)
					value:set(nextValue)
					changes += 1
				end,
			}
			return UI.Stepper(props)
		end)
		expect(Nodes.as(find(node, "Increase"), "TextButton"):FindFirstChild("LeadingIcon", true) ~= nil):toBe(true)
		expect(Nodes.as(find(node, "Increase"), "TextButton").Text):toBe("")
		expect((Nodes.as(find(node, "Decrease"), "TextButton"):GetAttribute("label"))):toBe("Decrease")
		local decreaseTitle =
			Nodes.maybe(Nodes.as(find(node, "Decrease"), "TextButton"):FindFirstChild("Title", true), "TextLabel")
		expect(decreaseTitle == nil or decreaseTitle.Text == ""):toBe(true)
		Nodes.fire(Nodes.as(find(node, "Increase"), "TextButton").Activated)
		expect((value:peek())):toBe(10)
		step:set(2)
		Nodes.fire(Nodes.as(find(node, "Increase"), "TextButton").Activated)
		expect((value:peek())):toBe(13)
		enabled:set(false)
		Nodes.fire(Nodes.as(find(node, "Increase"), "TextButton").Activated)
		expect((value:peek())):toBe(13)
		expect(changes):toBe(2)
		stop()
	end)

	scenario("lets the native drag detector drive one bounded slider model and cancel", function()
		local value, commits = Compose.cell(25), 0
		local node, stop, engine = world(function(UI: FacetControls)
			local props: InputProps.SliderCellProps = {
				value = value,
				min = 0,
				max = 100,
				step = 5,
				onCommit = function()
					commits += 1
				end,
			}
			return UI.Slider(props)
		end)
		local track, drag = Nodes.as(find(node, "Track"), "Frame"), Nodes.as(find(node, "Drag"), "UIDragDetector")
		Nodes.fire(node.SelectionGained)
		engine.environment.poke(track, "AbsoluteSize", engine.types.Vector2.new(200, 44))
		engine.environment.poke(track, "AbsolutePosition", engine.types.Vector2.new(20, 0))
		Nodes.fire(drag.DragStart, engine.types.Vector2.new(164, 0))
		expect((value:peek())):toBe(75)
		Nodes.fire(drag.DragContinue, engine.types.Vector2.new(500, 0))
		expect((value:peek())):toBe(100)
		Nodes.fire(Nodes.as(find(assert(node.Parent), "Cancel"), "InputAction").Pressed)
		expect((value:peek())):toBe(25)
		expect(commits):toBe(0)
		Nodes.fire(drag.DragStart, engine.types.Vector2.new(120, 0))
		Nodes.fire(drag.DragEnd)
		expect((value:peek())):toBe(50)
		expect(commits):toBe(1)
		stop()
	end)

	scenario("supports clearing a rating and keeps read-only levels inert", function()
		local value = Compose.cell(3)
		local node, stop, engine = world(function(UI: FacetControls)
			local props: InputProps.RatingCellProps = { value = value }
			return UI.Rating(props)
		end)
		engine.environment.poke(node, "AbsoluteSize", engine.types.Vector2.new(100, 44))
		Nodes.fire(Nodes.as(node, "TextButton").Activated, { Position = engine.types.Vector2.new(50, 0) })
		expect((value:peek())):toBe(0)
		Nodes.fire(Nodes.as(node, "TextButton").Activated, { Position = engine.types.Vector2.new(90, 0) })
		expect((value:peek())):toBe(5)
		stop()
		node, stop = world(function(UI: FacetControls)
			local props: InputProps.LevelPickerReadOnlyProps = { value = value, readOnly = true }
			return UI.LevelPicker(props)
		end)
		Nodes.fire(Nodes.as(node, "TextButton").Activated, { Position = engine.types.Vector2.new(10, 0) })
		expect((value:peek())):toBe(5)
		stop()
	end)

	scenario("clears search fields and submits the on-screen keyboard only once", function()
		local value, commits, changes = Compose.cell("search"), 0, 0
		local node, stop = world(function(UI: FacetControls)
			local props: InputProps.TextInputCellProps = {
				value = value,
				presentation = "search",
				onChange = function(nextValue)
					value:set(nextValue)
					changes += 1
				end,
				onCommit = function()
					commits += 1
				end,
			}
			return UI.TextInput(props)
		end)
		local clear = Nodes.as(find(node, "Clear"), "TextButton")
		expect(clear.Visible):toBe(true)
		expect((clear:GetAttribute("label"))):toBe("Clear")
		expect(clear:FindFirstChild("LeadingIcon", true) ~= nil):toBe(true)
		expect((clear:FindFirstChild("Title", true))):toBeNil()
		expect(clear.Text):toBe("")
		expect(clear.Size.Y.Offset > 0 and clear.Size.Y.Offset < 36):toBe(true)
		expect((clear:HasTag("facet-shape-circle"))):toBe(true)
		Nodes.fire(clear.Activated)
		expect((value:peek())):toBe("")
		expect(clear.Visible):toBe(false)
		expect(changes):toBe(1)
		local field = Nodes.as(find(node, "Field"), "TextBox")
		field:CaptureFocus()
		field.Text = "find"
		Nodes.fire(field.ReturnPressedFromOnScreenKeyboard)
		expect(commits):toBe(1)
		expect((field:IsFocused())):toBe(false)
		stop()
	end)

	scenario("repeats while held and cancels native frame subscriptions on disposal", function()
		local activated = 0
		local node, stop, engine = world(function(UI: FacetControls)
			return UI.Button {
				label = "Repeat",
				repeatDelay = 0.4,
				repeatInterval = 0.1,
				onActivate = function()
					activated += 1
				end,
			}
		end)
		local input = {
			UserInputType = engine.types.Enum.UserInputType.MouseButton1,
			KeyCode = engine.types.Enum.KeyCode:FromValue(0),
		}
		Nodes.fire(node.InputBegan, input)
		engine.heartbeat:Fire(0.4)
		engine.heartbeat:Fire(0.1)
		expect(activated):toBe(2)
		Nodes.fire(node.InputEnded, input)
		Nodes.fire(Nodes.as(node, "TextButton").Activated)
		expect(activated):toBe(2)
		stop()
		engine.heartbeat:Fire(1)
		expect(activated):toBe(2)
		expect((engineLib.connections(engine.heartbeat))):toBe(0)
	end)

	scenario("cancels a held Button exactly once on destruction or owner disposal", function()
		for _, destroy in { false, true } do
			for _, kind in { "MouseButton1", "Touch" } do
				local cancels, ups = 0, 0
				local node, stop, engine = world(function(UI: FacetControls)
					return UI.Button {
						label = "Hold",
						onPointerCancel = function()
							cancels += 1
						end,
						onPointerUp = function()
							ups += 1
						end,
					}
				end)
				Nodes.fire(node.InputBegan, {
					UserInputType = engine.types.Enum.UserInputType:FromName(kind),
					KeyCode = engine.types.Enum.KeyCode:FromName("Unknown"),
				})
				if destroy then
					node:Destroy()
				else
					stop()
				end
				expect(cancels):toBe(1)
				expect(ups):toBe(0)
				stop()
				expect(cancels):toBe(1)
			end
		end
	end)

	scenario("reports a pointer cancel when onPointerCancel is the only pointer option", function()
		local cancels = 0
		local node, stop, engine = world(function(UI: FacetControls)
			return UI.Button "Hold" {
				label = "Hold",
				onPointerCancel = function()
					cancels += 1
				end,
			}
		end)
		Nodes.fire(node.InputBegan, {
			UserInputType = engine.types.Enum.UserInputType.MouseButton1,
			KeyCode = engine.types.Enum.KeyCode:FromValue(0),
		})
		Nodes.fire(node.MouseLeave)
		expect(cancels):toBe(1)
		Nodes.fire(node.MouseLeave)
		expect(cancels):toBe(1)
		stop()
	end)

	scenario("follows GuiService.ReducedMotionEnabled for pop, validation pulse and busy dots", function()
		local gui: GuiService
		local busy, value, number = Compose.cell(false), Compose.cell("2"), Compose.cell(2)
		local root, stop, engine = world(function(UI: FacetControls, engine, runtime)
			local amount: InputProps.TextInputNumberCellProps = {
				value = value,
				numericValue = number,
				presentation = "number",
				max = 10,
			}
			return Facet.host(runtime).Frame({
				UI.Button "Pop" { label = "Pop", pop = true, busy = busy, onActivate = function() end },
				UI.TextInput "Amount"(amount),
			})
		end, function(engine)
			gui = engine.new("GuiService")
			engine.environment.poke(VerifyRoblox.assertInstance(gui), "ReducedMotionEnabled", true)
			return { guiService = gui, services = { GuiService = gui } }
		end)
		local button, field = Nodes.as(find(root, "Pop"), "TextButton"), Nodes.as(find(root, "Amount"), "TextBox")
		local scale = assert(button:FindFirstChildWhichIsA("UIScale", true))
		Nodes.fire(button.Activated)
		engine.heartbeat:Fire(0.1)
		expect(scale.Scale):toBe(1)
		field:CaptureFocus()
		field.Text = "11"
		field:ReleaseFocus(true)
		engine.heartbeat:Fire(0.08)
		expect(Nodes.as(find(field, "ValidationPulse"), "UIScale").Scale):toBe(1)
		busy:set(true)
		engine.heartbeat:Fire(0.3)
		expect(Nodes.as(find(button, "Dot1"), "Frame").BackgroundTransparency):toBe(0)
		busy:set(false)
		engine.environment.poke(VerifyRoblox.assertInstance(gui), "ReducedMotionEnabled", false)
		Nodes.fire(button.Activated)
		engine.heartbeat:Fire(0.1)
		expect(scale.Scale > 1):toBe(true)
		stop()
	end)

	scenario("does not commit a number TextInput that its parse callback disables", function()
		local value, number, enabled, commits = Compose.cell("2"), Compose.cell(2), Compose.cell(true), 0
		local node, stop = world(function(UI: FacetControls)
			local props: InputProps.TextInputNumberCellProps = {
				value = value,
				numericValue = number,
				presentation = "number",
				enabled = enabled,
				parse = function(text)
					enabled:set(false)
					return tonumber(text)
				end,
				onCommit = function()
					commits += 1
				end,
			}
			return UI.TextInput "Amount"(props)
		end)
		Nodes.as(node, "TextBox"):CaptureFocus()
		Nodes.as(node, "TextBox").Text = "5"
		Nodes.as(node, "TextBox"):ReleaseFocus(true)
		expect(commits):toBe(0)
		expect((number:peek())):toBe(2)
		stop()
	end)

	scenario("accepts a readable Button corners value and follows it", function()
		local corners = Compose.cell<<"pill" | "square">>("square")
		local node, stop = world(function(UI: FacetControls)
			return UI.Button "Corners" { label = "Corners", corners = corners }
		end)
		local corner = assert(node:FindFirstChildWhichIsA("UICorner"))
		expect(corner.CornerRadius.Scale):toBe(0)
		corners:set("pill")
		expect(corner.CornerRadius.Scale):toBe(1)
		stop()
		expect(function()
			world(function(UI: FacetControls)
				return Nodes.invoke(UI.Button, { Name = "Corners", label = "Corners", corners = "round" })
			end)
		end):toThrow()
	end)

	scenario("edits a controlled map field without duplicating durable state", function()
		local notes = Compose.cell({ item = "saved" })
		local requests = 0
		local node, stop = world(function(UI: FacetControls)
			local props: InputProps.TextInputRequestProps = {
				value = function(use: Use)
					return use(notes).item
				end,
				onChange = function(value)
					requests += 1
					if value ~= "rejected" then
						notes:set({ item = value })
					end
				end,
			}
			return UI.TextInput(props)
		end)
		Nodes.as(node, "TextBox"):CaptureFocus()
		Nodes.as(node, "TextBox").Text = "updated"
		expect(notes:peek().item):toBe("updated")
		expect(requests):toBe(1)
		Nodes.as(node, "TextBox").Text = "rejected"
		expect(Nodes.as(node, "TextBox").Text):toBe("updated")
		notes:set({ item = "external" })
		expect(requests):toBe(2)
		expect(Nodes.as(node, "TextBox").Text):toBe("external")
		Nodes.fire(Nodes.as(find(assert(node.Parent), "Cancel"), "InputAction").Pressed)
		expect(notes:peek().item):toBe("saved")
		expect(requests):toBe(3)
		stop()
	end)

	scenario("does not mutate writable controlled models before callbacks accept requests", function()
		local value = Compose.cell(3)
		local requested: number | string | nil = nil
		local node, stop = world(function(UI: FacetControls)
			local props: InputProps.StepperCellProps = {
				value = value,
				min = 0,
				max = 10,
				onChange = function(nextValue)
					requested = nextValue
				end,
			}
			return UI.Stepper(props)
		end)
		Nodes.fire(Nodes.as(find(node, "Increase"), "TextButton").Activated)
		expect(requested):toBe(4)
		expect((value:peek())):toBe(3)
		stop()
		local text = Compose.cell("accepted")
		node, stop = world(function(UI: FacetControls)
			local props: InputProps.TextInputCellProps = {
				value = text,
				onChange = function(nextValue)
					requested = nextValue
				end,
			}
			return UI.TextInput(props)
		end)
		Nodes.as(node, "TextBox"):CaptureFocus()
		Nodes.as(node, "TextBox").Text = "rejected"
		expect(requested):toBe("rejected")
		expect((text:peek())):toBe("accepted")
		expect(Nodes.as(node, "TextBox").Text):toBe("accepted")
		stop()
	end)
end
