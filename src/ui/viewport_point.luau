--!strict
local Shared = require("./types")
local Env = require("./environment_types")

local function guiInset(ctx: Shared.Context): (number, number)
	local gui = ctx.config.guiService
	if gui == nil then
		return 0, 0
	end
	local ok, topLeft = pcall(gui.GetGuiInset, gui)
	if ok and typeof(topLeft) == "Vector2" then
		return topLeft.X, topLeft.Y
	end
	return 0, 0
end

local function convert(
	holder: GuiObject,
	insetX: number,
	insetY: number,
	scale: number,
	x: number,
	y: number
): (number, number)
	local origin = holder.AbsolutePosition
	local unit = if scale > 0 then scale else 1
	return (x - insetX - origin.X) / unit, (y - insetY - origin.Y) / unit
end

local function install(ctx: Shared.Context, UI: Env.EnvironmentControls)
	UI.viewportPoint = function(container: GuiObject): (x: number, y: number) -> (number, number)
		assert(
			typeof(container) == "Instance" and container:IsA("GuiObject"),
			"Facet UI.viewportPoint: give the GuiObject that holds the content"
		)
		local unit = ctx.layoutUnit(container, "ViewportUnit")
		return function(x: number, y: number): (number, number)
			local insetX, insetY = 0, 0
			if container:FindFirstAncestorWhichIsA("ScreenGui") ~= nil then
				insetX, insetY = guiInset(ctx)
			end
			return convert(container, insetX, insetY, unit:peek(), x, y)
		end
	end
end

return table.freeze({ install = install, guiInset = guiInset, convert = convert })
