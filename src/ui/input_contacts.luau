--!strict
local Types = require("./types")
local pointerFollow = require("./pointer_follow")
local pointerService = require("./pointer_service")

return function(ctx: Types.Context, root: GuiObject, onBegin: () -> (), onEnd: (boolean) -> ())
	local runtime, E = ctx.runtime, ctx.types.Enum
	local held: { [InputObject]: () -> () } = {}
	local listening: { [GuiObject]: boolean } = {}
	setmetatable(listening, { __mode = "ks" })
	pointerService.pointerOf(ctx)
	local function finish(value: InputObject)
		local stop = held[value]
		if stop then
			held[value] = nil
			stop()
			if next(held) == nil then
				onEnd(value.UserInputState == E.UserInputState.Cancel)
			end
		end
	end
	local function ignore(_: Vector2) end
	local bound = ctx.Compose.bindOwner(function(value: InputObject)
		finish(value)
	end)
	local function finishInOwner(value: InputObject): (boolean, Vector2) -> ()
		return function(_: boolean, _: Vector2)
			bound(value)
		end
	end
	local function begin(value: InputObject)
		if value.UserInputType ~= E.UserInputType.Touch and value.UserInputType ~= E.UserInputType.MouseButton1 then
			return
		end
		if held[value] then
			return
		end
		local first = next(held) == nil
		held[value] = function() end
		if first then
			onBegin()
		end
		local stop = pointerFollow.follow(ctx, value, {
			moved = ignore,
			ended = finishInOwner(value),
		})
		if held[value] then
			held[value] = stop
		else
			stop()
		end
	end
	local function listen(node: Instance)
		if node:IsA("GuiObject") and not listening[node] then
			listening[node] = true
			runtime.connect(node, "InputBegan", begin)
		end
	end
	listen(root)
	for _, node in root:GetDescendants() do
		listen(node)
	end
	runtime.connect(root, "DescendantAdded", ctx.Compose.bindOwner(listen))
	runtime.connect(root, "InputEnded", finish)
	local function release()
		local stops = held
		held = {}
		for _, stop in stops do
			stop()
		end
	end
	ctx.Compose.cleanup(release)
	local input = ctx.config.userInputService
	if input then
		runtime.connect(input, "WindowFocusReleased", function()
			if next(held) ~= nil then
				release()
				onEnd(true)
			end
		end)
	end
end
