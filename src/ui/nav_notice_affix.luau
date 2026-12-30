--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local layoutKit = require("./layout_kit")
local reservations = require("./reservations")

return function(ctx: Types.Context, root: Frame, extent: ComposeTypes.ReadOnlyValue<Vector2>)
	local Compose, runtime = ctx.Compose, ctx.runtime
	local owner = assert(Compose.currentOwner())
	local token = {}
	local at = ctx.observe.AbsolutePosition(root)
	local rescope = layoutKit.scope(Compose, owner)
	local current: Instance? = nil
	local function locate()
		if Compose.owner.isDisposed(owner) then
			return
		end
		rescope()
		if current then
			reservations.clear(current, token)
			current = nil
		end
		rescope(function()
			local layer = root:FindFirstAncestorWhichIsA("LayerCollector")
			if layer == nil then
				return
			end
			current = layer
			local visible = ctx.observe.Visible(root)
			local origin = ctx.observe.AbsolutePosition(layer)
			local height = ctx.observe.AbsoluteSize(layer)
			local function publish()
				local box = root.AbsoluteSize
				local paints = box.X > 0 and box.Y > 0 and root.Visible
				local top = root.AbsolutePosition.Y - layer.AbsolutePosition.Y
				reservations.set(layer, token, "top", if paints then top else nil, if paints then box.Y else nil)
			end
			local services = ctx.config.services
			local frames = services and services.RunService
			Compose.watch(function(use: ComposeTypes.Use)
				use(height)
				use(at)
				use(origin)
				use(extent)
				use(visible)
				publish()
				if frames then
					local stop: (() -> ())? = nil
					stop = runtime.connect(frames, "Heartbeat", function()
						if stop then
							stop()
							stop = nil
						end
						publish()
					end)
				end
			end)
		end)
	end
	runtime.connect(root, "AncestryChanged", locate)
	locate()
	Compose.cleanup(function()
		if current then
			reservations.clear(current, token)
		end
	end)
end
