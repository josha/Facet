--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local reservations = require("./reservations")

return function(
	ctx: Types.Context,
	root: GuiObject,
	regions: { Frame },
	placement: ComposeTypes.ReadOnlyValue<{ string }>,
	later: ComposeTypes.Scheduler,
	notify: (message: string) -> ()
)
	local Compose, runtime = ctx.Compose, ctx.runtime
	local V2 = ctx.types.Vector2
	local ancestry = Compose.cell(0)
	local function moved()
		ancestry:set(ancestry:peek() + 1)
	end
	runtime.connect(root, "AncestryChanged", moved)
	local shown = ctx.observe.Visible(root)
	local regionShown: { ComposeTypes.ReadOnlyValue<unknown> } = {}
	local regionPos: { ComposeTypes.ReadOnlyValue<Vector2> } = {}
	local regionSize: { ComposeTypes.ReadOnlyValue<Vector2> } = {}
	for index, region in regions do
		regionShown[index] = ctx.observe.Visible(region)
		regionPos[index] = ctx.observe.AbsolutePosition(region)
		regionSize[index] = ctx.observe.AbsoluteSize(region)
	end
	local claimed: LayerCollector? = nil
	local claimedParent: Instance? = nil
	local layerConnections: { RBXScriptConnection } = {}
	local checking = false
	local topToken: unknown = root
	local bottomToken: unknown = {}
	local function clearHudReservations(layer: LayerCollector)
		reservations.clearZones(layer, root)
		reservations.clear(layer, topToken)
		reservations.clear(layer, bottomToken)
	end
	local function releaseLayer()
		for _, connection in layerConnections do
			connection:Disconnect()
		end
		table.clear(layerConnections)
		if claimed then
			clearHudReservations(claimed)
		end
	end
	local function report()
		checking = false
		local layer = claimed
		if layer == nil then
			return
		end
		for _, contest in reservations.contests(layer, root) do
			reservations.note(root, contest.token, contest.zone)
			notify(
				`Facet Composition: Compositions '{root.Name}' and '{contest.token.Name}' both place regions in the {contest.zone} zone of one screen. Each Composition lays out only its own regions, so the regions can overlap. Keep the HUD of a screen in one Composition`
			)
		end
	end
	Compose.watch(function(use: ComposeTypes.Use)
		use(ancestry)
		local layer = root:FindFirstAncestorWhichIsA("LayerCollector")
		if layer ~= claimed then
			releaseLayer()
			claimed = layer
			if layer then
				table.insert(layerConnections, layer:GetPropertyChangedSignal("Enabled"):Connect(moved))
				if layer:IsA("GuiBase2d") then
					for _, property in { "AbsoluteSize", "AbsolutePosition" } do
						table.insert(layerConnections, layer:GetPropertyChangedSignal(property):Connect(moved))
					end
				end
			end
		end
		local now = use(placement)
		if layer == nil then
			return
		end
		local held: { [string]: boolean } = {}
		local topReach = 0
		local bottomReach = 0
		local layerAt = if layer:IsA("GuiBase2d") then layer.AbsolutePosition else V2.zero
		local layerSize = if layer:IsA("GuiBase2d") then layer.AbsoluteSize else V2.zero
		local layerX, layerY, layerW, layerH = layerAt.X, layerAt.Y, layerSize.X, layerSize.Y
		local toastW = math.min(560, math.max(0, layerW - 32))
		local toastLeft = layerX + (layerW - toastW) * 0.5
		local toastRight = toastLeft + toastW
		if layer.Enabled and use(shown) ~= false then
			for index, zone in now do
				if zone ~= "" and use(regionShown[index]) ~= false then
					held[zone] = true
					local pos = use(regionPos[index])
					local size = use(regionSize[index])
					if size.X > 0 and size.Y > 0 and layerW > 0 and layerH > 0 then
						local overlapsToastBand = pos.X < toastRight and (pos.X + size.X) > toastLeft
						if zone == "topbar" or zone == "top" or zone == "topLeft" or zone == "topRight" then
							if zone == "topbar" or zone == "top" or overlapsToastBand then
								topReach = math.max(topReach, (pos.Y + size.Y) - layerY)
							end
						elseif
							zone == "bottom"
							or zone == "bottomLeft"
							or zone == "bottomRight"
							or zone == "action"
						then
							if zone == "bottom" or overlapsToastBand then
								bottomReach = math.max(bottomReach, (layerY + layerH) - pos.Y)
							end
						end
					end
				end
			end
		end
		if topReach > 0 then
			reservations.set(layer, topToken, "top", 0, topReach)
		else
			reservations.clear(layer, topToken)
		end
		if bottomReach > 0 and bottomReach < layerH then
			reservations.set(layer, bottomToken, "bottom", layerH - bottomReach, bottomReach)
		else
			reservations.clear(layer, bottomToken)
		end
		local changed = reservations.setZones(layer, root, held, ctx.config.compositionScope)
			or layer.Parent ~= claimedParent
		claimedParent = layer.Parent
		if changed and not checking and #reservations.contests(layer, root) > 0 then
			checking = true
			later.after(2, report)
		end
	end)
	Compose.cleanup(releaseLayer)
end
