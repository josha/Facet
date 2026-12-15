--!strict
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	local expect = Verify.expect
	local textPress = require("../src/ui/text_press")
	local Compose = require("../src/vendor/compose/src/core")
	local Roblox = require("../src/vendor/compose/src/roblox")
	local SharedTypes = require("../src/ui/types")
	local context = require("../src/ui/context")
	local engineLib = require("./lib/native_engine")
	local actions = require("./lib/actions")
	local pointerInput = require("./lib/pointer_input")

	local function probe(text: string?, policy: string?, handlers: any?)
		local engine: any = engineLib.new()
		local runtime: ComposeRuntime = Roblox.createRuntime(engine)
		local E, V2, V3 = engine.types.Enum, engine.types.Vector2, engine.types.Vector3
		local gui, uis = engine.new("GuiService"), engine.new("UserInputService")
		local host = pointerInput.parent(engine)
		local config: SharedTypes.Config = {
			types = engine.types,
			guiService = gui,
			services = { GuiService = gui, UserInputService = uis },
			inputParent = host,
			motionLevel = "none",
		}
		local ctx = context(Compose, runtime, config)
		local screen = engine.new("ScreenGui")
		local instance = engine.new("TextBox")
		instance.ClearTextOnFocus = false
		instance.Text = text or "12.5 km"
		instance.Parent = screen
		local writes: { string } = {}
		local quiet = false
		engine.onWrite(function(object: any, member: string, value: any)
			if object == instance and not quiet and (member == "CursorPosition" or member == "SelectionStart") then
				table.insert(writes, `{member}={value}`)
			end
		end)
		local function engineWrite(cursor: number, selection: number)
			quiet = true
			instance.CursorPosition, instance.SelectionStart = cursor, selection
			quiet = false
		end
		engineWrite(-1, -1)
		local handle: any = { instance = instance, selectOnFocus = policy }
		local p: any = {
			engine = engine,
			ctx = ctx,
			E = E,
			host = host,
			uis = uis,
			instance = instance,
			handle = handle,
			writes = writes,
		}
		local root = Compose.createOwner()
		local wired: any = nil
		local reset: (() -> ())? = nil
		function p.wire(h: any?)
			if reset then
				reset()
			end
			if wired then
				Compose.owner.dispose(wired)
			end
			local chosen = h or handlers or {}
			local scope = Compose.owner.createChild(root)
			wired = scope
			reset = Compose.withOwner(scope, function()
				return textPress({
					box = instance,
					ctx = ctx,
					policy = function()
						return handle.selectOnFocus
					end,
					disabled = function()
						return handle.disabledState == true
					end,
					onScrub = chosen.onScrub,
				})
			end)
		end
		p.mouse =
			pointerInput.object(engine, { UserInputType = E.UserInputType.MouseButton1, Position = V3.new(100, 30, 0) })
		function p.focus()
			quiet = true
			instance:CaptureFocus()
			quiet = false
		end
		function p.mouseDown()
			p.mouse.UserInputState = E.UserInputState.Begin
			local focusing = not instance:IsFocused()
			instance.InputBegan:Fire(p.mouse)
			if focusing then
				p.focus()
				engineWrite(5, -1)
			end
		end
		function p.mouseMove(dx: number, dy: number)
			pointerInput.mouse(host, V2.new(100 + dx, 30 + dy))
		end
		function p.key(code: string)
			uis.InputBegan:Fire({
				UserInputType = E.UserInputType.Keyboard,
				KeyCode = if code == "Unknown" then nil else E.KeyCode[code],
			})
		end
		function p.buttonB()
			local action = actions.find(host, "FacetScrubCancel", "ScrubCancel")
			if action then
				action:Fire(true)
				action:Fire(false)
			end
		end
		function p.mouseUp()
			if instance:IsFocused() then
				engineWrite(5, -1)
			end
			p.mouse.UserInputState = E.UserInputState.End
		end
		function p.capture()
			p.focus()
			engineWrite(#instance.Text + 1, -1)
		end
		function p.blur()
			instance:ReleaseFocus(false)
		end
		function p.caret(): string
			return `{instance.CursorPosition} {instance.SelectionStart}`
		end
		function p.census(): number
			return engine.census().connections
		end
		function p.following(value: InputObject?): number
			local input = value or p.mouse
			return engineLib.connections(input:GetPropertyChangedSignal("UserInputState"))
				+ engineLib.connections(input:GetPropertyChangedSignal("Position"))
		end
		function p.stop()
			Compose.owner.dispose(root)
			runtime:dispose()
		end
		p.wire()
		p.ending = engineLib.connections(uis.InputEnded)
		return p
	end

	verifyHarness:suite("native text press selectOnFocus", function()
		verifyHarness:case("a pointer focus selects at its own release, after the engine's release writes", {
			id = "native_text_press::native text press selectOnFocus::a pointer focus selects at its own release, after the engine's release writes",
			run = function()
				for _, case in { { "all", "8 1" }, { "end", "8 -1" } } do
					local p = probe("12.5 km", case[1])
					p.mouseDown()
					expect(`{case[1]} held: {p.caret()} {#p.writes}`):toBe(`{case[1]} held: 5 -1 0`)
					p.mouseUp()
					expect(`{case[1]} released: {p.caret()}`):toBe(`{case[1]} released: {case[2]}`)
					p.mouseDown()
					p.mouseUp()
					expect((p.caret())):toBe("5 -1")
				end
			end,
		})

		verifyHarness:case("a first click whose focus lands before the box's own press still selects at its release", {
			id = "native_text_press::native text press selectOnFocus::a first click whose focus lands before the box's own press still selects at its release",
			run = function()
				for _, case in { { "all", "8 1" }, { "end", "8 -1" } } do
					local p = probe("12.5 km", case[1])
					p.focus()
					p.instance.InputBegan:Fire(p.mouse)
					p.mouseUp()
					expect(`{case[1]} released: {p.caret()}`):toBe(`{case[1]} released: {case[2]}`)
					p.capture()
					p.mouseDown()
					p.mouseUp()
					expect(`{case[1]} later click: {p.caret()}`):toBe(`{case[1]} later click: 5 -1`)
					p.stop()
				end
			end,
		})

		verifyHarness:case(
			"a focus with no press on a never-clicked box selects at the next frame, either event order",
			{
				id = "native_text_press::native text press selectOnFocus::a focus with no press on a never-clicked box selects at the next frame, either event order",
				run = function()
					local keys = probe("12.5 km", "all")
					keys.capture()
					expect(`keys focused: {#keys.writes}`):toBe("keys focused: 0")
					keys.engine.heartbeat:Fire(1 / 60)
					expect(`keys next frame: {keys.caret()}`):toBe("keys next frame: 8 1")
					keys.stop()
					for _, order in { "press first", "focus first" } do
						local p = probe("12.5 km", "all")
						p.mouse.UserInputState = p.E.UserInputState.Begin
						if order == "press first" then
							p.instance.InputBegan:Fire(p.mouse)
							p.focus()
						else
							p.focus()
							p.instance.InputBegan:Fire(p.mouse)
						end
						p.engine.heartbeat:Fire(1 / 60)
						expect(`{order} held: {#p.writes}`):toBe(`{order} held: 0`)
						p.mouseUp()
						expect(`{order} released: {p.caret()}`):toBe(`{order} released: 8 1`)
						p.stop()
					end
					for _, order in { "press first", "focus first" } do
						local p = probe("12.5 km", "all")
						local tap = pointerInput.object(p.engine, {
							UserInputType = p.E.UserInputType.Touch,
							Position = p.engine.types.Vector3.new(50, 20, 0),
						})
						if order == "press first" then
							p.instance.InputBegan:Fire(tap)
							p.focus()
						else
							p.focus()
							p.instance.InputBegan:Fire(tap)
						end
						p.engine.heartbeat:Fire(1 / 60)
						expect(`touch {order} held: {#p.writes}`):toBe(`touch {order} held: 0`)
						tap.UserInputState = p.E.UserInputState.End
						expect(`touch {order} lifted: {p.caret()}`):toBe(`touch {order} lifted: 8 1`)
						p.stop()
					end
				end,
			}
		)

		verifyHarness:case("blur before release, recycle and disabled cancel a pending selection", {
			id = "native_text_press::native text press selectOnFocus::blur before release, recycle and disabled cancel a pending selection",
			run = function()
				local p = probe("12.5 km", "all")
				p.mouseDown()
				p.blur()
				p.mouseUp()
				expect(#p.writes):toBe(0)
				p.mouseDown()
				p.handle.selectOnFocus = nil
				p.wire()
				p.mouseUp()
				p.capture()
				expect(#p.writes):toBe(0)
				expect((engineLib.connections(p.uis.InputEnded))):toBe(p.ending)
				local d = probe("12.5 km", "all")
				d.handle.disabledState = true
				d.capture()
				expect(#d.writes):toBe(0)
			end,
		})

		verifyHarness:case("a touch on a field with nothing to select or scrub adds no listener", {
			id = "native_text_press::native text press selectOnFocus::a touch on a field with nothing to select or scrub adds no listener",
			run = function()
				local p = probe("12.5 km", "none")
				local before = p.census()
				local touch = pointerInput.object(
					p.engine,
					{ UserInputType = p.E.UserInputType.Touch, Position = p.engine.types.Vector3.new(50, 20, 0) }
				)
				p.instance.InputBegan:Fire(touch)
				expect(`{p.census() - before} {p.following(touch)}`):toBe("0 0")
				p.stop()
			end,
		})
	end)

	verifyHarness:suite("native text press scrub", function()
		local function scrubProbe(refuse: string?): (any, { string })
			local log: { string } = {}
			local p = probe("10", nil, {
				onScrub = function(phase: string, arg: any?): boolean
					table.insert(log, if arg ~= nil then `{phase}:{arg}` else phase)
					return phase ~= refuse
				end,
			})
			return p, log
		end

		verifyHarness:case("a press under the slop is a native tap: focus and caret stay, nothing is promoted", {
			id = "native_text_press::native text press scrub::a press under the slop is a native tap: focus and caret stay, nothing is promoted",
			run = function()
				local p, log = scrubProbe()
				p.mouseDown()
				local held = p.following()
				p.mouseMove(4, 3)
				p.mouseUp()
				expect(`{table.concat(log, " ")} | {p.caret()} {p.instance:IsFocused()} {#p.writes}`):toBe(
					"press:pointer | 5 -1 true 0"
				)
				expect(`{held > 0} {p.following()}`):toBe("true 0")
			end,
		})

		verifyHarness:case(
			"past the slop a horizontal drag releases focus and reports the total travel once to its end",
			{
				id = "native_text_press::native text press scrub::past the slop a horizontal drag releases focus and reports the total travel once to its end",
				run = function()
					local p, log = scrubProbe()
					local lost = 0
					p.instance.FocusLost:Connect(function()
						lost += 1
					end)
					p.mouseDown()
					p.mouseMove(7, 2)
					expect(`{p.instance:IsFocused()} {lost}`):toBe("false 1")
					p.mouseMove(-300, 90)
					p.mouseUp()
					p.mouseUp()
					expect((table.concat(log, " "))):toBe("press:pointer begin move:7 move:-300 end")
				end,
			}
		)

		verifyHarness:case("a vertical drag or a refused promotion stays native for the rest of the press", {
			id = "native_text_press::native text press scrub::a vertical drag or a refused promotion stays native for the rest of the press",
			run = function()
				local p, log = scrubProbe()
				p.mouseDown()
				p.mouseMove(2, 8)
				p.mouseMove(40, 8)
				p.mouseUp()
				expect(`{table.concat(log, " ")} {p.instance:IsFocused()}`):toBe("press:pointer true")
				local r, refused = scrubProbe("begin")
				r.mouseDown()
				r.mouseMove(10, 0)
				r.mouseMove(40, 0)
				expect(`{table.concat(refused, " ")} {r.instance:IsFocused()}`):toBe("press:pointer begin true")
				local n, never = scrubProbe("press")
				n.mouseDown()
				expect(`{table.concat(never, " ")} {n.following()}`):toBe("press:pointer 0")
			end,
		})

		verifyHarness:case("Escape cancels, a recycle cancels, and a second finger never joins the first", {
			id = "native_text_press::native text press scrub::Escape cancels, a recycle cancels, and a second finger never joins the first",
			run = function()
				local p, log = scrubProbe()
				p.mouseDown()
				p.mouseMove(8, 0)
				p.key("Unknown")
				p.key("Escape")
				p.mouseMove(30, 0)
				p.mouseUp()
				expect((table.concat(log, " "))):toBe("press:pointer begin move:8 cancel")
				local r, recycled = scrubProbe()
				r.mouseDown()
				r.mouseMove(8, 0)
				r.wire({})
				r.mouseUp()
				expect((table.concat(recycled, " "))):toBe("press:pointer begin move:8 cancel")
				local t2, touches = scrubProbe()
				local V3, Touch, End = t2.engine.types.Vector3, t2.E.UserInputType.Touch, t2.E.UserInputState.End
				local finger = pointerInput.object(t2.engine, { UserInputType = Touch, Position = V3.new(50, 20, 0) })
				local other = pointerInput.object(t2.engine, { UserInputType = Touch, Position = V3.new(90, 20, 0) })
				local stray = pointerInput.object(t2.engine, { UserInputType = Touch, Position = V3.new(70, 20, 0) })
				t2.instance.InputBegan:Fire(finger)
				t2.instance.InputBegan:Fire(other)
				stray.Position = V3.new(80, 20, 0)
				finger.Position = V3.new(63, 20, 0)
				other.Position = V3.new(120, 20, 0)
				finger.Position = V3.new(65, 20, 0)
				other.UserInputState = End
				finger.UserInputState = End
				expect((table.concat(touches, " "))):toBe("press:touch begin move:15 end")
			end,
		})

		verifyHarness:case("ButtonB cancels a promoted scrub and is not live before the promotion", {
			id = "native_text_press::native text press scrub::ButtonB cancels a promoted scrub and is not live before the promotion",
			run = function()
				local p, log = scrubProbe()
				p.mouseDown()
				p.buttonB()
				p.mouseMove(8, 0)
				p.buttonB()
				p.mouseMove(30, 0)
				p.mouseUp()
				expect((table.concat(log, " "))):toBe("press:pointer begin move:8 cancel")
				p.stop()
			end,
		})

		verifyHarness:case(
			"Escape cancels the scrub without sinking a lower handler, and a higher sinking one cannot stop it",
			{
				id = "native_text_press::native text press scrub::Escape cancels the scrub without sinking a lower handler, and a higher sinking one cannot stop it",
				run = function()
					local p, log = scrubProbe()
					local heard: { string } = {}
					local owner = Compose.createOwner()
					Compose.withOwner(owner, function()
						type Entry = { name: string, priority: number, sink: boolean }
						local entries: { Entry } = {
							{ name = "lower", priority = 30, sink = false },
							{ name = "modal", priority = 2000, sink = true },
						}
						for _, entry in entries do
							p.ctx.reserveKeys({
								keys = { Escape = true },
								priority = entry.priority,
								sink = entry.sink,
								enabled = function(): boolean
									return true
								end,
								press = function()
									table.insert(heard, entry.name)
								end,
								release = function() end,
							})
						end
					end)
					p.mouseDown()
					p.mouseMove(8, 0)
					p.key("Escape")
					expect(`{table.concat(log, " ")} | {table.concat(heard, " ")}`):toBe(
						"press:pointer begin move:8 cancel | modal"
					)
					Compose.owner.dispose(owner)
					local q, other = scrubProbe()
					local lower: { string } = {}
					local scope = Compose.createOwner()
					Compose.withOwner(scope, function()
						q.ctx.reserveKeys({
							keys = { Escape = true },
							priority = 30,
							sink = false,
							enabled = function(): boolean
								return true
							end,
							press = function()
								table.insert(lower, "lower")
							end,
							release = function() end,
						})
					end)
					q.mouseDown()
					q.mouseMove(8, 0)
					q.key("Escape")
					expect(`{table.concat(other, " ")} | {table.concat(lower, " ")}`):toBe(
						"press:pointer begin move:8 cancel | lower"
					)
					Compose.owner.dispose(scope)
					p.stop()
					q.stop()
				end,
			}
		)

		verifyHarness:case("a mouse press whose release never came does not block the next scrub", {
			id = "native_text_press::native text press scrub::a mouse press whose release never came does not block the next scrub",
			run = function()
				local p, log = scrubProbe()
				p.mouseDown()
				p.instance.InputBegan:Fire(p.mouse)
				p.mouseMove(8, 0)
				p.mouseUp()
				expect((table.concat(log, " "))):toBe("press:pointer press:pointer begin move:8 end")
			end,
		})
	end)
end
