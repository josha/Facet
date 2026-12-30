--!strict
--!native
local ThemeTypes = require("./theme_types")
local support = require("./theme_support")
local segmentMetrics = require("./segment_metrics")
local Tools = require("./themes_rules_tools")

local contrast = support.contrast
local reads, authorsSelection = Tools.reads, Tools.authorsSelection

local SEGMENT_INSET = segmentMetrics.inset

return function(build: Tools.Build, base: Tools.Base, controls: Tools.Controls)
	local kit = build.kit
	local package, neutral, types, paint, fades, lines =
		build.package, build.neutral, build.types, build.paint, build.fades, build.lines
	local px, pad, inkContents, stateFills, carved =
		build.px, build.pad, build.inkContents, build.stateFills, build.carved
	local extra, source, c, f, rule, resolved = kit.extra, kit.source, kit.c, kit.f, kit.rule, kit.resolved
	local color, white, black, mixed = paint.color, paint.white, paint.black, paint.mixed
	local onSelected, rowGap, buttonLeft, buttonRight = base.onSelected, base.rowGap, base.buttonLeft, base.buttonRight
	local statusRoles, families, softInk, linkInk =
		controls.statusRoles, controls.families, controls.softInk, controls.linkInk
	local track, quiet, loud =
		assert(resolved("control")), assert(resolved("contentSecondary")), assert(resolved("content"))
	local segmentInk = if reads(quiet, track, loud, 4.5) then c("contentSecondary") else c("content")
	pad(".facet-tab-item.facet-button-tight::UIPadding", rowGap + buttonLeft, rowGap + buttonRight)
	rule(".facet-tab-item", { BackgroundTransparency = 1, TextColor3 = c("contentSecondary") })
	rule(".facet-tab-item >> .facet-button-caption", { TextColor3 = c("contentSecondary") })
	rule(".facet-tab-item.facet-skinned", { TextColor3 = segmentInk })
	rule(".facet-tab-item.facet-skinned >> .facet-button-caption", { TextColor3 = segmentInk })
	rule(".facet-tab-item:Hover", { BackgroundTransparency = 1, TextColor3 = c("content") })
	rule(".facet-tab-item:Hover >> .facet-button-caption", { TextColor3 = c("content") })
	rule(".facet-tab-item:Press", { BackgroundTransparency = 1, TextColor3 = c("content") })
	rule(".facet-tab-item:Press >> .facet-button-caption", { TextColor3 = c("content") })
	rule(".facet-tab-current", { TextColor3 = c("content") })
	rule(".facet-tab-current >> .facet-button-caption", { TextColor3 = c("content") })
	rule(".facet-tab-item.facet-selected", { BackgroundTransparency = 0, TextColor3 = onSelected })
	rule(".facet-tab-item.facet-selected >> .facet-button-caption", { TextColor3 = onSelected })
	rule(
		".facet-tab-filled",
		{ BackgroundTransparency = 0, BackgroundColor3 = c("accent"), TextColor3 = c("onAccent") }
	)
	rule(".facet-tab-filled >> .facet-button-caption", { TextColor3 = c("onAccent") })
	rule(".facet-tab-filled >> .facet-icon", { ImageColor3 = c("onAccent") })
	rule(".facet-tab-filled >> .facet-tab-glyph >> .facet-path", { Color3 = c("onAccent") })
	rule(".facet-stepper-track", { BackgroundColor3 = c("control"), BackgroundTransparency = 0, BorderSizePixel = 0 })
	rule(".facet-stepper-track::UICorner", { CornerRadius = px(package.metrics.radii.control) })
	rule(".facet-skinned > #Content > .facet-stepper-track", { BackgroundTransparency = 1 })
	do
		local inset = carved("stepperPlate")
		rule(".facet-skinned >> .facet-stepper-inset", {
			PaddingLeft = px(math.max(12, inset.left or 0)),
		})
	end
	rule(".facet-stepper-button", { BackgroundTransparency = 1 })
	stateFills(".facet-stepper-button")
	rule(".facet-choice", { BackgroundTransparency = 1, TextXAlignment = types.Enum.TextXAlignment.Left })
	stateFills(".facet-choice")
	rule(
		".facet-choice-current",
		{ BackgroundTransparency = fades.chosen, BackgroundColor3 = c("accent"), TextColor3 = c("accent") }
	)
	rule(".facet-choice-current:Hover", { BackgroundTransparency = fades.chosenHover, BackgroundColor3 = c("accent") })
	rule(".facet-choice-current:Press", { BackgroundTransparency = fades.chosenPress, BackgroundColor3 = c("accent") })
	rule(".facet-choice-current >> .facet-button-caption", { TextColor3 = c("accent") })
	rule(".facet-choice-current >> .facet-icon", { ImageColor3 = c("accent") })
	rule(".facet-segmented", { BackgroundColor3 = c("control"), BackgroundTransparency = 0, BorderSizePixel = 0 })
	local trackRadius = if package.metrics.radii.control > 0 then package.metrics.radii.control + 2 else 0
	rule(".facet-segmented::UICorner", { CornerRadius = px(trackRadius) })

	rule(".facet-tab-plate", { BackgroundColor3 = c("surfaceStrong") })
	local tabRadius = package.metrics.radii.tab or package.metrics.radii.control
	rule(".facet-top-tabs > .facet-tab-plate::UICorner", {
		CornerRadius = px(if tabRadius > 0 then tabRadius + 2 else 0),
	})
	rule(".facet-top-tabs > #Tabs >> .facet-tab-item::UICorner", { CornerRadius = px(tabRadius) })
	rule(".facet-tab-plate::UIStroke", {
		Color = c("hairline"),
		Transparency = extra.hairlineOpacity,
		Thickness = package.metrics.strokes.hairline or 1,
	})
	pad(".facet-segmented::UIPadding", SEGMENT_INSET, SEGMENT_INSET, SEGMENT_INSET, SEGMENT_INSET)
	rule(".facet-segment", { BackgroundTransparency = 1, TextColor3 = segmentInk })
	rule(".facet-segment::UICorner", { CornerRadius = px(math.max(0, trackRadius - SEGMENT_INSET)) })
	rule(".facet-segmented-pill >> .facet-segment::UICorner", { CornerRadius = types.UDim.new(1, 0) })
	rule(".facet-stack-pill >> .facet-button::UICorner", { CornerRadius = types.UDim.new(1, 0) })
	rule(".facet-stack-pill >> .facet-cooldown::UICorner", { CornerRadius = types.UDim.new(1, 0) })
	rule(".facet-segmented-square >> .facet-segment::UICorner", { CornerRadius = px(0) })
	rule(".facet-segment-fill", { BackgroundColor3 = c("accent"), BackgroundTransparency = 0, BorderSizePixel = 0 })
	rule(".facet-segment-fill::UICorner", { CornerRadius = px(math.max(0, trackRadius - SEGMENT_INSET)) })
	rule(".facet-segmented-pill >> .facet-segment-fill::UICorner", { CornerRadius = types.UDim.new(1, 0) })
	rule(".facet-segmented-square >> .facet-segment-fill::UICorner", { CornerRadius = px(0) })
	rule(".facet-segment >> .facet-button-caption", { TextColor3 = segmentInk })
	rule(
		".facet-segment:Hover",
		{ BackgroundTransparency = 0, BackgroundColor3 = c("controlHover"), TextColor3 = c("content") }
	)
	rule(
		".facet-segment:Press",
		{ BackgroundTransparency = 0, BackgroundColor3 = c("controlPressed"), TextColor3 = c("content") }
	)
	rule(
		".facet-segment-current",
		{ BackgroundTransparency = 0, BackgroundColor3 = c("accent"), TextColor3 = c("onAccent") }
	)
	rule(".facet-segment-current:Hover", { BackgroundColor3 = c("accent"), TextColor3 = c("onAccent") })
	rule(".facet-segment-current:Press", { BackgroundColor3 = c("accent"), TextColor3 = c("onAccent") })
	rule(".facet-segment-current >> .facet-button-caption", { TextColor3 = c("onAccent") })
	rule(".facet-segment-current >> .facet-icon", { ImageColor3 = c("onAccent") })
	rule(".facet-menu-destructive >> .facet-text", { TextColor3 = c("danger") })
	rule(".facet-appearance-soft >> .facet-text", { TextColor3 = softInk })
	rule(".facet-appearance-soft.facet-selected >> .facet-text", { TextColor3 = c("onAccent") })
	rule(".facet-appearance-link >> .facet-text", { TextColor3 = linkInk })
	rule(".facet-quiet-destructive >> .facet-text", { TextColor3 = c("danger") })
	rule(".facet-menu-item::UICorner", {
		CornerRadius = px(
			math.max(0, package.metrics.radii.panel - (package.metrics.space or neutral.metrics.space).xs)
		),
	})
	rule(".facet-menu-destructive", { TextColor3 = c("content") })
	rule(".facet-menu-destructive >> .facet-button-caption", { TextColor3 = c("content") })
	rule(".facet-menu-destructive >> .facet-text", { TextColor3 = c("content") })
	for _, state in { ":Hover", ":Press" } do
		rule(".facet-menu-destructive" .. state, { BackgroundTransparency = 0, BackgroundColor3 = c("danger") })
		inkContents(".facet-menu-destructive" .. state, c("onDanger"))
	end
	for _, state in { "", ":Hover", ":Press" } do
		local selector = ".facet-menu-destructive.facet-disabled" .. state
		rule(selector, { BackgroundTransparency = 1 })
		inkContents(selector, c("content"))
	end
	rule(".facet-choice-current >> .facet-text", { TextColor3 = c("accent") })
	rule(".facet-tab-filled >> .facet-text", { TextColor3 = c("onAccent") })
	rule(".facet-segment-current >> .facet-text", { TextColor3 = c("onAccent") })
	rule(".facet-accent >> .facet-text", { TextColor3 = c("onAccent") })
	rule(".facet-accent >> .facet-icon", { ImageColor3 = c("onAccent") })
	rule(
		".facet-charges, .facet-button >> .facet-charges",
		{ BackgroundColor3 = c("inverseSurface"), BackgroundTransparency = 0, TextColor3 = c("onInverse") }
	)
	rule(".facet-charges::UIStroke", { Color = c("surface"), Thickness = lines.heavy, Transparency = 0 })
	local bareGlyph = " >> .facet-shortcut-hint-bare >> .facet-shortcut-glyph"
	rule(".facet-role-destructive" .. bareGlyph, { ImageColor3 = c("onDanger") })
	rule(".facet-appearance-inverse" .. bareGlyph, { ImageColor3 = c("onInverse") })
	rule(".facet-accent" .. bareGlyph, { ImageColor3 = c("onAccent") })
	local buttonFamily: { [string]: number } = families.button or {}
	local captionStroke = buttonFamily.captionStroke or 1.5
	if captionStroke > 0 then
		local halo: ThemeTypes.RuleProperties = {
			ApplyStrokeMode = types.Enum.ApplyStrokeMode.Contextual,
			Color = c("surface"),
			Thickness = captionStroke,
			Transparency = 1 - (buttonFamily.captionStrokeOpacity or 0.7),
		}
		rule("TextLabel.facet-button-outside::UIStroke", halo)
		rule(".facet-button-outside >> .facet-text::UIStroke", halo)
	end
	rule(".facet-calendar-day", { BackgroundTransparency = 1 })
	pad(".facet-calendar-day::UIPadding", 0, 0, 0, 0)
	local calendarInsets = carved("panel")
	pad(
		".facet-panel.facet-calendar-scroll::UIPadding",
		calendarInsets.left or 0,
		calendarInsets.right or 0,
		calendarInsets.top or 0,
		calendarInsets.bottom or 0
	)
	stateFills(".facet-calendar-day")
	rule(".facet-calendar-band", { BackgroundColor3 = c("controlSelected"), BackgroundTransparency = 0 })
	rule(".facet-calendar-disc", { BackgroundColor3 = c("accent"), BackgroundTransparency = 0 })
	rule(".facet-calendar-end", { BackgroundColor3 = c("content") })
	rule(".facet-calendar-today::UIStroke", { Color = c("accent"), Thickness = lines.thin })
	rule(".facet-calendar-strike", { BackgroundColor3 = c("contentSecondary"), BackgroundTransparency = 0 })
	rule(".facet-calendar-number", { FontFace = f({ weight = "SemiBold" }) })
	rule(".facet-calendar-banded", { TextColor3 = onSelected })
	rule(".facet-calendar-dim", { TextColor3 = c("contentSecondary"), FontFace = f({ weight = "Regular" }) })
	rule(".facet-calendar-chosen", { TextColor3 = c("onAccent") })
	rule(".facet-calendar-chosen-end", { TextColor3 = c("surface") })
	rule(".facet-skinned", { BackgroundTransparency = 1 })

	for _, slot in { "control", "field", "panel", "panelTail" } do
		rule(".facet-skin-art-" .. slot, if extra.artTint then { ImageColor3 = c("artTint") } else {})
	end
	for status, role in statusRoles do
		rule(".facet-badge.facet-status-" .. status .. " > #SkinBoundary >> .facet-skin-art", { ImageColor3 = c(role) })
	end
	for _, appearance in { "status", "utility" } do
		rule(".facet-badge-" .. appearance .. " > #SkinBoundary >> .facet-skin-art", { ImageColor3 = white(types) })
	end
	local selectedLink, _, pressedEmphasis = support.controlSelectedArtwork(package, neutral, types, paint)
	local selectedArt = selectedLink ~= nil
	local bright, dark = white(types), black(types)
	for _, entry in { { ".facet-role-destructive", "danger", "onDanger" }, { ".facet-accent", "accent", "onAccent" } } do
		local selector, fill, ink = entry[1], assert(resolved(entry[2])), assert(resolved(entry[3]))
		local pressed = pressedEmphasis and entry[2] == "accent"
		local tinted = not pressed and contrast(ink, dark) > contrast(fill, dark)
		rule(
			selector .. " > #SkinBoundary >> .facet-skin-art",
			{ ImageColor3 = if tinted then c(entry[2]) else bright }
		)
		rule(selector .. ".facet-skinned", {
			BackgroundTransparency = if tinted or pressed then 1 else 0,
			TextColor3 = if pressed then onSelected else nil,
		})
		rule(selector .. " > #SkinBoundary", { Visible = tinted or pressed })
		inkContents(selector .. ".facet-skinned", if pressed then onSelected else nil)
	end
	rule(".facet-toggle-checkbox.facet-skinned::UIStroke", { Transparency = 1 })
	rule(".facet-menu.facet-skinned::UIStroke", { Transparency = 1 })
	rule(".facet-segment-current.facet-skinned", if selectedArt then {} else { BackgroundTransparency = 0 })
	rule(".facet-segment-current > #SkinBoundary", if selectedArt then {} else { Visible = false })
	rule(".facet-segment-fill", if selectedArt then { Visible = false } else {})
	rule(".facet-segmented-slides > .facet-segment-current", if selectedArt then {} else { BackgroundTransparency = 1 })
	local authoredSelection = authorsSelection(package)
	local markPlate = if authoredSelection then c("selection") else c("controlSelected")
	local markInk = if authoredSelection then c("onSelection") else onSelected
	local markStates: { string } = if authoredSelection then { "", ":Hover", ":Press" } else { "" }
	for _, suffix in markStates do
		rule(".facet-selection-mark.facet-selected" .. suffix, { BackgroundColor3 = markPlate, TextColor3 = markInk })
	end
	inkContents(".facet-selection-mark.facet-selected", markInk)
	if authoredSelection then
		local linkInk = c("selection")
		rule(".facet-appearance-link.facet-selected", { TextColor3 = linkInk })
		inkContents(".facet-appearance-link.facet-selected", linkInk)
	end
	if extra.dimDisabledPlates ~= true and extra.dimDisabledPlates ~= false then
		rule(".facet-button.facet-disabled", { BackgroundTransparency = fades.muted })
		rule(
			".facet-appearance-utility.facet-disabled, .facet-appearance-link.facet-disabled, .facet-appearance-bare.facet-disabled",
			{ BackgroundTransparency = 1 }
		)
	end
	if extra.dimDisabledPlates == true then
		local dim = extra.disabledContentOpacity or 0.4
		local page = source("surface")
		local function faded(role: string): (Color3 | string)?
			local plate, base = source(role), page
			if plate == nil or base == nil then
				return c(role)
			end
			return kit.derived(role .. "Disabled", mixed(types, plate, base, dim))
		end
		for _, entry in
			{
				{ ".facet-button.facet-disabled", "control" },
				{ ".facet-button.facet-selected.facet-disabled", "controlSelected" },
				{ ".facet-accent.facet-disabled", "accent" },
				{ ".facet-appearance-soft.facet-disabled", "accent" },
				{ ".facet-appearance-inverse.facet-disabled", "inverseSurface" },
				{ ".facet-role-destructive.facet-disabled", "danger" },
				{ ".facet-disabled >> .facet-toggle-indicator", "control" },
				{ ".facet-disabled >> .facet-toggle-on", "selection" },
			}
		do
			rule(entry[1], { BackgroundColor3 = faded(entry[2]) })
		end
		rule(".facet-appearance-utility.facet-disabled", { BackgroundColor3 = c("surface") })
		if authoredSelection then
			rule(".facet-selection-mark.facet-selected.facet-disabled", { BackgroundColor3 = faded("selection") })
		end
	end
	do
		local on = selectedArt
		local tint = if selectedLink then selectedLink.tint else nil
		rule(
			".facet-skinned.facet-selected",
			if on then { BackgroundTransparency = 1, TextColor3 = onSelected } else {}
		)
		rule(".facet-skinned.facet-selected > #SkinBoundary", if on then { Visible = true } else {})
		rule(
			".facet-skinned.facet-selected > #SkinBoundary >> .facet-skin-art",
			if on then { ImageColor3 = color(types, tint) or white(types) } else {}
		)
		inkContents(".facet-skinned.facet-selected", if on then onSelected else nil)
	end
	rule(".facet-selected >> .facet-text.facet-field", { TextColor3 = c("content") })
	rule(".facet-selected >> .facet-text-input >> .facet-text", { TextColor3 = c("content") })
	rule(".facet-tab-filled.facet-skinned", if selectedArt then {} else { BackgroundTransparency = 0 })
	rule(".facet-tab-filled > #SkinBoundary", if selectedArt then {} else { Visible = false })
	rule(".facet-button-outside, .facet-button-outside >> .facet-text", { TextColor3 = c("content") })
	rule(".facet-button-outside >> .facet-shortcut-glyph", { ImageColor3 = c("contentStrong") })
	for _, pair in
		{
			{ "facet-accent", "onAccent", "accent" },
			{ "facet-role-destructive", "onDanger", "danger" },
			{ "facet-appearance-inverse", "onInverse", "inverseSurface" },
		}
	do
		local ink, background = color(types, source(pair[2])), color(types, source(pair[3]))
		if ink and background then
			if extra.dimDisabledPlates then
				local surface = color(types, source("surface"))
				if surface then
					background = background:Lerp(surface, extra.disabledContentOpacity or 0.4)
				end
			end
			local opacity = support.readableTransparency(ink, background, extra.disabledContentOpacity or 0.4)
			local selector = "." .. pair[1] .. ".facet-disabled"
			rule(
				selector .. ", " .. selector .. " >> .facet-button-caption, " .. selector .. " >> .facet-text",
				{ TextTransparency = opacity }
			)
		end
	end
	rule(".facet-button >> .facet-charges", { TextColor3 = c("onInverse") })
	rule(".facet-button-captioned.facet-disabled", { TextTransparency = 1 })
end
