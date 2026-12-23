--!strict
local Nodes = require("./lib/nodes")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)

	local Facet = require("../src")
	type Use = Facet.Use
	local Compose = require("../src/vendor/compose/src/core")
	local overlay = require("./lib/overlay_world")
	local reservations = require("../src/ui/reservations")
	local Vector2 = require("./lib/native_engine").types.Vector2
	verifyHarness:case("passive Toasts accept Folder overlay targets", function()
		local engine, bridge = require("./lib/native_engine").new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local Host = Facet.host(runtime)
		local destination: Folder = engine.new("Folder")
		local UI = Facet.controls(runtime, { types = engine.types, motionLevel = "none", overlayParent = destination })
		local stop = runtime.mount(function()
			return Host.ScreenGui { UI.Toast { message = "Saved" } }
		end, engine.new("Folder"))
		local message = Nodes.as(destination:FindFirstChild("Message", true), "TextLabel")
		Verify.expect(message ~= nil and message:IsA("TextLabel") and message.Text == "Saved"):toBe(true)
		stop()
		runtime:dispose()
		bridge.close()
	end)

	type Caller = {
		shown: Compose.Value<boolean>,
		changes: { boolean },
		dismissed: { string },
		onPresentedChange: (presented: boolean, reason: Facet.ToastDismissReason?) -> (),
		onDismiss: (string) -> (),
	}

	local function caller(accept: boolean?): Caller
		local c: Caller = {
			shown = Compose.cell(false),
			changes = {},
			dismissed = {},
			onPresentedChange = function() end,
			onDismiss = function() end,
		}
		c.onPresentedChange = function(nextValue: boolean)
			table.insert(c.changes, nextValue)
			if accept ~= false then
				c.shown:set(nextValue)
			end
		end
		c.onDismiss = function(reason: string)
			table.insert(c.dismissed, reason)
		end
		return c
	end

	type Entry = { c: Caller, message: string?, spec: {}? }

	local noop = function() end
	local UNDO: Facet.ToastAction = { label = "Undo", onActivate = noop }

	type MountOptions = { motionLevel: "normal" | "limited" | "none"?, size: Vector2?, runService: boolean? }

	local function mount(list: { Entry }, options: MountOptions?)
		local o: MountOptions = options or {}
		local gate = Compose.cell(true)
		local w = overlay.new(
			function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame {
					Name = "Page",
					UI.Button "Content" { label = "Content" },
					Compose.show(gate, function()
						local nodes: { Facet.Child } = {}
						for index, entry in list do
							local spec: Facet.ToastSpec = {
								isPresented = entry.c.shown,
								message = entry.message or `Message {index}`,
								onPresentedChange = entry.c.onPresentedChange,
								onDismiss = entry.c.onDismiss,
								action = UNDO,
							}
							Nodes.merge(spec, entry.spec)
							table.insert(nodes, UI.Toast(spec, `S{index}`))
						end
						return Host.Frame { Name = "Holder", table.unpack(nodes) }
					end),
				}
			end,
			{ motionLevel = o.motionLevel or "none" },
			{ size = o.size or Vector2.new(390, 844), runService = o.runService }
		)
		return Nodes.extend(w, {
			gate = gate,
			rows = function(): number
				return #w.all("Snack", "GuiObject")
			end,
			message = function(): string?
				local rows = w.all("Snack", "GuiObject")
				local label = Nodes.maybe(Nodes.find(rows[#rows], "Message"), "TextLabel")
				return if label then label.Text else nil
			end,
		})
	end

	local function frames(w: overlay.World, seconds: number)
		w.advance(seconds, math.max(1, math.floor(seconds * 60 + 0.5)))
	end

	verifyHarness:suite("native Toast with an action: presentation", function()
		verifyHarness:case(
			"does not read a disposed presentation formula after its timeout callback removes the page",
			{
				id = "native_toast_action::native Toast with an action: presentation::does not read a disposed presentation formula after its timeout callback removes the page",
				run = function()
					local page, asked, dismissed = Compose.cell(true), 0, 0
					local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
						return Host.Frame {
							Compose.show(page, function()
								local presented = Compose.formula(function(use: Use)
									return use(page)
								end)
								return UI.Toast {
									message = "Saved",
									isPresented = presented,
									duration = 0.1,
									onPresentedChange = function(value: boolean)
										Verify.expect(value):toBe(false)
										asked += 1
										page:set(false)
									end,
									onDismiss = function()
										dismissed += 1
									end,
								}
							end),
						}
					end)
					frames(w, 1)
					Verify.expect(asked):toBe(1)
					Verify.expect(dismissed):toBe(1)
					frames(w, 1)
					Verify.expect(asked):toBe(1)
					w.stop()
				end,
			}
		)

		verifyHarness:case("excludes its placeholder from layout and preserves caller and ancestor availability", {
			id = "native_toast_action::native Toast with an action: presentation::excludes its placeholder from layout and preserves caller and ancestor availability",
			run = function()
				local c, visible = caller(), Compose.cell(true)
				c.shown:set(true)
				local w = assert(mount({ { c = c, spec = { Visible = visible } } }))
				Verify.expect(w.get("S1", "Frame").Visible):toBe(false)
				Verify.expect(w.rows()):toBe(1)
				visible:set(false)
				Verify.expect(w.rows()):toBe(0)
				visible:set(true)
				Verify.expect(w.rows()):toBe(1)
				Nodes.as(w.find("Holder"), "Frame").Visible = false
				Verify.expect(w.rows()):toBe(0)
				Nodes.as(w.find("Holder"), "Frame").Visible = true
				Verify.expect(w.rows()):toBe(1)
				Nodes.as(w.find("S1"), "Frame").Interactable = false
				Verify.expect(w.rows()):toBe(0)
				Nodes.as(w.find("S1"), "Frame").Interactable = true
				Verify.expect(w.rows()):toBe(1)
				w.gate:set(false)
				Verify.expect(w.rows()):toBe(0)
				w.stop()
			end,
		})

		verifyHarness:case("a registration presents nothing and reserves nothing while its fact is false", {
			id = "native_toast_action::native Toast with an action: presentation::a registration presents nothing and reserves nothing while its fact is false",
			run = function()
				local c = caller()
				local w = assert(mount({ { c = c, spec = { closeButton = false, onPresentedChange = noop } } }))
				Verify.expect((w.rows())):toBe(0)
				Verify.expect(w.screen:GetAttribute("FacetInsetBottom") or 0):toBe(0)
				Verify.expect((Nodes.as(w.find("S1"), "Frame"):GetAttribute("ToastQueued"))):toBe(false)
				local stops: { string } = {}
				local registration = Nodes.as(w.find("S1"), "Frame")
				for _, node in w.screen:GetDescendants() do
					if node:IsA("GuiObject") and node.Selectable and node:IsDescendantOf(registration) then
						local shown, at = true, node
						while at and at:IsA("GuiObject") do
							shown = shown and at.Visible
							at = at.Parent
						end
						if shown then
							table.insert(stops, `{assert(node.Parent).Name}/{node.Name}:{node.ClassName}`)
						end
					end
					if node:IsA("InputContext") and node.Enabled then
						table.insert(stops, node.Name)
					end
				end
				Verify.expect((table.concat(stops, ","))):toBe("")
				Verify.expect(w.gui.SelectedObject):toBeNil()
				w.stop()
			end,
		})

		verifyHarness:case("shows a message when the caller's fact turns true, and close proposes", {
			id = "native_toast_action::native Toast with an action: presentation::shows a message when the caller's fact turns true, and close proposes",
			run = function()
				local c = caller()
				local w = assert(mount({ { c = c, message = "Saved to your garage" } }))
				c.shown:set(true)
				Verify.expect((w.rows())):toBe(1)
				Verify.expect((w.message())):toBe("Saved to your garage")
				local plates = 0
				for _, node in w.screen:GetDescendants() do
					if node:HasTag("facet-snackbar") and node:HasTag("facet-floating") then
						plates += 1
					end
				end
				Verify.expect(plates):toBe(1)
				Nodes.fire(Nodes.as(w.find("Close"), "TextButton").Activated)
				Verify.expect(c.changes):toEqual({ false })
				Verify.expect(c.dismissed):toEqual({ "close" })
				Verify.expect((w.rows())):toBe(0)
				w.stop()
			end,
		})

		verifyHarness:case("the four compositions pick their parts and take the strip's width", {
			id = "native_toast_action::native Toast with an action: presentation::the four compositions pick their parts and take the strip's width",
			run = function()
				local cases: { { name: string, spec: { read closeButton: boolean?, read icon: string? } } } = {
					{ name = "message+action", spec = { closeButton = false } },
					{ name = "icon+message+action", spec = { closeButton = false, icon = "status.info" } },
					{ name = "message+action+close", spec = {} },
					{ name = "icon+message+action+close", spec = { icon = "status.info" } },
				}
				for _, case in cases do
					local c = caller()
					c.shown:set(true)
					local w = mount({ { c = c, message = "Saved", spec = case.spec } })
					local row = w.get("Snack", "Frame")
					Verify.expect(`{case.name} icon: {Nodes.find(row, "Icon") ~= nil}`)
						:toBe(`{case.name} icon: {case.spec.icon ~= nil}`)
					Verify.expect(`{case.name} action: {Nodes.find(row, "Action") ~= nil}`)
						:toBe(`{case.name} action: true`)
					Verify.expect(`{case.name} close: {Nodes.find(row, "Close") ~= nil}`)
						:toBe(`{case.name} close: {case.spec.closeButton ~= false}`)
					w.engine.environment.poke(
						Nodes.as(Nodes.find(row, "MessageMeasure"), "TextLabel"),
						"TextBounds",
						Vector2.new(48, 18)
					)
					Verify.expect(`{case.name}: {row.Size.X.Offset}`):toBe(`{case.name}: {math.min(480, 390 - 32)}`)
					local close = Nodes.maybe(Nodes.find(row, "Close"), "TextButton")
					if close then
						Verify.expect(close.Size.Y.Offset >= 44):toBe(true)
					end
					w.stop()
				end
			end,
		})

		verifyHarness:case("long copy wraps and the action moves below it", {
			id = "native_toast_action::native Toast with an action: presentation::long copy wraps and the action moves below it",
			run = function()
				local c = caller()
				c.shown:set(true)
				local w = mount({
					{
						c = c,
						message = "Your garage is full",
						spec = { action = { label = "Open garage", onActivate = noop } },
					},
				})
				local row = w.get("Snack", "Frame")
				local layout = assert(Nodes.as(Nodes.find(row, "Body"), "Frame"):FindFirstChildWhichIsA("UIListLayout"))
				w.engine.environment.poke(
					Nodes.as(Nodes.find(row, "Action"), "TextButton"),
					"AbsoluteSize",
					Vector2.new(100, 44)
				)
				w.engine.environment.poke(
					Nodes.as(Nodes.find(row, "MessageMeasure"), "TextLabel"),
					"TextBounds",
					Vector2.new(120, 18)
				)
				Verify.expect(layout.FillDirection):toBe(w.Enum.FillDirection.Horizontal)
				w.engine.environment.poke(
					Nodes.as(Nodes.find(row, "MessageMeasure"), "TextLabel"),
					"TextBounds",
					Vector2.new(600, 18)
				)
				Verify.expect(layout.FillDirection):toBe(w.Enum.FillDirection.Vertical)
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("native Toast with an action: proposals and reasons", function()
		verifyHarness:case("an action runs once and leaves the row mounted; closing inside it reports action", {
			id = "native_toast_action::native Toast with an action: proposals and reasons::an action runs once and leaves the row mounted; closing inside it reports action",
			run = function()
				local c = caller()
				local runs, closeIt = 0, false
				c.shown:set(true)
				local w = assert(mount({
					{
						c = c,
						spec = {
							action = {
								label = "Undo",
								onActivate = function()
									runs += 1
									if closeIt then
										c.shown:set(false)
									end
								end,
							},
						},
					},
				}))
				Nodes.fire(w.get("Action", "TextButton").Activated)
				Verify.expect(runs):toBe(1)
				Verify.expect((w.rows())):toBe(1)
				Verify.expect(#c.dismissed):toBe(0)
				closeIt = true
				Nodes.fire(Nodes.as(w.find("Action"), "TextButton").Activated)
				Verify.expect(runs):toBe(2)
				Verify.expect(c.dismissed):toEqual({ "action" })
				Verify.expect((w.rows())):toBe(0)
				w.stop()
			end,
		})

		verifyHarness:case("a refused close keeps the same row and reports nothing", {
			id = "native_toast_action::native Toast with an action: proposals and reasons::a refused close keeps the same row and reports nothing",
			run = function()
				local c = caller(false)
				c.shown:set(true)
				local w = mount({ { c = c } })
				local row = w.get("Snack", "Frame")
				Nodes.fire(w.get("Close", "TextButton").Activated)
				Verify.expect(c.changes):toEqual({ false })
				Verify.expect((w.get("Snack", "Frame"))):toBe(row)
				Verify.expect(#c.dismissed):toBe(0)
				w.stop()
			end,
		})

		verifyHarness:case("an accepted timeout retires with reason timeout; nil duration never expires", {
			id = "native_toast_action::native Toast with an action: proposals and reasons::an accepted timeout retires with reason timeout; nil duration never expires",
			run = function()
				local a = caller()
				a.shown:set(true)
				local w = mount({ { c = a, spec = { duration = 3 } } })
				frames(w, 3.3)
				Verify.expect(a.dismissed):toEqual({ "timeout" })
				w.stop()
				local b = caller()
				b.shown:set(true)
				local w2 = mount({ { c = b } })
				frames(w2, 60)
				Verify.expect((w2.rows())):toBe(1)
				Verify.expect(#b.changes):toBe(0)
				w2.stop()
			end,
		})

		verifyHarness:case("hover and focus pause the dwell; queued time never counts", {
			id = "native_toast_action::native Toast with an action: proposals and reasons::hover and focus pause the dwell; queued time never counts",
			run = function()
				local a, b = caller(), caller()
				a.shown:set(true)
				b.shown:set(true)
				local w = mount({ { c = a, spec = { duration = 3 } }, { c = b, spec = { duration = 3 } } })
				frames(w, 0.5)
				local row = w.get("Snack", "Frame")
				w.engine.environment.poke(row, "GuiState", w.Enum.GuiState.Hover)
				frames(w, 5)
				Verify.expect(#a.changes):toBe(0)
				w.engine.environment.poke(row, "GuiState", w.Enum.GuiState.Idle)
				w.gui.SelectedObject = w.get("Close", "TextButton")
				frames(w, 5)
				Verify.expect(#a.changes):toBe(0)
				w.gui.SelectedObject = nil
				frames(w, 2.6)
				Verify.expect(a.dismissed):toEqual({ "timeout" })
				Verify.expect((w.message())):toBe("Message 2")
				frames(w, 2)
				Verify.expect(#b.changes):toBe(0)
				frames(w, 1.1)
				Verify.expect(b.dismissed):toEqual({ "timeout" })
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("native Toast with an action: admission and lifetime", function()
		verifyHarness:case("owner teardown never asks and reports cancel once, like Dialog and Popover", {
			id = "native_toast_action::native Toast with an action: admission and lifetime::owner teardown never asks and reports cancel once, like Dialog and Popover",
			run = function()
				local a = caller()
				a.shown:set(true)
				local w = mount({ { c = a } })
				w.gate:set(false)
				Verify.expect(#a.changes):toBe(0)
				Verify.expect((table.concat(a.dismissed, ","))):toBe("cancel")
				Verify.expect((w.rows())):toBe(0)
				w.stop()
			end,
		})

		verifyHarness:case("a visible row reserves its bottom rectangle, and releases it after it has slid out", {
			id = "native_toast_action::native Toast with an action: admission and lifetime::a visible row reserves its bottom rectangle, and releases it after it has slid out",
			run = function()
				local a = caller()
				a.shown:set(true)
				local w = mount({ { c = a } }, { motionLevel = "normal" })
				local row = w.get("Snack", "Frame")
				w.engine.environment.poke(row, "AbsolutePosition", Vector2.new(16, 844 - 16 - 60))
				w.engine.environment.poke(row, "AbsoluteSize", Vector2.new(358, 60))
				Verify.expect((w.screen:GetAttribute("FacetInsetBottom"))):toBe(76)
				a.shown:set(false)
				Verify.expect((w.get("Snack", "Frame"))):toBe(row)
				Verify.expect((w.screen:GetAttribute("FacetInsetBottom"))):toBe(76)
				frames(w, 0.1)
				Verify.expect((w.get("Snack", "Frame"))):toBe(row)
				frames(w, 0.3)
				Verify.expect((w.find("Snack"))):toBeNil()
				Verify.expect((w.screen:GetAttribute("FacetInsetBottom"))):toBe(0)
				local token = {}
				reservations.set(w.screen, token, "bottom", 700, 60)
				Verify.expect((w.screen:GetAttribute("FacetInsetBottom"))):toBe(844 - 700)
				reservations.clear(w.screen, token)
				Verify.expect((w.screen:GetAttribute("FacetInsetBottom"))):toBe(0)
				w.stop()
			end,
		})

		verifyHarness:case("the row docks above the app's bottom chrome, and its own reservation does not lift it", {
			id = "native_toast_action::native Toast with an action: admission and lifetime::the row docks above the app's bottom chrome, and its own reservation does not lift it",
			run = function()
				local a = caller()
				a.shown:set(true)
				local w = mount({ { c = a } })
				local bar = {}
				reservations.set(w.screen, bar, "bottom", 844 - 60, 60)
				frames(w, 0.1)
				local row = w.get("Snack", "Frame")
				w.engine.environment.poke(row, "AbsolutePosition", Vector2.new(16, 844 - 16 - 60 - 60))
				w.engine.environment.poke(row, "AbsoluteSize", Vector2.new(358, 60))
				frames(w, 0.1)
				Verify.expect(row.Position.Y.Offset):toBe(-16 - 60)
				reservations.clear(w.screen, bar)
				frames(w, 0.1)
				Verify.expect(row.Position.Y.Offset):toBe(-16)
				w.stop()
			end,
		})

		verifyHarness:case("refuses a malformed spec before registering", {
			id = "native_toast_action::native Toast with an action: admission and lifetime::refuses a malformed spec before registering",
			run = function()
				local invalid: { unknown } = {
					{ isPresented = true, message = 4, action = UNDO, closeButton = false },
					{ isPresented = true, message = "m", icon = "", action = UNDO, closeButton = false },
					{ isPresented = true, message = "m", action = { label = "L" }, closeButton = false },
					{ isPresented = true, message = "m", action = UNDO, closeButton = "no" },
					{ isPresented = true, message = "m", action = UNDO },
					{ isPresented = true, message = "m", action = UNDO, closeButton = false, duration = 3 },
					{
						isPresented = true,
						message = "m",
						action = UNDO,
						closeButton = false,
						duration = -1,
						onPresentedChange = noop,
					},
					{ isPresented = true, message = "m", action = UNDO, closeButton = false, priority = 0 / 0 },
					{ isPresented = true, message = "m", action = UNDO, closeButton = false, tone = "x" },
					{ message = "m", closeButton = true },
					{ message = "m", action = UNDO, position = "top" },
					{ message = "m", action = UNDO, onPresentedChange = noop },
					{ message = "m", reading = { duration = -1 } },
					{ message = "m", reading = { duration = math.huge } },
					{ message = "m", reading = { duration = 1, readFloor = 0 / 0 } },
					{ message = "m", reading = { duration = 1 }, duration = 1 },
					{ message = "m", reading = { duration = 1 }, readFloor = 1 },
					{
						message = "m",
						action = UNDO,
						isPresented = true,
						closeButton = false,
						reading = { duration = 1 },
					},
				}
				for index, bad in invalid do
					local ok = pcall(function()
						overlay
							.new(function(UI: FacetControls)
								return UI.Toast(bad :: never)
							end)
							.stop()
					end)
					Verify.expect(`case {index}: {ok}`):toBe(`case {index}: false`)
				end
			end,
		})

		verifyHarness:case("a throwing caller callback is raised, and the row stays consistent", {
			id = "native_toast_action::native Toast with an action: admission and lifetime::a throwing caller callback is raised, and the row stays consistent",
			run = function()
				local shown = Compose.cell(true)
				local w = overlay.new(function(UI: FacetControls)
					return UI.Toast "S1" {
						isPresented = shown,
						message = "Saved",
						action = UNDO,
						onPresentedChange = function(_: boolean): ()
							error("proposal bug")
						end,
					}
				end, { motionLevel = "none" })
				local ok, failure = pcall(function()
					Nodes.fire(w.get("Close", "TextButton").Activated)
				end)
				Verify.expect(ok):toBe(false)
				Verify.expect(string.find(tostring(failure), "proposal bug", 1, true) ~= nil):toBe(true)
				Verify.expect(#w.all("Snack", "GuiObject")):toBe(1)
				shown:set(false)
				Verify.expect(#w.all("Snack", "GuiObject")):toBe(0)
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("native Toast with an action: the schedule under re-entrant callbacks", function()
		verifyHarness:case("callbacks may show and hide other rows during a retirement without a stale entry", {
			id = "native_toast_action::native Toast with an action: the schedule under re-entrant callbacks::callbacks may show and hide other rows during a retirement without a stale entry",
			run = function()
				local a, b, c = caller(), caller(), caller()
				a.onDismiss = function(reason: string)
					table.insert(a.dismissed, reason)
					b.shown:set(false)
					c.shown:set(true)
				end
				a.shown:set(true)
				b.shown:set(true)
				local w =
					assert(mount({ { c = a, message = "a" }, { c = b, message = "b" }, { c = c, message = "c" } }))
				Verify.expect((w.message())):toBe("a")
				Nodes.fire(Nodes.as(w.find("Close"), "TextButton").Activated)
				Verify.expect(a.dismissed):toEqual({ "close" })
				Verify.expect(b.dismissed):toEqual({ "cancel" })
				Verify.expect((w.message())):toBe("c")
				Verify.expect((w.rows())):toBe(1)
				Verify.expect((Nodes.as(w.find("S2"), "Frame"):GetAttribute("ToastQueued"))):toBe(false)
				Verify.expect((Nodes.as(w.find("S3"), "Frame"):GetAttribute("ToastVisible"))):toBe(true)
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("native Toast with an action: focus and input", function()
		verifyHarness:case(
			"arrival never steals focus; Cancel on a focused row returns focus to the content even when refused",
			{
				id = "native_toast_action::native Toast with an action: focus and input::arrival never steals focus; Cancel on a focused row returns focus to the content even when refused",
				run = function()
					local a = caller(false)
					local w = mount({ { c = a } })
					local content = w.get("Content", "TextButton")
					w.gui.SelectedObject = content
					a.shown:set(true)
					Verify.expect(w.gui.SelectedObject):toBe(content)
					w.gui.SelectedObject = w.get("Close", "TextButton")
					Nodes.fire(w.action("ToastCancel").Pressed)
					Verify.expect(a.changes):toEqual({ false })
					Verify.expect(w.gui.SelectedObject):toBe(content)
					Verify.expect((w.rows())):toBe(1)
					w.stop()
				end,
			}
		)

		verifyHarness:case("accepted removal of the focused row puts focus back on the content", {
			id = "native_toast_action::native Toast with an action: focus and input::accepted removal of the focused row puts focus back on the content",
			run = function()
				local a = caller()
				local w = mount({ { c = a } })
				local content = w.get("Content", "TextButton")
				w.gui.SelectedObject = content
				a.shown:set(true)
				w.gui.SelectedObject = w.get("Close", "TextButton")
				Nodes.fire(w.get("Close", "TextButton").Activated)
				Verify.expect((w.rows())):toBe(0)
				Verify.expect(w.gui.SelectedObject):toBe(content)
				w.stop()
			end,
		})

		verifyHarness:case("an owner teardown of the focused row puts focus back on the content", {
			id = "native_toast_action::native Toast with an action: focus and input::an owner teardown of the focused row puts focus back on the content",
			run = function()
				local a = caller()
				local w = mount({ { c = a } })
				local content = w.get("Content", "TextButton")
				w.gui.SelectedObject = content
				a.shown:set(true)
				w.gui.SelectedObject = w.get("Action", "TextButton")
				w.gate:set(false)
				Verify.expect((w.rows())):toBe(0)
				Verify.expect(w.gui.SelectedObject):toBe(content)
				w.stop()
			end,
		})

		verifyHarness:case("one Down from the control that raised the row reaches it, and the link goes with the row", {
			id = "native_toast_action::native Toast with an action: focus and input::one Down from the control that raised the row reaches it, and the link goes with the row",
			run = function()
				local a = caller()
				local w = mount({ { c = a } })
				local content = w.get("Content", "TextButton")
				w.gui.SelectedObject = content
				a.shown:set(true)
				local undo = w.get("Action", "TextButton")
				Verify.expect(undo ~= nil):toBe(true)
				Verify.expect(content.NextSelectionDown):toBe(undo)
				a.shown:set(false)
				frames(w, 1)
				Verify.expect(content.NextSelectionDown):toBe(nil)
				w.stop()
			end,
		})

		verifyHarness:case("the Down link from the raiser goes away once the selection moves on", {
			id = "native_toast_action::native Toast with an action: focus and input::the Down link from the raiser goes away once the selection moves on",
			run = function()
				local a = caller()
				local w = mount({ { c = a } })
				local content = w.get("Content", "TextButton")
				w.gui.SelectedObject = content
				a.shown:set(true)
				Verify.expect(content.NextSelectionDown):toBe(w.get("Action", "TextButton"))
				w.gui.SelectedObject = w.get("Action", "TextButton")
				Verify.expect(content.NextSelectionDown):toBe(w.get("Action", "TextButton"))
				local page = w.get("Page", "Frame")
				page.Selectable = true
				w.gui.SelectedObject = page
				Verify.expect(content.NextSelectionDown):toBe(nil)
				Verify.expect((w.rows())):toBe(1)
				w.stop()
			end,
		})

		verifyHarness:case("a pointer press on Close leaves no click-eating catcher behind", {
			id = "native_toast_action::native Toast with an action: focus and input::a pointer press on Close leaves no click-eating catcher behind",
			run = function()
				local a = caller()
				a.shown:set(true)
				local w = mount({ { c = a } })
				Nodes.fire(w.get("Close", "TextButton").Activated)
				Verify.expect((w.find("Scrim"))):toBeNil()
				Verify.expect((w.find("ModalBack"))):toBeNil()
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("native Toast with an action: without a binding", function()
		verifyHarness:case("the action runs and retires it; Close retires it; no duration never expires", {
			id = "native_toast_action::native Toast with an action: without a binding::the action runs and retires it; Close retires it; no duration never expires",
			run = function()
				local runs, reasons = 0, {}
				local shown = Compose.cell(true)
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame {
						Compose.show(shown, function()
							return Host.Frame {
								UI.Toast "A" {
									message = "Kart sold",
									action = {
										label = "Undo",
										onActivate = function()
											runs += 1
										end,
									},
									onDismiss = function(
										reason: "action" | "cancel" | "capacity" | "close" | "manual" | "preempt" | "supersede" | "timeout"
									)
										table.insert(reasons, reason)
									end,
								},
								UI.Toast "B" {
									message = "Saved",
									action = UNDO,
									onDismiss = function(
										reason: "action" | "cancel" | "capacity" | "close" | "manual" | "preempt" | "supersede" | "timeout"
									)
										table.insert(reasons, reason)
									end,
								},
							}
						end),
					}
				end, { motionLevel = "none" })
				frames(w, 30)
				Verify.expect((w.get("A", "Frame"):GetAttribute("ToastVisible"))):toBe(true)
				Verify.expect((w.get("B", "Frame"):GetAttribute("ToastQueued"))):toBe(true)
				Nodes.fire(w.get("Action", "TextButton").Activated)
				Verify.expect(runs):toBe(1)
				Verify.expect((w.get("B", "Frame"):GetAttribute("ToastVisible"))):toBe(true)
				Nodes.fire(w.get("Close", "TextButton").Activated)
				Verify.expect((table.concat(reasons, ","))):toBe("action,close")
				Verify.expect(#w.all("Snack", "GuiObject")):toBe(0)
				w.stop()
			end,
		})
	end)
end
