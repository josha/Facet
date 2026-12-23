--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type ScreenGuiConstructor = typeof(require("@repo/tools/typecheck/aliases").ScreenGuiConstructor)

	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local farmModel = require("../examples/facet_farm/model")
	local screens = require("../examples/facet_farm/screens")
	local theme = require("../examples/facet_farm/theme")
	local Compose: ComposeModule = Facet.Compose

	local function clockAt(start: number)
		local now = start
		return function()
			return now
		end, function(seconds: number)
			now += seconds
		end
	end

	local function mount(width: number?, height: number?)
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local gui, input = engine.new("GuiService"), engine.new("UserInputService")
		engine.environment.fakeOn(input, "GetFocusedTextBox", function()
			return nil
		end)
		local clock, advance = clockAt(100)
		local UI = Facet.controls(runtime, {
			types = engine.types,
			environment = { viewportSize = engine.types.Vector2.new(width or 1280, height or 720) },
			theme = theme.create(Facet),
			motionLevel = "none",
			services = { GuiService = gui, UserInputService = input },
		})
		local made: farmModel.Farm? = nil
		local stop, screen = Nodes.mount(runtime, function()
			made = farmModel.new(Compose, clock)
			return Facet.host(runtime).ScreenGui({
				screens.farm(Facet, UI, runtime.constructors, engine.types, assert(made)),
			})
		end, engine.new("Folder"), "ScreenGui")
		local farm = assert(made)
		return {
			engine = engine,
			screen = screen,
			farm = farm,
			advance = function(seconds: number)
				advance(seconds)
				farm.tick()
			end,
			step = function(frames: number)
				for _ = 1, frames do
					engine.heartbeat:Fire(1 / 60)
				end
			end,
			find = function(name: string)
				return screen:FindFirstChild(name, true)
			end,
			stop = function()
				stop()
				runtime:dispose()
			end,
		}
	end

	verifyHarness:suite("Facet Farm", function()
		verifyHarness:case("mounts both farm views and the market at the smoke viewports", {
			id = "native_facet_farm::Facet Farm::mounts both farm views and the market at the smoke viewports",
			run = function()
				for _, size in { { 389, 762 }, { 430, 932 }, { 1280, 720 } } do
					local world = mount(size[1], size[2])
					Verify.expect(world.find("Plot1") ~= nil):toBe(true)
					Nodes.fire(Nodes.as(world.find("View"), "TextButton").Activated)
					world.step(2)
					Verify.expect(world.find("Plot1") ~= nil):toBe(true)
					Nodes.fire(Nodes.as(world.find("Market"), "TextButton").Activated)
					world.step(40)
					Verify.expect(world.find("Seed_wheat") ~= nil):toBe(true)
					world.stop()
				end
			end,
		})

		verifyHarness:case("reserves both view labels before toggling the hugging controls", {
			id = "native_facet_farm::Facet Farm::reserves both view labels before toggling the hugging controls",
			run = function()
				local world = mount()
				local button = Nodes.as(world.find("View"), "TextButton")
				local reserve = Nodes.as(button:FindFirstChild("WidthReserve"), "Frame")
				Verify.expect(reserve ~= nil):toBe(true)
				Verify.expect(reserve.AutomaticSize):toBe(world.engine.types.Enum.AutomaticSize.XY)
				local board, farm =
					Nodes.as(reserve:FindFirstChild("BoardWidth"), "TextLabel"),
					Nodes.as(reserve:FindFirstChild("FarmWidth"), "TextLabel")
				Verify.expect(board.Text):toBe("2D board")
				Verify.expect(farm.Text):toBe("3D farm")
				local labels: { TextLabel } = { board, farm }
				for _, label in labels do
					Verify.expect(label.TextTransparency):toBe(1)
					Verify.expect(label.BackgroundTransparency):toBe(1)
					Verify.expect(label:HasTag("facet-type-control")):toBe(true)
				end
				for _, caption in { "2D board", "3D farm", "2D board", "3D farm" } do
					Nodes.fire(button.Activated)
					Verify.expect(button.Text):toBe(caption)
					Verify.expect(board.Parent):toBe(reserve)
					Verify.expect(farm.Parent):toBe(reserve)
				end
				world.stop()
			end,
		})

		verifyHarness:case("mounts a field of plot buttons that play the game through Facet controls", {
			id = "native_facet_farm::Facet Farm::mounts a field of plot buttons that play the game through Facet controls",
			run = function()
				local world = mount()
				local plot = Nodes.as(world.find("Plot1"), "TextButton")
				Verify.expect((plot:IsA("TextButton"))):toBe(true)
				Verify.expect((plot:GetAttribute("label"))):toBe("Plot 1, grass")
				Nodes.fire(plot.Activated)
				Verify.expect((plot:GetAttribute("label"))):toBe("Plot 1, plowed")
				world.farm.tool:set("plant")
				Nodes.fire(plot.Activated)
				Verify.expect((plot:GetAttribute("label"))):toBe("Plot 1, Wheat growing")
				Verify.expect(world.find("Growth") ~= nil):toBe(true)
				Verify.expect(world.find("Sprout") ~= nil):toBe(true)
				world.advance(20)
				Verify.expect((plot:GetAttribute("label"))):toBe("Plot 1, Wheat ready")
				Verify.expect(world.find("Wheat") ~= nil):toBe(true)
				Nodes.fire(Nodes.as(world.find("HarvestAll"), "TextButton").Activated)
				Verify.expect((world.farm.coins:peek())):toBe(120 - farmModel.PLOW_COST - 5 + 14)
				Verify.expect(Nodes.as(world.find("Coins"), "TextLabel").Text):toBe(`{world.farm.coins:peek()} coins`)
				local previous
				for _ = 1, 3 do
					Nodes.fire(Nodes.as(world.find("Market"), "TextButton").Activated)
					world.step(40)
					local row = Nodes.as(world.find("Seed_wheat"), "TextButton")
					Verify.expect(row ~= nil and row ~= previous):toBe(true)
					previous = row
					Nodes.fire(Nodes.as(world.find("ModalBack"), "InputAction").Pressed)
					world.step(40)
					Verify.expect((world.farm.marketOpen:peek())):toBe(false)
					Verify.expect((world.find("Seed_wheat"))):toBeNil()
				end
				Verify.expect((Nodes.as(world.find("SeedMarket"), "Frame"):GetAttribute("FacetError"))):toBeNil()
				Nodes.fire(Nodes.as(world.find("Market"), "TextButton").Activated)
				Verify.expect(#Nodes.as(world.screen:FindFirstChild("Field", true), "Frame"):GetChildren() > 20)
					:toBe(true)
				world.farm.marketOpen:set(false)
				world.step(40)
				Verify.expect(Nodes.as(world.find("Board"), "Frame").Visible):toBe(true)
				Nodes.fire(Nodes.as(world.find("View"), "TextButton").Activated)
				Verify.expect((world.farm.view:peek())):toBe("3d")
				Verify.expect(Nodes.as(world.find("Board"), "Frame").Visible):toBe(false)
				Verify.expect(Nodes.as(world.find("View"), "TextButton").Text):toBe("2D board")
				Nodes.fire(Nodes.as(world.find("View"), "TextButton").Activated)
				Verify.expect((world.farm.view:peek())):toBe("2d")
				world.stop()
			end,
		})
	end)

	return nil
end
