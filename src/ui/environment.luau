--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local Env = require("./environment_types")
local ThemeTypes = require("./theme_types")
local adaptive = require("./adaptive")
local motion = require("./motion")
local freeze = require("./freeze")
local support = require("./theme_support")
local gameplayHold = require("./gameplay_hold")
local displayScale = require("./theme_distance")
local safeArea = require("./safe_area")
local focusNavigation = require("./focus_navigation")

local ANCHOR_KEYS: { [string]: boolean } = {
	target = true,
	padding = true,
	offscreen = true,
	occlusion = true,
	camera = true,
}

local function finite(value: unknown): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function enumName(value: unknown, fallback: string): string
	if typeof(value) == "EnumItem" then
		return value.Name
	end
	return fallback
end

type SelectionOwner = { prior: GuiObject?, rings: { GuiObject } }
local selectionOwners: { [Instance]: SelectionOwner } = setmetatable({}, { __mode = "ks" })

return function(ctx: Shared.Context, UI: Env.EnvironmentControls)
	local Compose = ctx.Compose
	local config = ctx.config
	local runtime = ctx.runtime
	local V2 = ctx.types.Vector2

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

	local function scene(): Workspace?
		return config.services.Workspace
	end

	UI.focusRing = function(playerGui: PlayerGui): Frame
		assert(Compose.currentOwner() ~= nil, "Facet UI.focusRing must run inside a component or Compose owner")
		local Host, E, D, D2 = ctx.Host, ctx.types.Enum, ctx.types.UDim, ctx.types.UDim2
		local input = config.services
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
		local service = input.UserInputService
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
				Transparency = function(use: ComposeTypes.Use): number
					return fade(use, 0.35)
				end,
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
				Transparency = function(use: ComposeTypes.Use): number
					return fade(use, 0.35)
				end,
			},
			Host.UIShadow((function()
				local properties = table.clone(glowProperties)
				properties.Enabled = function(use: ComposeTypes.Use): boolean
					return use(selected) == nil and layer(use).kind == "glow" and shown(use)
				end
				return properties
			end)()),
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

	local function layoutSize(node: GuiBase2d): ComposeTypes.ReadOnlyValue<Vector2>
		assert(
			Compose.currentOwner() ~= nil,
			"Facet environment.layoutSize must run inside a component or Compose owner"
		)
		local measured = ctx.layoutSize(node)
		local held: Vector2? = nil
		return Compose.formula(function(use: ComposeTypes.Use): Vector2
			local size = use(measured)
			local previous = held
			local at: Instance? = node
			while at do
				local zoom: unknown = at:GetAttribute("FacetTransitionZoom")
				if previous and type(zoom) == "number" and zoom ~= 1 then
					return previous
				end
				at = at.Parent
			end
			held = size
			return size
		end)
	end
	local windowFocus = Compose.createSharedResource(function(): (ComposeTypes.ReadOnlyValue<boolean>, () -> ())
		local focused = Compose.cell(true)
		local owner = Compose.createRootOwner(function()
			local parent = config.inputParent
			local window = if parent and parent:IsA("PluginGui") then parent else config.userInputService
			if window then
				runtime.connect(window, "WindowFocusReleased", function()
					focused:set(false)
				end)
				runtime.connect(window, "WindowFocused", function()
					focused:set(true)
				end)
			end
		end, runtime.reactor)
		return focused, owner.dispose
	end)
	local function build(source: Env.EnvironmentSource?): Env.Environment
		local node: Instance? = source
		if node == nil then
			local world = scene()
			node = if world then world.CurrentCamera else nil
		end
		local screenSize = if node and node:IsA("GuiBase2d")
			then watched(node, ctx.observe.AbsoluteSize, V2.zero)
			elseif node and node:IsA("Camera") then watched(node, ctx.observe.ViewportSize, V2.zero)
			else Compose.cell(V2.zero)
		local unit = if node and node:IsA("GuiBase2d") then ctx.layoutUnit(node) else nil
		local forced = if source == nil and config.environment then config.environment.viewportSize else nil
		local last: Vector2 = V2.zero
		local viewportSize: ComposeTypes.ReadOnlyValue<Vector2> = Compose.formula(
			function(use: ComposeTypes.Use): Vector2
				local size = ctx.read(forced, use)
				if size == nil then
					local native = use(screenSize)
					size = if unit and typeof(native) == "Vector2" then native / use(unit) else native
				end
				if typeof(size) == "Vector2" and size.X >= 2 and size.Y >= 2 then
					last = size
				end
				return last
			end
		)
		local function derived<T>(body: (ComposeTypes.Use) -> T): ComposeTypes.ReadOnlyValue<T>
			return Compose.formula(body)
		end
		local viewportWidth = derived(function(use: ComposeTypes.Use): number
			return use(viewportSize).X
		end)
		local viewportHeight = derived(function(use: ComposeTypes.Use): number
			return use(viewportSize).Y
		end)
		local tenFoot = ctx.tenFoot()
		local sizeClass = derived(function(use: ComposeTypes.Use): Env.SizeClass
			local class: Env.SizeClass = adaptive.sizeClass(use(viewportWidth))
			return if class == "wide" and tenFoot(use) then "regular" else class
		end)
		local heightClass = derived(function(use: ComposeTypes.Use): Env.HeightClass
			local class: Env.HeightClass = adaptive.heightClass(use(viewportHeight))
			return if class == "tall" and tenFoot(use) then "medium" else class
		end)
		local function atLeast(target: Env.SizeClass): ComposeTypes.ReadOnlyValue<boolean>
			local wanted: Env.SizeClass = target
			assert(
				target == "compact" or target == "regular" or target == "wide",
				"Facet environment.atLeast expects compact, regular or wide"
			)
			return derived(function(use: ComposeTypes.Use): boolean
				local current = use(sizeClass)
				return adaptive.sizeClassAtLeast(current, wanted)
			end)
		end
		local gui = config.guiService
		local input = config.userInputService
		local primaryInput = ctx.effectiveInput()
		local mouse = watched(input, ctx.observe.MouseEnabled, false)
		local touch = watched(input, ctx.observe.TouchEnabled, false)
		local gamepad = watched(input, ctx.observe.GamepadEnabled, false)
		local keyboard = watched(input, ctx.observe.KeyboardEnabled, false)
		local interactionClasses = derived(function(use: ComposeTypes.Use): Env.InteractionClasses
			local classes: Env.InteractionClasses = {
				primary = "pointer",
				pointer = use(mouse) == true,
				touch = use(touch) == true,
				gamepad = use(gamepad) == true,
				keyboard = use(keyboard) == true,
			}
			local primary = primaryInput(use)
			classes.primary = if primary == "Touch"
				then "touch"
				elseif primary == "Gamepad" then "gamepad"
				else "pointer"
			if classes.primary == "pointer" then
				classes.pointer = true
			elseif classes.primary == "touch" then
				classes.touch = true
			else
				classes.gamepad = true
			end
			return freeze(classes)
		end)
		local effectiveInput = derived(function(use: ComposeTypes.Use): "Touch" | "Gamepad" | "KeyboardAndMouse"
			return primaryInput(use)
		end)
		local displayRaw = watched(gui, ctx.observe.ViewportDisplaySize, nil)
		local displaySize = derived(function(use: ComposeTypes.Use): Env.DisplaySize
			local name = enumName(use(displayRaw), "Medium")
			return if name == "Small" or name == "Large" then name else "Medium"
		end)
		local textRaw = watched(gui, ctx.observe.PreferredTextSize, nil)
		local preferredTextSize = derived(function(use: ComposeTypes.Use): string
			return enumName(use(textRaw), "Medium")
		end)
		local topbar = watched(gui, ctx.observe.TopbarInset, nil)
		local topbarInset = derived(function(use: ComposeTypes.Use): Rect
			local inset = use(topbar)
			return if typeof(inset) == "Rect" then inset else ctx.types.Rect.new()
		end)
		local topbarControlDiameter = derived(function(use: ComposeTypes.Use): number
			use(viewportSize)
			local nativeTenFoot = false
			if gui then
				local service = gui
				local ok, value = pcall(function()
					return service:IsTenFootInterface()
				end)
				nativeTenFoot = ok and value == true
			end
			return math.round(use(topbarInset).Height * (if nativeTenFoot then 0.5 else 0.75))
		end)
		local bars = safeArea.bars(ctx, input)
		local zoneRevision = safeArea.zoneRevision(ctx, gui)
		local safeInsets = derived(function(use: ComposeTypes.Use): Env.SafeInsets
			use(screenSize)
			use(viewportSize)
			use(topbar)
			use(zoneRevision)
			return safeArea.insets(ctx, gui, bars, use)
		end)
		local overscan = derived(function(use: ComposeTypes.Use): Env.SafeInsets
			local authored =
				ctx.read<<Env.SafeInsets | "none"?>>(config.environment and config.environment.overscanInsets, use)
			if authored == "none" or (authored == nil and not tenFoot(use)) then
				return freeze({ top = 0, left = 0, bottom = 0, right = 0 })
			end
			if type(authored) == "table" then
				return freeze(table.clone(authored))
			end
			local size = use(viewportSize)
			return adaptive.overscanInsets(size.X, size.Y)
		end)
		local level = motion.level(ctx)
		local isTenFoot = derived(function(use: ComposeTypes.Use): boolean
			return tenFoot(use)
		end)
		local metricScale = derived(function(use: ComposeTypes.Use): number
			local package = ctx.read<<ThemeTypes.ReadOnlyThemePackage?>>(config.theme, use)
			return displayScale.resolutionScale(package) * (if use(isTenFoot) then adaptive.TEN_FOOT_SCALE else 1)
		end)
		local textService = config.services
		local function textFactor(role: string, use: ComposeTypes.Use): number
			local path = `typography.{role}.size`
			local authored = ctx.metric(path, use, true)
			local chosen = ctx.metric(path, use)
			use(preferredTextSize)
			local engine = 1
			local service = textService.TextService
			if service and authored > 0 then
				local ok, bounds = pcall(function()
					return service:GetTextSize("Mg", authored, ctx.types.Enum.Font.SourceSans, V2.new(100000, 100000))
				end)
				if ok and typeof(bounds) == "Vector2" and bounds.Y > 0 then
					engine = math.max(1, bounds.Y / authored)
				end
			end
			return engine * (if authored > 0 then chosen / authored else 1)
		end
		local function scaled(value: number | string, relativeTo: string?): ComposeTypes.ReadOnlyValue<number>
			assert(
				relativeTo == nil
					or (type(relativeTo) == "string" and pcall(ctx.metric, `typography.{relativeTo}.size`, nil, nil)),
				"Facet environment.scaled relativeTo must be a type role"
			)
			if type(value) == "string" then
				ctx.metric(value)
				return derived(function(use: ComposeTypes.Use): number
					local length = ctx.metric(value, use)
					return if relativeTo then length * textFactor(relativeTo, use) else length
				end)
			end
			assert(
				type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge,
				"Facet environment.scaled expects a finite number or a theme metric path"
			)
			return derived(function(use: ComposeTypes.Use): number
				local length = value * use(metricScale)
				return if relativeTo then length * textFactor(relativeTo, use) else length
			end)
		end
		local environment: Env.Environment = freeze({
			viewportSize = viewportSize,
			viewportWidth = viewportWidth,
			viewportHeight = viewportHeight,
			sizeClass = sizeClass,
			heightClass = heightClass,
			orientation = derived(function(use: ComposeTypes.Use): Env.Orientation
				local size = use(viewportSize)
				return adaptive.orientationFor(size.X, size.Y)
			end),
			isCompact = derived(function(use: ComposeTypes.Use): boolean
				return use(sizeClass) == "compact"
			end),
			isRegular = derived(function(use: ComposeTypes.Use): boolean
				return use(sizeClass) == "regular"
			end),
			isWide = derived(function(use: ComposeTypes.Use): boolean
				return use(sizeClass) == "wide"
			end),
			isRegularOrWider = atLeast("regular"),
			isShort = derived(function(use: ComposeTypes.Use): boolean
				return use(heightClass) == "short"
			end),
			isTall = derived(function(use: ComposeTypes.Use): boolean
				return use(heightClass) == "tall"
			end),
			thumbTarget = derived(function(use: ComposeTypes.Use): number
				local size = use(viewportSize)
				local short = math.min(size.X, size.Y)
				return ctx.metric(if short <= 500 then "targetSizes.thumb" else "targetSizes.thumbLarge", use)
			end),
			isLandscape = derived(function(use: ComposeTypes.Use): boolean
				local size = use(viewportSize)
				return size.X > size.Y
			end),
			axis = derived(function(use: ComposeTypes.Use): "x" | "y"
				return adaptive.axisFor(use(viewportWidth))
			end),
			atLeast = atLeast,
			interactionClasses = interactionClasses,
			effectiveInput = effectiveInput,
			displaySize = displaySize,
			isTenFoot = isTenFoot,
			viewingDistanceSource = derived(function(use: ComposeTypes.Use): "authored" | "inferred"
				return if ctx.viewingDistance(use) == "automatic" then "inferred" else "authored"
			end),
			metricScale = metricScale,
			scaled = scaled,
			layoutSize = layoutSize,
			overscanInsets = overscan,
			navPlacement = derived(function(use: ComposeTypes.Use): adaptive.NavPlacement
				return adaptive.navPlacement({
					sizeClass = use(sizeClass),
					heightClass = use(heightClass),
					primary = use(interactionClasses).primary,
					displaySize = use(displaySize),
					tenFoot = use(isTenFoot),
				})
			end),
			safeInsets = safeInsets,
			topbarInset = topbarInset,
			topbarControlDiameter = topbarControlDiameter,
			gameplaySuspended = gameplayHold.suspended(ctx),
			ownsInput = gameplayHold.owned(ctx),
			windowFocused = windowFocus(),
			preferredTextSize = preferredTextSize,
			reducedMotion = derived(function(use: ComposeTypes.Use): boolean
				return level(use) ~= "normal"
			end),
			motionLevel = derived(function(use: ComposeTypes.Use): Shared.MotionLevel
				return level(use)
			end),
		})
		return environment
	end

	local current: Env.Environment? = nil
	local acquire = Compose.createSharedResource(function(): (Env.Environment, () -> ())
		local built: Env.Environment? = nil
		local scope = Compose.createRootOwner(function()
			built = build(nil)
		end, runtime.reactor)
		local environment = assert(built)
		current = environment
		return environment,
			function()
				if current == environment then
					current = nil
				end
				scope.dispose()
			end
	end)
	UI.environment = function(source: Env.EnvironmentSource?): Env.Environment
		local owned = Compose.currentOwner() ~= nil
		if source == nil and not owned and current ~= nil then
			return current
		end
		assert(
			owned,
			"Facet UI.environment must run inside a component or Compose owner. Call it once at the top of the component and read its fields with use()."
		)
		if source == nil then
			return acquire()
		end
		return build(source)
	end

	UI.responder = ctx.responder
	local SECTION_KEYS: { [string]: boolean } = {
		navigation = true,
		entry = true,
		preferred = true,
		focusOnAppear = true,
		returnFocus = true,
	}
	UI.focusSection = function(group: GuiObject, options: Env.FocusSectionOptions?)
		assert(Compose.currentOwner() ~= nil, "Facet UI.focusSection must run inside a component or Compose owner")
		assert(
			group ~= nil and group.IsA ~= nil and group:IsA("GuiObject"),
			"Facet UI.focusSection expects a GuiObject"
		)
		local settings: Env.FocusSectionOptions = options or {}
		local fields: unknown = settings
		assert(type(fields) == "table")
		for key in fields do
			assert(
				type(key) == "string" and SECTION_KEYS[key] == true,
				`Facet UI.focusSection: unknown option '{tostring(key)}'`
			)
		end
		local entry = settings.entry or "restore"
		assert(
			entry == "restore" or entry == "first" or entry == "nearest",
			"Facet UI.focusSection: entry must be restore, first or nearest"
		)
		local appear = settings.focusOnAppear
		assert(
			appear == nil or type(appear) == "boolean" or (type(appear) == "string" and appear ~= ""),
			"Facet UI.focusSection: focusOnAppear is a boolean or a descendant name"
		)
		local gui = config.guiService
		if gui == nil then
			return
		end
		if settings.navigation then
			focusNavigation(ctx, group, settings.navigation)
		end
		local function usable(node: GuiObject?): boolean
			return node ~= nil
				and node:IsDescendantOf(group)
				and node.Selectable
				and node.Visible
				and node:FindFirstAncestorWhichIsA("LayerCollector") ~= nil
		end
		local function ordered(node: Instance, into: { GuiObject })
			local children = node:GetChildren()
			local index: { [Instance]: number } = {}
			for position, child in children do
				index[child] = position
			end
			table.sort(children, function(a: Instance, b: Instance): boolean
				local left = if a:IsA("GuiObject") then a.LayoutOrder else 0
				local right = if b:IsA("GuiObject") then b.LayoutOrder else 0
				return if left ~= right then left < right else index[a] < index[b]
			end)
			for _, child in children do
				if child:IsA("GuiObject") then
					if not child.Visible then
						continue
					end
					if child.Selectable then
						table.insert(into, child)
					end
				end
				ordered(child, into)
			end
		end
		local function named(name: string): GuiObject?
			local at: Instance? = group
			for part in string.gmatch(name, "[^/]+") do
				at = if at then at:FindFirstChild(part, true) else nil
			end
			return if at and at:IsA("GuiObject") and usable(at) then at else nil
		end
		local function first(): GuiObject?
			local list: { GuiObject } = {}
			ordered(group, list)
			return list[1]
		end
		local selected = ctx.selection.observe()
		local last: GuiObject? = nil
		local inside = false
		Compose.watch(function(use: ComposeTypes.Use)
			local current: GuiObject? = use(selected)
			local entered = current ~= nil and current:IsDescendantOf(group)
			if entered and not inside and entry ~= "nearest" then
				local target: GuiObject? = nil
				if entry == "first" then
					target = first()
				elseif usable(last) then
					target = last
				elseif settings.preferred then
					target = named(settings.preferred)
				end
				inside = true
				if target and target ~= current then
					ctx.selection.set(target)
					return
				end
			end
			inside = entered
			if entered then
				last = current
			end
		end)
		if appear or settings.returnFocus then
			local input = config.userInputService
			local before: GuiObject? = nil
			local layer: LayerCollector? = nil
			local function claim()
				local at = group:FindFirstAncestorWhichIsA("LayerCollector")
				if layer or at == nil then
					return
				end
				layer, before = at, ctx.selection.get()
				local navigating = before ~= nil
					or (input ~= nil and input.PreferredInput == ctx.types.Enum.PreferredInput.Gamepad)
				if not navigating or not appear then
					return
				end
				local target = if type(appear) == "string" then named(appear) else first()
				local placed = pcall(function()
					if target then
						ctx.selection.set(target)
					elseif appear == true then
						gui:Select(group)
					end
				end)
				if not placed then
					layer = nil
				end
			end
			runtime.connect(group, "AncestryChanged", claim)
			claim()
			if settings.returnFocus then
				local held, returned = false, false
				local function restore()
					returned = true
					local target = before
					if target and target.Selectable and not ctx.selection.hidden(target) then
						ctx.selection.set(target)
					elseif target and layer then
						gui:Select(layer)
					end
				end
				Compose.watch(function(use: ComposeTypes.Use)
					local current: GuiObject? = use(selected)
					local within = current ~= nil and current:IsDescendantOf(group)
					if
						held
						and not within
						and not returned
						and group:FindFirstAncestorWhichIsA("LayerCollector") == nil
					then
						restore()
						return
					end
					held = within
				end)
				Compose.cleanup(function()
					local current = ctx.selection.get()
					if returned or before == nil or (current ~= nil and not current:IsDescendantOf(group)) then
						return
					end
					restore()
				end)
			end
		end
	end
	local HIDDEN_POINT: Env.WorldAnchorPoint = { visible = false }
	local OCCLUDED_POINT: Env.WorldAnchorPoint = { visible = false, occluded = true }
	local anchorPollers: { [() -> ()]: true } = {}
	local stopAnchors: (() -> ())? = nil
	local function stopAnchorHook()
		local stop = stopAnchors
		if stop ~= nil and next(anchorPollers) == nil then
			stopAnchors = nil
			stop()
		end
	end
	local function stepAnchors()
		for step in anchorPollers do
			step()
		end
	end
	local function pollAnchors()
		ctx.runtime:batch(stepAnchors)
	end
	local function afterCamera(): ComposeTypes.FrameOptions
		local ok, last = pcall(function(): number
			return ctx.types.Enum.RenderPriority.Last.Value
		end)
		return { phase = "RenderStep", priority = if ok and type(last) == "number" then last else 2000 }
	end
	local function addAnchorPoller(poller: () -> ()): boolean
		local frames = runtime.host.frames
		if frames == nil then
			return false
		end
		anchorPollers[poller] = true
		if stopAnchors == nil then
			local scope = Compose.createRootOwner(function()
				if frames.onPhase == nil or not pcall(runtime.onFrame, pollAnchors, afterCamera()) then
					runtime.onFrame(pollAnchors)
				end
			end, runtime.reactor)
			stopAnchors = scope.dispose
		end
		return true
	end
	UI.worldAnchor = function(options: Env.WorldAnchorOptions): Env.WorldAnchor
		assert(type(options) == "table", "Facet UI.worldAnchor expects an options table")
		local fields: unknown = options
		assert(type(fields) == "table")
		for key in fields do
			assert(
				type(key) == "string" and ANCHOR_KEYS[key] == true,
				`Facet UI.worldAnchor: unknown option '{tostring(key)}'`
			)
		end
		assert(options.target ~= nil, "Facet UI.worldAnchor: target is required")
		local padding = if options.padding == nil then 0.15 else options.padding
		assert(
			finite(padding) and padding >= 0 and padding <= 1,
			"Facet UI.worldAnchor: padding must be a fraction from 0 to 1"
		)
		assert(
			options.offscreen == nil or options.offscreen == "hide" or options.offscreen == "retain",
			"Facet UI.worldAnchor: offscreen must be hide or retain"
		)
		assert(
			options.occlusion == nil or type(options.occlusion) == "boolean",
			"Facet UI.worldAnchor: occlusion must be a boolean"
		)
		local world = scene()
		local targetOption = options.target
		local cameraOption = options.camera
		local dynamicTarget = Compose.isValue(targetOption) or type(targetOption) == "function"
		local dynamicCamera = Compose.isValue(cameraOption) or type(cameraOption) == "function"
		local staticTarget: (BasePart | Model | Player)? = if dynamicTarget
			then nil
			else ctx.read<<BasePart | Model | Player?>>(targetOption)
		local staticCamera: Camera? = if dynamicCamera then nil else ctx.read<<Camera?>>(cameraOption)
		local retainOffscreen = options.offscreen == "retain"
		local checkOcclusion = options.occlusion == true
		local cachedFound: (BasePart | Model | Player)? = nil
		local cachedPart: BasePart? = nil
		local cachedModel: Model? = nil
		local cachedPlayer: Player? = nil
		local cornerX: { number }? = nil
		local cornerY: { number }? = nil
		local function sample(): Env.WorldAnchorPoint
			local place = world
			local found: (BasePart | Model | Player)? = if dynamicTarget
				then ctx.read<<BasePart | Model | Player?>>(targetOption)
				else staticTarget
			local chosen: Camera? = if dynamicCamera then ctx.read<<Camera?>>(cameraOption) else staticCamera
			local camera = chosen or (if place then place.CurrentCamera else nil)
			if found == nil or camera == nil or place == nil then
				return HIDDEN_POINT
			end
			if found ~= cachedFound then
				cachedFound = found
				cachedPart, cachedModel, cachedPlayer = nil, nil, nil
				if found:IsA("BasePart") then
					cachedPart = found
				elseif found:IsA("Model") then
					cachedModel = found
				elseif found:IsA("Player") then
					cachedPlayer = found
				else
					error("Facet UI.worldAnchor: target must be a BasePart, Model or Player", 0)
				end
			end
			local target: Instance?
			local frame: CFrame, size: Vector3
			if cachedPart ~= nil then
				if cachedPart.Parent ~= place and not cachedPart:IsDescendantOf(place) then
					return HIDDEN_POINT
				end
				target = cachedPart
				frame, size = cachedPart.CFrame, cachedPart.Size
			elseif cachedModel ~= nil then
				if
					not cachedModel:IsDescendantOf(place) or not cachedModel:FindFirstChildWhichIsA("BasePart", true)
				then
					return HIDDEN_POINT
				end
				target = cachedModel
				frame, size = cachedModel:GetBoundingBox()
			elseif cachedPlayer ~= nil then
				local character = cachedPlayer.Character
				if character == nil or not character:IsDescendantOf(place) then
					return HIDDEN_POINT
				end
				target = character
				if character:IsA("Model") then
					if not character:FindFirstChildWhichIsA("BasePart", true) then
						return HIDDEN_POINT
					end
					frame, size = character:GetBoundingBox()
				elseif character:IsA("BasePart") then
					frame, size = character.CFrame, character.Size
				else
					return HIDDEN_POINT
				end
			else
				return HIDDEN_POINT
			end
			if checkOcclusion and target ~= nil then
				local origin = camera.CFrame.Position
				local hit = place:Raycast(origin, frame.Position - origin)
				if hit then
					local hitInstance: Instance = hit.Instance
					local targetInstance: Instance = target
					if hitInstance ~= targetInstance and not hitInstance:IsDescendantOf(targetInstance) then
						return OCCLUDED_POINT
					end
				end
			end
			local near = math.abs(camera.NearPlaneZ)
			local view = camera.ViewportSize
			if retainOffscreen then
				local point = camera:WorldToViewportPoint(frame.Position)
				if not finite(point.X) or not finite(point.Y) or not finite(point.Z) then
					return HIDDEN_POINT
				end
				local x, y = point.X, point.Y
				local onscreen = point.Z > near and x >= 0 and y >= 0 and x <= view.X and y <= view.Y
				if point.Z <= 0 then
					local dx, dy = view.X * 0.5 - x, view.Y * 0.5 - y
					local length = math.sqrt(dx * dx + dy * dy)
					if length < 0.001 then
						dx, dy, length = 0, 1, 1
					end
					local reach = math.max(view.X, view.Y) * 2
					x, y = view.X * 0.5 + dx / length * reach, view.Y * 0.5 + dy / length * reach
				end
				return { x = x, y = y, visible = true, onscreen = onscreen, clearance = 0 }
			end
			local xs: { number } = cornerX or table.create(8, 0)
			local ys: { number } = cornerY or table.create(8, 0)
			cornerX, cornerY = xs, ys
			local pos = frame.Position
			local rx = frame.RightVector * (size.X * 0.5)
			local uy = frame.UpVector * (size.Y * 0.5)
			local lz = frame.LookVector * (size.Z * 0.5)
			local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
			local count = 0
			for sx = -1, 1, 2 do
				local cx = pos + rx * sx
				for sy = -1, 1, 2 do
					local cxy = cx + uy * sy
					for sz = -1, 1, 2 do
						local p = camera:WorldToViewportPoint(cxy + lz * sz)
						if not finite(p.X) or not finite(p.Y) or not finite(p.Z) or p.Z <= near then
							return HIDDEN_POINT
						end
						if p.X < minX then
							minX = p.X
						end
						if p.Y < minY then
							minY = p.Y
						end
						if p.X > maxX then
							maxX = p.X
						end
						if p.Y > maxY then
							maxY = p.Y
						end
						count += 1
						xs[count] = p.X
						ys[count] = p.Y
					end
				end
			end
			local x, y = (minX + maxX) * 0.5, (minY + maxY) * 0.5
			if x < 0 or y < 0 or x > view.X or y > view.Y then
				return HIDDEN_POINT
			end
			local maxDistSq = 0
			for i = 1, 8 do
				local dx, dy = xs[i] - x, ys[i] - y
				local distSq = dx * dx + dy * dy
				if distSq > maxDistSq then
					maxDistSq = distSq
				end
			end
			return { x = x, y = y, clearance = math.sqrt(maxDistSq) * (1 + padding), visible = true }
		end
		local anchor = Compose.cell(sample())
		local poller: (() -> ())? = nil
		do
			local function step()
				local ok, fresh = pcall(sample)
				local nextValue: Env.WorldAnchorPoint = if ok then fresh else HIDDEN_POINT
				local old = anchor:peek()
				if
					old.visible ~= nextValue.visible
					or old.x ~= nextValue.x
					or old.y ~= nextValue.y
					or old.clearance ~= nextValue.clearance
					or old.onscreen ~= nextValue.onscreen
					or old.occluded ~= nextValue.occluded
				then
					anchor:set(nextValue)
				end
			end
			if addAnchorPoller(step) then
				poller = step
			end
		end
		local disposed = false
		local function dispose()
			if disposed then
				return
			end
			disposed = true
			if poller ~= nil then
				anchorPollers[poller] = nil
				poller = nil
				stopAnchorHook()
			end
			anchor:set(HIDDEN_POINT)
		end
		if Compose.currentOwner() then
			Compose.cleanup(dispose)
		end
		local handle: Env.WorldAnchor = { anchor = anchor, dispose = dispose }
		return freeze(handle)
	end
end
