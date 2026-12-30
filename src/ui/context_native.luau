--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local Theme = require("./theme_types")
local themeSupport = require("./theme_support")

return function(
	ctx: Shared.Context,
	config: Shared.Config,
	services: Shared.Services,
	themes: Theme.Themes,
	observeStyled: (Instance, string) -> ComposeTypes.ReadOnlyValue<unknown>,
	authoredTheme: Shared.Input<Theme.ReadOnlyThemePackage>?
)
	local Compose, runtime, types, Host = ctx.Compose, ctx.runtime, ctx.types, ctx.Host
	local Enum = types.Enum
	local read = ctx.read
	local readNumber = ctx.read<<number>>
	local hapticWaves: { [string]: { number } } = {
		warning = { 0, 0, 10, 0.7, 40, 0, 90, 0.7, 130, 0 },
		error = { 0, 0, 8, 1, 40, 0, 80, 1, 112, 0, 152, 1, 190, 0 },
	}
	local hapticPresets: { [string]: string } =
		{ selection = "UIClick", impact = "GameplayCollision", success = "UINotification" }
	local hapticPool: { [string]: HapticEffect } = {}
	ctx.haptic = function(kind: unknown): HapticEffect?
		if kind == true then
			kind = config.pressHaptic
		end
		if kind == nil or kind == false then
			return nil
		end
		if type(kind) ~= "string" then
			return kind :: HapticEffect
		end
		local pooled = hapticPool[kind]
		if pooled then
			return pooled
		end
		local wave = hapticWaves[kind]
		assert(
			wave or hapticPresets[kind],
			`Facet haptic: unknown feedback kind '{kind}'. Use selection, impact, success, warning or error`
		)
		local effect = runtime.host.render.createNode("HapticEffect") :: HapticEffect
		effect.Name = `FacetHaptic_{kind}`
		if wave then
			effect.Type = Enum.HapticEffectType.Custom
			local keys = {}
			for index = 1, #wave, 2 do
				table.insert(
					keys,
					types.FloatCurveKey.new(wave[index], wave[index + 1], Enum.KeyInterpolationMode.Linear)
				)
			end
			effect:SetWaveformKeys(keys)
		else
			effect.Type = ((Enum.HapticEffectType :: unknown) :: { [string]: Enum.HapticEffectType })[hapticPresets[kind]]
		end
		effect.Parent = services.Workspace
		hapticPool[kind] = effect
		return effect
	end
	function ctx.watchShown(node: Instance, changed: (boolean) -> ())
		local ancestry = Compose.cell(0)
		runtime.connect(node, "AncestryChanged", function()
			ancestry:set(ancestry:peek() + 1)
		end)
		Compose.watch(function(use)
			use(ancestry)
			local sources: { ComposeTypes.ReadOnlyValue<boolean> } = {}
			local at: Instance? = node
			while at do
				if at:IsA("GuiObject") then
					table.insert(sources, ctx.observe.Visible(at))
				elseif at:IsA("LayerCollector") then
					table.insert(sources, ctx.observe.Enabled(at))
					break
				end
				at = at.Parent
			end
			Compose.watch(function(use: ComposeTypes.Use)
				for _, source in sources do
					if not use(source) then
						changed(false)
						return
					end
				end
				changed(true)
			end)
		end)
	end
	function ctx.playWhileShown(timeline: Shared.Playback, node: Instance)
		ctx.watchShown(node, function(shown: boolean)
			if shown then
				timeline:play()
			else
				timeline:pause()
			end
		end)
	end
	function ctx.pathPoints(points: { Shared.PathPoint }): { Path2DControlPoint }
		local native: { Path2DControlPoint } = {}
		for _, point in points do
			table.insert(
				native,
				types.Path2DControlPoint.new(
					types.UDim2.fromScale(point.x, point.y),
					types.UDim2.fromScale(point.inX, point.inY),
					types.UDim2.fromScale(point.outX, point.outY)
				)
			)
		end
		return native
	end
	local fades = (setmetatable({}, { __mode = "ks" }) :: unknown) :: {
		[Instance]: { source: ComposeTypes.Value<{ Shared.Input<number> }>, transparency: (ComposeTypes.Use) -> number },
	}
	function ctx.fadeTo(node: Instance, value: Shared.Input<number>): ()
		assert(fades[node], "Facet: fadeTo needs a node made by ctx.fade").source:set({ value })
	end
	function ctx.fade(
		properties: Shared.CanvasGroupProps,
		persistent: boolean?,
		chrome: boolean?,
		scrolls: boolean?
	): Frame
		local fields = properties
		local source: ComposeTypes.Value<{ Shared.Input<number> }> = Compose.cell({ fields.GroupTransparency or 0 })
		fields.GroupTransparency = nil
		local node = if scrolls
			then (Host.ScrollingFrame((properties :: unknown) :: Shared.ScrollingFrameNativeProps) :: unknown) :: Frame
			else Host.Frame((properties :: unknown) :: Shared.FrameNativeProps)
		local function amount(use: ComposeTypes.Use): number
			return readNumber(use(source)[1], use) or 0
		end
		local shown = ctx.observe.Visible(node)
		local warming = Compose.cell(false)
		local frames = services.RunService
		local function transparency(use: ComposeTypes.Use): number
			return if use(warming) then 1 else amount(use)
		end
		fades[node] = { source = source, transparency = transparency }
		local function paint(use: ComposeTypes.Use): NumberSequence
			return types.NumberSequence.new(transparency(use))
		end
		local latched = Compose.cell(true)
		local function fading(use: ComposeTypes.Use): boolean
			return chrome ~= false and use(shown) and transparency(use) > 0
		end
		-- The style sheet turns the theme stroke on again a frame after the tag goes: the stand-in waits for it.
		local edged = Compose.cell(false)
		local held: RBXScriptConnection? = nil
		local function release()
			if held then
				held:Disconnect()
				held = nil
			end
		end
		local stop = runtime.mountFragment(function()
			return {
				Compose.show(fading, function()
					release()
					edged:set(true)
					node:AddTag("facet-fading")
					Compose.cleanup(function()
						node:RemoveTag("facet-fading")
						if frames == nil then
							edged:set(false)
							return
						end
						local beats = 0
						held = frames.Heartbeat:Connect(function()
							beats += 1
							if beats >= 2 then
								release()
								edged:set(false)
							end
						end)
					end)
					return Host.UIGradient "FadePaint" { Transparency = paint }
				end),
				Compose.show(edged, function()
					return ctx.styled(
						Host.UIStroke "FadeStroke" {
							Host.UIGradient "FadePaint" {
								Transparency = function(use: ComposeTypes.Use): NumberSequence
									return if use(latched) then types.NumberSequence.new(1) else paint(use)
								end,
							},
						},
						"fade-stroke"
					)
				end),
				Compose.show(function(use: ComposeTypes.Use)
					return use(shown) and (persistent == true or amount(use) > 0)
				end, function()
					local automatic = ctx.observe.AutomaticSize(node)
					local leaving = frames ~= nil and (readNumber(source:peek()[1]) or 0) < 0.5
					local gather: (() -> ())? = nil
					if frames then
						warming:set(not leaving)
						local connection: RBXScriptConnection? = nil
						connection = frames.Heartbeat:Connect(function()
							if connection then
								connection:Disconnect()
								connection = nil
							end
							warming:set(false)
							if gather then
								gather()
							end
						end)
						Compose.cleanup(function()
							if connection then
								connection:Disconnect()
							end
							warming:set(false)
						end)
					end
					local group = Host.CanvasGroup "Fade" {
						BackgroundTransparency = 1,
						Visible = false,
						Size = function(use: ComposeTypes.Use)
							local mode = use(automatic)
							local freeX = mode == Enum.AutomaticSize.X or mode == Enum.AutomaticSize.XY
							local freeY = mode == Enum.AutomaticSize.Y or mode == Enum.AutomaticSize.XY
							return types.UDim2.fromScale(if freeX then 0 else 1, if freeY then 0 else 1)
						end,
						AutomaticSize = automatic,
						GroupTransparency = function(use: ComposeTypes.Use)
							return transparency(use)
						end,
					}
					local gui = config.guiService
					local function keepSelection(move: () -> ())
						local held = if gui then ctx.selection.get() else nil
						move()
						if gui and held and ctx.selection.get() ~= held and held:IsDescendantOf(node) then
							ctx.selection.set(held)
						end
					end
					group.Parent = node
					local function carried(child: Instance): boolean
						return child ~= group
							and not child:HasTag("facet-independent-fade")
							and (
								child:IsA("GuiBase2d")
								or child:IsA("Path2D")
								or child:IsA("Folder")
								or child:IsA("UIGridStyleLayout")
							)
					end
					gather = function()
						gather = nil
						keepSelection(function()
							for _, child: Instance in node:GetChildren() do
								if carried(child) then
									child.Parent = group
								end
							end
							group.Visible = true
						end)
					end
					assert(gather)()
					local collecting = true
					local delayed = if task == nil and frames == nil then runtime.scheduler() else nil
					runtime.connect(
						node,
						"ChildAdded",
						Compose.bindOwner(function(child: Instance)
							if collecting and carried(child) then
								local function collect()
									if collecting and child.Parent == node then
										keepSelection(function()
											child.Parent = group
										end)
									end
								end
								if delayed then
									delayed.after(0, collect)
								elseif task == nil and frames then
									local stop: (() -> ())? = nil
									stop = runtime.connect(frames, "Heartbeat", function()
										if stop then
											stop()
											stop = nil
										end
										collect()
									end)
								else
									local release: (() -> ())? = nil
									local work: thread? = nil
									work = task.defer(function()
										work = nil
										if release then
											release()
										end
										collect()
									end)
									release = Compose.cleanup(function()
										if work then
											task.cancel(work)
										end
									end)
								end
							end
						end)
					)
					Compose.cleanup(function()
						collecting = false
						keepSelection(function()
							for _, child in group:GetChildren() do
								child.Parent = node
							end
						end)
					end)
					latched:set(false)
					return Compose.fragment(function()
						return {}
					end)
				end),
			}
		end, node)
		Compose.cleanup(function()
			stop()
			release()
		end)
		return node
	end
	local liveAuthoredTheme = Compose.isValue(authoredTheme) or type(authoredTheme) == "function"
	local awaiting: { [string]: { [() -> ()]: true } } = {}
	function ctx.whenTheme(key: string, ready: (Theme.ReadOnlyThemePackage?) -> boolean, body: () -> ())
		if ready(read<<Theme.ReadOnlyThemePackage?>>(config.theme)) then
			body()
			return
		end
		if not liveAuthoredTheme then
			return
		end
		local owner = assert(Compose.currentOwner(), "Facet: build controls inside runtime.mount")
		local waiting = awaiting[key]
		if waiting == nil then
			local fresh: { [() -> ()]: true } = {}
			waiting = fresh
			awaiting[key] = fresh
			Compose.withOwner(ctx.lifetime, function()
				Compose.watch(function(use: ComposeTypes.Use)
					if ready(read<<Theme.ReadOnlyThemePackage?>>(config.theme, use)) then
						local due: { () -> () } = {}
						for entry in fresh do
							table.insert(due, entry)
						end
						table.clear(fresh)
						for _, entry in due do
							entry()
						end
					end
				end)
			end)
		end
		local pending = assert(waiting)
		local function entry()
			Compose.withOwner(owner, body)
		end
		pending[entry] = true
		Compose.cleanup(function()
			pending[entry] = nil
		end)
	end
	function ctx.skin(
		node: GuiObject,
		slot: string,
		skinOptions: Shared.SkinStateOptions?
	): (ComposeTypes.Dispose?, GuiObject?)
		if config.theme == nil then
			return nil, nil
		end
		local function skinned(package: Theme.ReadOnlyThemePackage?): boolean
			local recipe = if package then themeSupport.chromeLayer(package.chrome, slot) else nil
			return recipe ~= nil and (recipe.kind ~= "native" and recipe.kind ~= "none" or recipe.shadow ~= nil)
		end
		local function shades(package: Theme.ReadOnlyThemePackage?): boolean
			local recipe = if package then themeSupport.chromeLayer(package.chrome, slot) else nil
			local named: unknown = if recipe then recipe.shadow else nil
			local shadow: unknown = if type(named) == "string" and package
				then (package.style.shadows or {})[named]
				else named
			return type(shadow) == "table" and (shadow :: Theme.Shadow).shade ~= nil
		end
		local live = liveAuthoredTheme
		local tinted = slot == "control" and (live or shades(ctx.read<<Theme.ReadOnlyThemePackage?>>(config.theme)))
		local function hasSkin(): boolean
			return skinned(ctx.read<<Theme.ReadOnlyThemePackage?>>(config.theme))
		end
		if node:FindFirstChildWhichIsA("UIPadding") == nil then
			local pad = Host.UIPadding {}
			pad.Parent = node
		end
		if not live then
			if not hasSkin() then
				return nil, nil
			end
		end
		local stateOptions: Shared.SkinStateOptions = skinOptions or {}
		local fade = fades[node]
		local artTransparency = if stateOptions.fullPanelArtFade and fade then fade.transparency else nil
		local function independent(art: Frame): Frame
			if artTransparency then
				art:AddTag("facet-independent-fade")
			end
			return art
		end
		local function createSkin(zIndex: number): Frame
			local state = ctx.observe.GuiState(node)
			local background = observeStyled(node, "BackgroundTransparency")
			return independent(themes.skin(runtime, config.theme, slot, {
				types = types,
				target = node,
				fill = if tinted
					then (observeStyled(node, "BackgroundColor3") :: unknown) :: ComposeTypes.ReadOnlyValue<Color3>
					else nil,
				artTransparency = artTransparency,
				emphasisTheme = if stateOptions.emphasis then authoredTheme else nil,
				shadowTransparency = function(use: ComposeTypes.Use)
					local package = ctx.read<<Theme.ReadOnlyThemePackage?>>(config.theme, use)
					local recipe = if package then themeSupport.chromeLayer(package.chrome, slot) else nil
					local fill = if recipe and recipe.kind == "native"
						then math.clamp(use(background) :: number, 0, 1)
						else 0
					local seen = 1 - (if fade then fade.transparency(use) else 0)
					return 1 - (1 - fill) * seen * seen * seen
				end,
				label = if stateOptions.label ~= nil
					then stateOptions.label
					elseif node:IsA("TextButton") or node:IsA("TextLabel") then ctx.observe.Text(node)
					else nil,
				onCaption = stateOptions.onCaption,
				state = function(use: ComposeTypes.Use)
					if ctx.read(stateOptions.disabled, use) == true then
						return "disabled"
					end
					local value = use(state)
					if value == Enum.GuiState.Press then
						return "pressed"
					end
					if value == Enum.GuiState.Hover then
						return "hover"
					end
					if ctx.read(stateOptions.selected, use) == true then
						return "selected"
					end
					return "default"
				end,
				selected = function(use: ComposeTypes.Use)
					return ctx.read(stateOptions.selected, use) == true
				end,
				ZIndex = zIndex,
			}))
		end
		local function place(art: GuiObject?)
			if art and stateOptions.visible ~= nil then
				runtime.decorate(art, {
					Visible = function(use: ComposeTypes.Use): boolean
						return ctx.read(stateOptions.visible, use) ~= false
					end,
				})
			end
			if art and node:FindFirstChildWhichIsA("UIGridStyleLayout") then
				local _, chrome = runtime.mount(function()
					return Host.Folder "Chrome" {}
				end, node);
				(art :: GuiObject).Parent = chrome :: Instance
			end
		end
		if hasSkin() then
			local dispose, art = runtime.mount(function()
				return createSkin(stateOptions.ZIndex or 0)
			end, node)
			place(art :: GuiObject)
			return dispose, art :: GuiObject
		end
		ctx.whenTheme("skin:" .. slot, skinned, function()
			local _, art = runtime.mount(function()
				return independent(Host.Frame "SkinHost" {
					Size = types.UDim2.fromOffset(0, 0),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ZIndex = stateOptions.ZIndex or 0,
					createSkin(0),
				})
			end, node)
			place(art :: GuiObject)
		end)
		return nil, nil
	end
end
