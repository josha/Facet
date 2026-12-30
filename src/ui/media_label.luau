--!strict
local layoutKit = require("./layout_kit")
local Types = require("./types")
local Engine = require("./engine_types")
local Media = require("./media_types")
local Theme = require("./theme_types")
local standardIcons = require("./icons")
local ComposeTypes = require("../vendor/compose/src/core")
local bindThemes = require("./themes")
local ControlTypes = require("./control_types")
local MediaProps = require("./media_props")
local sizeLimits = require("./size_limits")

local ICON_ROLES: { [string]: boolean } =
	{ info = true, success = true, warning = true, error = true, accent = true, neutral = true, contrast = true }

return function(ctx: Types.Context, UI: ControlTypes.Controls)
	local runtime, Compose = ctx.runtime, ctx.Compose
	local themes = bindThemes(Compose)
	local lists = layoutKit.of(ctx)
	local limits = sizeLimits(ctx)
	local types, read = ctx.types, ctx.read
	local E, D2, D = types.Enum, types.UDim2, types.UDim
	local metric = ctx.metric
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
