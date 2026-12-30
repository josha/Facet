--!strict
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RadialSpec = typeof(require("@repo/tools/typecheck/aliases").RadialMenuSpec)
type RegionZone = typeof(require("@repo/tools/typecheck/aliases").RegionZone)
type Radial = typeof(require("@repo/tools/typecheck/aliases").StringRadialItem)
type Fit = "both" | "radial" | "angular" | "none"
type Corner = "bottom-left" | "bottom-right" | "top-right" | "top-left"
type Center = "empty" | "back"
type Scrim = "none" | "dark" | "light"
type Scene = {
	id: string,
	kind: string,
	skin: boolean,
	separate: boolean,
	fit: Fit,
	corner: Corner,
	center: Center,
	passThrough: boolean,
	scrim: Scrim,
}
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Runtime = typeof(require("@repo/tools/typecheck/aliases").Runtime)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type ExampleContext = typeof(require("@repo/examples/types").Context)

return function(ctx: ExampleContext)
	local UI = ctx.UI
	local Host = ctx.Host
	local Compose: ComposeModule = ctx.Compose
	local nativeTypes = ctx.types
	local UDim, UDim2, Vector2, Color3, Enum =
		nativeTypes.UDim, nativeTypes.UDim2, nativeTypes.Vector2, nativeTypes.Color3, nativeTypes.Enum
	local initialKind: string = "corner"
	local selected = Compose.cell(initialKind)
	local status = Compose.cell("Ready for a little adventure")
	local glow = Compose.cell(false)
	local moving = Compose.cell(false)
	local skinned = Compose.cell(false)
	local separate = Compose.cell(false)
	local initialCorner: Corner = "bottom-left"
	local corner = Compose.cell(initialCorner)
	local corners: { Corner } = { "bottom-left", "bottom-right", "top-right", "top-left" }
	local cornerZones: { [Corner]: RegionZone } = {
		["bottom-left"] = "bottomLeft",
		["bottom-right"] = "bottomRight",
		["top-right"] = "topRight",
		["top-left"] = "topLeft",
	}
	local initialFit: Fit = "radial"
	local fitting = Compose.cell(initialFit)
	local fitModes: { Fit } = { "both", "radial", "angular", "none" }
	local fitNames: { [Fit]: string } =
		{ both = "Hug content", radial = "Slim band", angular = "Short arcs", none = "Full arcs" }
	local advanced = Compose.cell(false)
	local passThrough = Compose.cell(false)
	local initialCenter: Center = "empty"
	local centerPolicy = Compose.cell(initialCenter)
	local initialScrim: Scrim = "none"
	local dim = Compose.cell(initialScrim)
	local lastAction = Compose.cell("ready")
	local current: Frame? = nil
	local currentPresented: typeof(Compose.cell(false))? = nil
	local worldState: (() -> { angle: number, unpacked: boolean, taken: boolean })? = nil
	local function action(id: string, text: string)
		return function()
			lastAction:set(id)
			status:set(text)
		end
	end
	local scenes = Compose.formula(function(use: Use): { Scene }
		return {
			{
				id = use(selected)
					.. ":"
					.. tostring(use(skinned))
					.. ":"
					.. tostring(use(centerPolicy))
					.. ":"
					.. tostring(use(passThrough))
					.. ":"
					.. tostring(use(separate))
					.. ":"
					.. tostring(use(fitting))
					.. ":"
					.. tostring(use(corner))
					.. ":"
					.. tostring(use(dim)),
				kind = use(selected),
				skin = use(skinned),
				separate = use(separate),
				fit = use(fitting),
				corner = use(corner),
				center = use(centerPolicy),
				passThrough = use(passThrough),
				scrim = use(dim),
			},
		}
	end)
	local function scene(itemReadable: ReadOnlyValue<Scene>)
		local item = itemReadable:peek()
		local menu = nil
		local presented = Compose.cell(false)
		local turnAngle, unpacked, taken = Compose.cell(0), Compose.cell(false), Compose.cell(false)
		local stage: GuiObject?
		local Vector3, CFrame = ctx.types.Vector3, ctx.types.CFrame
		local spec: RadialSpec = {
			items = {},

			center = "empty",
			contentFit = item.fit,
			scrim = item.scrim,
			isPresented = presented,
			ref = function(record)
				menu = record
			end,
		}
		if item.kind == "world" then
			stage = UI.Stage "TrailPack" {
				Size = UDim2.fromOffset(260, 200),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Visible = function(use: Use)
					return not use(taken)
				end,
				content = function(runtime: Runtime, world: WorldModel): (() -> ())?
					local stop = runtime.mount(function()
						return Host.Model "TrailPack" {
							Host.Part "Bag" {
								Anchored = true,
								CanCollide = false,
								Color = Color3.fromRGB(91, 121, 80),
								Size = function(use: Use)
									return Vector3.new(1.7, if use(unpacked) then 2.5 else 1.8, 0.9)
								end,
								CFrame = function(use: Use)
									return CFrame.Angles(0, math.rad(use(turnAngle)), 0)
								end,
							},
							Host.Part "Pocket" {
								Anchored = true,
								CanCollide = false,
								Color = Color3.fromRGB(51, 76, 44),
								Size = Vector3.new(1.2, 0.75, 0.35),
								Position = Vector3.new(0, -0.35, 0.6),
							},
						}
					end, world)
					return stop
				end,
			}
			worldState = function()
				return { angle = turnAngle:peek(), unpacked = unpacked:peek(), taken = taken:peek() }
			end
			spec.preset, spec.center = "donut", "empty"
			spec.anchor = stage
			spec.ringWidth = "narrow"
			spec.appearance = if item.separate then "buttons" else "wedges"
			spec.items = {
				{
					id = "inspect",
					label = "Inspect",
					icon = "facet:search",
					completion = "stay",
					onSelect = function()
						turnAngle:update(function(value: number)
							return value + 45
						end)
						action("inspect", "A sturdy trail pack. Turn it to inspect the pocket.")()
					end,
				},
				{
					id = "resize",
					label = "Unpack",
					icon = "menu",
					completion = "stay",
					onSelect = function()
						unpacked:update(function(value: boolean)
							return not value
						end)
						action("resize", "The pack expands. The menu adjusts around it.")()
					end,
				},
				{
					id = "take",
					label = "Pick up",
					icon = "checkmark",
					onSelect = function()
						taken:set(true)
						action("take", "Pack collected. Switch tabs and return to try again.")()
					end,
				},
			}
		elseif item.kind == "corner" then
			spec.preset = item.corner
			spec.appearance = "buttons"
			local packItems: { Radial } = {
				{
					id = "map",
					label = "Map",
					compactLabel = { icon = "flag" },
					onSelect = action("map", "Map opened. The lookout is just ahead."),
				},
				{
					id = "snack",
					label = "Snack",
					compactLabel = { icon = "checkmark" },
					onSelect = action("snack", "A quick snack. Ready to keep exploring."),
				},
			}
			spec.items = {
				{
					id = "look",
					label = "Look",
					icon = "facet:search",
					onSelect = action("look", "You spotted a trail beyond the trees."),
				},
				{
					id = "pack",
					label = "Pack",
					icon = "menu",
					navigation = "replace",
					children = packItems,
				},
				{
					id = "wave",
					label = "Wave",
					icon = "flag",
					onSelect = action("wave", "You wave hello to a friend."),
				},
			}
		elseif item.kind == "gestures" then
			spec.preset = "donut"
			spec.distribution = "compass"
			spec.gestureSelection = "direction"
			spec.center = "back"
			spec.appearance = "wedges"
			spec.items = {
				{
					id = "wave",
					label = "Wave",
					slot = "N",
					icon = "flag",
					onSelect = action("wave", "You wave hello to a friend."),
				},
				{
					id = "cheer",
					label = "Cheer",
					slot = "NE",
					icon = "increment",
					onSelect = action("cheer", "A cheer for the next adventure!"),
				},
				{
					id = "point",
					label = "Point",
					slot = "E",
					icon = "chevron.trailing",
					onSelect = action("point", "You point toward the lookout."),
				},
				{
					id = "sit",
					label = "Sit",
					slot = "SW",
					icon = "chevron.down",
					onSelect = action("sit", "You take a seat and enjoy the view."),
				},
				{
					id = "inspect",
					label = "Inspect",
					slot = "W",
					icon = "facet:search",
					onSelect = action("inspect", "Trail guide · explorer · ready to help"),
				},
			}
		else
			spec.preset = "donut"
			spec.appearance = if item.separate then "buttons" else "wedges"
			spec.center = item.center
			spec.centerPassThrough = item.passThrough
			spec.clearance = 82
			spec.ringWidth = "narrow"
			local toolItems: { Radial } = {
				{
					id = "lantern",
					label = "Lantern",
					compactLabel = { icon = "increment" },
					checked = glow,
					onChange = function(on: boolean)
						status:set(if on then "Lantern on. A little light for the trail." else "Lantern off.")
					end,
				},
				{
					id = "stow",
					label = "Stow",
					compactLabel = { icon = "chevron.leading" },
					completion = "back",
					onSelect = action("stow", "Tools tucked away. Back to equipment."),
				},
				{
					id = "ready",
					label = "Ready",
					compactLabel = { icon = "checkmark" },
					completion = "root",
					onSelect = action("ready", "All set. Back to your main commands."),
				},
			}
			local equipmentItems: { Radial } = {
				{
					id = "tools",
					label = "Tools",
					icon = "edit",
					navigation = "expand",
					expansion = "fan",
					children = toolItems,
				},
				{
					id = "wear",
					label = "Wear",
					completion = "back",
					onSelect = action("wear", "Your adventure gear is on."),
				},
			}
			spec.items = {
				{
					id = "equipment",
					label = "Equipment",
					compactLabel = { icon = "menu", prefer = true },
					icon = "menu",
					navigation = "replace",
					children = equipmentItems,
				},
				{
					id = "wave",
					label = "Wave",
					icon = "flag",
					labelStyle = "icon",
					completion = "close",
					onSelect = action("wave", "You wave, then return to exploring."),
				},
				{
					id = "inspect",
					label = "Inspect",
					compactLabel = { icon = "facet:search", prefer = true },
					completion = "stay",
					onSelect = action(
						"inspect",
						"Trail guide · explorer · lantern " .. (if glow:peek() then "on" else "off")
					),
				},
			}
		end
		if item.skin then
			spec.appearance = "buttons"
			spec.buttonSurface = "none"

			spec.skin = { item = { default = "rbxassetid://75192659975960", pressed = "rbxassetid://119648517302972" } }
		end
		local armAngle = Compose.formula(function(use: Use)
			local a = use(lastAction)
			return if a == "wave" or a == "cheer" then -55 elseif a == "point" then -90 else 12
		end)
		local bodyY = Compose.formula(function(use: Use)
			return if use(lastAction) == "sit" then 14 else 0
		end)
		local orbit = ctx.runtime.timeline({ duration = 4, repeats = math.huge, autoplay = false })
		Compose.watch(function(use: Use)
			if use(moving) then
				orbit:play()
			else
				orbit:pause()
			end
		end)
		local silhouette = Host.Frame "Explorer" {
			BackgroundTransparency = 1,
			Size = UDim2.new(0, 76, 0, 110),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function(use: Use)
				return UDim2.new(0.5, 32 * math.sin(use(orbit.progress) * math.pi * 2), 0.5, use(bodyY))
			end,
			Host.Frame "Head" {
				BackgroundColor3 = Color3.fromRGB(229, 181, 139),
				Size = UDim2.new(0, 32, 0, 32),
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 0),
			},
			Host.Frame "Coat" {
				BackgroundColor3 = Color3.fromRGB(80, 135, 93),
				Size = UDim2.new(0, 40, 0, 46),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, 0),
			},
			Host.Frame "Arm" {
				Position = UDim2.fromOffset(60, 32),
				BackgroundColor3 = Color3.fromRGB(80, 135, 93),
				Size = UDim2.new(0, 12, 0, 42),
				Rotation = armAngle,
			},
			Host.Frame "LegLeft" {
				Position = UDim2.fromOffset(22, 80),
				BackgroundColor3 = Color3.fromRGB(43, 59, 84),
				Size = UDim2.new(0, 13, 0, 30),
			},
			Host.Frame "LegRight" {
				Position = UDim2.fromOffset(42, 80),
				BackgroundColor3 = Color3.fromRGB(43, 59, 84),
				Size = UDim2.new(0, 13, 0, 30),
			},
		}
		if item.kind == "character" or item.kind == "gestures" then
			spec.anchor = silhouette
		end
		local RadialMenu: typeof(require("@repo/tools/typecheck/aliases").RadialMenuBuilder) = UI.RadialMenu
		local menuNode = RadialMenu<<string>>(spec, "Commands")
		current, currentPresented = menu, presented
		Compose.cleanup(function()
			if current == menu then
				current, currentPresented, worldState = nil, nil, nil
			end
		end)
		local zone: RegionZone = if item.kind == "corner" then cornerZones[item.corner] else "bottomLeft"
		return UI.Composition "Scene" {
			LayoutOrder = 3,
			Size = UDim2.new(1, 0, 0, 260),
			Host.UIFlexItem { FlexMode = Enum.UIFlexMode.Grow },
			UI.Region "Subject" {
				zone = "center",
				rank = 1,
				if item.kind == "world"
					then stage
					else Host.Frame "Orbit" {
						BackgroundTransparency = 1,
						Size = UDim2.fromOffset(140, 120),
						silhouette,
					},
			},
			UI.Region "LauncherCorner" {
				zone = zone,
				rank = 2,
				menuNode,
			},
		}
	end

	local function presentation()
		return currentPresented
	end
	local function worldNow()
		return worldState
	end

	return {
		UI = UI,
		Host = Host,
		Compose = Compose,
		UDim = UDim,
		UDim2 = UDim2,
		Enum = Enum,
		selected = selected,
		status = status,
		glow = glow,
		moving = moving,
		skinned = skinned,
		separate = separate,
		corner = corner,
		corners = corners,
		fitting = fitting,
		fitModes = fitModes,
		fitNames = fitNames,
		advanced = advanced,
		passThrough = passThrough,
		centerPolicy = centerPolicy,
		dim = dim,
		lastAction = lastAction,
		action = action,
		scenes = scenes,
		scene = scene,
		presentation = presentation,
		worldNow = worldNow,
	}
end
