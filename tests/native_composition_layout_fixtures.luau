--!strict
local Nodes = require("./lib/nodes")
local Roblox = require("@verify/src/roblox")
local Lute = require("@verify/src/lute")
local Facet = require("../src")
local engineLib = require("./lib/native_engine")
local make = require("./native_composition_fixtures").make
local sized = require("./native_composition_fixtures").sized
local form = require("./native_composition_fixtures").form
local function console(studio: boolean?, height: number)
	local engine, runtime, UI, gui = make({ tenFootInterface = true, studio = studio })
	local T = engine.types
	local layer = engine.new("ScreenGui")
	layer.Parent = engine.new("Folder")
	engine.environment.poke(layer, "AbsolutePosition", T.Vector2.zero)
	engine.environment.poke(layer, "AbsoluteSize", T.Vector2.new(1920, 1022))
	local _, root = Nodes.mount(runtime, function()
		local Host = Facet.host(runtime)
		return UI.Composition "Hud" {
			gap = 8,
			padding = 0,
			UI.Region "Gear" { zone = "topbar", rank = 1, leading = true, form(Host, "GearFull") },
			UI.Region "Score" { zone = "topLeft", rank = 2, form(Host, "ScoreFull") },
		}
	end, layer, "Frame")
	sized(engine, root, 1920, 1022)
	sized(engine, root:FindFirstChild("GearFull", true), 66, height)
	sized(engine, root:FindFirstChild("ScoreFull", true), 200, 66)
	engine.environment.poke(gui, "TopbarInset", T.Rect.new(24, 0, 1920, 87))
	local gear =
		Nodes.as(root:FindFirstChild("Gear", true) or assert(layer.Parent):FindFirstChild("Gear", true), "Frame")
	local strip = assert(gear:FindFirstAncestorWhichIsA("ScreenGui"))
	sized(engine, strip, 1896, 87)
	sized(engine, root:FindFirstChild("Zones"), 1740, 933)
	return {
		engine = engine,
		runtime = runtime,
		T = T,
		gui = gui,
		root = root,
		strip = strip,
		gear = gear,
		layer = layer,
	}
end
local function hud(lesson: boolean)
	local roots: { Roblox.Instance } = {}
	local viewport = { X = 749, Y = 331 }
	local engine, bridge = engineLib.new({
		layout = {
			roots = function()
				return roots
			end,
			viewport = function()
				return viewport
			end,
		},
	})
	local T = engine.types
	local player: PlayerGui = engine.new("PlayerGui")
	player.Parent = engine.new("DataModel")
	table.insert(roots, Roblox.assertInstance(player))
	local input: UserInputService = engine.new("UserInputService")
	local gui: GuiService = engine.new("GuiService")
	input.Parent, gui.Parent = player.Parent, player.Parent
	engine.environment.fakeOn(gui, "GetInsetArea", function()
		return T.Rect.new(0, 0, viewport.X, viewport.Y)
	end)
	engine.environment.poke(Roblox.assertInstance(input), "TouchEnabled", true)
	engine.environment.poke(Roblox.assertInstance(input), "MouseEnabled", false)
	engine.environment.poke(Roblox.assertInstance(input), "PreferredInput", T.Enum.PreferredInput.Touch)
	local runtime = Facet.Roblox.createRuntime(engine)
	local app = Facet.app({
		runtime = runtime,
		types = T,
		parent = player,
		motionLevel = "none",
		services = { UserInputService = input, GuiService = gui },
	})
	local UI = app.UI
	local counts = { pit = 0, next = 0, retired = "" }
	app.mount(function()
		local anchor = UI.Button "Garage" { label = "Open garage", Size = T.UDim2.fromOffset(220, 44) }
		local callout = UI.Callout "Lesson" {
			anchor = anchor,
			title = "Prepare your kart",
			steps = { index = 1, count = 3 },
			closeButton = true,
			content = function()
				return UI.Button "Skip" { label = "Skip help" }
			end,
			actions = {
				{ id = "back", label = "Back", enabled = false, onActivate = function() end },
				{
					id = "next",
					label = "Next",
					role = "default",
					onActivate = function()
						counts.next += 1
					end,
				},
			},
			onRetire = function(reason)
				counts.retired = reason
			end,
		}
		local commands = UI.HStack {
			width = 240,
			gap = "s",
			UI.Button "Pit" {
				label = "Pit",
				onActivate = function()
					counts.pit += 1
				end,
			},
			UI.Button "Map" { label = "Map" },
		}
		if not lesson then
			local Host = Facet.host(runtime)
			return Host.Frame {
				Name = "Plain",
				BackgroundTransparency = 1,
				Size = T.UDim2.fromScale(1, 1),
				Host.Frame {
					Name = "Lead",
					BackgroundTransparency = 1,
					Position = T.UDim2.fromOffset(264, 16),
					Size = T.UDim2.fromOffset(220, 44),
					anchor,
					callout,
				},
				Host.Frame {
					Name = "Side",
					BackgroundTransparency = 1,
					Position = T.UDim2.fromOffset(493, 160),
					Size = T.UDim2.fromOffset(240, 44),
					commands,
				},
			}
		end
		return UI.Composition "RaceHUD" {
			padding = "m",
			UI.Region "Identity" {
				zone = "topLeft",
				rank = 2,
				reveal = false,
				UI.Text { text = "Ion", Size = T.UDim2.fromOffset(52, 30) },
			},
			UI.Region "Wallet" {
				zone = "topRight",
				rank = 3,
				label = "Wallet",
				UI.Text { text = "1,250", Size = T.UDim2.fromOffset(83, 50) },
			},
			UI.Region "Tutorial" {
				zone = "top",
				rank = 4,
				mayDrop = true,
				label = "First race help",
				UI.VStack { width = 220, anchor, callout },
			},
			UI.Region "Commands" { zone = "action", rank = 1, label = "Pit controls", commands },
		}
	end)
	local backend = Roblox.inputHost.simulated(bridge.environment, {
		playerGui = Roblox.assertInstance(player),
		inputService = Roblox.assertInstance(input),
		layout = assert(bridge.layout),
		inset = function()
			return { X = 0, Y = 0 }
		end,
		library = Roblox.reflectionSnapshot.library(Lute.fixture.load()),
		activationWindowSeconds = 0.5,
		read = assert(bridge.ui).styled,
	})
	local function settle()
		for _ = 1, 12 do
			assert(bridge.layout).step()
			engine.environment.step(1 / 60)
			engine.heartbeat:Fire(1 / 60)
		end
	end
	local function find(name: string): GuiObject?
		local found = player:FindFirstChild(name, true)
		return if found and found:IsA("GuiObject") then found else nil
	end
	local function tap(x: number, y: number)
		backend.pointer({ x = x, y = y, button = "left", down = true })
		backend.pointer({ x = x, y = y, button = "left", down = false })
		settle()
	end
	return {
		viewport = viewport,
		player = player,
		counts = counts,
		settle = settle,
		find = find,
		tap = tap,
		stop = function()
			runtime:dispose()
			bridge.close()
		end,
	}
end
local function covered(player: PlayerGui, viewport: { X: number, Y: number }): number
	local found = 0
	local snapshot = Facet.review.collect({ root = player })
	snapshot.width, snapshot.height = viewport.X, viewport.Y
	for _, finding in require("../src/ui/review_rules").analyze(snapshot).findings do
		if finding.rule == "covered-control" then
			found += 1
		end
	end
	return found
end

return {
	console = console,
	hud = hud,
	covered = covered,
}
