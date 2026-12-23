--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)

	local expect = Verify.expect

	local Facet = require("../src")
	type Use = Facet.Use
	local Facet = require("../src")
	local toast_schedule = require("../src/ui/toast_schedule")
	local Compose = require("../src/vendor/compose/src/core")
	local overlay = require("./lib/overlay_world")
	local reservations = require("../src/ui/reservations")
	local Vector2 = require("./lib/native_engine").types.Vector2

	type ScheduleOptions = toast_schedule.Options
	type ScheduleEntry = toast_schedule.Entry
	type Fixture = {
		schedule: toast_schedule.Schedule,
		advance: (seconds: number) -> (),
		events: { { id: number, key: string?, reason: string } },
		keys: () -> string,
	}

	local function fixture(opts: ScheduleOptions?): Fixture
		local now = 0
		local events: { { id: number, key: string?, reason: string } } = {}
		local options: ScheduleOptions = opts or {}
		options.now = function()
			return now
		end
		options.onDismiss = function(entry: ScheduleEntry, reason: string)
			table.insert(events, { id = entry.id, key = entry.key, reason = reason })
		end
		local schedule = toast_schedule.new<<unknown, string>>(options)
		return {
			schedule = schedule,
			events = events,
			advance = function(seconds: number)
				now += seconds
				schedule.update()
			end,
			keys = function(): string
				local out: { string } = {}
				for _, entry in schedule.visible() do
					table.insert(out, tostring(entry.data))
				end
				return table.concat(out, ",")
			end,
		}
	end

	verifyHarness:suite("toast schedule: showing, queueing and timing out", function()
		verifyHarness:case("shows up to maxVisible and queues the rest, newest last", {
			id = "native_toast_schedule::toast schedule: showing, queueing and timing out::shows up to maxVisible and queues the rest, newest last",
			run = function()
				local f = fixture()
				for i = 1, 5 do
					f.schedule.push({ data = `t{i}` })
				end
				expect((f.keys())):toBe("t1,t2,t3")
				expect(f.schedule.counts().queued):toBe(2)
			end,
		})

		verifyHarness:case("a toast times out after its duration and the queue promotes in that frame", {
			id = "native_toast_schedule::toast schedule: showing, queueing and timing out::a toast times out after its duration and the queue promotes in that frame",
			run = function()
				local f = fixture()
				f.schedule.push({ data = "a", duration = 2 })
				f.schedule.push({ data = "b", duration = 2 })
				f.schedule.push({ data = "c", duration = 2 })
				f.schedule.push({ data = "d", duration = 2 })
				expect((f.keys())):toBe("a,b,c")
				f.advance(1.9)
				expect((f.keys())):toBe("a,b,c")
				f.advance(0.2)
				expect((f.keys())):toBe("d")
				expect(#f.events):toBe(3)
				expect(f.events[1].reason):toBe("timeout")
			end,
		})

		verifyHarness:case("durations and read floors are per-toast, not global", {
			id = "native_toast_schedule::toast schedule: showing, queueing and timing out::durations and read floors are per-toast, not global",
			run = function()
				local f = fixture()
				f.schedule.push({ data = "short", duration = 1 })
				f.schedule.push({ data = "long", duration = 6 })
				f.advance(1.5)
				expect((f.keys())):toBe("long")
			end,
		})
	end)

	verifyHarness:suite("toast schedule: priority", function()
		verifyHarness:case("renewal preserves queued order and restarts the visible replacement floor", function()
			local f = fixture({ maxVisible = 1 })
			local a = f.schedule.push({ data = "a", duration = 10, readFloor = 2, key = "same" })
			local b = f.schedule.push({ data = "b", duration = 1 })
			f.advance(1.9)
			expect(f.schedule.renew(a, 10, 2)):toBe(true)
			expect(f.schedule.renew(b, 3, 0)):toBe(true)
			f.schedule.push({ data = "replacement", key = "same", duration = 1 })
			f.advance(1.9)
			expect(f.keys()):toBe("a")
			f.advance(0.2)
			expect(f.keys()):toBe("b")
			expect(f.events[1].reason):toBe("supersede")
			expect(f.schedule.renew(a, 10, 2)):toBe(false)
			f.advance(2.9)
			expect(f.keys()):toBe("b")
			f.advance(0.2)
			expect(f.keys()):toBe("replacement")
		end)

		verifyHarness:case("a renewed period cancels other proposals from the old period", function()
			local now = 0
			local requests: { string } = {}
			local schedule: toast_schedule.Schedule<string, string>
			schedule = toast_schedule.new<<string, string>>({
				maxVisible = 1,
				now = function()
					return now
				end,
				onPropose = function(entry, reason)
					table.insert(requests, reason)
					schedule.renew(entry.id, 2, 2)
				end,
			})
			schedule.push({ data = "a", key = "same", duration = 2, readFloor = 2, held = true })
			schedule.push({ data = "b", key = "same" })
			now = 2
			schedule.update()
			expect(requests):toEqual({ "timeout" })
			now = 3.9
			schedule.update()
			expect(#requests):toBe(1)
			now = 4
			schedule.update()
			expect(requests):toEqual({ "timeout", "timeout" })
		end)

		verifyHarness:case("a more urgent toast NEVER truncates a showing toast's read floor", {
			id = "native_toast_schedule::toast schedule: priority::a more urgent toast NEVER truncates a showing toast's read floor",
			run = function()
				local f = fixture({ maxVisible = 1 })
				f.schedule.push({ data = "reading", duration = 10, readFloor = 1.5 })
				f.schedule.push({ data = "urgent", priority = 10 })

				f.advance(1.4)
				expect((f.keys())):toBe("reading")
				expect(#f.events):toBe(0)

				f.advance(0.2)
				expect((f.keys())):toBe("urgent")
				expect(#f.events):toBe(1)
				expect(f.events[1].reason):toBe("preempt")
			end,
		})

		verifyHarness:case("preemption takes the WEAKEST showing toast, not the oldest", {
			id = "native_toast_schedule::toast schedule: priority::preemption takes the WEAKEST showing toast, not the oldest",
			run = function()
				local f = fixture({ maxVisible = 2 })
				f.schedule.push({ data = "important", priority = 5, duration = 10 })
				f.schedule.push({ data = "trivial", priority = 0, duration = 10 })
				f.schedule.push({ data = "urgent", priority = 9 })
				f.advance(3)
				expect((f.keys())):toBe("important,urgent")
			end,
		})

		verifyHarness:case("a queued toast no more urgent than the weakest showing one just waits", {
			id = "native_toast_schedule::toast schedule: priority::a queued toast no more urgent than the weakest showing one just waits",
			run = function()
				local f = fixture({ maxVisible = 1 })
				f.schedule.push({ data = "showing", priority = 5, duration = 10 })
				f.schedule.push({ data = "same", priority = 5 })
				f.advance(5)
				expect((f.keys())):toBe("showing")
				expect(#f.events):toBe(0)
			end,
		})
	end)

	verifyHarness:suite("toast schedule: supersede and capacity", function()
		verifyHarness:case("a same-key toast replaces a SHOWING one only once its floor is met", {
			id = "native_toast_schedule::toast schedule: supersede and capacity::a same-key toast replaces a SHOWING one only once its floor is met",
			run = function()
				local f = fixture({ maxVisible = 3 })
				f.schedule.push({ data = "lap 1", key = "lap", duration = 10, readFloor = 1.5 })
				f.schedule.push({ data = "lap 2", key = "lap", duration = 10 })
				expect((f.keys())):toBe("lap 1")
				f.advance(1.0)
				expect((f.keys())):toBe("lap 1")
				f.advance(0.6)
				expect((f.keys())):toBe("lap 2")
				expect(f.events[1].reason):toBe("supersede")
			end,
		})

		verifyHarness:case("a SHOWING toast is never dropped for capacity", {
			id = "native_toast_schedule::toast schedule: supersede and capacity::a SHOWING toast is never dropped for capacity",
			run = function()
				local f = fixture({ maxVisible = 2, queueCap = 1 })
				f.schedule.push({ data = "a", duration = 10 })
				f.schedule.push({ data = "b", duration = 10 })
				for i = 1, 6 do
					f.schedule.push({ data = `flood{i}`, priority = -1 })
				end
				expect((f.keys())):toBe("a,b")
				for _, event in f.events do
					expect(event.reason):toBe("capacity")
				end
			end,
		})
	end)

	verifyHarness:suite("toast schedule: held entries propose instead of retiring", function()
		verifyHarness:case("a held entry asks once per reason and stays until dismissed", {
			id = "native_toast_schedule::toast schedule: held entries propose instead of retiring::a held entry asks once per reason and stays until dismissed",
			run = function()
				local asked: { string } = {}
				local f = fixture({
					maxVisible = 1,
					onPropose = function(entry: ScheduleEntry, reason: string)
						table.insert(asked, `{entry.data}:{reason}`)
					end,
				})
				f.schedule.push({ data = "held", duration = 2, held = true })
				f.advance(2.1)
				f.advance(5)
				expect((table.concat(asked, ","))):toBe("held:timeout")
				expect((f.keys())):toBe("held")
				f.schedule.push({ data = "urgent", priority = 5 })
				f.advance(1)
				expect((table.concat(asked, ","))):toBe("held:timeout,held:preempt")
				expect((f.keys())):toBe("held")
				f.schedule.dismiss(1, "action")
				expect((f.keys())):toBe("urgent")
				expect(f.events[1].reason):toBe("action")
			end,
		})

		verifyHarness:case("a queue cap below one still lets a toast show", {
			id = "native_toast_schedule::toast schedule: held entries propose instead of retiring::a queue cap below one still lets a toast show",
			run = function()
				local f = fixture({ queueCap = 0 })
				f.schedule.push({ data = "only" })
				expect((f.keys())):toBe("only")
			end,
		})

		verifyHarness:case("an infinite duration never times out", {
			id = "native_toast_schedule::toast schedule: held entries propose instead of retiring::an infinite duration never times out",
			run = function()
				local f = fixture()
				f.schedule.push({ data = "sticky", duration = math.huge })
				f.advance(1e6)
				expect((f.keys())):toBe("sticky")
			end,
		})
	end)

	verifyHarness:suite("toast schedule: explicit dismissal", function()
		verifyHarness:case("dismiss retires a showing toast and promotes the queue in the same call", {
			id = "native_toast_schedule::toast schedule: explicit dismissal::dismiss retires a showing toast and promotes the queue in the same call",
			run = function()
				local f = fixture({ maxVisible = 1 })
				local id = f.schedule.push({ data = "a", duration = 10 })
				f.schedule.push({ data = "b", duration = 10 })
				expect((f.schedule.dismiss(id))):toBe(true)
				expect((f.keys())):toBe("b")
				expect(f.events[1].reason):toBe("manual")
			end,
		})
	end)

	type Toasts = { world: overlay.World, shown: { Compose.Value<boolean> }, reasons: { string } }

	local function toasts(specs: { Facet.ToastSpec }, options: ControlOptions?): Toasts
		local reasons: { string } = {}
		local shown: { Compose.Value<boolean> } = {}
		for index, spec in specs do
			shown[index] = Compose.cell(true)
			Nodes.merge(spec, {
				onDismiss = function(reason: string)
					table.insert(reasons, `{spec.message or "content"}:{reason}`)
				end,
			})
		end
		local world = overlay.new(function(UI: FacetControls, Host: RobloxHost)
			local children: { Facet.Child } = { UI.Button "Under" { label = "Under" } }
			for index, spec in specs do
				table.insert(
					children,
					Compose.show(function(use: Use)
						return use(shown[index])
					end, function()
						return UI.Toast(spec, `T{index}`)
					end)
				)
			end
			return Host.Frame { Name = "S", table.unpack(children) }
		end, options or { motionLevel = "none" })
		return { world = world, shown = shown, reasons = reasons }
	end

	local function slotOrder(row: Instance): number
		local slot = row:FindFirstAncestor("ToastSlot")
		assert(slot and slot:IsA("GuiObject"))
		return slot.LayoutOrder
	end

	local function rows(world: overlay.World): { GuiObject }
		local out = world.all("ToastRow", "GuiObject")
		table.sort(out, function(a: Instance, b: Instance)
			return slotOrder(a) < slotOrder(b)
		end)
		return out
	end

	local function messages(world: overlay.World): string
		local out = {}
		for _, row in rows(world) do
			table.insert(out, Nodes.as(Nodes.find(row, "Message"), "TextLabel").Text)
		end
		return table.concat(out, ",")
	end

	verifyHarness:suite("UI.Toast: presentation", function()
		verifyHarness:case("is input-transparent and never takes the selection", {
			id = "native_toast_schedule::UI.Toast: presentation::is input-transparent and never takes the selection",
			run = function()
				local f = toasts({ { message = "Saved" } })
				local under = f.world.get("Under", "TextButton")
				f.world.gui.SelectedObject = under
				f.world.advance(0.1)
				local row = rows(f.world)[1]
				expect(row.Interactable):toBe(false)
				expect(row.Active):toBe(false)
				for _, node in row:GetDescendants() do
					if node:IsA("GuiObject") then
						expect(node.Selectable):toBe(false)
					end
					expect((node:IsA("InputContext"))):toBe(false)
				end
				expect(f.world.gui.SelectedObject):toBe(under)
				expect(row.ZIndex > 1 and row.ZIndex < 100):toBe(true)
				f.world.stop()
			end,
		})

		verifyHarness:case("stacks down from the top edge and the survivors close a vacated slot", {
			id = "native_toast_schedule::UI.Toast: presentation::stacks down from the top edge and the survivors close a vacated slot",
			run = function()
				local f = toasts({ { message = "a", duration = 10 }, { message = "b", duration = 10 } })
				f.world.advance(0.1)
				local list = rows(f.world)
				for _, row in list do
					f.world.engine.environment.poke(row, "AbsoluteSize", Vector2.new(300, 40))
				end
				f.world.advance(0.1)
				list = rows(f.world)
				expect(list[1].AnchorPoint.Y):toBe(0)
				local stack = assert(list[1]:FindFirstAncestor("ToastStack"))
				local layout = assert(stack:FindFirstChildWhichIsA("UIListLayout"))
				expect(stack.Name):toBe("ToastStack")
				expect(list[2]:FindFirstAncestor("ToastStack")):toBe(stack)
				expect(layout.FillDirection):toBe(f.world.Enum.FillDirection.Vertical)
				expect(layout.Padding.Offset):toBe(8)
				expect(slotOrder(list[1])):toBe(1)
				expect(slotOrder(list[2])):toBe(2)
				expect(assert(stack:FindFirstChildWhichIsA("UIPadding")).PaddingTop.Offset):toBe(8)
				f.shown[1]:set(false)
				f.world.advance(0.3)
				expect((messages(f.world))):toBe("b")
				expect(slotOrder(rows(f.world)[1])):toBe(1)
				expect(#stack:GetChildren()):toBe(3)
				expect(f.reasons[1]):toBe("a:manual")
				f.world.stop()
			end,
		})

		verifyHarness:case("docks clear of the app's reserved chrome on its edge, in its own or a sibling ScreenGui", {
			id = "native_toast_schedule::UI.Toast: presentation::docks clear of the app's reserved chrome on its edge, in its own or a sibling ScreenGui",
			run = function()
				local f = toasts({ { message = "a", position = "bottom" }, { message = "b" } })
				f.world.advance(0.1)
				local other = f.world.engine.new("ScreenGui")
				other.Parent = f.world.screen.Parent
				f.world.engine.environment.poke(other, "AbsoluteSize", Vector2.new(800, 600))
				local bar, notice = {}, {}
				reservations.set(other, bar, "bottom", 540, 60)
				reservations.set(f.world.screen, notice, "top", 0, 30)
				f.world.advance(0.1)
				local function offsets(): string
					local out = {}
					for _, row in rows(f.world) do
						local stack = assert(row:FindFirstAncestor("ToastStack"))
						local padding = assert(stack:FindFirstChildWhichIsA("UIPadding"))
						local bottom = assert(stack:FindFirstChildWhichIsA("UIListLayout")).VerticalAlignment
							== f.world.Enum.VerticalAlignment.Bottom
						local offset = if bottom then -padding.PaddingBottom.Offset else padding.PaddingTop.Offset
						table.insert(out, `{Nodes.as(Nodes.find(row, "Message"), "TextLabel").Text}:{offset}`)
					end
					table.sort(out)
					return table.concat(out, " ")
				end
				expect((offsets())):toBe("a:-68 b:38")
				other.Enabled = false
				f.world.advance(0.1)
				expect((offsets())):toBe("a:-8 b:38")
				other.Enabled = true
				reservations.clear(other, bar)
				reservations.clear(f.world.screen, notice)
				f.world.advance(0.1)
				expect((offsets())):toBe("a:-8 b:8")
				f.world.stop()
			end,
		})

		verifyHarness:case("a TabView bottom bar reserves its band on its layer, and a top bar does not", {
			id = "native_toast_schedule::UI.Toast: presentation::a TabView bottom bar reserves its band on its layer, and a top bar does not",
			run = function()
				local cases: { { placement: "bottomBar" | "topBar", height: number } } =
					{ { placement = "bottomBar", height = 44 }, { placement = "topBar", height = 0 } }
				for _, case in cases do
					local world = overlay.new(function(UI: FacetControls, Host: RobloxHost)
						local tabs: { Facet.Tab } = {}
						for _, id in { "home", "feed" } do
							table.insert(tabs, {
								id = id,
								label = id,
								content = function(): Instance
									return Host.Frame { Name = "Page-" .. id }
								end,
							})
						end
						return UI.TabView {
							selection = Compose.cell("home"),
							placement = case.placement,
							tabs = tabs,
						}
					end, { motionLevel = "none" })
					local bar = world.get("Tabs", "ScrollingFrame")
					world.engine.environment.poke(
						bar,
						"AbsolutePosition",
						Vector2.new(0, if case.height > 0 then 556 else 0)
					)
					world.engine.environment.poke(bar, "AbsoluteSize", Vector2.new(800, 44))
					expect(`{case.placement}: {world.screen:GetAttribute("FacetInsetBottom") or 0}`):toBe(
						`{case.placement}: {case.height}`
					)
					world.stop()
					expect(`{case.placement} after: {world.screen:GetAttribute("FacetInsetBottom") or 0}`):toBe(
						`{case.placement} after: 0`
					)
				end
			end,
		})

		verifyHarness:case("a passive toast with no width hugs its text", {
			id = "native_toast_schedule::UI.Toast: presentation::a passive toast with no width hugs its text",
			run = function()
				local f = toasts({ { message = "a" } }, { motionLevel = "none" })
				f.world.advance(0.1)
				local list = rows(f.world)
				expect(Nodes.as(Nodes.find(list[1], "WidthCap"), "UISizeConstraint").MaxSize.X):toBe(560)
			end,
		})

		verifyHarness:case("fill spans the layer less the margins; hug fits the text, centred, up to 560", {
			id = "native_toast_schedule::UI.Toast: presentation::fill spans the layer less the margins; hug fits the text, centred, up to 560",
			run = function()
				local f = toasts(
					{ { message = "a", width = "fill" :: "fill" }, { message = "b", width = "hug" :: "hug" } },
					{ motionLevel = "none" }
				)
				f.world.advance(0.1)
				local list = rows(f.world)
				expect(Nodes.find(list[1], "WidthCap")):toBe(nil)
				expect(list[1].Size.X.Scale):toBe(1)
				expect(Nodes.as(list[1]:FindFirstAncestor("ToastStack"), "Frame").Size.X.Offset):toBe(-32)
				expect(assert(assert(list[1].Parent):FindFirstChildWhichIsA("UIListLayout")).HorizontalAlignment):toBe(
					f.world.Enum.HorizontalAlignment.Center
				)
				expect(list[2].AutomaticSize):toBe(f.world.Enum.AutomaticSize.Y)
				expect(list[2].Size.X.Scale):toBe(1)
				expect(Nodes.as(Nodes.find(list[2], "WidthCap"), "UISizeConstraint").MaxSize.X):toBe(560)
				local message = Nodes.as(Nodes.find(list[2], "Message"), "TextLabel")
				expect(message.AutomaticSize):toBe(f.world.Enum.AutomaticSize.Y)
				expect(Nodes.find(list[2], "MessageMeasure")):toBe(nil)
				f.world.engine.environment.poke(message, "TextBounds", Vector2.new(100, 16))
				expect(list[2].Size.X.Offset):toBe(0)
				f.world.engine.environment.poke(message, "TextBounds", Vector2.new(2000, 16))
				expect(list[2].Size.X.Offset):toBe(0)
				f.world.stop()
			end,
		})

		verifyHarness:case("fits the overlay that receives it and follows its resized width", {
			id = "native_toast_schedule::UI.Toast: presentation::fits the overlay that receives it and follows its resized width",
			run = function()
				local mounted: Frame? = nil
				local w = overlay.new(function(_, Host: RobloxHost, engine, _, runtime)
					local panel = Host.Frame "Presentation" {}
					mounted = panel
					local UI = require("../src/ui")(Compose, runtime, {
						types = engine.types,
						overlayParent = panel,
						motionLevel = "none",
					})
					return Host.Frame { panel, UI.Toast { message = "Ready" } }
				end)
				local presentation = assert(mounted)
				w.engine.environment.poke(presentation, "AbsoluteSize", Vector2.new(390, 720))
				w.advance(0.1)
				local row = w.get("ToastRow", "Frame")
				expect((row:IsDescendantOf(presentation))):toBe(true)
				expect(row.Size.X.Scale):toBe(1)
				expect(Nodes.as(row:FindFirstAncestor("ToastStack"), "Frame").Size.X.Scale):toBe(1)
				expect(Nodes.as(row:FindFirstAncestor("ToastStack"), "Frame").Size.X.Offset):toBe(-32)
				w.engine.environment.poke(presentation, "AbsoluteSize", Vector2.new(280, 720))
				w.advance(0.1)
				expect(row.Size.X.Scale):toBe(1)
				expect(Nodes.as(row:FindFirstAncestor("ToastStack"), "Frame").Size.X.Offset):toBe(-32)
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("app.presentToast", function()
		local engineLib = require("./lib/native_engine")
		verifyHarness:case("renews controlled reading in place across pauses and motion preferences", function()
			local levels: { "normal" | "limited" | "none" } = { "normal", "limited", "none" }
			for _, level in levels do
				local engine = engineLib.new()
				local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
				local target = engine.new("PlayerGui")
				local paused = Compose.cell(false)
				local app = Facet.app({
					runtime = runtime,
					types = engine.types,
					parent = target,
					motionLevel = level,
					toastMaxVisible = 1,
					toastPaused = paused,
				})
				local reading = Compose.cell<<Facet.ToastReading>>({ duration = 2 })
				local shown = Compose.cell(true)
				local page = Compose.cell(1)
				local proposals, builds, cleaned = 0, 0, 0
				local reasons: { string } = {}
				local order: { string } = {}
				app.presentToast(function(UI: FacetControls)
					builds += 1
					table.insert(order, "a")
					Compose.cleanup(function()
						cleaned += 1
					end)
					return UI.Text {
						text = function(use: Use)
							return `Page {use(page)}`
						end,
					}
				end, {
					reading = reading,
					isPresented = shown,
					onPresentedChange = function(value, reason)
						expect(reason):toBe("timeout")
						proposals += 1
						if proposals == 1 then
							page:set(2)
							reading:set({ duration = 2 })
						else
							shown:set(value)
						end
					end,
					onDismiss = function(reason)
						table.insert(reasons, reason)
					end,
				})
				app.presentToast(function(UI: FacetControls)
					table.insert(order, "b")
					return UI.Text { text = "Next event" }
				end, { duration = 2 })
				engine.heartbeat:Fire(1.8)
				local row = Nodes.find(target, "ToastRow")
				paused:set(true)
				reading:set({ duration = 2 })
				engine.heartbeat:Fire(20)
				expect(proposals):toBe(0)
				paused:set(false)
				engine.heartbeat:Fire(1.8)
				reading:set(reading:peek())
				expect(proposals):toBe(0)
				engine.heartbeat:Fire(0.3)
				expect(proposals):toBe(1)
				expect(page:peek()):toBe(2)
				expect(Nodes.find(target, "ToastRow")):toBe(row)
				expect(builds):toBe(1)
				expect(order):toEqual({ "a" })
				paused:set(true)
				engine.heartbeat:Fire(20)
				expect(proposals):toBe(1)
				paused:set(false)
				engine.heartbeat:Fire(1.8)
				expect(proposals):toBe(1)
				engine.heartbeat:Fire(0.3)
				expect(proposals):toBe(2)
				expect(reasons):toEqual({ "timeout" })
				expect(order):toEqual({ "a", "b" })
				engine.heartbeat:Fire(1)
				expect(cleaned):toBe(1)
				reading:set({ duration = 20 })
				expect(builds):toBe(1)
				app.dispose()
				runtime:dispose()
			end
		end)

		verifyHarness:case("renews queued reading and initial content without aging or rebuilding", function()
			local engine = engineLib.new()
			local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
			local target = engine.new("PlayerGui")
			local app = Facet.app({
				runtime = runtime,
				types = engine.types,
				parent = target,
				motionLevel = "none",
				toastMaxVisible = 1,
			})
			local first = app.presentToast(function(UI: FacetControls)
				return UI.Text { text = "First" }
			end, { duration = 20 })
			local reading = Compose.cell<<Facet.ToastReading>>({ duration = 1 })
			local built, cleaned = 0, 0
			local reasons: { string } = {}
			local nextToast = app.presentToast(function(UI: FacetControls)
				built += 1
				reading:set({ duration = 3 })
				Compose.cleanup(function()
					cleaned += 1
				end)
				return UI.Text { text = "Second" }
			end, {
				reading = reading,
				onDismiss = function(reason)
					table.insert(reasons, reason)
				end,
			})
			reading:set({ duration = 2 })
			engine.heartbeat:Fire(10)
			expect(built):toBe(0)
			first.dismiss()
			expect(built):toBe(1)
			engine.heartbeat:Fire(2.9)
			expect(cleaned):toBe(0)
			engine.heartbeat:Fire(0.2)
			expect(reasons):toEqual({ "timeout" })
			expect(cleaned):toBe(1)
			expect(nextToast.dismiss()):toBe(false)
			reading:set({ duration = 3 })
			expect(built):toBe(1)
			app.dispose()
			runtime:dispose()
		end)
		verifyHarness:case("honors finite and unbounded passive queue capacity through pause and drain", {
			id = "native_toast_schedule::app.presentToast::honors finite and unbounded passive queue capacity through pause and drain",
			run = function()
				for _, capacity in { 12, math.huge } do
					local engine = engineLib.new()
					local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
					local target = engine.new("PlayerGui")
					local paused = Compose.cell(true)
					local app = Facet.app({
						runtime = runtime,
						types = engine.types,
						parent = target,
						motionLevel = "none",
						toastMaxVisible = 1,
						toastQueueCapacity = capacity,
						toastPaused = paused,
					})
					local built: { number } = {}
					local timedOut, dropped, active = 0, 0, 0
					for index = 1, 18 do
						app.presentToast(function(UI: FacetControls)
							table.insert(built, index)
							active += 1
							Compose.cleanup(function()
								active -= 1
							end)
							return UI.Text { text = `Notice {index}` }
						end, {
							duration = 4,
							onDismiss = function(reason)
								if reason == "capacity" then
									dropped += 1
								elseif reason == "timeout" then
									timedOut += 1
								end
							end,
						})
					end
					local retained = math.min(18, capacity + 1)
					expect(dropped):toBe(18 - retained)
					engine.heartbeat:Fire(20)
					expect(built):toEqual({ 1 })
					expect(timedOut):toBe(0)
					paused:set(false)
					for index = 1, retained do
						expect(built[index]):toBe(index)
						expect(active):toBe(1)
						engine.heartbeat:Fire(4)
					end
					expect(#built):toBe(retained)
					expect(timedOut):toBe(retained)
					expect(active):toBe(0)
					app.dispose()
					runtime:dispose()
				end
			end,
		})
		verifyHarness:case("keeps custom-host rows inside their slots throughout entrance and exit", {
			id = "native_toast_schedule::app.presentToast::keeps custom-host rows inside their slots throughout entrance and exit",
			run = function()
				local edges: { "top" | "bottom" } = { "top", "bottom" }
				for _, edge in edges do
					local engine = engineLib.new()
					local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
					local target = engine.new("PlayerGui")
					local panel = engine.new("Frame")
					panel.Parent = target
					engine.environment.poke(panel, "AbsoluteSize", Vector2.new(360, 180))
					local app = Facet.app({
						runtime = runtime,
						types = engine.types,
						parent = target,
						motionLevel = "normal",
						toastParent = panel,
					})
					local presented = Compose.cell(true)
					app.mount(function()
						return app.UI.Toast {
							message = "Saved",
							position = edge,
							isPresented = presented,
							onPresentedChange = function(value: boolean)
								presented:set(value)
							end,
						}
					end)
					local samples = 0
					local function advance()
						for _ = 1, 30 do
							engine.heartbeat:Fire(1 / 60)
							for _, lane in Nodes.all(panel, "ToastLane", "Frame") do
								expect(lane.AnchorPoint):toBe(engine.types.Vector2.zero)
								expect(lane.Position):toBe(engine.types.UDim2.fromOffset(0, 0))
								samples += 1
							end
						end
					end
					advance()
					expect(samples):toBe(30)
					presented:set(false)
					advance()
					expect(samples > 30):toBe(true)
					expect(#Nodes.all(panel, "ToastRow", "GuiObject")):toBe(0)
					app.dispose()
					runtime:dispose()
				end
			end,
		})
		verifyHarness:case("waits for its passive host and preserves queued reading time while paused", {
			id = "native_toast_schedule::app.presentToast::waits for its passive host and preserves queued reading time while paused",
			run = function()
				local engine = engineLib.new()
				local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
				local target = engine.new("PlayerGui")
				local destination = Compose.cell<<GuiBase2d?>>(nil)
				local paused = Compose.cell(false)
				local app = Facet.app({
					runtime = runtime,
					types = engine.types,
					parent = target,
					motionLevel = "none",
					toastParent = destination,
					toastMaxVisible = 1,
					toastPaused = paused,
				})
				local built: { number } = {}
				local retired: { number } = {}
				local active = 0
				for index = 1, 3 do
					app.presentToast(function(UI: FacetControls)
						expect(UI):toBe(app.UI)
						table.insert(built, index)
						active += 1
						Compose.cleanup(function()
							active -= 1
						end)
						return UI.Text { text = `Notice {index}` }
					end, {
						duration = 4,
						onDismiss = function()
							table.insert(retired, index)
						end,
					})
				end
				engine.heartbeat:Fire(20)
				expect(#built):toBe(0)
				expect(#retired):toBe(0)
				local host: Frame? = nil
				app.mount(function()
					local Host = Facet.host(runtime)
					host = Host.Frame "NoticeHost" {}
					return assert(host)
				end)
				local panel = assert(host)
				engine.environment.poke(
					Nodes.as(Nodes.find(target, "NoticeHost"), "Frame"),
					"AbsoluteSize",
					Vector2.new(360, 180)
				)
				destination:set(panel)
				engine.heartbeat:Fire(0.1)
				expect(built):toEqual({ 1 })
				expect(active):toBe(1)
				expect(#Nodes.all(panel, "ToastRow", "Frame")):toBe(1)
				paused:set(true)
				engine.heartbeat:Fire(20)
				expect(built):toEqual({ 1 })
				expect(#retired):toBe(0)
				paused:set(false)
				engine.heartbeat:Fire(4)
				expect(built):toEqual({ 1, 2 })
				expect(retired):toEqual({ 1 })
				expect(active):toBe(1)
				engine.heartbeat:Fire(4)
				expect(built):toEqual({ 1, 2, 3 })
				expect(retired):toEqual({ 1, 2 })
				engine.heartbeat:Fire(4)
				expect(retired):toEqual({ 1, 2, 3 })
				expect(active):toBe(0)
				app.dispose()
				runtime:dispose()
			end,
		})
		verifyHarness:case("parents imperative passive toasts to their edge stack", {
			id = "native_toast_schedule::app.presentToast::parents imperative passive toasts to their edge stack",
			run = function()
				local engine = engineLib.new()
				local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
				local target = engine.new("PlayerGui")
				local app =
					Facet.app({ runtime = runtime, types = engine.types, parent = target, motionLevel = "none" })
				local live = 0
				local edges: { "top" | "bottom" } = { "top", "bottom" }
				for _, edge in edges do
					for index = 1, 2 do
						app.presentToast(function(UI: FacetControls)
							live += 1
							Compose.cleanup(function()
								live -= 1
							end)
							return UI.Text { text = `{edge} {index}` }
						end, { position = edge, width = "hug", duration = 20 })
					end
				end
				expect(live):toBe(4)
				local slots = Nodes.all(target, "ToastSlot", "Frame")
				expect(#slots):toBe(4)
				for _, slot in slots do
					local stack = assert(slot.Parent)
					expect(stack.Name):toBe("ToastStack")
					local label = assert(stack:FindFirstChildWhichIsA("TextLabel", true))
					local edge = if string.sub(label.Text, 1, 3) == "top" then "Top" else "Bottom"
					expect(assert(stack:FindFirstChildWhichIsA("UIListLayout")).VerticalAlignment.Name):toBe(edge)
				end
				app.dispose()
				expect(live):toBe(0)
				expect(#target:GetChildren()):toBe(0)
				runtime:dispose()
			end,
		})
		verifyHarness:case("owns its body, returns an id and dismiss, and releases the layer when it retires", {
			id = "native_toast_schedule::app.presentToast::owns its body, returns an id and dismiss, and releases the layer when it retires",
			run = function()
				local engine = engineLib.new()
				local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
				local gui, input = engine.new("GuiService"), engine.new("UserInputService")
				local target = engine.new("PlayerGui")
				local app: Facet.App = Facet.app({
					runtime = runtime,
					types = engine.types,
					parent = target,
					services = { GuiService = gui, UserInputService = input },
					motionLevel = "none",
				})
				local function layers(): number
					local count = 0
					for _, child in target:GetChildren() do
						if child:IsA("ScreenGui") then
							count += 1
						end
					end
					return count
				end
				local live = 0
				local toast = app.presentToast(function(UI: FacetControls)
					live += 1
					Compose.cleanup(function()
						live -= 1
					end)
					return UI.Text "Line" { text = "Saved" }
				end, { key = "save", duration = 20 })
				expect((type(toast.id))):toBe("number")
				expect(live):toBe(1)
				expect(layers()):toBe(1)
				for index = 2, 4 do
					app.presentToast(function(UI: FacetControls)
						return UI.Text { text = `Saved {index}` }
					end, { duration = 20 })
				end
				expect(layers()):toBe(1)
				expect(#Nodes.all(target, "ToastRow", "Frame")):toBe(3)
				expect((toast.dismiss())):toBe(true)
				expect(live):toBe(0)
				expect(#Nodes.all(target, "ToastRow", "Frame")):toBe(3)
				expect((toast.dismiss())):toBe(false)
				local present = app.presentToast
				expect((pcall(function()
					return present(123 :: never)
				end))):toBe(false)
				app.dispose()
				local nestedApp: Facet.App = Facet.app({
					runtime = runtime,
					types = engine.types,
					parent = target,
					services = { GuiService = gui, UserInputService = input },
					motionLevel = "none",
				})
				local nestedOk, nestedErr = pcall(function()
					nestedApp.presentToast(function(UI: FacetControls)
						return UI.Toast { message = "Nested" }
					end)
				end)
				expect(nestedOk):toBe(false)
				expect(string.find(tostring(nestedErr), "return toast content", 1, true) ~= nil):toBe(true)
				nestedApp.dispose()
				runtime:dispose()
			end,
		})
	end)
end
