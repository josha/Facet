--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")
local Lute = require("@verify/src/lute")
type HostModules = typeof(require("./fixtures/design_host_modules"))
local Facet = require("../src")
local engines = require("./lib/native_engine")
local Loader = require("./lib/loader")
local function workspace(test: Verify.Context)
	local engine = engines.new()
	local globals = Nodes.fields((table.clone(engine.types)))
	local services: { [string]: unknown } = {}
	local function service(name: string): unknown
		if name == "CollectionService" then
			return nil
		end
		if not services[name] then
			services[name] = engine.new(name)
		end
		return services[name]
	end
	globals.game = {
		GetService = function(_self: unknown, name: string): unknown
			return service(name)
		end,
	}
	local loader = Lute.loader.new({
		globals = globals,
		files = Loader.mounted(),
	})
	local modules = Nodes.fixtures().design(loader.require("tests/fixtures/design_host_modules"))
	local loaded = modules.Facet
	local runtime = loaded.Roblox.createRuntime(engine)
	local dispose = runtime.dispose
	local disposed = 0
	runtime.dispose = function(self)
		disposed += 1
		dispose(self)
	end
	test:defer(function()
		runtime:dispose()
	end)
	local roblox = table.clone(loaded.Roblox)
	local created = 0
	roblox.createRuntime = function()
		created += 1
		return runtime
	end
	roblox.designEnvironment = function()
		local types = engine.types
		return loaded.Roblox.designEnvironment({
			service = service,
			values = {
				vector2 = types.Vector2.new,
				vector3 = types.Vector3.new,
				udim = types.UDim.new,
				udim2 = types.UDim2.new,
				color = types.Color3.new,
				font = function(family: string, weight: string): unknown
					return types.Font.new(family, types.Enum.FontWeight:FromName(weight))
				end,
				enum = function(name: string, item: string): unknown
					return types.Enum[name][item]
				end,
				cframe = function(): unknown
					return types.CFrame.new()
				end,
				raycastParams = function(): unknown
					return nil
				end,
			},
		})
	end
	local surface = loaded.bind(loaded.Compose, roblox)
	surface.designEditor(function(): Facet.DesignEditorModule
		return modules.Editor
	end)
	local registry: { [string]: Facet.DesignRegistered } = {}
	local samples: { Facet.DesignStudioSample } = {}
	local environments: { Facet.Environment } = {}
	for _, name in { "Emblem", "Bulletin" } do
		local inputs: { Facet.DesignInput } = {
			{ id = "label", kind = "value", type = "string", required = true, preview = "Ready" },
		}
		registry[name] = {
			contract = {
				inputs = inputs,
				outputs = {},
			},
			call = "Components." .. name,
			prelude = { "local Components = require(game.ReplicatedStorage.Components)" },
			build = function(controls: unknown, props: { [string]: unknown }, nodeName: string): unknown
				local UI = Nodes.fixtures().controls(controls)
				local label = props.label
				assert(type(label) == "string")
				table.insert(environments, UI.environment())
				return UI.Text(nodeName) { text = label }
			end,
		}
		for _, state in { "Ready", "Busy", "Empty", "Failed" } do
			table.insert(samples, { design = name, name = state, props = { label = name .. " " .. state } })
		end
	end
	local parent = engine.new("ScreenGui")
	test:defer(function()
		parent:Destroy()
	end)
	return {
		surface = surface,
		engine = engine,
		runtime = runtime,
		parent = parent,
		services = services,
		environments = environments,
		options = { registry = registry, samples = samples },
		created = function(): number
			return created
		end,
		disposed = function(): number
			return disposed
		end,
	}
end
local function button(editor: Facet.DesignStudioEditor, name: string): VerifyRoblox.Instance
	local root = VerifyRoblox.assertInstance(editor.root)
	local found = root:FindFirstChild(name, true)
	assert(found and found:IsA("TextButton"), "Missing visible control: " .. name)
	Verify.expect(found.Visible):toBe(true)
	return found
end
local function label(editor: Facet.DesignStudioEditor): string
	local stage = assert(editor.canvas.current().stage)
	local text = VerifyRoblox.assertInstance(assert(stage.nodes.n1))
	local value = text.Text
	assert(type(value) == "string")
	return value
end

return {
	workspace = workspace,
	button = button,
	label = label,
}
