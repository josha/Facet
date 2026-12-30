--!strict
local Shared = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local InputProps = require("./input_props")
local ThemeTypes = require("./theme_types")
local adaptive = require("./adaptive")
local decoration = require("./native_decoration")
local inputKit = require("./input_kit")

return function(ctx: Shared.Context, kit: inputKit.Kit, validTextSize: ((string | number)?) -> boolean)
	local runtime, Host, Compose = ctx.runtime, ctx.Host, ctx.Compose
	local read = ctx.read
	local D2, V2, E = ctx.types.UDim2, ctx.types.Vector2, ctx.types.Enum
	local typeRoles = kit.typeRoles
	local contentGap = 8
	local typeRoleTags: { [string]: string } = {}
	for name in typeRoles do
		typeRoleTags[name] = "facet-type-" .. name
	end
	local function captioned(package: ThemeTypes.ReadOnlyThemePackage?): boolean
		local recipe = package and package.chrome and package.chrome.control
		return recipe ~= nil and recipe.kind ~= "native" and recipe.kind ~= "none"
	end
	local function tightPadding(
		node: TextButton,
		controlSize: Shared.Input<Shared.ControlSize?>?,
		use: ComposeTypes.Use
	): number
		local unit = 1
		local at: Instance? = node
		while at do
			local transform = at:FindFirstChildWhichIsA("UIScale")
			if transform then
				unit *= transform.Scale
			end
			at = at.Parent
		end
		local package = read<<ThemeTypes.ReadOnlyThemePackage?>>(ctx.config.theme, use)
		local skin = package and package.chrome and package.chrome.control
		local carve: ThemeTypes.Insets = if skin then skin.contentInsets or {} else {}
		return (2 * ctx.controlSize(controlSize, "paddingX", use) + (carve.left or 0) + (carve.right or 0)) * unit
	end
	local function mountButtonTighten(
		owner: ComposeTypes.Owner,
		node: TextButton,
		controlSize: Shared.Input<Shared.ControlSize?>?,
		getCaptionFits: () -> ComposeTypes.Value<boolean>?
	)
		Compose.withOwner(owner, function()
			local sizing, words = ctx.observe.AutomaticSize(node), ctx.observe.Text(node)
			local fits: ComposeTypes.ReadOnlyValue<boolean>? = nil
			local box: ComposeTypes.ReadOnlyValue<Vector2>? = nil
			local measured: string? = nil
			local function setTight(now: boolean)
				if node:HasTag("facet-button-tight") ~= now then
					if now then
						node:AddTag("facet-button-tight")
					else
						node:RemoveTag("facet-button-tight")
					end
				end
			end
			Compose.watch(function(use: ComposeTypes.Use)
				local grows = use(sizing)
				if grows == E.AutomaticSize.X or grows == E.AutomaticSize.XY or use(words) == "" then
					measured = nil
					setTight(false)
					return
				end
				if fits == nil or box == nil then
					Compose.withOwner(owner, function()
						fits, box = ctx.observe.TextFits(node), ctx.observe.AbsoluteSize(node)
					end)
				end
				use(assert(box))
				use(assert(fits))
				local captionFits = getCaptionFits()
				local width, whole = node.AbsoluteSize.X, node.TextFits and (captionFits == nil or use(captionFits))
				local tight = node:HasTag("facet-button-tight")
				if not tight and (whole or width <= 0) then
					return
				end
				local points, face = ctx.observeStyled.TextSize(node), ctx.observeStyled.FontFace(node)
				local metrics = `{width}|{use(words)}|{use(points)}|{use(face)}`
				if metrics ~= measured and tight then
					measured = metrics
					local drawn = node.TextBounds.X
					local padding = tightPadding(node, controlSize, use)
					if drawn == 0 or (whole and drawn + padding <= width) then
						setTight(false)
						tight = false
					end
				end
				if not whole and width > 0 and not tight then
					measured = metrics
					setTight(true)
				end
			end)
			Compose.cleanup(function()
				setTight(false)
			end)
		end)
	end
	local function mountButtonCaption(
		node: TextButton,
		needsCaption: (ComposeTypes.Use?) -> boolean,
		ensureCaptionFits: () -> ComposeTypes.Value<boolean>,
		tighten: (() -> ())?
	): GuiObject
		Compose.cleanup(function()
			node:RemoveTag("facet-button-captioned")
		end)
		local labelProps: Shared.TextLabelProps = {
			Name = "Label",
			Size = D2.fromScale(1, 1),
			AutomaticSize = E.AutomaticSize.None,
			ZIndex = 1,
			Text = ctx.observe.Text(node),
			TextColor3 = ctx.observeStyled.TextColor3(node),
			FontFace = ctx.observeStyled.FontFace(node),
			TextSize = ctx.observeStyled.TextSize(node),
			TextXAlignment = ctx.observeStyled.TextXAlignment(node),
			TextYAlignment = ctx.observeStyled.TextYAlignment(node),
			TextWrapped = ctx.observeStyled.TextWrapped(node),
			RichText = ctx.observeStyled.RichText(node),
			TextScaled = ctx.observeStyled.TextScaled(node),
			TextTruncate = ctx.observeStyled.TextTruncate(node),
			LineHeight = ctx.observeStyled.LineHeight(node),
		}
		local label = ctx.styled(ctx.text(labelProps), "button-caption")
		local captionCell = ensureCaptionFits()
		local fits, size = ctx.observe.TextFits(label), ctx.observe.AbsoluteSize(label)
		Compose.watch(function(use: ComposeTypes.Use)
			use(size)
			use(fits)
			local whole = not needsCaption(use) or label.TextFits
			captionCell:set(whole)
			if not whole and tighten then
				tighten()
			end
		end)
		local boundary = decoration(Compose, runtime, ctx.types, node, label, { inset = true })
		Compose.watch(function(use: ComposeTypes.Use)
			local visible = needsCaption(use)
			boundary.Visible = visible
			if visible then
				node:AddTag("facet-button-captioned")
			else
				node:RemoveTag("facet-button-captioned")
			end
		end)
		return boundary
	end
	local function sized(label: TextLabel | TextButton, textSize: Shared.Input<(number | Shared.TextRole)?>?)
		if textSize == nil then
			return
		end
		local fallback: string? = nil
		for role, tagged in typeRoleTags do
			if label:HasTag(tagged) then
				fallback = role
			end
		end
		local activeRole: string? = fallback
		local tenFoot = ctx.tenFoot()
		local function apply(value: (string | number)?, use: ComposeTypes.Use?)
			assert(validTextSize(value), "Facet.Button: textSize must be a type role or a positive number")
			local role = if type(value) == "string" then value elseif value == nil then fallback else nil
			if role ~= activeRole then
				if activeRole ~= nil then
					label:RemoveTag(typeRoleTags[activeRole])
				end
				if role ~= nil then
					label:AddTag(typeRoleTags[role])
				end
				activeRole = role
			elseif role ~= nil and not label:HasTag(typeRoleTags[role]) then
				label:AddTag(typeRoleTags[role])
			end
			if type(value) == "number" then
				label.TextSize = if tenFoot(use)
					then math.max(adaptive.MIN_TEN_FOOT_TEXT_SIZE, math.round(value * adaptive.TEN_FOOT_SCALE))
					else math.max(adaptive.MIN_TEXT_SIZE, value)
			else
				label:ResetPropertyToDefault("TextSize")
			end
		end
		Compose.watch(function(use: ComposeTypes.Use)
			apply(read<<(number | Shared.TextRole)?>>(textSize, use), use)
		end)
	end
	local function fit(
		node: TextButton,
		controlSize: Shared.Input<Shared.ControlSize?>?,
		getCaptionFits: () -> ComposeTypes.Value<boolean>?
	): () -> ()
		local owner = assert(Compose.currentOwner())
		local detach: ComposeTypes.Dispose?
		local attached = false
		local fitting: RBXScriptConnection? = nil
		local function attach()
			local grows = node.AutomaticSize
			if attached or grows == E.AutomaticSize.X or grows == E.AutomaticSize.XY then
				return
			end
			attached = true
			if fitting then
				fitting:Disconnect()
				fitting = nil
			end
			if detach then
				detach()
				detach = nil
			end
			mountButtonTighten(owner, node, controlSize, getCaptionFits)
		end
		if node.TextFits then
			local connection = node:GetPropertyChangedSignal("TextFits"):Connect(function()
				if not node.TextFits then
					attach()
				end
			end)
			fitting = connection
			detach = Compose.cleanup(function()
				connection:Disconnect()
			end)
		else
			attach()
		end
		return attach
	end
	local function floor(
		spec: InputProps.ButtonProps,
		plateFloor: (ComposeTypes.Use?) -> number,
		targetWidth: (number, ComposeTypes.Use?) -> number
	): UISizeConstraint
		return Host.UISizeConstraint {
			MinSize = function(use: ComposeTypes.Use): Vector2
				local package = read<<ThemeTypes.ReadOnlyThemePackage?>>(ctx.config.theme, use)
				local skin = package and package.chrome and package.chrome.control
				local carve: ThemeTypes.Insets = if skin then skin.contentInsets or {} else {}
				local minimum = plateFloor(use)
				local leadingGlyph, trailingGlyph = read(spec.icon, use), read(spec.trailingIcon, use)
				local glyphs = (if spec.glyph or (leadingGlyph ~= nil and leadingGlyph ~= "") then 1 else 0)
					+ (if trailingGlyph ~= nil and trailingGlyph ~= "" then 1 else 0)
				local glyphSide = ctx.controlSize(
					if spec.controlSize ~= nil then spec.controlSize else ctx.config.controlSize,
					"iconSize",
					use
				)
				local caption = read(spec.label, use)
				local captioned = caption ~= nil and caption ~= ""
				local content = if captioned
					then ctx.metric("typography.control.size", use) + glyphs * (glyphSide + contentGap)
					else glyphs * glyphSide + math.max(0, glyphs - 1) * contentGap
				return V2.new(
					math.max(
						targetWidth(minimum, use),
						2 * ctx.controlSize(spec.controlSize, "paddingX", use)
							+ (carve.left or 0)
							+ (carve.right or 0)
							+ content
					),
					minimum
				)
			end,
		}
	end
	local function compact(node: TextButton, spec: InputProps.ButtonProps)
		local size = ctx.observe.AbsoluteSize(node)
		local measure: TextLabel
		runtime.mount(function()
			measure = ctx.text({
				Name = "FullLabelMeasure",
				Text = spec.label,
				FontFace = ctx.observeStyled.FontFace(node),
				TextSize = ctx.observeStyled.TextSize(node),
				Visible = false,
				TextWrapped = false,
				AutomaticSize = E.AutomaticSize.XY,
			})
			return measure
		end, node)
		local unit = ctx.layoutUnit(node)
		local bounds = ctx.observe.TextBounds(measure)
		local automatic = ctx.observe.AutomaticSize(node)
		local parent = ctx.observe.Parent(node)
		local available = Compose.cell(0)
		Compose.watch(function(use: ComposeTypes.Use)
			local holder = use(parent)
			if holder and (holder:IsA("GuiObject") or holder:IsA("ScreenGui")) then
				local box = ctx.observe.AbsoluteSize(holder)
				Compose.watch(function(inner: ComposeTypes.Use)
					available:set(inner(box).X)
				end)
			else
				available:set(0)
			end
		end)
		runtime.decorate(node, {
			Text = function(use: ComposeTypes.Use)
				local mode, scale = use(automatic), use(unit)
				local automaticWidth = mode == E.AutomaticSize.X or mode == E.AutomaticSize.XY
				local width = if automaticWidth and use(available) > 0
					then use(available) / scale
					else use(size).X / scale
				local compact = width > 0
					and use(bounds).X / scale > width - 2 * ctx.controlSize(spec.controlSize, "paddingX", use)
				return read(if compact then spec.compactLabel else spec.label, use)
			end,
		})
	end
	return {
		captioned = captioned,
		caption = mountButtonCaption,
		sized = sized,
		fit = fit,
		floor = floor,
		compact = compact,
	}
end
