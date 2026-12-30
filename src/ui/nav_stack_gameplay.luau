--!strict
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local gameplayHold = require("./gameplay_hold")

return function<P>(ctx: Types.Context, root: Frame, path: ComposeTypes.Value<{ Nav.NavigationEntry<P> }>): ()
	local Compose, runtime = ctx.Compose, ctx.runtime
	local ancestry = Compose.cell(0)
	local shown = Compose.cell(false)
	runtime.connect(root, "AncestryChanged", function()
		ancestry:set(ancestry:peek() + 1)
	end)
	Compose.watch(function(use: ComposeTypes.Use)
		use(ancestry)
		local sources: { ComposeTypes.ReadOnlyValue<boolean> } = {}
		local attached = false
		local at: Instance? = root
		while at do
			if at:IsA("GuiObject") then
				table.insert(sources, ctx.observe.Visible(at))
			elseif at:IsA("LayerCollector") then
				table.insert(sources, ctx.observe.Enabled(at))
				attached = true
				break
			end
			at = at.Parent
		end
		Compose.watch(function(use: ComposeTypes.Use)
			local on = attached
			for _, source in sources do
				if not use(source) then
					on = false
				end
			end
			shown:set(on)
		end)
	end)
	local open = Compose.formula(function(use: ComposeTypes.Use): boolean
		return #use(path) > 0 and use(shown)
	end)
	Compose.watch(function(use: ComposeTypes.Use)
		if use(open) then
			Compose.cleanup(gameplayHold.hold(ctx, ctx.config.guiService, true))
		end
	end)
end
