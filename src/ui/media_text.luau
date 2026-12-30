--!strict
local Types = require("./types")
local Engine = require("./engine_types")
local Media = require("./media_types")
local ComposeTypes = require("../vendor/compose/src/core")
local bindThemes = require("./themes")
local help = require("./help")
local textReveal = require("./text_reveal")
local ControlTypes = require("./control_types")
local MediaProps = require("./media_props")
local MediaShared = require("./media_shared")
local textHug = require("./text_hug")
local textDirection = require("./text_direction")
local sizeLimits = require("./size_limits")
local adaptive = require("./adaptive")

type Cut = typeof(require("./text_cut"))
local loadedCut: Cut? = nil
local function loadCut(): Cut
	local cut = loadedCut or require("./text_cut")
	loadedCut = cut
	return cut
end

return function(ctx: Types.Context, UI: ControlTypes.Controls, shared: MediaShared.Shared)
	local Host, Compose = ctx.Host, ctx.Compose
	local themes = bindThemes(Compose)
	local limits = sizeLimits(ctx)
	local types, read = ctx.types, ctx.read
	local E, D2 = types.Enum, types.UDim2
	local hugText = textHug(ctx)
	local metric = ctx.metric
	local bind = shared.bind
	local function fitOf(value: Media.TextSize?): { read cap: Media.TextFitBound?, read floor: Media.TextFitBound? }?
		if value == nil then
			return nil
		end
		if value == "fit" then
			return {}
		end
		local refusal =
			'Facet Text textSize must be a size, a type role, "fit" or { fit = { cap = size, floor = size } }'
		assert(type(value) == "table" and type(value.fit) == "table", refusal)
		local band = value.fit
		local fields: unknown = band
		assert(type(fields) == "table", refusal)
		for key in fields do
			assert(key == "cap" or key == "floor", "Facet Text textSize fit takes only cap and floor")
		end
		for _, bound in { band.cap, band.floor } do
			assert(
				bound == nil
					or (type(bound) == "number" and bound > 0)
					or (type(bound) == "string" and table.find(themes.TYPE_ROLES, bound) ~= nil),
				"Facet Text textSize fit cap and floor must be a positive size or a type role"
			)
		end
		return band
	end

	local TEXT_KEYS = table.freeze({
		"text",
		"textRole",
		"role",
		"truncate",
		"textSize",
		"textAlign",
		"wrap",
		"rich",
		"direction",
		"tint",
		"lines",
		"disclose",
		"reveal",
		"grow",
		"minWidth",
		"maxWidth",
	})
	local ALIGN: { [string]: boolean } = { start = true, center = true, ["end"] = true }
	local DIRECTION: { [string]: Enum.TextDirection } = {
		auto = E.TextDirection.Auto,
		ltr = E.TextDirection.LeftToRight,
		rtl = E.TextDirection.RightToLeft,
	}
	UI.Text = ctx.construct("Text", function(spec: MediaProps.TextProps): TextLabel
		if spec.Text ~= nil then
			error("Facet UI.Text: set the text with text. Remove label and Text.", 0)
		end
		if spec.TextXAlignment ~= nil then
			error("Facet UI.Text: set the alignment with textAlign. Remove TextXAlignment.", 0)
		end
		if spec.TextDirection ~= nil then
			error("Facet UI.Text: set the direction with direction. Remove TextDirection.", 0)
		end
		local source: Types.Input<string>? = spec.text
		if not Compose.isValue(source) and type(source) ~= "function" then
			assert(type(source) == "string", "Facet UI.Text requires text")
		end
		local truncate = spec.truncate
		assert(
			truncate == nil or truncate == "end" or truncate == "middle",
			"Facet Text truncate must be end or middle"
		)
		local cut = truncate == "middle"
		local rich = spec.rich == true or spec.RichText == true
		assert(spec.rich == nil or type(spec.rich) == "boolean", "Facet Text rich must be a boolean")
		assert(not cut or not rich, "Facet Text cannot cut rich text in the middle")
		assert(
			not cut or (spec.TextWrapped ~= true and spec.wrap ~= true),
			"Facet Text middle truncation needs one line; remove wrap"
		)
		assert(
			spec.direction == nil or DIRECTION[spec.direction] ~= nil,
			"Facet Text direction must be auto, ltr or rtl"
		)
		local size = spec.textSize
		local pixels: number? = if type(size) == "number" then size else nil
		assert(pixels == nil or (pixels > 0 and pixels < math.huge), "Facet Text textSize must be a positive size")
		local sizeRole: Media.TextRole? = nil
		if type(size) == "string" and size ~= "fit" then
			assert(
				table.find(themes.TYPE_ROLES, size) ~= nil,
				`Facet Text textSize "{size}" is not a type role; use one of {table.concat(themes.TYPE_ROLES, ", ")}`
			)
			sizeRole = size
		end
		assert(
			sizeRole == nil or spec.textRole == nil,
			"Facet Text: set the type role one time, with textSize or textRole"
		)
		local fit = if pixels == nil and sizeRole == nil then fitOf(size) else nil
		local lines = spec.lines
		assert(
			lines == nil or (type(lines) == "number" and lines >= 1 and lines % 1 == 0),
			"Facet Text lines must be a whole number, 1 or more"
		)
		assert(lines == nil or not cut, "Facet Text lines cannot combine with a middle cut")
		assert(lines == nil or fit == nil, "Facet Text lines cannot combine with a fitted text size")
		assert(spec.reveal == nil or spec.reveal == "auto", "Facet Text reveal must be auto")
		assert(
			spec.reveal == nil or (lines == nil and not cut and spec.wrap ~= true and spec.TextWrapped ~= true),
			"Facet Text reveal needs one line that truncates at the end; remove wrap, lines or the middle cut"
		)
		local defaults: Engine.TextLabelProps = {
			Text = if cut then read<<string?>>(source) or "" else bind<<string>>(source, ""),
			AutoLocalize = if Compose.isValue(source) or type(source) == "function" then false else nil,
		}
		if rich then
			defaults.RichText = true
		end
		if pixels then
			local tenFoot = ctx.tenFoot()
			local basePixels = pixels
			defaults.TextSize = function(use: ComposeTypes.Use): number
				if tenFoot(use) then
					return math.max(adaptive.MIN_TEN_FOOT_TEXT_SIZE, math.round(basePixels * adaptive.TEN_FOOT_SCALE))
				end
				return math.max(adaptive.MIN_TEXT_SIZE, basePixels)
			end
		end
		if spec.wrap ~= nil then
			defaults.TextWrapped = spec.wrap
		end
		if spec.TextWrapped == true or (spec.TextWrapped == nil and spec.wrap == true) then
			defaults.Size = D2.fromScale(1, 0)
			defaults.AutomaticSize = E.AutomaticSize.Y
		end
		if spec.direction ~= nil then
			defaults.TextDirection = DIRECTION[spec.direction]
		end
		if spec.tint ~= nil then
			defaults.TextColor3 = spec.tint
		end
		if spec.textAlign ~= nil then
			local pinned = spec.direction
			local wanted = spec.textAlign
			local function edge(align: Media.TextAlign?, flow: textDirection.Base): Enum.TextXAlignment
				local chosen = align or "start"
				assert(ALIGN[chosen], "Facet Text textAlign must be start, center or end")
				return if chosen == "center"
					then E.TextXAlignment.Center
					elseif (chosen == "start") == (flow == "ltr") then E.TextXAlignment.Left
					else E.TextXAlignment.Right
			end
			local fixed: textDirection.Base? = if pinned == "ltr" or pinned == "rtl"
				then pinned
				elseif type(source) == "string" then textDirection.base(source, rich)
				else nil
			local follows = Compose.isValue(wanted) or type(wanted) == "function"
			if fixed ~= nil and not follows then
				defaults.TextXAlignment = edge(read<<Media.TextAlign?>>(wanted), fixed)
			else
				local flow: ComposeTypes.ReadOnlyValue<textDirection.Base>? = if fixed == nil
					then Compose.formula(function(use: ComposeTypes.Use): textDirection.Base
						return textDirection.base(read<<string?>>(source, use) or "", rich)
					end)
					else nil
				defaults.TextXAlignment = function(use: ComposeTypes.Use): Enum.TextXAlignment
					return edge(read<<Media.TextAlign?>>(wanted, use), if flow then use(flow) else fixed or "ltr")
				end
			end
		end
		if cut then
			defaults.Size = D2.fromScale(1, 0)
			defaults.AutomaticSize = E.AutomaticSize.Y
			defaults.TextWrapped = false
			defaults.TextTruncate = E.TextTruncate.None
		elseif
			truncate == "end"
			or spec.reveal
			or (spec.disclose == true and spec.wrap ~= true and spec.TextWrapped ~= true)
		then
			defaults.TextTruncate = E.TextTruncate.AtEnd
		end
		if lines then
			defaults.Size = D2.fromScale(1, 0)
			defaults.AutomaticSize = E.AutomaticSize.Y
			defaults.TextWrapped = true
			defaults.TextTruncate = E.TextTruncate.AtEnd
		end
		local roleSource: Types.Input<Media.TextRole>? = sizeRole or spec.textRole
		if fit then
			local function scale(bound: Media.TextFitBound, use: ComposeTypes.Use): number
				return math.round(
					if type(bound) == "string" then metric("typography." .. bound .. ".size", use) else bound
				)
			end
			defaults.TextScaled = true
			defaults.Size = D2.fromScale(1, 1)
			defaults.AutomaticSize = E.AutomaticSize.None
			defaults[1] = Host.UITextSizeConstraint {
				MaxTextSize = function(use: ComposeTypes.Use): number
					return scale(fit.cap or read<<Media.TextRole?>>(roleSource, use) or "body", use)
				end,
				MinTextSize = function(use: ComposeTypes.Use): number
					return scale(fit.floor or "caption", use)
				end,
			}
		end
		for _, child in limits.children(spec) do
			defaults[#defaults + 1] = child
		end
		local nativeSize = spec.TextSize
		local label = ctx.text(
			ctx.props(spec, TEXT_KEYS, defaults),
			true,
			if pixels == nil and nativeSize == nil then roleSource else nil,
			lines,
			true
		)
		if (pixels ~= nil or nativeSize ~= nil) and roleSource ~= nil then
			ctx.textRole(label, roleSource)
		end
		if spec.textAlign ~= nil then
			label:AddTag("facet-text-aligned")
		end
		local canFit = not lines
			and not cut
			and not fit
			and truncate == nil
			and not spec.reveal
			and not spec.disclose
			and spec.wrap ~= true
			and spec.TextWrapped ~= true
			and spec.TextScaled == nil
			and spec.TextTruncate == nil
			and spec.AutomaticSize == nil
			and spec.Size == nil
		if canFit then
			label:AddTag("facet-text-fits")
		end
		if not lines and not cut and not fit and spec.Size == nil and spec.AutomaticSize == nil then
			hugText(label, {
				canFit = canFit,
				wrapped = spec.TextWrapped == true or (spec.TextWrapped == nil and spec.wrap == true),
				placed = spec.Position ~= nil or spec.AnchorPoint ~= nil,
				aligned = spec.textAlign ~= nil,
			})
		end
		if cut then
			loadCut()(ctx, label, function(use: ComposeTypes.Use): string
				return read<<string?>>(source, use) or ""
			end)
		end
		assert(spec.disclose == nil or type(spec.disclose) == "boolean", "Facet Text disclose must be a boolean")
		if spec.disclose or spec.reveal then
			label:AddTag("facet-text-disclosed")
			local fits, painted = ctx.observe.TextFits(label), ctx.observe.Text(label)
			local shown = Compose.cell(false)
			local disclosure = if type(source) == "function" then Compose.formula(source) else source
			help.attach(ctx, label, bind<<string>>(disclosure, ""), {
				name = "Disclosure",
				gate = function(use: ComposeTypes.Use): boolean
					return not use(fits) or (cut and use(painted) ~= (read<<string?>>(source, use) or ""))
				end,
				shown = shown,
			})
			if spec.reveal then
				textReveal(ctx, label, shown)
			end
		end
		if spec.role ~= nil then
			Compose.watch(function(use: ComposeTypes.Use)
				local role = read(spec.role, use)
				assert(
					role == nil or role == "secondary" or role == "content",
					"Facet Text role must be secondary or content"
				)
				if role == "secondary" then
					label:AddTag("facet-secondary")
				elseif label:HasTag("facet-secondary") then
					label:RemoveTag("facet-secondary")
				end
			end)
		end
		return label
	end)
end
