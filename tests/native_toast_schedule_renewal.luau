--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	local expect = require("./native_toast_schedule_fixtures").expect
	local Facet = require("../src")
	type Use = Facet.Use
	local Compose = require("../src/vendor/compose/src/core")
	local Vector2 = require("./lib/native_engine").types.Vector2
	local scenario = Cases.harness(verifyHarness, "native_toast_schedule::app.presentToast::")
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

	scenario("honors finite and unbounded passive queue capacity through pause and drain", function()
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
	end)

	scenario("keeps custom-host rows inside their slots throughout entrance and exit", function()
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
	end)

	scenario("waits for its passive host and preserves queued reading time while paused", function()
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
	end)

	scenario("parents imperative passive toasts to their edge stack", function()
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local target = engine.new("PlayerGui")
		local app = Facet.app({ runtime = runtime, types = engine.types, parent = target, motionLevel = "none" })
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
	end)

	scenario("owns its body, returns an id and dismiss, and releases the layer when it retires", function()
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
			return Nodes.invoke(present, 123)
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
	end)
end
