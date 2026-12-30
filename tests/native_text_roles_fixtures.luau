--!strict
local Nodes = require("./lib/nodes")
local VerifyRoblox = require("@verify/src/roblox")
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local FixtureCollectionProps = require("../src/ui/collection_props")
local FixtureComposeTypes = require("../src/vendor/compose/src/core")
local Facet = require("../src")
local engines = require("./lib/native_engine")
local types = engines.types
local E, D2 = types.Enum, types.UDim2
type World = {
	screen: Instance,
	styled: (Instance, string) -> unknown,
	find: (string) -> Instance,
	stop: () -> (),
}
local LONG = "Midnight harbor racing league finals with friends"
local function world(build: (Facet.Controls, RobloxHost) -> { Facet.Child }): World
	local roots: { VerifyRoblox.Instance } = {}
	local engine, bridge = engines.new({
		layout = {
			roots = function()
				return roots
			end,
			viewport = function()
				return { X = 800, Y = 600 }
			end,
		},
	})
	local runtime = Facet.Roblox.createRuntime(engine)
	local gui, input = engine.new("GuiService"), engine.new("UserInputService")
	engine.environment.fakeOn(input, "GetFocusedTextBox", function()
		return nil
	end)
	engine.environment.fakeOn(input, "IsKeyDown", function()
		return false
	end)
	local UI = Facet.controls(runtime, {
		types = engine.types,
		services = { GuiService = gui, UserInputService = input },
		motionLevel = "none",
	})
	local Host: RobloxHost = Facet.host(runtime)
	local parent = engine.new("Folder")
	local stop, mounted = Nodes.mount(runtime, function()
		local sheet = Facet.themes.createStyleSheet(runtime, Facet.themes.neutralPackage(), { types = engine.types })
		return Host.ScreenGui {
			Name = "Screen",
			sheet,
			Host.StyleLink { StyleSheet = Facet.Compose.static(sheet) },
			table.unpack(build(UI, Host)),
		}
	end, parent, "ScreenGui")
	local screen = Nodes.as(mounted, "Instance")
	table.insert(roots, VerifyRoblox.assertInstance(screen))
	local layout = assert(bridge.layout)
	layout.step()
	for _, node in screen:GetDescendants() do
		if node:IsA("ScrollingFrame") then
			engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteWindowSize", node.AbsoluteSize)
		end
	end
	for _ = 1, 4 do
		layout.step()
	end
	local ui = assert(bridge.ui)
	return {
		screen = screen,
		styled = function(node: Instance, property: string): unknown
			return ui.styled(VerifyRoblox.assertInstance(node), property)
		end,
		find = function(name: string): Instance
			return assert(screen:FindFirstChild(name, true), name)
		end,
		stop = function()
			stop()
			runtime:dispose()
			parent:Destroy()
		end,
	}
end
local function roles(node: Instance): { string }
	local found: { string } = {}
	for _, tag in node:GetTags() do
		if string.sub(tag, 1, 11) == "facet-type-" then
			table.insert(found, string.sub(tag, 12))
		end
	end
	return found
end
local function grid(
	UI: Facet.Controls,
	Host: RobloxHost,
	overflow: ("visible" | "clip" | "grow")?,
	render: (number) -> GuiObject
): Frame
	local spec: FixtureCollectionProps.KeyedCollectionSpec<number, number> = {
		from = { 1, 2, 3, 4 },
		key = function(value: number): number
			return value
		end,
		columns = 2,
		itemSize = 120,
		mode = "all",
		contentOverflow = overflow,
		render = function(current: FixtureComposeTypes.ReadOnlyValue<number>): GuiObject
			return render(current:peek())
		end,
	}
	return Host.Frame "Page" {
		Size = D2.fromOffset(320, 600),
		BackgroundTransparency = 1,
		UI.VirtualGrid(spec),
	}
end

return {
	types = types,
	E = E,
	D2 = D2,
	LONG = LONG,
	world = world,
	roles = roles,
	grid = grid,
}
