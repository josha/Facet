--!strict
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")
local Shared = require("../src/ui/types")
local context = require("../src/ui/context")
local engineLib = require("./lib/native_engine")
local Compose = Facet.Compose
type World = {
	engine: engineLib.Engine,
	runtime: ComposeRuntime,
	ctx: Shared.Context,
	model: Instance,
	player: Player,
	storage: ReplicatedStorage,
	input: UserInputService,
	E: typeof(Enum),
	dispose: () -> (),
}
type ClientOptions = { players: boolean?, input: boolean? }
local function client(options: ClientOptions?): World
	local o: ClientOptions = options or {}
	local engine = engineLib.new()
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local model: Instance = engine.new("DataModel")
	local players = engine.new("Players")
	players.Parent = model
	local player: Player = engine.new("Player")
	player.Parent = players
	engine.environment.poke(players, "LocalPlayer", player)
	local storage: ReplicatedStorage = engine.new("ReplicatedStorage")
	storage.Parent = model
	local input: UserInputService = engine.new("UserInputService")
	local services: Shared.Services = {
		UserInputService = if o.input == false then nil else input,
		Players = if o.players == false then nil else players,
		ReplicatedStorage = if o.players == false then nil else storage,
	}
	engine.environment.fakeOn(input, "GetFocusedTextBox", function(): TextBox?
		return nil
	end)
	local ctx = context(Compose, runtime, { types = engine.types, services = services })
	return {
		engine = engine,
		runtime = runtime,
		ctx = ctx,
		model = model,
		player = player,
		storage = storage,
		input = input,
		E = engine.types.Enum,
		dispose = function()
			runtime:dispose()
		end,
	}
end
local function key(w: World, code: Enum.KeyCode, pad: Enum.UserInputType?, position: Vector3?): InputObject
	local event: InputObject = w.engine.new("InputObject")
	event.KeyCode = code
	event.UserInputType = pad or w.E.UserInputType.Keyboard
	if position then
		event.Position = position
	end
	return event
end
local function modified(w: World, code: Enum.KeyCode, held: string?): InputObject
	local event = key(w, code)
	w.engine.environment.fakeOn(
		VerifyRoblox.assertInstance(event),
		"IsModifierKeyDown",
		function(_: unknown, modifier: Enum.ModifierKey): boolean
			return modifier.Name == held
		end
	)
	return event
end
local function signal(w: World, name: string, event: InputObject): ()
	w.engine.environment.fire(VerifyRoblox.assertInstance(w.input), name, event, false)
end
local function began(w: World, event: InputObject): ()
	signal(w, "InputBegan", event)
end
local function ended(w: World, event: InputObject): ()
	signal(w, "InputEnded", event)
end
local function changed(w: World, event: InputObject): ()
	signal(w, "InputChanged", event)
end
local function failedOnce(body: () -> ()): string
	local ok, problem = pcall(body)
	local text = if ok then "" else tostring(problem)
	local _, count = string.gsub(text, "listener%-boom", "")
	return `{ok} {count}`
end

return {
	Compose = Compose,
	client = client,
	key = key,
	modified = modified,
	signal = signal,
	began = began,
	ended = ended,
	changed = changed,
	failedOnce = failedOnce,
}
