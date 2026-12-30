--!strict
--!native
local ThemeTypes = require("./theme_types")
local Tools = require("./themes_rules_tools")

return function(build: Tools.Build): Tools.Base
	local package, neutral, types, fades, lines, px =
		build.package, build.neutral, build.types, build.fades, build.lines, build.px
	local pad, carved = build.pad, build.carved
	local extra, source, c, f, rule = build.kit.extra, build.kit.source, build.kit.c, build.kit.f, build.kit.rule
	local color, solid, black = build.paint.color, build.paint.solid, build.paint.black
	rule("ScrollingFrame", {
		VerticalScrollBarInset = types.Enum.ScrollBarInset.Always,
		HorizontalScrollBarInset = types.Enum.ScrollBarInset.ScrollBar,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = c("contentSecondary"),
		ScrollBarImageTransparency = fades.soft,
	})
	rule(".facet-layout", { BackgroundTransparency = 1 })
	local materialize: { [string]: number } = package.metrics.motion.materialize or {}
	local neutralMaterialize: { [string]: number } = neutral.metrics.motion.materialize or {}
	rule(".facet-region-pop", { Scale = 1 })
	rule(".facet-region-pop#Rest", { Scale = materialize.modal or neutralMaterialize.modal or 1 })
	rule(".facet-text", {
		TextColor3 = c("content"),
		FontFace = f(package.metrics.typography.body.font),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	})
	for _, role in build.typeRoles do
		local typography = package.metrics.typography[role] or neutral.metrics.typography[role]
		rule(".facet-type-" .. role, {
			FontFace = f(typography.font),
			TextSize = typography.size,
			LineHeight = typography.lineHeight or 1.2,
			TextColor3 = if role == "caption" then c("contentSecondary") else nil,
		})
	end
	rule(
		".facet-badge.facet-type-caption, .facet-badge > .facet-type-caption, .facet-shortcut-hint >> .facet-type-caption",
		{
			TextColor3 = c("content"),
		}
	)
	rule(".facet-validation", { TextColor3 = c("danger"), TextSize = package.metrics.typography.caption.size })
	local textTones: { { string } } = {
		{ ".facet-secondary", "contentSecondary" },
		{ ".facet-tone-accent", "accent" },
		{ ".facet-tone-positive", "success" },
		{ ".facet-tone-warning", "warning" },
		{ ".facet-tone-negative", "danger" },
		{ ".facet-tone-muted", "contentSecondary" },
		{ ".facet-accent-text", "accent" },
		{ ".facet-strong", "contentStrong" },
	}
	for _, tone in textTones do
		rule(tone[1], { TextColor3 = c(tone[2]) })
	end
	rule("TextBox.facet-text", { PlaceholderColor3 = c("contentSecondary") })
	rule(".facet-flash", { BackgroundColor3 = c("accent") })
	local washes: { [string]: { top: Color3, fill: Color3, base: Color3 } } = {}
	local gradients: { [string]: ThemeTypes.Gradient } = extra.chromeGradient or {}
	for role, gradient in gradients do
		local fill = if gradient.wash then color(types, source(gradient.wash)) else nil
		local first = gradient.stops[1]
		if fill and first then
			local alphaStops: { { t: number, v: number } } = gradient.alpha or {}
			local strength = math.clamp(if alphaStops[1] then alphaStops[1].v else 0, 0, 1)
			local top = fill:Lerp(solid(types, first.r, first.g, first.b), strength)
			washes[role] = {
				top = top,
				fill = fill,
				base = solid(types, math.max(top.R, fill.R), math.max(top.G, fill.G), math.max(top.B, fill.B)),
			}
		end
	end
	for _, role in
		{
			"surface",
			"panel",
			"control",
			"field",
			"button",
			"badge",
			"track",
			"skeleton",
			"avatar",
			"menu",
			"tab",
			"sheet",
		}
	do
		local paletteRole = if role == "surface"
			then "surface"
			elseif role == "panel" or role == "menu" or role == "sheet" then "surfaceStrong"
			else "control"
		local washed = washes[role]
		rule(".facet-" .. role, {
			BackgroundColor3 = if washed then washed.base else c(paletteRole),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
		})
		local radius = if role == "panel"
				or role == "sheet"
				or role == "menu"
			then package.metrics.radii.panel
			else package.metrics.radii.control
		rule(".facet-" .. role .. "::UICorner", { CornerRadius = px(radius) })
	end
	rule(".facet-cooldown::UICorner", { CornerRadius = px(package.metrics.radii.control) })
	rule(
		".facet-cooldown-track",
		{ BackgroundColor3 = c("content"), BackgroundTransparency = fades.track, BorderSizePixel = 0 }
	)
	rule(".facet-cooldown-bar", { BackgroundColor3 = c("accent"), BackgroundTransparency = 0, BorderSizePixel = 0 })
	rule(
		".facet-cooldown-track::UICorner, .facet-cooldown-bar::UICorner",
		{ CornerRadius = px(package.metrics.radii.pill) }
	)
	rule(
		".facet-accent >> .facet-cooldown-track, .facet-accent >> .facet-cooldown-bar",
		{ BackgroundColor3 = c("onAccent") }
	)
	rule(".facet-appearance-inverse >> .facet-cooldown-track", { BackgroundColor3 = c("onInverse") })
	rule(".facet-button", {
		TextColor3 = c("content"),
		FontFace = f(package.metrics.typography.control.font),
		TextSize = package.metrics.typography.control.size,
	})
	for _, role in build.typeRoles do
		local typography = package.metrics.typography[role] or neutral.metrics.typography[role]
		rule(".facet-button.facet-type-" .. role, { FontFace = f(typography.font), TextSize = typography.size })
	end
	for _, role in
		{ "toggle", "toggle-indicator", "slider-rail", "slider-track", "chip", "shortcut-hint", "text-input" }
	do
		rule(".facet-" .. role, { BackgroundColor3 = c("control"), BackgroundTransparency = 0, BorderSizePixel = 0 })
	end
	rule(".facet-chip::UICorner", { CornerRadius = px(package.metrics.radii.pill) })
	for _, role in { "toggle-mark", "slider-fill", "slider-thumb", "selection-indicator" } do
		local ink = if role == "slider-fill" or role == "selection-indicator" then "selection" else "accent"
		rule(".facet-" .. role, { BackgroundColor3 = c(ink), BackgroundTransparency = 0, BorderSizePixel = 0 })
	end
	local skinSlots: { [string]: string } = {
		button = "control",
		field = "field",
		badge = "badge",
		panel = "panel",
		["control.facet-skinned"] = "control",
	}
	for role, slot in skinSlots do
		local inset = carved(slot)
		local regular = package.metrics.controlSizes.regular
		local horizontal = if role == "button"
			then if regular then regular.paddingX else 12
			elseif role == "badge" then 8
			elseif role == "panel" then package.metrics.space.m
			else 0
		local vertical = if role == "badge" then 3 elseif role == "panel" then package.metrics.space.m else 0
		local function side(face: number, carve: number?): UDim
			return px(if role == "badge" or role == "panel" then math.max(face, carve or 0) else face + (carve or 0))
		end
		rule(".facet-" .. role .. "::UIPadding", {
			PaddingLeft = side(horizontal, inset.left),
			PaddingRight = side(horizontal, inset.right),
			PaddingTop = side(vertical, inset.top),
			PaddingBottom = side(vertical, inset.bottom),
		})
	end
	local button = carved("control")
	local buttonLeft, buttonRight = button.left or 0, button.right or 0
	local buttonTop, buttonBottom = button.top or 0, button.bottom or 0

	rule(".facet-sheet >> .facet-card-body, .facet-panel >> .facet-card-body", { BackgroundColor3 = c("control") })
	rule(".facet-sheet >> .facet-card-text, .facet-panel >> .facet-card-text", { BackgroundColor3 = c("control") })
	rule(".facet-card-text >> .facet-card-text", { BackgroundColor3 = c("surfaceStrong") })
	rule(
		".facet-sheet >> .facet-card-text >> .facet-card-text, .facet-panel >> .facet-card-text >> .facet-card-text",
		{ BackgroundColor3 = c("control") }
	)
	rule(".facet-card-text >> .facet-card-body, .facet-card-text >> .facet-card-inflow", { BackgroundTransparency = 1 })
	rule(".facet-card-text::UIPadding", {
		PaddingBottom = px(package.metrics.space.s),
		PaddingLeft = px(0),
		PaddingRight = px(0),
		PaddingTop = px(0),
	})

	pad(
		".facet-panel.facet-card-body::UIPadding, .facet-panel.facet-card-body > UIPadding, "
			.. ".facet-panel.facet-dialog::UIPadding, .facet-panel.facet-dialog > UIPadding",
		0,
		0,
		0,
		0
	)

	for _, pair in
		{ { "tablehead", "tableHeader" }, { "tablerow", "tableRow" }, { "tablerow-alternate", "tableRowAlternate" } }
	do
		rule(".facet-" .. pair[1], { BackgroundColor3 = c(pair[2]), BackgroundTransparency = 0, BorderSizePixel = 0 })
	end
	for _, band in { "tablehead", "tablerow" } do
		rule(".facet-" .. band .. "::UICorner", { CornerRadius = px(package.metrics.radii.control) })
	end
	for _, row in { "tablerow", "row-action" } do
		rule(".facet-" .. row .. "::UIStroke", {
			Color = c("surface"),
			Thickness = lines.thin,
			Transparency = 0,
			BorderStrokePosition = types.Enum.BorderStrokePosition.Inner,
		})
	end
	rule(".facet-tableheading", { BackgroundTransparency = 1 })
	local function rungMetric(rung: string, field: "height" | "paddingX" | "iconSize"): number
		local sizes = package.metrics.controlSizes
		local authored: ThemeTypes.ControlSize? = if sizes then sizes[rung] else nil
		local value = if not authored
			then nil
			elseif field == "height" then authored.height
			elseif field == "paddingX" then authored.paddingX
			else authored.iconSize
		if type(value) == "number" then
			return value
		end
		local fallback = neutral.metrics.controlSizes[rung]
		if fallback then
			return if field == "height"
				then fallback.height
				elseif field == "paddingX" then fallback.paddingX
				else fallback.iconSize
		end
		return math.max(0, 2 * rungMetric("compact", field) - rungMetric("regular", field))
	end
	local pill = math.floor(rungMetric("regular", "height") / 2 + 0.5)
	pad(".facet-button.facet-chip::UIPadding", pill + buttonLeft, pill + buttonRight)
	for _, rung in { "xsmall", "compact", "regular", "large" } do
		local paddingX = rungMetric(rung, "paddingX")
		pad(".facet-button.facet-size-" .. rung .. "::UIPadding", paddingX + buttonLeft, paddingX + buttonRight)
	end
	pad(".facet-button-tight::UIPadding", buttonLeft, buttonRight)
	local cellLeft, cellRight = 12 + buttonLeft, 12 + buttonRight
	for _, cell in { "tablevalue", "tableheading" } do
		pad(".facet-" .. cell .. "::UIPadding", cellLeft, cellRight)
	end
	rule(".facet-tablecellinset", {
		Position = types.UDim2.fromOffset(cellLeft, 0),
		Size = types.UDim2.new(1, -(cellLeft + cellRight), 1, 0),
	})
	pad(".facet-button.facet-button-glyph::UIPadding", buttonLeft, buttonRight)
	pad(".facet-button-glyph.facet-appearance-utility::UIPadding", 0, 0, 0, 0)
	rule(".facet-disclosure::UIPadding", { PaddingRight = px(32 + buttonRight) })
	rule(".facet-menu-mark::UIPadding", {
		PaddingRight = px(8 + rungMetric("regular", "paddingX") + rungMetric("regular", "iconSize") + buttonRight),
	})
	rule(".facet-button-described::UIPadding", {
		PaddingTop = px(10 + buttonTop),
		PaddingBottom = px(10 + buttonBottom),
	})
	pad(".facet-toggle-row::UIPadding", 0, 0)
	pad(".facet-toggle-settings::UIPadding", 12 + buttonLeft, 12 + buttonRight)
	pad(".facet-slider-settings::UIPadding", 12 + buttonLeft, 12 + buttonRight)
	local space: { [string]: number } = package.metrics.space or neutral.metrics.space
	local rowGap = space.xs or neutral.metrics.space.xs
	pad(".facet-calendar-choice::UIPadding", rowGap, rowGap)
	for _, rung in { "", "xsmall", "compact", "regular", "large" } do
		local step = if rung == "" then "regular" else rung
		local paddingX = rungMetric(step, "paddingX")
		local paddingY = math.max(0, (rungMetric(step, "height") - rungMetric(step, "iconSize") - rowGap) // 2)
		rule(".facet-list-row" .. (if rung == "" then "" else ".facet-size-" .. rung) .. "::UIPadding", {
			PaddingLeft = px(paddingX + buttonLeft),
			PaddingRight = px(paddingX + buttonRight),
			PaddingTop = px(math.max(paddingY, buttonTop)),
			PaddingBottom = px(math.max(paddingY, buttonBottom)),
		})
	end
	rule(".facet-menu-dense::UIPadding", { PaddingTop = px(0), PaddingBottom = px(0) })
	rule(".facet-busy.facet-busy-inset::UIPadding", { PaddingRight = px(32 + buttonRight) })
	pad(".facet-shape-circle::UIPadding", 0, 0, 0, 0)
	pad(".facet-button-media::UIPadding", buttonLeft, buttonRight, buttonTop, 10 + buttonBottom)
	pad(".facet-button-media-body::UIPadding", 12, 12)
	rule(".facet-button-captioned", { TextTransparency = 1 })
	rule(".facet-badge-captioned", { TextTransparency = 1 })
	rule(".facet-badge-caption", { TextTransparency = 0 })
	rule(".facet-button-caption", {
		TextTransparency = 0,
		TextColor3 = c("content"),
		FontFace = f(package.metrics.typography.control.font),
		TextSize = package.metrics.typography.control.size,
	})
	rule(".facet-accent >> .facet-button-caption", { TextColor3 = c("onAccent") })
	rule(".facet-disabled >> .facet-button-caption", { TextTransparency = extra.disabledContentOpacity })
	rule(".facet-disabled >> .facet-text", { TextTransparency = extra.disabledContentOpacity })
	rule(".facet-skin-caption > Frame > Frame > .facet-button-caption", { TextTransparency = 1 })
	rule(".facet-skin-caption-text", {
		TextTransparency = 0,
		TextColor3 = c("content"),
		BackgroundTransparency = 1,
		FontFace = f(package.metrics.typography.control.font),
		TextSize = package.metrics.typography.control.size,
	})
	rule(".facet-button:Hover", { BackgroundColor3 = c("controlHover") })
	rule(".facet-button:Press", { BackgroundColor3 = c("controlPressed") })
	rule(".facet-role-destructive", { BackgroundColor3 = c("danger"), TextColor3 = c("onDanger") })
	rule(".facet-role-destructive:Hover", { BackgroundColor3 = c("danger") })
	rule(".facet-role-destructive:Press", { BackgroundColor3 = c("danger") })
	rule(".facet-role-destructive >> .facet-button-caption", { TextColor3 = c("onDanger") })
	rule(".facet-role-cancel", { TextColor3 = c("contentSecondary") })
	rule(".facet-role-cancel >> .facet-button-caption", { TextColor3 = c("contentSecondary") })
	rule(".facet-role-onIndicator >> .facet-button-caption", { TextColor3 = c("onAccent") })
	rule(".facet-role-destructive >> .facet-text", { TextColor3 = c("onDanger") })
	local onSelected = c("onSelected") or c("content")
	rule(".facet-selected", { BackgroundColor3 = c("controlSelected"), TextColor3 = onSelected })
	rule(".facet-selected >> .facet-text", { TextColor3 = onSelected })
	rule(
		".facet-selected >> .facet-card-part, .facet-selected >> .facet-card-text",
		{ BackgroundColor3 = c("controlSelected") }
	)
	rule(".facet-disabled", { TextTransparency = extra.disabledContentOpacity })
	rule(".facet-disabled >> .facet-icon", { ImageTransparency = extra.disabledContentOpacity })

	rule(".facet-drag-held", { TextTransparency = 1 })
	rule(".facet-drag-held >> .facet-text", { TextTransparency = 1 })
	rule(".facet-drag-held >> .facet-icon", { ImageTransparency = 1 })
	rule(".facet-accent", { BackgroundColor3 = c("accent"), TextColor3 = c("onAccent") })
	rule(".facet-fill", { BackgroundColor3 = c("accent"), BackgroundTransparency = 0, BorderSizePixel = 0 })
	rule(".facet-track >> .facet-fill::UICorner", { CornerRadius = px(package.metrics.radii.control) })
	rule(".facet-level-segment", { BackgroundColor3 = c("control"), BackgroundTransparency = 0, BorderSizePixel = 0 })
	rule(".facet-level-on", { BackgroundColor3 = c("accent") })
	rule(".facet-progress-ring-track", { Color3 = c("control") })
	rule(".facet-path", { Color3 = c("content") })
	rule(".facet-path-content", { Color3 = c("content") })
	rule(".facet-path-secondary", { Color3 = c("contentSecondary") })
	rule(".facet-path-accent", { Color3 = c("accent") })
	rule(".facet-accent >> .facet-button-glyph >> .facet-path", { Color3 = c("onAccent") })
	rule(".facet-selected >> .facet-button-glyph >> .facet-path", { Color3 = onSelected })
	rule(".facet-role-destructive >> .facet-button-glyph >> .facet-path", { Color3 = c("onDanger") })
	rule(".facet-role-cancel >> .facet-button-glyph >> .facet-path", { Color3 = c("contentSecondary") })
	rule(".facet-role-onIndicator >> .facet-button-glyph >> .facet-path", { Color3 = c("onAccent") })
	rule(".facet-disabled >> .facet-button-glyph >> .facet-path", { Color3 = c("contentSecondary") })
	rule(".facet-progress-ring-fill", { Color3 = c("accent") })
	for _, role in { "accent", "success", "warning", "danger" } do
		local selector = ".facet-progress-role-" .. role
		rule(selector .. " >> .facet-fill", { BackgroundColor3 = c(role) })
		rule(selector .. " >> .facet-progress-ring-fill", { Color3 = c(role) })
	end
	rule(".facet-progress-gauge-needle", { Color3 = c("content") })
	rule(".facet-progress-gauge-hub", { BackgroundColor3 = c("content"), BackgroundTransparency = 0 })
	rule(".facet-icon", { ImageColor3 = c("content"), BackgroundTransparency = 1 })
	rule(".facet-role-destructive >> .facet-icon", { ImageColor3 = c("onDanger") })
	rule(".facet-selected >> .facet-icon", { ImageColor3 = onSelected })
	rule(
		".facet-divider",
		{ BackgroundColor3 = c("hairline"), BackgroundTransparency = extra.hairlineOpacity, BorderSizePixel = 0 }
	)
	rule(".facet-divider-strong", {
		BackgroundTransparency = extra.strongHairlineOpacity
			or math.max(0, 1 - (1 - (extra.hairlineOpacity or 0.92)) * 3),
	})
	rule(".facet-pane", { BackgroundColor3 = c("surfaceStrong"), BackgroundTransparency = 0, BorderSizePixel = 0 })
	rule(".facet-over-world::UIStroke", {
		Color = c("surface"),
		Thickness = lines.thin,
		Transparency = fades.soft,
		ApplyStrokeMode = types.Enum.ApplyStrokeMode.Contextual,
	})
	rule(".facet-scrim", {
		BackgroundColor3 = color(types, extra.scrim) or black(types),
		BackgroundTransparency = 1 - (extra.scrimOpacity or 0.45),
		BorderSizePixel = 0,
	})
	rule(".facet-scrim.facet-radial-scrim", {
		BackgroundColor3 = black(types),
		BackgroundTransparency = 1 - math.max(extra.scrimOpacity or 0.45, 0.8),
	})
	return {
		washes = washes,
		textTones = textTones,
		onSelected = onSelected,
		rowGap = rowGap,
		buttonLeft = buttonLeft,
		buttonRight = buttonRight,
	}
end
