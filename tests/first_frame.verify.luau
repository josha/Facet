--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local Facet = require("../src")
local firstFrame = require("../src/ui/first_frame")
local engineLib = require("./lib/native_engine")
local Roblox = require("@verify/src/roblox")

local function world()
	local styled = { value = false }
	local engine = engineLib.new({
		lenientProperties = true,
		getStyled = function(object, property)
			if property == "BackgroundTransparency" and styled.value and object.Name == "FacetFirstFrame" then
				return firstFrame.STYLED
			end
			return Nodes.double(object)[property]
		end,
	})
	local runtime = Facet.Roblox.createRuntime(engine)
	local Host = Facet.host(runtime)
	local C = Facet.Compose
	local screen = engine.new("ScreenGui")
	local on = C.cell(false)
	local built: { card: Frame?, label: TextLabel? } = {}
	local stopMount = runtime.mount(function()
		return Host.Frame("Live")({
			C.show(on, function()
				local label = Host.TextLabel({ Text = "Karts coming" })
				local card = Host.Frame("Card")({ label })
				built.card, built.label = card, label
				return card
			end),
		})
	end, screen)
	local stopWatch = firstFrame.watch(runtime, screen)
	local function probes(): number
		local count = 0
		for _, child in screen:GetDescendants() do
			if child.Name == "FacetFirstFrame" then
				count += 1
			end
		end
		return count
	end
	return {
		screen = screen,
		on = on,
		built = built,
		styled = styled,
		frame = function()
			engine.heartbeat:Fire(1 / 60)
		end,
		probes = probes,
		stop = function()
			stopWatch()
			stopMount()
		end,
	}
end

local function hud()
	local styled = { value = false }
	local engine = engineLib.new({
		lenientProperties = true,
		getStyled = function(object, property)
			if property == "BackgroundTransparency" and styled.value and object.Name == "FacetFirstFrame" then
				return firstFrame.STYLED
			end
			return Nodes.double(object)[property]
		end,
	})
	local runtime = Facet.Roblox.createRuntime(engine)
	local T = engine.types
	local gui = engine.new("GuiService")
	engine.environment.fakeOn(gui, "GetGuiInset", function()
		return T.Vector2.new(0, 58), T.Vector2.zero
	end)
	engine.environment.fakeOn(gui, "GetInsetArea", function()
		return T.Rect.new(0, 0, 1280, 720)
	end)
	engine.environment.poke(gui, "TopbarInset", T.Rect.new(0, 0, 0, 0))
	local UI = Facet.controls(runtime, { types = T, guiService = gui, services = { GuiService = gui } })
	local C = Facet.Compose
	local shown = C.cell(false)
	local layer = engine.new("ScreenGui")
	layer.Parent = engine.new("Folder")
	local root: Frame? = nil
	runtime.mount(function()
		local function circle(name: string)
			return UI.Button(name)({ name = name, icon = "view.grid", shape = "circle", controlSize = "regular" })
		end
		local made = UI.Composition("Hud")({
			gap = 8,
			padding = 0,
			topbar = false,
			UI.Region("Actions")({
				zone = "bottomLeft",
				rank = 2,
				Visible = shown,
				UI.HStack("Circles")({ gap = 12, circle("Shop"), circle("Garage"), circle("Pass") }),
			}),
			UI.Region("Go")({ zone = "bottomRight", rank = 1, UI.Button("Race")({ label = "Race" }) }),
		})
		root = made
		return made
	end, layer)
	local hudRoot = assert(root)
	local function sized(node: Instance?, width: number, height: number)
		engine.environment.poke(Roblox.assertInstance(assert(node)), "AbsoluteSize", T.Vector2.new(width, height))
	end
	sized(hudRoot:FindFirstChild("Race", true), 80, 44)
	sized(hudRoot:FindFirstChild("Zones"), 1920, 1080)
	sized(hudRoot:FindFirstChild("Circles", true), 400, 44)
	local stopWatch = firstFrame.watch(runtime, layer)
	return {
		root = hudRoot,
		region = assert(hudRoot:FindFirstChild("Actions", true)),
		shown = shown,
		styled = styled,
		frame = function()
			engine.heartbeat:Fire(1 / 60)
		end,
		stop = function()
			stopWatch()
			runtime:dispose()
		end,
	}
end

local function zones()
	local styled = { value = false }
	local engine = engineLib.new({
		lenientProperties = true,
		getStyled = function(object, property)
			if property == "BackgroundTransparency" and styled.value and object.Name == "FacetFirstFrame" then
				return firstFrame.STYLED
			end
			return Nodes.double(object)[property]
		end,
	})
	local runtime = Facet.Roblox.createRuntime(engine)
	local T = engine.types
	local gui = engine.new("GuiService")
	engine.environment.fakeOn(gui, "GetGuiInset", function()
		return T.Vector2.new(0, 58), T.Vector2.zero
	end)
	engine.environment.fakeOn(gui, "GetInsetArea", function()
		return T.Rect.new(0, 0, 1280, 720)
	end)
	engine.environment.poke(gui, "TopbarInset", T.Rect.new(0, 0, 0, 0))
	local UI = Facet.controls(runtime, { types = T, guiService = gui, services = { GuiService = gui } })
	local Host = Facet.host(runtime)
	local C = Facet.Compose
	local count, note, corner = C.cell(false), C.cell(false), C.cell(false)
	local layer = engine.new("ScreenGui")
	layer.Parent = engine.new("Folder")
	local root: Frame? = nil
	runtime.mount(function()
		local made = UI.Composition("Hud")({
			gap = 8,
			padding = 0,
			topbar = false,
			UI.Region("Banner")({
				zone = "center",
				rank = 1,
				UI.VStack("Stack")({
					Host.Frame("Strut")({ Size = T.UDim2.fromOffset(300, 1) }),
					C.show(count, function()
						return Host.Frame("Count")({ Size = T.UDim2.fromOffset(300, 96) })
					end),
				}),
			}),
			UI.Region("Note")({
				zone = "center",
				rank = 2,
				Visible = note,
				UI.VStack("Lines")({ Host.Frame("Line")({ Size = T.UDim2.fromOffset(200, 40) }) }),
			}),
			UI.Region("Corner")({
				zone = "bottomRight",
				rank = 3,
				Visible = corner,
				UI.VStack("Pads")({ Host.Frame("Pad")({ Size = T.UDim2.fromOffset(120, 60) }) }),
			}),
		})
		root = made
		return made
	end, layer)
	local hudRoot = assert(root)
	local function sized(name: string, width: number, height: number)
		local node = Roblox.assertInstance(assert(hudRoot:FindFirstChild(name, true)))
		engine.environment.poke(node, "AbsoluteSize", T.Vector2.new(width, height))
	end
	sized("Zones", 1280, 662)
	sized("Stack", 300, 1)
	sized("Lines", 200, 40)
	sized("Pads", 120, 60)
	local stopWatch = firstFrame.watch(runtime, layer)
	local function region(name: string): Frame
		local found = Nodes.as(hudRoot:FindFirstChild(name, true), "Frame")
		assert(found ~= nil and found:IsA("Frame"))
		return found
	end
	return {
		region = region,
		zone = function(name: string): Frame
			local found = Nodes.as(assert(hudRoot:FindFirstChild("Zones")):FindFirstChild(name), "Frame")
			assert(found ~= nil and found:IsA("Frame"))
			return found
		end,
		sized = sized,
		count = count,
		note = note,
		corner = corner,
		styled = styled,
		frame = function()
			engine.heartbeat:Fire(1 / 60)
		end,
		stop = function()
			stopWatch()
			runtime:dispose()
		end,
	}
end

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect

	describe("first frame", function()
		it("holds a subtree shown into a live tree until the engine has styled it", {
			id = "first_frame::first frame::holds a subtree shown into a live tree until the engine has styled it",
			run = function()
				local w = world()
				w.on:set(true)
				local card = assert(w.built.card)
				expect(card.Visible):toBe(false)
				expect(assert(w.built.label).Visible):toBe(true)
				expect(w.probes()):toBe(1)
				expect(firstFrame.holding(w.built.label)):toBe(true)
				w.frame()
				expect(card.Visible):toBe(false)
				w.styled.value = true
				w.frame()
				expect(card.Visible):toBe(true)
				expect(w.probes()):toBe(0)
				expect(firstFrame.holding(w.built.label)):toBe(false)
				w.stop()
			end,
		})

		it("keeps an author's show that arrives during the hold for the reveal", {
			id = "first_frame::first frame::keeps an author's show that arrives during the hold for the reveal",
			run = function()
				local w = world()
				w.on:set(true)
				local card = assert(w.built.card)
				card.Visible = true
				expect(card.Visible):toBe(false)
				w.styled.value = true
				w.frame()
				expect(card.Visible):toBe(true)
				w.stop()
			end,
		})

		it("reveals after a bounded number of frames when nothing styles the probe", {
			id = "first_frame::first frame::reveals after a bounded number of frames when nothing styles the probe",
			run = function()
				local w = world()
				w.on:set(true)
				local card = assert(w.built.card)
				for _ = 1, firstFrame.LIMIT - 1 do
					w.frame()
				end
				expect(card.Visible):toBe(false)
				w.frame()
				expect(card.Visible):toBe(true)
				expect(w.probes()):toBe(0)
				w.stop()
			end,
		})

		it("does not hold a subtree mounted before the screen is watched or one already hidden", {
			id = "first_frame::first frame::does not hold a subtree mounted before the screen is watched or one already hidden",
			run = function()
				local w = world()
				local live = Nodes.as(w.screen:FindFirstChild("Live"), "Frame")
				expect(live.Visible):toBe(true)
				w.on:set(true)
				w.styled.value = true
				w.frame()
				w.on:set(false)
				w.on:set(true)
				expect(assert(w.built.card).Visible):toBe(false)
				w.frame()
				expect(assert(w.built.card).Visible):toBe(true)
				w.stop()
			end,
		})

		it("leaves an entering region out of its zone's layout until it shows", {
			id = "first_frame::first frame::leaves an entering region out of its zone's layout until it shows",
			run = function()
				local w = hud()
				local region = w.region
				assert(region:IsA("Frame"))
				expect(w.root:GetAttribute("FacetUnfit")):toBeNil()
				w.shown:set(true)
				expect(region.Visible):toBe(false)
				expect(w.root:GetAttribute("FacetUnfit")):toBeNil()
				w.styled.value = true
				w.frame()
				expect(region.Visible):toBe(true)
				expect(w.root:GetAttribute("FacetUnfit")):toBe(true)
				w.shown:set(false)
				expect(region.Visible):toBe(false)
				expect(w.root:GetAttribute("FacetUnfit")):toBeNil()
				w.stop()
			end,
		})

		it("gives an arriving region its zone's settled place on its first visible frame", {
			id = "first_frame::first frame::gives an arriving region its zone's settled place on its first visible frame",
			run = function()
				local w = zones()
				local banner, center = w.region("Banner"), w.zone("Center")
				local function size(node: Frame): { number }
					return { node.Size.X.Offset, node.Size.Y.Offset }
				end
				w.styled.value = true
				w.frame()
				expect({ "1", table.unpack(size(center)) }):toEqual({ "1", 300, 1 })
				w.count:set(true)
				expect(banner.Visible):toBe(false)
				expect({ "2", table.unpack(size(center)) }):toEqual({ "2", 0, 0 })
				w.sized("Stack", 300, 105)
				w.frame()
				expect(banner.Visible):toBe(true)
				expect({ "3", table.unpack(size(banner)) }):toEqual({ "3", 300, 105 })
				expect({ "4", table.unpack(size(center)) }):toEqual({ "4", 300, 105 })
				w.count:set(false)
				w.sized("Stack", 300, 1)
				w.frame()
				expect({ "5", table.unpack(size(center)) }):toEqual({ "5", 300, 1 })
				w.count:set(true)
				w.sized("Stack", 300, 105)
				w.frame()
				expect(banner.Visible):toBe(true)
				expect({ "6", table.unpack(size(center)) }):toEqual({ "6", 300, 105 })
				w.note:set(true)
				w.corner:set(true)
				expect(w.region("Note").Visible):toBe(false)
				expect({ "7", table.unpack(size(center)) }):toEqual({ "7", 300, 105 })
				expect({ "8", table.unpack(size(w.zone("BottomRight"))) }):toEqual({ "8", 0, 0 })
				w.frame()
				expect(w.region("Note").Visible):toBe(true)
				expect(w.region("Corner").Visible):toBe(true)
				expect({ "9", table.unpack(size(center)) }):toEqual({ "9", 300, 105 + 8 + 40 })
				expect({ "10", table.unpack(size(w.zone("BottomRight"))) }):toEqual({ "10", 120, 60 })
				w.stop()
			end,
		})
	end)
end
