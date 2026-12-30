--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local Kits = require("./layout_kit_types")

return function(ctx: Shared.Context, frame: GuiObject, room: ComposeTypes.Value<Kits.Room>, hard: boolean?)
	local Compose, runtime = ctx.Compose, ctx.runtime
	local function measure()
		local top, right, bottom, left = 0, 0, 0, 0
		for _, child in frame:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				for _, item in child:GetChildren() do
					if item:IsA("UIShadow") and item.Enabled then
						local shadow = item
						local blur = if hard then 0 else shadow.BlurRadius.Offset
						local ox, oy = shadow.Offset.X.Offset, shadow.Offset.Y.Offset
						local sx, sy = shadow.Spread.X.Offset, shadow.Spread.Y.Offset
						top = math.max(top, -oy + sy + blur)
						bottom = math.max(bottom, oy + sy + blur)
						left = math.max(left, -ox + sx + blur)
						right = math.max(right, ox + sx + blur)
					end
				end
			end
		end
		local now = room:peek()
		if now.top ~= top or now.right ~= right or now.bottom ~= bottom or now.left ~= left then
			room:set({ top = top, right = right, bottom = bottom, left = left })
		end
	end
	local owner = assert(Compose.currentOwner(), "Facet stack shadow room needs an owner")
	local function connect(node: Instance, event: "ChildAdded" | "ChildRemoved", handler: (Instance) -> ()): () -> ()
		return Compose.withOwner(owner, function(): () -> ()
			return runtime.connect(node, event, handler)
		end)
	end
	local function onChanged(node: Instance, handler: (string) -> ()): () -> ()
		return Compose.withOwner(owner, function(): () -> ()
			return runtime.connect(node, "Changed", handler)
		end)
	end
	local stops: { [Instance]: { () -> () } } = {}
	local function forget(item: Instance)
		local list = stops[item]
		if list then
			for _, stop in list do
				stop()
			end
		end
		stops[item] = nil
	end
	local function watchShadow(item: Instance)
		if item:IsA("UIShadow") and stops[item] == nil then
			stops[item] = { onChanged(item, measure) }
		end
	end
	local function watchChild(child: Instance)
		if not child:IsA("GuiObject") or stops[child] ~= nil then
			return
		end
		stops[child] = {
			onChanged(child, function(property: string)
				if property == "Visible" then
					measure()
				end
			end),
			connect(child, "ChildAdded", function(item: Instance)
				if item:IsA("UIShadow") then
					watchShadow(item)
					measure()
				end
			end),
			connect(child, "ChildRemoved", function(item: Instance)
				if item:IsA("UIShadow") then
					forget(item)
					measure()
				end
			end),
		}
		for _, item in child:GetChildren() do
			watchShadow(item)
		end
	end
	for _, child in frame:GetChildren() do
		watchChild(child)
	end
	connect(frame, "ChildAdded", function(child: Instance)
		watchChild(child)
		measure()
	end)
	connect(frame, "ChildRemoved", function(child: Instance)
		if child:IsA("GuiObject") then
			for _, item in child:GetChildren() do
				forget(item)
			end
			forget(child)
			measure()
		end
	end)
	measure()
end
