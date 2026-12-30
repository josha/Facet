--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness, c: (name: string, run: (Verify.Context) -> (), id: string?) -> ())
	type SheetDetent = typeof(require("@repo/tools/typecheck/aliases").SheetDetent)
	local Compose = require("../src/vendor/compose/src/core")
	local Facet = require("../src")
	local overlay = require("./lib/overlay_world")
	local V2 = require("./lib/native_engine").types.Vector2
	local expect = require("./native_sheet_parts_fixtures").expect
	local act = require("./native_sheet_parts_fixtures").act
	local mount = require("./native_sheet_parts_fixtures").mount
	local content = require("./native_sheet_parts_fixtures").content
	local refuseAll = require("./native_sheet_parts_fixtures").refuseAll
	local dragMove = require("./native_sheet_parts_fixtures").dragMove

	c("preparation frame cost does not advance the entrance clock", function()
		local function positions(preparationDelta: number): { number }
			local w = mount(nil, { unsettled = true })
			local panel, title = w.panel(), w.get("Title", "TextLabel")
			for width = 1, 2 do
				w.poke(title, "TextBounds", V2.new(width * 75, 25))
				w.advance(preparationDelta)
				expect(panel.Position.Y.Offset):toBe(panel.Size.Y.Offset)
			end
			w.advance(1 / 60)
			expect(panel.Position.Y.Offset):toBe(panel.Size.Y.Offset)
			local result: { number } = {}
			for _ = 1, 24 do
				w.advance(1 / 60)
				table.insert(result, panel.Position.Y.Offset)
			end
			expect(result[1] < panel.Size.Y.Offset):toBe(true)
			expect(result[#result]):toBe(0)
			w.stop()
			return result
		end
		local cold, warm = positions(0.12), positions(1 / 60)
		for index, position in cold do
			expect(position):toBe(warm[index])
		end
	end)

	c("appears when fonts finish after the preparation clock", function(t)
		local prepare = require("../src/ui/font_readiness")
		local environment = getfenv(prepare)
		local originalTask, pending, waiting = environment.task, typed<<{ thread }>>({}), typed<<{ thread }>>({})
		environment.task = {
			defer = function(callback: () -> ()): thread
				local work = coroutine.create(callback)
				table.insert(pending, work)
				return work
			end,
			cancel = function(work: thread)
				coroutine.close(work)
			end,
		}
		t:defer(function()
			environment.task = originalTask
		end)
		local engine, now = require("./lib/native_engine").new(), 0
		engine.clock = function()
			return now
		end
		local runtime = Facet.Roblox.createRuntime(engine)
		local Host = Facet.host(runtime)
		local provider = {
			PreloadAsync = function(_self: unknown, sources: { Instance })
				for _, source in sources do
					t:expect(source:IsA("TextLabel") or source:IsA("TextButton") or source:IsA("TextBox")):toBe(true)
				end
				table.insert(waiting, coroutine.running())
				coroutine.yield()
			end,
		}
		local UI = Facet.controls(runtime, {
			types = engine.types,
			motionLevel = "none",
			services = { ContentProvider = Nodes.service(provider, "ContentProvider") },
		})
		local stop, screen = Nodes.mount(runtime, function()
			return Host.ScreenGui {
				UI.Sheet {
					isPresented = Compose.cell(true),
					detent = Compose.cell("medium"),
					title = "Details",
					content = function()
						return Host.TextLabel { Text = "Sheet content" }
					end,
				},
			}
		end, engine.new("Folder"), "ScreenGui")
		t:defer(function()
			stop()
			runtime:dispose()
		end)
		engine.environment.poke(screen, "AbsoluteSize", V2.new(800, 600))
		t:expect(assert(Nodes.find(screen, "Sheet")):GetAttribute("FacetError")):toBe(nil)
		engine.environment.poke(Nodes.get(screen, "Modal", "Frame"), "AbsoluteSize", V2.new(800, 600))
		local panel = Nodes.get(screen, "SheetPanel", "Frame")
		local function advance()
			now += 1 / 60
			engine.heartbeat:Fire(1 / 60)
			while #pending > 0 do
				local queued = pending
				pending = {}
				for _, work in queued do
					if coroutine.status(work) == "suspended" then
						t:expect((coroutine.resume(work))):toBe(true)
					end
				end
			end
		end
		for _ = 1, 40 do
			advance()
		end
		t:expect(#waiting > 0):toBe(true)
		t:expect(panel.Position.Y.Offset):toBe(panel.Size.Y.Offset)
		for _, work in waiting do
			if coroutine.status(work) == "suspended" then
				t:expect((coroutine.resume(work))):toBe(true)
			end
		end
		for _ = 1, 5 do
			advance()
		end
		t:expect(panel.Position.Y.Offset):toBe(0)
	end, "")

	c("a late text size change, such as a font that loads, holds the sheet off screen", function()
		local w = mount(nil, { unsettled = true })
		local panel, title = w.panel(), w.get("Title", "TextLabel")
		w.poke(title, "TextBounds", V2.new(75, 12))
		w.advance(1 / 60)
		w.poke(title, "TextBounds", V2.new(143, 25))
		w.advance(1 / 60, 2)
		expect(panel.Position.Y.Offset):toBe(panel.Size.Y.Offset)
		w.advance(1 / 60, 2)
		expect(panel.Position.Y.Offset < panel.Size.Y.Offset):toBe(true)
		w.stop()
	end)

	c("reduced motion also waits for the settled layout, then appears at rest", function()
		local w = mount(nil, { unsettled = true, motionLevel = "none" })
		expect(w.panel().Position.Y.Offset):toBe(w.panel().Size.Y.Offset)
		w.advance(1 / 300, 2)
		expect(w.panel().Position.Y.Offset):toBe(0)
		w.stop()
	end)

	c("hug clamps to the safe room and keeps the minimum floor", function()
		local w = mount({ detents = typed<<{ SheetDetent }>>({ "hug" }) }, { detent = "hug", motionLevel = "none" })
		content(w, 5000)
		expect(w.panel().Size.Y.Offset):toBe(600)
		content(w, 1)
		expect(w.panel().Size.Y.Offset):toBe(4 * 44 + 2 * 16)
		w.stop()
	end)

	c("coinciding heights keep the declared id; the grabber grows past ties, then closes", function()
		local w = mount({
			detents = typed<<{ SheetDetent }>>({ { id = "a", height = 300 }, { id = "b", height = 300 }, "large" }),
		}, { detent = "b", motionLevel = "none" })
		expect(w.detent:peek()):toBe("b")
		expect(w.panel().Size.Y.Offset):toBe(300)
		Nodes.fire(w.grabber().Activated)
		expect(w.detent:peek()):toBe("large")
		w.detent:set("b")
		dragMove(w, w.get("UIDragDetector", "UIDragDetector"), 0, 0, 0, 2, 0.5)
		expect(w.detent:peek()):toBe("b")
		w.stop()
	end)

	c("an invalid late detent keeps the last geometry and a valid one recovers", function()
		local w = mount(nil, { motionLevel = "none" })
		local before = w.panel().Size.Y.Offset
		w.detent:set("bogus")
		expect(w.panel().Size.Y.Offset):toBe(before)
		w.detent:set("large")
		expect(w.panel().Size.Y.Offset):toBe(570)
		w.stop()
	end)

	c("a plain detent id starts the sheet there and the sheet owns later detent changes", function()
		local w = mount({ detent = "large" }, { motionLevel = "none" })
		expect(w.panel().Size.Y.Offset):toBe(570)
		expect(w.detent:peek()):toBe("medium")
		w.stop()
		local grown = mount({ detent = "medium" }, { motionLevel = "none" })
		local before = grown.panel().Size.Y.Offset
		Nodes.fire(grown.grabber().Activated)
		expect(grown.panel().Size.Y.Offset):toBe(570)
		expect(before < 570):toBe(true)
		expect(grown.detent:peek()):toBe("medium")
		grown.stop()
		local unknown = mount({ detent = "bogus" }, { motionLevel = "none" })
		expect(unknown.panel().Size.Y.Offset):toBe(before)
		unknown.stop()
	end)

	c("refuses a malformed hug entry", function()
		refuseAll({
			{ detents = { "hug", "hug" } },
			{ detents = { { id = "hug", fraction = 0.5 }, "hug" } },
			{ detents = { "Hug" } },
		}, { detent = "hug" })
	end)

	c("action callbacks that throw, close or dispose leave no stale surface", function()
		local shown, mounted = Compose.cell(false), Compose.cell(true)
		local w = overlay.new(function(UI, Host)
			return Host.Frame {
				Compose.show(mounted, function()
					return UI.Sheet "Sheet" {
						isPresented = shown,
						detent = Compose.cell("large"),
						title = "T",
						content = function(): Instance
							return Host.TextLabel "Body" { Text = "Body" }
						end,
						actions = {
							act("Boom", nil, function()
								error("caller bug")
							end),
							act("Finish", nil, function()
								shown:set(false)
								shown:set(true)
							end, "Done"),
							act("Drop", nil, function()
								mounted:set(false)
							end),
						},
					}
				end),
			}
		end)
		local baseline = w.engine.census()
		shown:set(true)
		expect((pcall(function()
			Nodes.fire(w.get("Boom", "TextButton", w.get("Actions", "Frame")).Activated)
		end))):toBe(false)
		expect(w.get("SheetPanel", "Frame") ~= nil):toBe(true)
		Nodes.fire(w.get("Finish", "TextButton", w.get("Actions", "Frame")).Activated)
		expect(w.find("SheetPanel") ~= nil):toBe(true)
		expect(shown:peek()):toBe(true)
		Nodes.fire(w.get("Drop", "TextButton", w.get("Actions", "Frame")).Activated)
		expect(w.find("SheetPanel")):toBeNil()
		mounted:set(true)
		shown:set(false)
		expect(w.engine.census().live):toBe(baseline.live)
		w.stop()
	end)

	c("a failing content build does not leave a surface behind", function()
		local failures = {}
		local shown = Compose.cell(true)
		local w = overlay.new(function(UI)
			return UI.Sheet "Sheet" {
				isPresented = shown,
				detent = Compose.cell("medium"),
				title = "T",
				content = function(): Instance
					error("content failed")
				end,
			}
		end)
		expect(w.find("SheetPanel")):toBeNil()
		expect(shown:peek()):toBe(false)
		expect(
			string.find(tostring(w.get("Sheet", "Frame"):GetAttribute("FacetError")), "content failed", 1, true) ~= nil
		):toBe(true)
		expect(#failures):toBe(0)
		w.stop()
	end)
end
