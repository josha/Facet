--!strict
local Facet = require("../src")
local Kit = Facet.design()
local Design = Kit.Design
local engines = require("./lib/native_engine")
type Context = { UI: Facet.Controls, types: typeof(engines.new().types), runtime: Facet.Runtime }
type Engine = typeof(engines.new())
local function mount(render: (ctx: Context, engine: Engine) -> unknown): { dispose: () -> () }
	local engine = engines.new()
	local gui, input = engine.new("GuiService"), engine.new("UserInputService")
	engine.environment.poke(input, "PreferredInput", engine.types.Enum.PreferredInput.KeyboardAndMouse)
	engine.environment.fakeOn(input, "GetFocusedTextBox", function()
		return nil
	end)
	local runtime = Facet.Roblox.createRuntime(engine)
	local UI = Facet.controls(runtime, {
		types = engine.types,
		services = { GuiService = gui, UserInputService = input },
		motionLevel = "none",
	})
	local stop = runtime.mount(function()
		local built = render({ UI = UI, types = engine.types, runtime = runtime }, engine)
		assert(typeof(built) == "Instance", "a design renders to an Instance")
		return built
	end, engine.new("ScreenGui"))
	return {
		dispose = function()
			stop()
			runtime:dispose()
		end,
	}
end
local function designEnvironment(ctx: Context, engine: Engine)
	local types = ctx.types
	return Facet.Roblox.designEnvironment({
		service = function(name: string): unknown
			return engine.new(name)
		end,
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
			cframe = function(components: { number }): unknown
				local c = components
				if #c == 3 then
					return types.CFrame.new(c[1], c[2], c[3])
				elseif #c == 7 then
					return types.CFrame.new(c[1], c[2], c[3], c[4], c[5], c[6], c[7])
				elseif #c == 12 then
					return types.CFrame.new(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8], c[9], c[10], c[11], c[12])
				end
				return types.CFrame.new()
			end,
			raycastParams = function(): unknown
				return nil
			end,
		},
	})
end
local function sample(field: Facet.DesignField, preset: Facet.DesignLiteral?): Facet.DesignValue?
	local kind = field.type
	local default = if preset ~= nil then preset else field.default
	local bindsOnly = kind == "node" or kind == "event" or kind == "content"
	if default ~= nil and not bindsOnly then
		return { literal = default }
	elseif kind == "string" then
		return { literal = "Sample" }
	elseif kind == "number" then
		return { literal = 1 }
	elseif kind == "boolean" then
		return { literal = true }
	elseif kind == "choice" then
		local options = field.options
		return if options ~= nil and options[1] ~= nil then { literal = options[1] } else nil
	elseif kind == "color" then
		return { literal = "#336699" }
	elseif kind == "vector3" then
		return { literal = { 1, 2, 3 } }
	elseif kind == "node" then
		return { node = "n1" }
	end
	return nil
end
local function names(): { string }
	local list: { string } = {}
	for name in Kit.controls do
		table.insert(list, name)
	end
	table.sort(list)
	return list
end
local function offline(): Facet.DesignLibrary
	return Kit.library({
		UI = {},
	})
end
local function live(
	ctx: { UI: Facet.Controls, types: typeof(engines.new().types) },
	motion: Facet.DesignMotion?
): Facet.DesignLibrary
	return Kit.library({
		UI = ctx.UI,
		types = ctx.types,
		motion = motion,
	})
end
local function anchoredCallout(library: Facet.DesignLibrary): Facet.DesignDocument
	local value = Design.document.new("AnchoredHelp", library, "VStack")
	local trigger, callout
	value, trigger = Design.document.insert(value, library, "n1", "Button")
	value = Design.document.rename(value, library, trigger, "AuthoredTrigger")
	value = Design.document.change(value, library, trigger, "label", { literal = "Learn more" })
	value, callout = Design.document.insert(value, library, "n1", "Callout")
	return Design.document.change(value, library, callout, "anchor", { node = trigger })
end
local function documentWith(kinds: { string }, library: Facet.DesignLibrary): Facet.DesignDocument
	local nextId = 2
	local function seeded(seed: Facet.DesignSeed): Facet.DesignNode
		local props: { [string]: Facet.DesignValue } = {}
		local literals = seed.props
		if literals ~= nil then
			for key, value in literals do
				props[key] = { literal = value }
			end
		end
		local node: Facet.DesignNode =
			{ id = `n{nextId}`, kind = seed.kind, name = `{seed.kind}{nextId}`, props = props, children = {} }
		nextId += 1
		local nested = seed.children
		if nested ~= nil then
			for _, child in nested do
				table.insert(node.children, seeded(child))
			end
		end
		return node
	end
	local children: { Facet.DesignNode } = {}
	for _, name in kinds do
		if library.kinds[name].children == "template" then
			local list = seeded({ kind = name })
			list.bind = { from = "rows", key = "id" }
			if library.kinds[name].template ~= nil then
				local row = seeded({ kind = "Text" })
				row.props.text = { item = "label" }
				table.insert(list.children, row)
			end
			table.insert(children, list)
			continue
		end
		table.insert(children, seeded({ kind = name, children = Kit.seeds(name) }))
	end
	local first: Facet.DesignLiteral = { id = "a", label = "First" }
	local second: Facet.DesignLiteral = { id = "b", label = "Second" }
	local idField: Facet.DesignItemField = { id = "id", type = "string" }
	local labelField: Facet.DesignItemField = { id = "label", type = "string" }
	local preview: Facet.DesignLiteral = { first, second }
	local rows: Facet.DesignInput = {
		id = "rows",
		kind = "value",
		type = "list",
		preview = preview,
		fields = { idField, labelField },
	}
	return {
		schema = "compose-design/1",
		name = "Every control",
		library = library.name,
		nextId = nextId,
		contract = { inputs = { rows }, outputs = {} },
		root = { id = "n1", kind = "ScrollView", name = "Root", props = {}, children = children },
	}
end

return {
	Kit = Kit,
	Design = Design,
	mount = mount,
	designEnvironment = designEnvironment,
	sample = sample,
	names = names,
	offline = offline,
	live = live,
	anchoredCallout = anchoredCallout,
	documentWith = documentWith,
}
