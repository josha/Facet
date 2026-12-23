--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local InputProps = require("../src/ui/input_props")
local CollectionProps = require("../src/ui/collection_props")
local NavProps = require("../src/ui/navigation_props")
local FixtureRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type FrameConstructor = typeof(require("@repo/tools/typecheck/aliases").FrameConstructor)
	local process = require("@std/process")

	local cells = require("./lib/cells")
	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local Compose = require("../src/vendor/compose/src/core")

	local function world()
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local root = engine.new("ScreenGui")
		local gui = engine.new("GuiService")
		local input = engine.new("UserInputService")
		engine.environment.fakeOn(input, "GetFocusedTextBox", function()
			return nil
		end)
		local before = engine.census()
		local UI = Facet.controls(runtime, {
			types = engine.types,
			services = { GuiService = gui, UserInputService = input },
			motionLevel = "none",
		})
		return engine, runtime, root, UI, input, gui, before
	end

	local find = Nodes.find

	local function within(node: Instance?, ancestor: Instance)
		local current = node
		while current do
			if current == ancestor then
				return true
			end
			current = current.Parent
		end
		return false
	end

	local function sameCensus(engine: engineLib.Engine, baseline, label: string)
		local now = engine.census()
		assert(now.live == baseline.live, `{label}: live instances {baseline.live} -> {now.live}`)
		assert(
			now.connections == baseline.connections,
			`{label}: connections {baseline.connections} -> {now.connections}`
		)
	end

	local function random(seed: number)
		return function(low: number, high: number)
			seed = (seed * 48271) % 2147483647
			return low + seed % (high - low + 1)
		end
	end

	describe("native stress invariants", function()
		it("detects detached instance and service connection leaks in the census", {
			id = "native_stress::native stress invariants::detects detached instance and service connection leaks in the census",
			run = function()
				local engine = engineLib.new()
				local service = engine.new("GuiService")
				local baseline = engine.census()
				local orphan = engine.new("Frame")
				expect((pcall(sameCensus, engine, baseline, "orphan"))):toBe(false)
				orphan:Destroy()
				local connection = service:GetPropertyChangedSignal("SelectedObject"):Connect(function() end)
				expect((pcall(sameCensus, engine, baseline, "connection"))):toBe(false)
				connection:Disconnect()
				sameCensus(engine, baseline, "cleaned")
			end,
		})

		it("collects disposed runtimes and disposed controls contexts whose reactive motion level closes over them", {
			id = "native_stress::native stress invariants::collects disposed runtimes and disposed controls contexts whose reactive motion level closes over them",
			run = function()
				local result = process.run({ "lute", "run", "tests/lib/motion_level_leak.luau" })
				expect((string.gsub(result.stdout, "\r\n", "\n"))):toBe("retained 0\npublished 0 contexts 0\n")
			end,
		})

		it("lets a disposed runtime's engine be collected", {
			id = "native_stress::native stress invariants::lets a disposed runtime's engine be collected",
			run = function()
				local result = process.run({ "lute", "run", "tests/lib/disposed_engine.luau" })
				expect((string.gsub(result.stdout, "\r\n", "\n"))):toBe("collected\n")
			end,
		})

		it("returns all instances and connections to baseline through 200 modal cycles twice", {
			id = "native_stress::native stress invariants::returns all instances and connections to baseline through 200 modal cycles twice",
			run = function()
				for replay = 1, 2 do
					local engine, runtime, root, UI, _, _, before = world()
					local shown = Compose.cell(false)
					local stop = runtime.mount(function()
						local alertSpec: NavProps.AlertSpec = {
							isPresented = shown,
							title = "Confirm",
							actions = { { id = "ok", label = "OK" } },
						}
						return Facet.host(runtime).Frame({
							UI.Button "Base" { label = "Open" },
							UI.Alert(alertSpec),
						})
					end, root)
					local baseline = engine.census()
					for cycle = 1, 200 do
						shown:set(true)
						assert(engine.census().live > baseline.live, "alert must actually mount")
						shown:set(false)
						sameCensus(engine, baseline, `modal replay {replay} cycle {cycle}`)
					end
					stop()
					runtime:dispose()
					sameCensus(engine, before, "modal teardown")
				end
			end,
		})

		it("reclaims detached and pooled rows through 100 structural cycles twice", {
			id = "native_stress::native stress invariants::reclaims detached and pooled rows through 100 structural cycles twice",
			run = function()
				for replay = 1, 2 do
					local engine, runtime, root, UI, _, _, before = world()
					local initial = { { id = "a" }, { id = "b" }, { id = "c" } }
					local source = Compose.cell(initial)
					local stop, node = Nodes.mount(runtime, function()
						local props: CollectionProps.KeyedCollectionSpec<{ id: string }, string> = {
							from = source,
							key = function(item)
								return item.id
							end,
							itemSize = 20,
							overscan = 0,
							render = function(current): GuiObject
								return UI.Button {
									label = function(use: Compose.Use)
										return use(current).id
									end,
								}
							end,
						}
						return UI.VirtualList(props)
					end, root, "ScrollingFrame")
					engine.environment.poke(node, "AbsoluteWindowSize", engine.types.Vector2.new(300, 100))
					local baseline = engine.census()
					for cycle = 1, 100 do
						source:set({ initial[2], initial[3], { id = `new{cycle}` } })
						source:set(initial)
						sameCensus(engine, baseline, `collection replay {replay} cycle {cycle}`)
					end
					stop()
					runtime:dispose()
					sameCensus(engine, before, "collection teardown")
				end
			end,
		})

		it("preserves keyed row content and bounded retention across 400 replayable mutation seeds", {
			id = "native_stress::native stress invariants::preserves keyed row content and bounded retention across 400 replayable mutation seeds",
			run = function()
				for seed = 1, 400 do
					local rng = random(260720 + seed)
					local engine, runtime, root, UI, _, _, before = world()
					local rows = {}
					for index = 1, 80 do
						rows[index] = { id = index, label = tostring(index) }
					end
					local nextId, source, status = 80, Compose.cell(rows), cells.collectionStatus()
					local stop, node = Nodes.mount(runtime, function()
						local props: CollectionProps.KeyedCollectionSpec<{ id: number, label: string }, number> = {
							from = source,
							key = function(item)
								return item.id
							end,
							itemSize = 20,
							overscan = 0,
							status = status,
							render = function(current): GuiObject
								return UI.Button "Value" {
									label = function(use: Compose.Use)
										return use(current).label
									end,
								}
							end,
						}
						return UI.VirtualList(props)
					end, root, "ScrollingFrame")
					for step = 1, 40 do
						local operation = rng(1, 5)
						rows = table.clone(rows)
						if operation == 1 then
							nextId += 1
							table.insert(rows, rng(1, #rows + 1), { id = nextId, label = tostring(nextId) })
						elseif operation == 2 and #rows > 5 then
							table.remove(rows, rng(1, #rows))
						elseif operation == 3 then
							local index = rng(1, #rows)
							rows[index] = { id = rows[index].id, label = `seed{seed}step{step}` }
						elseif operation == 4 then
							local first, second = rng(1, #rows), rng(1, #rows)
							rows[first], rows[second] = rows[second], rows[first]
						end
						source:set(rows)
						local visible = rng(1, 12)
						engine.environment.poke(node, "AbsoluteWindowSize", engine.types.Vector2.new(300, visible * 20))
						node.CanvasPosition = engine.types.Vector2.new(0, rng(0, #rows - visible) * 20)
						local snapshot = status:peek()
						assert(snapshot.total == #rows, `seed={seed} step={step}: total`)
						assert(snapshot.retained <= visible + 1, `seed={seed} step={step}: unbounded retention`)
						for index = snapshot.first, snapshot.last do
							local item = rows[index]
							local row = node:FindFirstChild(tostring(item.id), true)
							assert(
								row and Nodes.as(row:FindFirstChild("Value", true), "TextButton").Text == item.label,
								`seed={seed} step={step}: stale keyed row {item.id}`
							)
						end
					end
					stop()
					runtime:dispose()
					sameCensus(engine, before, `seed={seed} teardown`)
				end
			end,
		})

		it("preserves UTF8 edit state and gates actions through 200 seeded preference and visibility storms", {
			id = "native_stress::native stress invariants::preserves UTF8 edit state and gates actions through 200 seeded preference and visibility storms",
			run = function()
				local labels =
					{ "保存", "مرحبا", "Café", "👩‍🚀", "é", "Long translated label with spaces" }
				for seed = 1, 200 do
					local rng = random(845101 + seed)
					local engine, runtime, root, UI, _, _, before = world()
					local text, size, enabled = Compose.cell("Initial"), Compose.cell(16), Compose.cell(true)
					local activations = 0
					local field: TextBox
					local button: TextButton
					local stop, panel = Nodes.mount(runtime, function()
						local props: InputProps.TextInputCellProps = { value = text, TextSize = size }
						local editor = UI.TextInput(props)
						assert(editor:IsA("TextBox"))
						field = editor
						button = UI.Button {
							label = text,
							TextSize = size,
							enabled = enabled,
							onActivate = function()
								activations += 1
							end,
						}
						return Facet.host(runtime).Frame({
							field,
							button,
						})
					end, root, "Frame")
					field:CaptureFocus()
					for step = 1, 40 do
						panel.Visible = true
						root.Enabled = true
						field:CaptureFocus()
						local value = labels[rng(1, #labels)]
						field.Text = value
						size:set(rng(12, 48))
						assert(
							text:peek() == value and field.Text == value and button.Text == value,
							`seed={seed} step={step}: expected={value} model={text:peek()} editor={field.Text} button={button.Text}`
						)
						assert(field:IsFocused(), `seed={seed} step={step}: preference lost editing focus`)
						assert(
							field.TextSize == size:peek() and button.TextSize == size:peek(),
							`seed={seed}: stale text size`
						)
						enabled:set(rng(0, 1) == 1)
						panel.Visible = rng(0, 1) == 1
						root.Enabled = rng(0, 1) == 1
						local prior = activations
						engine.environment.fire(FixtureRoblox.assertInstance(button), "Activated")
						local expected = if enabled:peek() and panel.Visible and root.Enabled then 1 else 0
						assert(activations == prior + expected, `seed={seed} step={step}: action eligibility stale`)
					end
					stop()
					runtime:dispose()
					sameCensus(engine, before, `preference seed={seed} teardown`)
				end
			end,
		})

		it("keeps mounted controls and activation through 200 seeded preferred input storms", {
			id = "native_stress::native stress invariants::keeps mounted controls and activation through 200 seeded preferred input storms",
			run = function()
				for seed = 1, 200 do
					local rng = random(917359 + seed)
					local engine, runtime, root, UI, input, gui, before = world()
					local builds, activations, value = 0, 0, Compose.cell(3)
					local stop, panel = Nodes.mount(runtime, function()
						builds += 1
						return Facet.host(runtime).Frame({
							UI.Button "A" {
								label = "A",
								onActivate = function()
									activations += 1
								end,
							},
							UI.Button "B" { label = "B" },
							UI.Stepper "Stepper" { value = value, max = 10 },
						})
					end, root, "Frame")
					local a, b, stepper =
						Nodes.as(find(panel, "A"), "TextButton"),
						Nodes.as(find(panel, "B"), "TextButton"),
						Nodes.as(find(panel, "Stepper"), "Frame")
					local inputs = {
						engine.types.Enum.PreferredInput.Touch,
						engine.types.Enum.PreferredInput.Gamepad,
						engine.types.Enum.PreferredInput.KeyboardAndMouse,
					}
					local pressed = 0
					for step = 1, rng(5, 40) do
						local choice = inputs[rng(1, #inputs)]
						if rng(1, 10) <= 3 then
							gui.SelectedObject = a
							engine.environment.poke(input, "PreferredInput", choice)
							Nodes.fire(a.Activated)
							pressed += 1
						else
							engine.environment.poke(input, "PreferredInput", choice)
						end
						assert(builds == 1, `seed={seed} step={step}: the input switch rebuilt the screen`)
						assert(
							find(panel, "A") == a and find(panel, "B") == b and find(panel, "Stepper") == stepper,
							`seed={seed} step={step}: the input switch remounted a control`
						)
					end
					assert(activations == pressed, `seed={seed}: {pressed} presses produced {activations} activations`)
					gui.SelectedObject = b
					if input.PreferredInput == engine.types.Enum.PreferredInput.Touch then
						assert(gui.SelectedObject == nil, `seed={seed}: touch retains selection after the storm`)
					else
						assert(gui.SelectedObject == b, `seed={seed}: selection is lost after the storm`)
					end
					engine.environment.poke(input, "PreferredInput", engine.types.Enum.PreferredInput.KeyboardAndMouse)
					gui.SelectedObject = b
					assert(gui.SelectedObject == b, `seed={seed}: keyboard selection is lost after the storm`)
					stop()
					runtime:dispose()
					sameCensus(engine, before, `input switch seed={seed} teardown`)
				end
			end,
		})

		it("disposes with pending changes, twice, and from inside a change notification", {
			id = "native_stress::native stress invariants::disposes with pending changes, twice, and from inside a change notification",
			run = function()
				local engine, runtime, root, UI, _, _, before = world()
				local text = Compose.cell("hello")
				local factory = engine.census()
				local stop = runtime.mount(function()
					return UI.Text "Text" { text = text }
				end, root)
				text:set("dirty now")
				stop()
				stop()
				sameCensus(engine, factory, "dispose with a pending change, then again")
				local flag = Compose.cell(false)
				local disposed = 0
				local stopNotify, panel = Nodes.mount(runtime, function()
					return Facet.host(runtime).Frame({
						Compose.show(flag, function()
							return UI.Text "On" { text = "on" }
						end),
					})
				end, root, "Frame")
				local connection = panel.ChildAdded:Connect(function()
					disposed += 1
					stopNotify()
				end)
				flag:set(true)
				connection:Disconnect()
				expect(disposed >= 1):toBe(true)
				expect(panel.Parent):toBe(nil)
				stopNotify()
				runtime:dispose()
				sameCensus(engine, before, "dispose from a notification")
			end,
		})

		it("keeps the top modal active and selected when a covered modal dismisses, 50 times", {
			id = "native_stress::native stress invariants::keeps the top modal active and selected when a covered modal dismisses, 50 times",
			run = function()
				local engine, runtime, root, UI, input, gui, before = world()
				engine.environment.fakeOn(input, "GetLastInputType", function()
					return engine.types.Enum.UserInputType.Keyboard
				end)
				local sheet, alert = Compose.cell(false), Compose.cell(false)
				local stop = runtime.mount(function()
					local alertSpec: NavProps.AlertSpec = {
						isPresented = alert,
						title = "Confirm",
						actions = {
							{ id = "ok", label = "OK" },
							{ id = "cancel", label = "Cancel", role = "cancel" :: "cancel" },
						},
					}
					return Facet.host(runtime).Frame({
						UI.Button "Base" { label = "Base" },
						UI.Sheet {
							isPresented = sheet,
							detent = Compose.cell("medium"),
							content = function(): Instance
								return UI.Button "SheetAction" { label = "Sheet" }
							end,
						},
						UI.Alert(alertSpec),
					})
				end, root)
				for cycle = 1, 50 do
					gui.SelectedObject = Nodes.as(find(root, "Base"), "TextButton")
					sheet:set(true)
					alert:set(true)
					local alertPanel = Nodes.as(find(root, "AlertPanel"), "Frame")
					assert(alertPanel ~= nil, `cycle {cycle}: the alert is presented`)
					assert(
						within(gui.SelectedObject, alertPanel),
						`cycle {cycle}: the selection is not in the top alert`
					)
					sheet:set(false)
					assert(find(root, "SheetPanel") == nil, `cycle {cycle}: the covered sheet stayed`)
					assert(find(root, "AlertPanel") == alertPanel, `cycle {cycle}: the alert remounted`)
					assert(within(gui.SelectedObject, alertPanel), `cycle {cycle}: the selection left the top alert`)
					alert:set(false)
					assert(find(root, "AlertPanel") == nil, `cycle {cycle}: the alert stayed`)
				end
				stop()
				runtime:dispose()
				sameCensus(engine, before, "modal stack teardown")
			end,
		})
	end)
end
