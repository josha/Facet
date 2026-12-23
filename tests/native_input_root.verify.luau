--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)

	local Facet = require("../src")
	local EnvironmentTypes = require("../src/ui/environment_types")
	local engineLib = require("./lib/native_engine")
	local Compose: ComposeModule = Facet.Compose

	type World = {
		engine: engineLib.Engine,
		model: Instance,
		players: Players,
		player: Player,
		playerGui: PlayerGui,
		storage: ReplicatedStorage,
		gui: GuiService,
		input: UserInputService,
		window: Folder?,
		responder: EnvironmentTypes.Responder?,
		screen: () -> Instance,
		contexts: (Instance) -> { string },
		root: () -> Instance?,
		select: (string) -> (),
		stop: () -> (),
	}
	type Build = (Facet.Controls, World) -> Facet.Child
	type ClientOptions = { client: boolean?, inputParent: ((World) -> Instance)? }

	local function inputContext(found: Instance?): InputContext
		assert(found and found:IsA("InputContext"), "an InputContext")
		return found
	end

	local function client(build: Build, options: ClientOptions?): World
		local o: ClientOptions = options or {}
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local model: Instance = engine.new("DataModel")
		local players = engine.new("Players")
		players.Parent = model
		local player: Player = engine.new("Player")
		player.Parent = players
		local playerGui: PlayerGui = engine.new("PlayerGui")
		playerGui.Parent = player
		if o.client ~= false then
			engine.environment.poke(players, "LocalPlayer", player)
		end
		local storage: ReplicatedStorage = engine.new("ReplicatedStorage")
		storage.Parent = model
		local workspace: Workspace = engine.new("Workspace")
		workspace.Parent = model
		local gui: GuiService = engine.new("GuiService")
		local input = engine.new("UserInputService")
		engine.environment.fakeOn(input, "GetFocusedTextBox", function(): TextBox?
			return nil
		end)
		engine.environment.poke(input, "KeyboardEnabled", true)
		local stop: () -> () = function() end
		local world: World = {
			engine = engine,
			model = model,
			players = players,
			player = player,
			playerGui = playerGui,
			storage = storage,
			gui = gui,
			input = input,
			window = nil,
			responder = nil,
			screen = function(): Instance
				return assert(playerGui:FindFirstChild("Screen"))
			end,
			contexts = function(root: Instance): { string }
				local names = {}
				for _, node in root:GetDescendants() do
					if node:IsA("InputContext") then
						table.insert(names, node.Name)
					end
				end
				table.sort(names)
				return names
			end,
			root = function(): Instance?
				return storage:FindFirstChild("FacetInput")
			end,
			select = function(name: string)
				local found = model:FindFirstChild(name, true)
				local button = if found and found:IsA("GuiButton")
					then found
					elseif found then found:FindFirstChildWhichIsA("GuiButton", true)
					else nil
				gui.SelectedObject = button
			end,
			stop = function()
				stop()
				runtime:dispose()
			end,
		}
		local inputParent = if o.inputParent then o.inputParent(world) else nil
		local UI = Facet.controls(runtime, {
			types = engine.types,
			guiService = gui,
			inputParent = inputParent,
			services = {
				GuiService = gui,
				UserInputService = input,
				Players = players,
				ReplicatedStorage = storage,
				Workspace = workspace,
			},
		})
		local Host = Facet.host(runtime)
		stop = runtime.mount(function()
			return Host.ScreenGui "Screen" { build(UI, world) }
		end, playerGui)
		return world
	end

	local function surface(UI: Facet.Controls, w: World): Facet.Child
		local V3, V2 = w.engine.types.Vector3, w.engine.types.Vector2
		local hud = UI.Screen "Hud" {
			UI.Button "Play" { label = "Play" },
			UI.Slider "Volume" { label = "Volume", value = Compose.cell(5), min = 0, max = 10 },
			UI.TextInput "Name" { value = Compose.cell("") },
			UI.ColorPicker "Paint" { value = Compose.cell(w.engine.types.Color3.new(1, 0, 0)) },
		}
		w.responder = UI.responder(hud)
		UI.cameraRig {
			inputRoot = w.playerGui,
			initial = { focus = V3.zero, yaw = 0, pitch = 0, distance = 10 },
			focusBounds = { min = V3.new(-2, -1, -3), max = V3.new(2, 1, 3) },
			yawBounds = V2.new(-1, 1),
			pitchBounds = V2.new(-0.5, 0.5),
			distanceBounds = V2.new(2, 20),
		}
		return hud
	end

	local function one(UI: Facet.Controls): Facet.Child
		return UI.Button "One" { label = "One" }
	end

	local function activate(w: World): InputContext
		w.select("One")
		return inputContext(assert(w.root()):FindFirstChild("FacetActivate"))
	end

	describe("the Facet input root under Server Authority", function()
		it("a running client keeps every InputContext Facet makes outside the Player", {
			id = "native_input_root::the Facet input root under Server Authority::a running client keeps every InputContext Facet makes outside the Player",
			run = function()
				local w = client(surface)
				local root = assert(w.root())
				expect(root.ClassName):toBe("Folder")
				assert(w.responder).engage()
				w.select("Play")
				local inside = w.contexts(root)
				local expected = {
					"FacetTraversal",
					"FacetEntry",
					"FacetGameplayGuard",
					"FacetResponderCancel",
					"FacetCameraRig",
					"FacetActivate",
				}
				for _, name in expected do
					expect(if table.find(inside, name) then name else "missing " .. name):toBe(name)
				end
				expect(table.concat(w.contexts(w.player), ",")):toBe("")
				expect(#w.contexts(w.model)):toBe(#inside)
				w.stop()
				expect(table.concat(w.contexts(root), ",")):toBe("")
			end,
		})

		it("runtimes in one client share one FacetInput folder", {
			id = "native_input_root::the Facet input root under Server Authority::runtimes in one client share one FacetInput folder",
			run = function()
				local w = client(one)
				local root = assert(w.root())
				local runtime: ComposeRuntime = Facet.Roblox.createRuntime(w.engine)
				local UI = Facet.controls(runtime, {
					types = w.engine.types,
					guiService = w.gui,
					services = {
						GuiService = w.gui,
						UserInputService = w.input,
						Players = w.players,
						ReplicatedStorage = w.storage,
					},
				})
				local Host = Facet.host(runtime)
				local stop = runtime.mount(function()
					return Host.ScreenGui "Second" { UI.Button "Two" { label = "Two" } }
				end, w.playerGui)
				local folders = 0
				for _, child in w.storage:GetChildren() do
					if child.Name == "FacetInput" then
						folders += 1
					end
				end
				expect(folders):toBe(1)
				expect(w.root()):toBe(root)
				local traversals = 0
				for _, name in w.contexts(root) do
					if name == "FacetTraversal" then
						traversals += 1
					end
				end
				expect(traversals):toBe(2)
				stop()
				runtime:dispose()
				w.stop()
			end,
		})

		it("a host with no LocalPlayer creates nothing in ReplicatedStorage and keeps the context in its ScreenGui", {
			id = "native_input_root::the Facet input root under Server Authority::a host with no LocalPlayer creates nothing in ReplicatedStorage and keeps the context in its ScreenGui",
			run = function()
				local w = client(one, { client = false })
				w.select("One")
				expect(#w.storage:GetChildren()):toBe(0)
				expect(table.find(w.contexts(w.screen()), "FacetActivate") ~= nil):toBe(true)
				w.stop()
			end,
		})

		it("inputParent still wins outside the Player; inside the Player the root takes its place", {
			id = "native_input_root::the Facet input root under Server Authority::inputParent still wins outside the Player; inside the Player the root takes its place",
			run = function()
				local host = client(surface, {
					inputParent = function(w: World): Instance
						local window: Folder = w.engine.new("Folder")
						w.window = window
						return window
					end,
				})
				local window = assert(host.window)
				expect(table.find(host.contexts(window), "FacetTraversal") ~= nil):toBe(true)
				expect(table.find(host.contexts(window), "FacetCameraRig")):toBeNil()
				expect(table.concat(host.contexts(assert(host.root())), ",")):toBe("FacetCameraRig")
				expect(table.concat(host.contexts(host.player), ",")):toBe("")
				host.stop()
				local under = client(surface, {
					inputParent = function(w: World): Instance
						return w.playerGui
					end,
				})
				expect(under.root() ~= nil):toBe(true)
				expect(table.concat(under.contexts(under.player), ",")):toBe("")
				under.stop()
			end,
		})
		it("an inputParent moved into the Player later takes every context to the root", {
			id = "native_input_root::the Facet input root under Server Authority::an inputParent moved into the Player later takes every context to the root",
			run = function()
				local w = client(surface, {
					inputParent = function(world: World): Instance
						local window: Folder = world.engine.new("Folder")
						world.window = window
						return window
					end,
				})
				local window = assert(w.window)
				assert(w.responder).engage()
				w.select("Play")
				local before = w.contexts(window)
				expect(table.find(before, "FacetActivate") ~= nil):toBe(true)
				window.Parent = w.playerGui
				expect(table.concat(w.contexts(w.player), ",")):toBe("")
				local root = assert(w.root())
				local moved = w.contexts(root)
				for _, name in before do
					expect(if table.find(moved, name) then name else "missing " .. name):toBe(name)
				end
				window.Parent = nil
				expect(table.find(w.contexts(window), "FacetTraversal") ~= nil):toBe(true)
				w.stop()
			end,
		})
	end)

	describe("the availability gate does not depend on where the context lives", function()
		it("a ScreenGui destroyed outside Compose (ResetOnSpawn) disables and detaches its contexts", {
			id = "native_input_root::the availability gate does not depend on where the context lives::a ScreenGui destroyed outside Compose (ResetOnSpawn) disables and detaches its contexts",
			run = function()
				local w = client(one)
				local context = activate(w)
				expect(context.Enabled):toBe(true)
				w.screen():Destroy()
				expect(context.Enabled):toBe(false)
				expect(context.Parent):toBeNil()
				w.stop()
			end,
		})

		it("a ScreenGui taken out of the DataModel disables its contexts until it returns", {
			id = "native_input_root::the availability gate does not depend on where the context lives::a ScreenGui taken out of the DataModel disables its contexts until it returns",
			run = function()
				local w = client(one)
				local cleared = activate(w)
				w.playerGui:ClearAllChildren()
				expect(cleared.Enabled):toBe(false)
				w.stop()
				local again = client(one)
				local context = activate(again)
				local screen = again.screen()
				screen.Parent = nil
				expect(context.Enabled):toBe(false)
				expect(context.Parent):toBeNil()
				screen.Parent = again.playerGui
				expect(context.Enabled):toBe(true)
				expect(context.Parent):toBe(again.root())
				again.stop()
			end,
		})

		it("a node with no LayerCollector has no live action, also when inputParent is set", {
			id = "native_input_root::the availability gate does not depend on where the context lives::a node with no LayerCollector has no live action, also when inputParent is set",
			run = function()
				local engine = engineLib.new()
				local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
				local gui: GuiService = engine.new("GuiService")
				local input = engine.new("UserInputService")
				engine.environment.fakeOn(input, "GetFocusedTextBox", function(): TextBox?
					return nil
				end)
				local window: Folder = engine.new("Folder")
				local UI = Facet.controls(runtime, {
					types = engine.types,
					guiService = gui,
					inputParent = window,
					services = { GuiService = gui, UserInputService = input },
				})
				local Host = Facet.host(runtime)
				local loose: Folder = engine.new("Folder")
				local stop = runtime.mount(function()
					return Host.Frame "Loose" { UI.Button "One" { label = "One" } }
				end, loose)
				local found = assert(loose:FindFirstChild("One", true))
				gui.SelectedObject = if found:IsA("GuiButton")
					then found
					else found:FindFirstChildWhichIsA("GuiButton", true)
				local context = window:FindFirstChild("FacetActivate")
				expect(context == nil or inputContext(context).Enabled == false):toBe(true)
				stop()
				runtime:dispose()
			end,
		})
	end)
end
