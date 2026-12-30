--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local Env = require("./environment_types")
local ThemeTypes = require("./theme_types")
local motion = require("./motion")
local support = require("./theme_support")
local environmentValues = require("./environment_values")

local function rejectUnknown(control: string, options: unknown, known: { [string]: boolean })
	assert(type(options) == "table")
	for key in options do
		assert(type(key) == "string" and known[key] == true, `Facet UI.{control}: unknown option '{tostring(key)}'`)
	end
end

type SelectionOwner = { prior: GuiObject?, rings: { GuiObject } }
local selectionOwners: { [Instance]: SelectionOwner } = setmetatable({}, { __mode = "ks" })

return function(ctx: Shared.Context, UI: Env.EnvironmentControls)
	local Compose = ctx.Compose
	local config = ctx.config
	local runtime = ctx.runtime

	local function watched<N, T>(
		node: N?,
		observe: (N) -> ComposeTypes.ReadOnlyValue<T>,
		fallback: T
	): ComposeTypes.ReadOnlyValue<T>
		if node ~= nil then
			local ok, value = pcall(observe, node)
			if ok then
				return value
			end
		end
		return Compose.cell(fallback)
	end

	UI.focusRing = function(playerGui: PlayerGui): Frame
		assert(Compose.currentOwner() ~= nil, "Facet UI.focusRing must run inside a component or Compose owner")
		local Host, E, D, D2 = ctx.Host, ctx.types.Enum, ctx.types.UDim, ctx.types.UDim2
		local keyed = Compose.cell(false)
		local pointed = Compose.cell(false)
		local cursor = watched(config.services.GamepadService, ctx.observe.GamepadCursorEnabled, false)
		local function fromKeys(kind: Enum.UserInputType): boolean
			return kind == E.UserInputType.Keyboard or string.find(kind.Name, "^Gamepad") ~= nil
		end
		local function heard(kind: Enum.UserInputType)
			keyed:set(fromKeys(kind))
			pointed:set(kind == E.UserInputType.Touch or string.find(kind.Name, "^Mouse") ~= nil)
		end
		local service = config.services.UserInputService
		if service then
			local ok, last = pcall(function()
				return service:GetLastInputType()
			end)
			if ok and last then
				keyed:set(fromKeys(last))
			end
			runtime.connect(service, "LastInputTypeChanged", heard)
		end
		local env = UI.environment()
		local far = ctx.tenFoot()
		local reduced = motion.reduced(ctx)
		local package = Compose.formula(function(use: ComposeTypes.Use): ThemeTypes.ReadOnlyThemePackage?
			return ctx.read<<ThemeTypes.ReadOnlyThemePackage?>>(config.theme, use)
		end)
		local recipe = Compose.formula(function(use: ComposeTypes.Use): ThemeTypes.SkinLayer
			local current = use(package)
			local chrome = if current then current.chrome else nil
			return (if chrome then chrome.focus else nil) or { kind = "ring" }
		end)
		local function layer(use: ComposeTypes.Use): ThemeTypes.SkinLayer
			return use(recipe)
		end
		local function shown(use: ComposeTypes.Use): boolean
			return use(cursor) ~= true and (use(keyed) or (use(env.effectiveInput) == "Gamepad" and not use(pointed)))
		end
		local function scaled(use: ComposeTypes.Use, value: number, factor: number): number
			return if far(use) then math.round(value * factor) else value
		end
		local pulse = Compose.cell(0)
		local function fade(use: ComposeTypes.Use, depth: number): number
			return if shown(use) then use(pulse) * depth else 1
		end
		local function edgeFade(use: ComposeTypes.Use): number
			return fade(use, 0.35)
		end
		local corner = Host.UICorner {}
		local paint = Host.Frame { Name = "FocusRingPaint", Visible = false, Size = D2.fromOffset(0, 0), corner }
		paint:AddTag("facet-focus-ring")
		local color = ctx.observeStyled.BackgroundColor3(paint)
		local themeRadius = ctx.observeStyled.CornerRadius(corner)
		local gui = config.guiService
		local selected: ComposeTypes.ReadOnlyValue<GuiObject?> = if gui
			then ctx.selection.observe()
			else Compose.cell(nil)
		local reshaped = Compose.cell(0)
		local function partOf(target: Instance?): GuiObject?
			local path = if target then target:GetAttribute("FacetFocusPart") else nil
			if type(path) ~= "string" then
				return nil
			end
			local at: Instance? = target
			for name in string.gmatch(path, "[^/]+") do
				at = if at == nil then nil elseif name == ".." then at.Parent else at:FindFirstChild(name)
			end
			return if at and at:IsA("GuiObject") then at else nil
		end
		local partRevision = Compose.cell(0)
		local function partShare(target: Instance?): (Vector2?, Vector2?)
			local part = partOf(target)
			if part == nil or target == nil or not target:IsA("GuiObject") then
				return nil, nil
			end
			local whole = target.AbsoluteSize
			if whole.X <= 0 or whole.Y <= 0 then
				return nil, nil
			end
			local offset = part.AbsolutePosition - target.AbsolutePosition
			return ctx.types.Vector2.new(offset.X / whole.X, offset.Y / whole.Y),
				ctx.types.Vector2.new(part.AbsoluteSize.X / whole.X, part.AbsoluteSize.Y / whole.Y)
		end
		local observation = runtime.host.observation
		local function bump()
			reshaped:set(reshaped:peek() + 1)
		end
		local moved = ctx.afterLayout(bump)
		Compose.watch(function(use: ComposeTypes.Use)
			local target: GuiObject? = use(selected)
			use(partRevision)
			if observation and target and target:IsA("GuiObject") then
				Compose.cleanup(observation.observeProperty(target, "AbsoluteSize", moved))
				Compose.cleanup(observation.observeProperty(target, "SelectionImageObject", bump))
				local reach = target:GetAttributeChangedSignal("FacetFocusHeight"):Connect(bump)
				local named = target:GetAttributeChangedSignal("FacetFocusPart"):Connect(function()
					partRevision:set(partRevision:peek() + 1)
					bump()
				end)
				Compose.cleanup(function()
					reach:Disconnect()
					named:Disconnect()
				end)
				local part = partOf(target)
				if part then
					Compose.cleanup(observation.observeProperty(part, "AbsoluteSize", moved))
					Compose.cleanup(observation.observeProperty(part, "AbsolutePosition", moved))
					Compose.cleanup(observation.observeProperty(target, "AbsolutePosition", moved))
				end
				local own = (part or target):FindFirstChildWhichIsA("UICorner")
				if own then
					Compose.cleanup(observation.observeProperty(own, "CornerRadius", bump))
				end
			end
		end)
		local tweenService = config.services.TweenService
		if tweenService and observation then
			runtime.mountFragment(function()
				return {
					Compose.show(function(use: ComposeTypes.Use): boolean
						return shown(use) and layer(use).pulse == true and not reduced(use)
					end, function()
						local value = runtime.host.render.createNode("NumberValue")
						assert(typeof(value) == "Instance" and value:IsA("NumberValue"))
						value.Name = "FocusPulse"
						local playback = tweenService:Create(
							value,
							ctx.types.TweenInfo.new(
								ctx.metric("motion.durations.focusPulse"),
								ctx.motionStyle("pulse"),
								E.EasingDirection.InOut,
								-1,
								true
							),
							{ Value = 1 }
						)
						local stop = observation.observeProperty(value, "Value", function()
							pulse:set(value.Value)
						end)
						playback:Play()
						Compose.cleanup(function()
							playback:Cancel()
							stop()
							pulse:set(0)
						end)
						return value
					end),
				}
			end, paint)
		end
		local function art(use: ComposeTypes.Use): ThemeTypes.Asset?
			local current = use(package)
			local focus = layer(use)
			if focus.kind ~= "nineSlice" or type(focus.asset) ~= "string" or current == nil then
				return nil
			end
			return (current.assets or {})[focus.asset]
		end
		local function outset(use: ComposeTypes.Use): number
			return scaled(use, layer(use).outset or 0, 1.5)
		end
		local function stroked(use: ComposeTypes.Use): boolean
			local kind = layer(use).kind
			return kind == "ring" or kind == "brackets"
		end
		local function thickness(use: ComposeTypes.Use): number
			local focus = layer(use)
			if focus.kind == "brackets" then
				return scaled(use, focus.thickness or 4, 1.5)
			end
			return scaled(use, focus.thickness or 2, 2)
		end
		local lift = function(use: ComposeTypes.Use): number
			return (if far(use) then 3 else 0)
				+ (if stroked(use) then thickness(use) else 0)
				+ (if layer(use).kind == "ring" then 0 else outset(use))
		end
		local glowProperties: Shared.UIShadowProps = {
			Name = "Glow",
			Color = color,
			Enabled = function(use: ComposeTypes.Use): boolean
				return layer(use).kind == "glow" and shown(use)
			end,
			BlurRadius = function(use: ComposeTypes.Use): UDim
				local blur = layer(use).blurRadius
				return D.new(0, math.round(scaled(use, (if blur then blur.offset else nil) or 24, 1.6)))
			end,
			Transparency = function(use: ComposeTypes.Use): number
				local value = layer(use).transparency or 0.25
				return math.clamp((if far(use) then value * 0.55 else value) + use(pulse) * 0.2, 0, 1)
			end,
			ZIndex = function(use: ComposeTypes.Use): number
				return layer(use).zIndex or -1
			end,
		}
		local ringGlow = table.clone(glowProperties)
		ringGlow.Enabled = function(use: ComposeTypes.Use): boolean
			return use(selected) == nil and layer(use).kind == "glow" and shown(use)
		end
		local ring = Host.ImageLabel {
			Name = "FacetFocusRing",
			BackgroundTransparency = 1,
			ScaleType = E.ScaleType.Slice,
			Size = function(use: ComposeTypes.Use): UDim2
				local grow = lift(use)
				use(reshaped)
				local target: GuiObject? = use(selected)
				local _, share = partShare(target)
				if share then
					return D2.new(share.X, 2 * grow, share.Y, 2 * grow)
				end
				local height = if target then target:GetAttribute("FacetFocusHeight") else nil
				return D2.new(1, 2 * grow, if type(height) == "number" then height else 1, 2 * grow)
			end,
			Position = function(use: ComposeTypes.Use): UDim2
				local grow = lift(use)
				use(reshaped)
				local target: GuiObject? = use(selected)
				local at = partShare(target)
				if at then
					return D2.new(at.X, -grow, at.Y, -grow)
				end
				return D2.fromOffset(-grow, -grow)
			end,
			ImageTransparency = function(use: ComposeTypes.Use): number
				return if art(use) then fade(use, 0.35) else 1
			end,
			Image = function(use: ComposeTypes.Use): string
				local asset = art(use)
				return if asset then asset.content or asset.contentId or "" else ""
			end,
			SliceCenter = function(use: ComposeTypes.Use): Rect
				local asset = art(use)
				local slice = if asset then asset.sliceCenter else nil
				return if slice
					then ctx.types.Rect.new(slice.x0, slice.y0, slice.x1, slice.y1)
					else ctx.types.Rect.new(0, 0, 0, 0)
			end,
			SliceScale = function(use: ComposeTypes.Use): number
				local asset = art(use)
				local base = layer(use).sliceScale or (if asset then asset.sliceScale else nil) or 1
				return if far(use) then base * 1.5 else base
			end,
			Host.UICorner {
				CornerRadius = function(use: ComposeTypes.Use): UDim
					local shape = layer(use).corner
					if shape == "square" or art(use) then
						return D.new(0, 0)
					elseif shape == "pill" then
						return D.new(0.5, 0)
					end
					use(reshaped)
					local target: GuiObject? = use(selected)
					local radius = use(themeRadius)
					if target then
						local own = (partOf(target) or target):FindFirstChildWhichIsA("UICorner")
						if own then
							radius = own.CornerRadius
						elseif target:HasTag("facet-shape-circle") then
							return D.new(0.5, 0)
						elseif target:HasTag("facet-chip") then
							radius = D.new(0, ctx.metric("radii.pill", use))
						end
					end
					return if radius.Scale > 0 then radius else D.new(0, radius.Offset + lift(use))
				end,
			},
			Host.UIStroke {
				ApplyStrokeMode = E.ApplyStrokeMode.Border,
				BorderStrokePosition = E.BorderStrokePosition.Inner,
				Color = color,
				Enabled = stroked,
				Thickness = thickness,
				Transparency = edgeFade,
				Host.UIGradient {
					Name = "Brackets",
					Enabled = function(use: ComposeTypes.Use): boolean
						return layer(use).kind == "brackets"
					end,
					Transparency = function(use: ComposeTypes.Use): NumberSequence
						local focus = layer(use)
						use(reshaped)
						local target: GuiObject? = use(selected)
						local shape = partOf(target) or target
						local width = (if shape then shape.AbsoluteSize.X else 0) + 2 * lift(use)
						local arm = scaled(use, if type(focus.size) == "number" then focus.size else 12, 1.5)
						local reach = if width > 0 then math.clamp(arm / width, 0.02, 0.45) else 0.2
						local K = ctx.types.NumberSequenceKeypoint
						return ctx.types.NumberSequence.new({
							K.new(0, 0),
							K.new(reach, 0),
							K.new(reach + 0.001, 1),
							K.new(1 - reach - 0.001, 1),
							K.new(1 - reach, 0),
							K.new(1, 0),
						})
					end,
				},
			},
			Host.UIStroke {
				Name = "Halo",
				ApplyStrokeMode = E.ApplyStrokeMode.Border,
				BorderStrokePosition = E.BorderStrokePosition.Outer,
				ZIndex = 0,
				LineJoinMode = function(use: ComposeTypes.Use): Enum.LineJoinMode
					return if layer(use).corner == "square" then E.LineJoinMode.Miter else E.LineJoinMode.Round
				end,
				Color = function(use: ComposeTypes.Use): Color3
					local wanted = layer(use).halo
					if type(wanted) == "table" then
						return ctx.types.Color3.new(wanted.r, wanted.g, wanted.b)
					end
					local ink = use(color)
					local black, white = ctx.types.Color3.new(0, 0, 0), ctx.types.Color3.new(1, 1, 1)
					return if support.contrast(ink, black) >= support.contrast(ink, white) then black else white
				end,
				Enabled = function(use: ComposeTypes.Use): boolean
					return layer(use).kind == "ring" and layer(use).halo ~= false
				end,
				Thickness = function(use: ComposeTypes.Use): number
					return math.max(1, math.round(thickness(use) / 2))
				end,
				Transparency = edgeFade,
			},
			Host.UIShadow(ringGlow),
		}
		runtime.mountFragment(function()
			return {
				Compose.keyed({
					from = function(use: ComposeTypes.Use): { GuiObject }
						use(partRevision)
						local target: GuiObject? = use(selected)
						use(reshaped)
						if target == nil then
							return {}
						end
						local image: unknown = target.SelectionImageObject
						return if not image and layer(use).kind == "glow" then { partOf(target) or target } else {}
					end,
					render = function(item: ComposeTypes.ReadOnlyValue<GuiObject>): Folder
						runtime.mount(function()
							return Host.UIStroke {
								Name = "FacetFocusGlow",
								ApplyStrokeMode = E.ApplyStrokeMode.Border,
								BorderStrokePosition = E.BorderStrokePosition.Inner,
								Color = color,
								Enabled = glowProperties.Enabled,
								Transparency = glowProperties.Transparency,
								Thickness = thickness,
							}
						end, item:peek())
						return Host.Folder { Name = "FocusGlowOwner" }
					end,
				}),
			}
		end, ring)
		local owner = selectionOwners[playerGui]
		if owner == nil then
			local created: SelectionOwner = { prior = playerGui.SelectionImageObject, rings = {} }
			owner = created
			selectionOwners[playerGui] = owner
		end
		local held = owner
		table.insert(held.rings, ring)
		playerGui.SelectionImageObject = ring
		Compose.cleanup(function()
			local index = table.find(held.rings, ring)
			if index then
				table.remove(held.rings, index)
			end
			if playerGui.SelectionImageObject == ring then
				runtime.host.render.setProperty(
					playerGui,
					"SelectionImageObject",
					held.rings[#held.rings] or held.prior
				)
			end
			if #held.rings == 0 then
				selectionOwners[playerGui] = nil
			end
		end)
		return paint
	end

	UI.environment = environmentValues(ctx, watched)
	UI.responder = ctx.responder
	local focusSection: ((GuiObject, Env.FocusSectionOptions?) -> ())? = nil
	UI.focusSection = function(group: GuiObject, options: Env.FocusSectionOptions?)
		local section = focusSection or require("./environment_focus_section")(ctx, rejectUnknown)
		focusSection = section
		section(group, options)
	end
	local worldAnchor: ((Env.WorldAnchorOptions) -> Env.WorldAnchor)? = nil
	UI.worldAnchor = function(options: Env.WorldAnchorOptions): Env.WorldAnchor
		local anchor = worldAnchor or require("./environment_world_anchor")(ctx, rejectUnknown)
		worldAnchor = anchor
		return anchor(options)
	end
end
