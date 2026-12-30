--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
local Facet = require("../src")
local engines = require("./lib/native_engine")
local Roblox = require("./lib/native_engine").types
local Vector2, UDim2 = Roblox.Vector2, Roblox.UDim2
local Compose: ComposeModule = Facet.Compose
local themes = Facet.themes
local expect = Verify.expect
local find = Nodes.find
type WorldOptions = {
	read theme: Facet.Input<Facet.ReadOnlyThemePackage>?,
	read environment: typeof(require("@repo/tools/typecheck/aliases").ControlOptions.environment),
}
local function world(build: (Facet.Controls, Facet.Host, engines.Engine) -> Facet.Child, options: WorldOptions?)
	local o: WorldOptions = options or {}
	local engine = engines.new({
		measureText = function(node: engines.TextNode)
			local text = node.Text or ""
			return Vector2.new(#text * 11, if #text > 0 then 20 else 0)
		end,
	})
	local gui = engine.new("GuiService")
	local input = engine.new("UserInputService")
	engine.environment.fakeOn(input, "GetFocusedTextBox", function()
		return nil
	end)
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local UI = Facet.controls(runtime, {
		types = engine.types,
		services = { GuiService = gui, UserInputService = input },
		theme = o.theme,
		environment = o.environment,
	})
	local stop, screen = Nodes.mount(runtime, function()
		return Facet.host(runtime).ScreenGui({
			build(UI, Facet.host(runtime), engine),
		})
	end, engine.new("Folder"), "ScreenGui")
	return {
		engine = engine,
		runtime = runtime,
		screen = screen,
		UI = UI,
		step = function(count: number?)
			for _ = 1, count or 1 do
				engine.heartbeat:Fire(1 / 60)
			end
		end,
		stop = function()
			stop()
			runtime:dispose()
		end,
	}
end

return {
	Vector2 = Vector2,
	UDim2 = UDim2,
	Compose = Compose,
	themes = themes,
	expect = expect,
	find = find,
	world = world,
}
