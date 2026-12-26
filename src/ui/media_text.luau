--!strict
local layoutKit = require("./layout_kit")
local Types = require("./types")
local Engine = require("./engine_types")
local Media = require("./media_types")
local Theme = require("./theme_types")
local standardIcons = require("./icons")
local ComposeTypes = require("../vendor/compose/src/core")
local bindThemes = require("./themes")
local help = require("./help")
local textReveal = require("./text_reveal")
local ControlTypes = require("./control_types")
local MediaProps = require("./media_props")
local MediaShared = require("./media_shared")
local textChanges = require("./text_changes")
local textMeasure = require("./text_measure")
local textFit = require("./text_fit")
local textDirection = require("./text_direction")
local sizeLimits = require("./size_limits")
local adaptive = require("./adaptive")

local LOOSE_MEASURE = 320
local ICON_ROLES: { [string]: boolean } =
	{ info = true, success = true, warning = true, error = true, accent = true, neutral = true, contrast = true }

return function(ctx: Types.Context, UI: ControlTypes.Controls, shared: MediaShared.Shared)
	local Host, runtime, Compose = ctx.Host, ctx.runtime, ctx.Compose
	local themes = bindThemes(Compose)
	local lists = layoutKit.of(ctx)
	local limits = sizeLimits(ctx)
	local types, read = ctx.types, ctx.read
	local E, D2, D = types.Enum, types.UDim2, types.UDim
	local ZERO_SIZE, FILL_WIDTH = D2.fromOffset(0, 0), D2.fromScale(1, 0)
	local metric = ctx.metric
	local bind = shared.bind
	local ELLIPSIS = "\u{2026}"
	local function evaluateFit(
		label: TextLabel,
		owner: ComposeTypes.Owner?,
		refit: () -> (),
		settled: { key: string? },
		scaled: boolean?
	)
		if label.Parent == nil then
			return
		end
		local fits = label.TextFits
		if fits and not scaled then
			return
		end
		local own = if scaled then textFit.current(label) else 1
		if (fits and own >= 1) or textFit.eligible(ctx, label) == nil then
			return
		end
		local chain = textFit.chainScale(label.Parent)
		local room = label.AbsoluteSize.X / chain
		local key = `{math.round(room)}|{label.Text}|{label.FontFace.Family}|{label.TextSize}`
		if fits and key == settled.key then
			return
		end
		settled.key = key
		local width = label.TextBounds.X / (chain * math.max(own, 1e-3))
		if width <= 0 then
			return
		end
		local inset = label:FindFirstChildWhichIsA("UIPadding")
		if inset then
			width += inset.PaddingLeft.Offset + inset.PaddingRight.Offset
		end
		textFit.apply(label, textFit.target(ctx, label, room, width), function(): UIScale
			if owner ~= nil then
				return Compose.withOwner(owner, function(): UIScale
					return Host.UIScale { Name = "TextFit" }
				end)
			end
			return Host.UIScale { Name = "TextFit" }
		end)
		refit()
	end
	local function middle(label: TextLabel, text: string, width: number): string
		local function fits(candidate: string): boolean
			label.Text = candidate
			return label.TextBounds.X <= width
		end
		if text == "" or width <= 0 or fits(text) then
			return text
		end
		local offsets: { number } = {}
		for position, _ in utf8.codes(text) do
			table.insert(offsets, position)
		end
		local total = #offsets
		local function form(keep: number): string
			if keep <= 0 then
				return ELLIPSIS
			end
			local head = math.ceil(keep / 2)
			local tail = keep - head
			local headEnd = if offsets[head + 1] ~= nil then offsets[head + 1] - 1 else #text
			return string.sub(text, 1, headEnd)
				.. ELLIPSIS
				.. (if tail > 0 then string.sub(text, offsets[total - tail + 1]) else "")
		end
		local low, high, best = 0, total - 1, 0
		while low <= high do
			local keep = (low + high) // 2
			if fits(form(keep)) then
				best = keep
				low = keep + 1
			else
				high = keep - 1
			end
		end
		return form(best)
	end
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
			if pixels == nil and nativeSize == nil then roleSource else nil
		)
		if (pixels ~= nil or nativeSize ~= nil) and roleSource ~= nil then
			ctx.textRole(label, roleSource)
		end
		if spec.textAlign ~= nil then
			label:AddTag("facet-text-aligned")
		end
		local filling = false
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
			local owner = Compose.currentOwner()
			local wrapped = spec.TextWrapped == true or (spec.TextWrapped == nil and spec.wrap == true)
			local placed = spec.Position ~= nil or spec.AnchorPoint ~= nil
			local aligned = spec.textAlign ~= nil
			local appliedSize, appliedMode = label.Size, label.AutomaticSize
			local connection: (() -> ())? = nil
			local parentWatch: RBXScriptConnection? = nil
			local watchedParent: Instance? = nil
			local parentCleanup = false
			local bend: UIFlexItem? = nil
			local natural: ComposeTypes.ReadOnlyValue<Vector2>? = nil
			local hugActive = true
			local scaled = false
			local schedule: (() -> ())? = nil
			local settled: { key: string? }? = nil
			local function refit()
				local scale = textFit.current(label)
				scaled = scale < 1
				if filling and label.Size == appliedSize then
					appliedSize = if scale == 1 then FILL_WIDTH else D2.fromScale(1 / scale, 0)
					label.Size = appliedSize
				end
			end
			local function hug()
				if not hugActive then
					return
				end
				if label.Size ~= appliedSize or label.AutomaticSize ~= appliedMode then
					hugActive = false
					if not canFit and connection then
						connection()
						connection = nil
					end
					return
				end
				local parent = label.Parent
				local frame = parent ~= nil and parent:IsA("GuiObject")
				local automatic = if parent and frame then (parent :: GuiObject).AutomaticSize else nil
				local hugsX = automatic == E.AutomaticSize.X or automatic == E.AutomaticSize.XY
				if wrapped and frame and hugsX and parent ~= nil and parent ~= watchedParent then
					if parentWatch ~= nil then
						parentWatch:Disconnect()
						parentWatch = nil
					end
					watchedParent = parent
					local watched = parent
					if not parentCleanup and owner ~= nil then
						parentCleanup = true
						Compose.withOwner(owner, function()
							Compose.cleanup(function()
								if parentWatch ~= nil then
									parentWatch:Disconnect()
									parentWatch = nil
								end
								watchedParent = nil
							end)
						end)
					end
					parentWatch = watched:GetPropertyChangedSignal("Parent"):Connect(function()
						if watched.Parent ~= nil and label.Parent == watched then
							hug()
						end
					end)
				elseif parentWatch ~= nil and (not wrapped or not frame or not hugsX or parent ~= watchedParent) then
					parentWatch:Disconnect()
					parentWatch = nil
					watchedParent = nil
				end
				local list = if parent then parent:FindFirstChildWhichIsA("UIListLayout") else nil
				local across = list ~= nil and list.FillDirection == E.FillDirection.Horizontal
				local parentStretchedX = false
				if wrapped and frame and hugsX and parent ~= nil then
					local grandparent = parent.Parent
					local grandList = if grandparent then grandparent:FindFirstChildWhichIsA("UIListLayout") else nil
					if
						grandList ~= nil
						and grandList.FillDirection == E.FillDirection.Vertical
						and grandList.HorizontalFlex == E.UIFlexAlignment.Fill
					then
						parentStretchedX = true
					end
				end
				local row = if wrapped
					then not parentStretchedX
						and (automatic == E.AutomaticSize.X or (automatic == E.AutomaticSize.XY and across))
					else parent ~= nil
						and (
							not frame
							or across
							or automatic == E.AutomaticSize.X
							or automatic == E.AutomaticSize.XY
							or (list == nil and (placed or label:GetAttribute("FacetPlaced") == true))
						)
				local own = bend ~= nil and bend.Parent == label
				local bends = wrapped
					and across
					and not row
					and (own or label:FindFirstChildWhichIsA("UIFlexItem") == nil)
				if bends and not own then
					local item = bend
					if item == nil then
						local created: UIFlexItem = if owner ~= nil
							then Compose.withOwner(owner, function(): UIFlexItem
								return Host.UIFlexItem { Name = "Bend", FlexMode = E.UIFlexMode.Shrink }
							end)
							else Host.UIFlexItem { Name = "Bend", FlexMode = E.UIFlexMode.Shrink }
						bend = created
						item = created
					end
					assert(item).Parent = label
				elseif bend and not bends and parent ~= nil then
					bend.Parent = nil
				end
				row = row or bends
				local loose = wrapped
					and frame
					and not parentStretchedX
					and (automatic == E.AutomaticSize.X or automatic == E.AutomaticSize.XY)
				if loose and natural == nil and owner ~= nil then
					Compose.withOwner(owner, function()
						local bounds = textMeasure.natural(ctx, label)
						local primed = false
						natural = bounds
						Compose.watch(function(use: ComposeTypes.Use)
							use(bounds)
							if primed then
								hug()
							end
							primed = true
						end)
					end)
				end
				local line = if loose and natural then natural:peek().X else math.huge
				if line < math.huge then
					appliedSize = D2.fromOffset(math.min(math.ceil(line) + 1, LOOSE_MEASURE), 0)
					appliedMode = E.AutomaticSize.Y
				else
					appliedSize = if row
						then ZERO_SIZE
						elseif scaled then D2.fromScale(1 / textFit.current(label), 0)
						else FILL_WIDTH
					appliedMode = if row then E.AutomaticSize.XY else E.AutomaticSize.Y
				end
				filling = not row and line == math.huge
				if label.Size ~= appliedSize then
					label.Size = appliedSize
				end
				if label.AutomaticSize ~= appliedMode then
					label.AutomaticSize = appliedMode
				end
				if not wrapped and not aligned and list ~= nil and not across then
					local targetAlign = if list.HorizontalAlignment == E.HorizontalAlignment.Center
						then E.TextXAlignment.Center
						elseif list.HorizontalAlignment == E.HorizontalAlignment.Right then E.TextXAlignment.Right
						else E.TextXAlignment.Left
					if label.TextXAlignment ~= targetAlign then
						label.TextXAlignment = targetAlign
					end
				end
			end
			connection = textChanges(ctx, label, function(property: string)
				if property == "Parent" then
					hug()
				end
				if
					canFit
					and filling
					and (
						property == "TextFits"
						or property == "TextBounds"
						or property == "AbsoluteSize"
						or property == "AutomaticSize"
						or property == "Parent"
					)
				then
					local run = schedule
					if run == nil then
						local state = settled
						if state == nil then
							local fresh: { key: string? } = {}
							settled = fresh
							state = fresh
						end
						local held = assert(state)
						local function evaluate()
							if filling then
								evaluateFit(label, owner, refit, held, scaled)
							end
						end
						local created: () -> () = if owner ~= nil
							then Compose.withOwner(owner, function(): () -> ()
								return ctx.afterLayout(evaluate)
							end)
							else ctx.afterLayout(evaluate)
						schedule = created
						run = created
					end
					assert(run)()
				end
			end)
			hug()
		end
		if lines then
			ctx.clampLines(label, lines, true)
		end
		if cut then
			local measured = ctx.layoutSize(label)
			local insets = Compose.cell({ left = D.new(0, 0), right = D.new(0, 0) })
			local sideConnections: { RBXScriptConnection } = {}
			local function paddingChanged()
				for _, connection in sideConnections do
					connection:Disconnect()
				end
				table.clear(sideConnections)
				local inset = label:FindFirstChildWhichIsA("UIPadding")
				local function refresh()
					insets:set(
						if inset
							then { left = inset.PaddingLeft, right = inset.PaddingRight }
							else { left = D.new(0, 0), right = D.new(0, 0) }
					)
				end
				if inset then
					table.insert(sideConnections, inset:GetPropertyChangedSignal("PaddingLeft"):Connect(refresh))
					table.insert(sideConnections, inset:GetPropertyChangedSignal("PaddingRight"):Connect(refresh))
				end
				refresh()
			end
			runtime.connect(label, "ChildAdded", paddingChanged)
			runtime.connect(label, "ChildRemoved", paddingChanged)
			Compose.cleanup(function()
				for _, connection in sideConnections do
					connection:Disconnect()
				end
			end)
			paddingChanged()
			local width = Compose.formula(function(use: ComposeTypes.Use): number
				local box = use(measured).X
				local inset = use(insets)
				return math.max(
					0,
					box - inset.left.Scale * box - inset.left.Offset - inset.right.Scale * box - inset.right.Offset
				)
			end)
			local textSize = ctx.observe.TextSize(label)
			local face = ctx.observe.FontFace(label)
			local styledSize = ctx.observeStyled.TextSize(label)
			local styledFace = ctx.observeStyled.FontFace(label)
			Compose.watch(function(use: ComposeTypes.Use)
				local value = read<<string?>>(source, use) or ""
				use(textSize)
				use(face)
				use(styledSize)
				use(styledFace)
				label.Text = middle(label, value, use(width))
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

	local PRESENTATIONS = { titleAndIcon = true, titleOnly = true, iconOnly = true }
	local LABEL_KEYS = table.freeze({
		"title",
		"icon",
		"presentation",
		"iconSize",
		"textSize",
		"gap",
		"iconPosition",
		"iconRole",
		"grow",
		"minWidth",
		"maxWidth",
	})
	UI.Label = ctx.construct("Label", function(spec: MediaProps.LabelProps): Frame
		local initial = read<<string?>>(spec.title)
		assert(
			type(initial) == "string",
			"Facet UI.Label: title is required. For plain text without an icon, use UI.Text."
		)
		local presentation = spec.presentation or "titleAndIcon"
		if not PRESENTATIONS[presentation] then
			error(`Facet UI.Label: unknown presentation '{presentation}'. Use iconOnly | titleAndIcon | titleOnly.`, 0)
		end
		assert(
			spec.iconPosition == nil or spec.iconPosition == "leading" or spec.iconPosition == "trailing",
			"Facet UI.Label: iconPosition must be leading or trailing"
		)
		local effective = if spec.icon == nil then "titleOnly" else presentation
		local icon = spec.icon
		if type(icon) == "string" and not string.match(icon, "^rbx") then
			local package: Theme.IconRegistry = read<<Theme.ReadOnlyThemePackage?>>(ctx.config.theme) or {}
			local overrides = read<<{ [string]: Theme.IconEntry }?>>(ctx.config.icons)
			if overrides then
				package = { icons = overrides, assets = package.assets }
			end
			local known = themes.resolveIcon(package, icon)
			assert(
				known ~= nil or standardIcons.registered(icon) or standardIcons.textGlyph(icon),
				`Facet UI.Label: unknown icon '{icon}'. Use a theme icon name, an rbx asset, an emoji or a short symbol.`
			)
		end
		local children: { ComposeTypes.Child } = {}
		if effective ~= "titleOnly" then
			local iconSize = spec.iconSize
			local iconProps: Engine.ImageLabelProps = { Name = "Icon" }
			if iconSize ~= nil then
				assert(
					(type(iconSize) == "number" and iconSize > 0) or type(iconSize) == "string",
					"Facet UI.Label: iconSize must be a positive number or a theme metric name"
				)
				iconProps.Size = function(use: ComposeTypes.Use): UDim2
					local pixels = if type(iconSize) == "number" then iconSize else metric(iconSize, use)
					return D2.fromOffset(pixels, pixels)
				end
			end
			local mark = ctx.icon(assert(icon), iconProps)
			local role = spec.iconRole
			if role ~= nil then
				local normalized = if role == "danger" then "error" else role
				assert(
					ICON_ROLES[normalized] == true,
					"Facet UI.Label: iconRole must be info, success, warning, error, accent, neutral or contrast"
				)
				mark:AddTag("facet-icon-" .. normalized)
			end
			table.insert(children, mark)
		end
		if effective ~= "iconOnly" then
			local titleSize: Media.TextSize = spec.textSize or "body"
			table.insert(
				children,
				UI.Text "Title" {
					text = function(use: ComposeTypes.Use): string
						return read<<string?>>(spec.title, use) or ""
					end,
					textSize = titleSize,
					Visible = function(use: ComposeTypes.Use): boolean
						local current = read<<string?>>(spec.title, use)
						return type(current) == "string" and current ~= ""
					end,
				}
			)
		end
		if spec.iconPosition == "trailing" then
			local reversed: { ComposeTypes.Child } = {}
			for index = #children, 1, -1 do
				table.insert(reversed, children[index])
			end
			children = reversed
		end
		local properties = ctx.props(spec, LABEL_KEYS, { Name = "Label" })
		for _, child in limits.children(spec) do
			properties[#properties + 1] = child
		end
		local root = ctx.row(children, properties)
		local layout = assert(root:FindFirstChildWhichIsA("UIListLayout"))
		layout.VerticalAlignment = E.VerticalAlignment.Center
		local gap = spec.gap
		if gap ~= nil then
			runtime.decorate(layout, {
				Padding = function(use: ComposeTypes.Use)
					return D.new(0, lists.spacing(gap, use))
				end,
			})
		end
		root:SetAttribute("FacetPresentation", effective)
		local iconFallback = if type(icon) == "string" then icon else ""
		Compose.watch(function(use: ComposeTypes.Use)
			local current = read<<string?>>(spec.title, use)
			root:SetAttribute(
				"AccessibleLabel",
				if type(current) == "string" and current ~= "" then current else iconFallback
			)
		end)
		return root
	end)
end
