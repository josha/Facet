--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local Env = require("./environment_types")
local gameplayHold = require("./gameplay_hold")

local OPTIONS: { [string]: true } = { enabled = true }

return function(ctx: Shared.Context, UI: Env.EnvironmentControls)
	local Compose = ctx.Compose
	UI.gameplayInput = function(target: Env.GameplayInputTarget, options: Env.GameplayInputOptions?): Env.GameplayInput
		local contexts: { InputContext } = {}
		local setter: ((enabled: boolean) -> ())? = nil
		if type(target) == "function" then
			setter = target
		elseif typeof(target) == "Instance" then
			assert(target:IsA("InputContext"), "Facet UI.gameplayInput: the Instance must be an InputContext")
			contexts = { target }
		elseif type(target) == "table" then
			for index, context in target do
				assert(
					typeof(context) == "Instance" and context:IsA("InputContext"),
					`Facet UI.gameplayInput: item {tostring(index)} must be an InputContext`
				)
				table.insert(contexts, context)
			end
			assert(#contexts > 0, "Facet UI.gameplayInput: give at least one InputContext")
		else
			error("Facet UI.gameplayInput: give an InputContext, a list of them or a function (enabled) -> ()", 2)
		end
		if options ~= nil then
			assert(type(options) == "table", "Facet UI.gameplayInput: options must be a table")
			local fields: unknown = options
			assert(type(fields) == "table")
			for key in fields do
				assert(
					type(key) == "string" and OPTIONS[key] == true,
					`Facet UI.gameplayInput: unknown option '{tostring(key)}'`
				)
			end
		end
		assert(
			Compose.currentOwner() ~= nil,
			"Facet UI.gameplayInput: call it in a component or a Compose owner, so its release restores the input"
		)
		local wanted = if options then options.enabled else nil
		local owned = gameplayHold.owned(ctx)
		local function wants(use: ComposeTypes.Use?): boolean
			return wanted == nil or ctx.read<<boolean>>(wanted, use) ~= false
		end
		local before: { boolean } = {}
		local held = false
		local lastWanted = true
		local function write(enabled: boolean)
			if setter then
				setter(enabled)
				return
			end
			for index, context in contexts do
				context.Enabled = enabled and before[index] ~= false
			end
		end
		local function restore()
			if setter then
				pcall(setter, lastWanted)
				return
			end
			for index, context in contexts do
				pcall(function()
					context.Enabled = lastWanted and before[index] ~= false
				end)
			end
		end
		local stop = Compose.watch(function(use: ComposeTypes.Use)
			local owns = use(owned)
			local allowed = wants(use)
			lastWanted = allowed
			if wanted == nil then
				if owns and not held then
					for index, context in contexts do
						before[index] = context.Enabled
					end
					write(false)
				elseif not owns and held then
					write(true)
				end
			else
				write(allowed and not owns)
			end
			held = owns
		end)
		local released = false
		local function release()
			if released then
				return
			end
			released = true
			stop()
			if held then
				held = false
				gameplayHold.afterOwned(ctx, restore)
			end
		end
		Compose.cleanup(release)
		local binding: Env.GameplayInput = table.freeze({
			enabled = Compose.formula(function(use: ComposeTypes.Use): boolean
				return wants(use) and not use(owned)
			end),
			dispose = release,
		})
		return binding
	end
end
