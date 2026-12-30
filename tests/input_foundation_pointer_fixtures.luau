--!strict
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")
local Compose = require("../src/vendor/compose/src/core")
local Roblox = require("../src/vendor/compose/src/roblox")
local context = require("../src/ui/context")
local pointerService = require("../src/ui/pointer_service")
local SharedTypes = require("../src/ui/types")
local engineLib = require("./lib/native_engine")
local Nodes = require("./lib/nodes")
local expect = Verify.expect
local E, V2, V3 = engineLib.types.Enum, engineLib.types.Vector2, engineLib.types.Vector3
local UIT, UIS, KC = E.UserInputType, E.UserInputState, E.KeyCode
local noop: (...unknown) -> () = function() end
local function boom(): ()
	error("listener-boom")
end
type Options = { client: boolean?, inputParent: string? }
local function world(options: Options?)
	local o: Options = options or {}
	local engine = engineLib.new()
	local runtime = Roblox.createRuntime(engine)
	local model, players, player = engine.new("DataModel"), engine.new("Players"), engine.new("Player")
	players.Parent, player.Parent = model, players
	if o.client ~= false then
		engine.environment.poke(players, "LocalPlayer", player)
	end
	local storage = engine.new("ReplicatedStorage")
	storage.Parent = model
	local gui, input = engine.new("GuiService"), engine.new("UserInputService")
	engine.environment.fakeOn(VerifyRoblox.assertInstance(gui), "GetGuiInset", function()
		return V2.new(0, 58), V2.zero
	end)
	engine.environment.fakeOn(VerifyRoblox.assertInstance(gui), "GetInsetArea", function()
		return engine.types.Rect.new(-47, -58, 800, 600)
	end)
	local config: SharedTypes.Config = {
		types = engine.types,
		guiService = gui,
		services = { GuiService = gui, UserInputService = input, Players = players, ReplicatedStorage = storage },
		motionLevel = "none",
	}
	if o.inputParent then
		local window = engine.new(o.inputParent)
		window.Parent = model
		config.inputParent = window
	end
	local ctx = context(Compose, runtime, config)
	local owner = Compose.createOwner()
	local function run<T>(body: () -> T): T
		return Compose.withOwner(owner, body)
	end
	local function action(name: string): InputAction
		local root = Nodes.as(storage:FindFirstChild("FacetInput"), "Folder")
		local pointer = root and root:FindFirstChild("FacetPointer")
		return Nodes.as(assert(pointer and pointer:FindFirstChild(name), name), "InputAction")
	end
	return {
		engine = engine,
		ctx = ctx,
		input = input,
		gui = gui,
		storage = storage,
		owner = owner,
		run = run,
		pointer = function()
			return run(function()
				return pointerService.pointerOf(ctx)
			end)
		end,
		action = action,
		fireAction = function(name: string, value: unknown)
			action(name):Fire(value)
		end,
		fire = function(name: string, ...: unknown)
			engine.environment.fire(input, name, ...)
		end,
		silence = function(value: InputObject)
			local quiet = engine.environment.newSignal()
			engine.environment.fakeOn(VerifyRoblox.assertInstance(value), "GetPropertyChangedSignal", function()
				return quiet
			end)
		end,
		event = function(kind: Enum.UserInputType, state: Enum.UserInputState, at: Vector2?)
			local value = engine.new("InputObject")
			value.UserInputType, value.UserInputState = kind, state
			local point = at or V2.zero
			value.Position = V3.new(point.X, point.Y, 0)
			return value
		end,
		stop = function()
			Compose.owner.dispose(owner)
			runtime:dispose()
		end,
	}
end
local function failedOnce(body: () -> ()): string
	local ok, problem = pcall(body)
	local _, count = string.gsub(if ok then "" else tostring(problem), "listener%-boom", "")
	return `{ok} {count}`
end
local function followHandlers(log: { string })
	return {
		moved = function(at: Vector2)
			table.insert(log, `moved {at.X},{at.Y}`)
		end,
		ended = function(cancelled: boolean, at: Vector2)
			table.insert(log, `ended {cancelled} {at.X},{at.Y}`)
		end,
	}
end

return {
	expect = expect,
	E = E,
	V2 = V2,
	V3 = V3,
	UIT = UIT,
	UIS = UIS,
	KC = KC,
	noop = noop,
	boom = boom,
	world = world,
	failedOnce = failedOnce,
	followHandlers = followHandlers,
}
