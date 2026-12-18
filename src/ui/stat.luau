--!strict
local Shared = require("./types")
local Controls = require("./control_types")
local Props = require("./hud_props")
local Hud = require("./hud_types")
local Media = require("./media_types")
local LayoutProps = require("./layout_props")
local format = require("./format")
local ComposeTypes = require("../vendor/compose/src/core")

local FORMATS: { [string]: boolean } = { grouped = true, compact = true, integer = true, duration = true }
local LAYOUTS: { [string]: boolean } = { stacked = true, inline = true }
local TIERS: { [string]: boolean } = { primary = true, secondary = true }
local ICON_ROLES: { [string]: boolean } =
	{ info = true, success = true, warning = true, error = true, accent = true, neutral = true, contrast = true }

local STAT_KEYS = {
	"value",
	"label",
	"icon",
	"format",
	"decimals",
	"prefix",
	"suffix",
	"layout",
	"tier",
	"surface",
	"status",
}
table.freeze(STAT_KEYS)

local function formatNumber(raw: number, mode: Hud.StatFormat, decimals: number?): string
	if raw ~= raw or math.abs(raw) == math.huge then
		return "--"
	end
	if mode == "compact" then
		return format.compact(raw)
	elseif mode == "duration" then
		return format.duration(raw)
	elseif mode == "integer" then
		local rounded = math.floor(raw + 0.5)
		if rounded == 0 then
			rounded = 0
		end
		return string.format("%.0f", rounded)
	end
	return format.grouped(raw, if decimals ~= nil then { decimals = decimals } else nil)
end

local function readStatValue(source: Hud.StatValue, use: ComposeTypes.Use): number | string
	if type(source) == "number" then
		return source
	end
	if type(source) == "string" then
		return source
	end
	if type(source) == "function" then
		return source(use)
	end
	return use(source)
end

return function(ctx: Shared.Context, UI: Controls.Controls)
	local read = ctx.read
	local D2 = ctx.types.UDim2
	local readString = read<<string?>>
	local readStatus = read<<Media.Status?>>

	UI.Stat = ctx.construct("Stat", function(spec: Props.StatProps): Frame
		assert(spec.value ~= nil, "Facet UI.Stat: value is required")
		local mode: Hud.StatFormat = spec.format or "grouped"
		assert(FORMATS[mode] == true, "Facet UI.Stat: format must be grouped, compact, integer or duration")
		local decimals = spec.decimals
		if decimals ~= nil then
			assert(
				type(decimals) == "number" and decimals >= 0 and decimals <= 15 and decimals % 1 == 0,
				"Facet UI.Stat: decimals must be an integer 0 through 15"
			)
		end
		local layout: Hud.StatLayout = spec.layout or "stacked"
		assert(LAYOUTS[layout] == true, "Facet UI.Stat: layout must be stacked or inline")
		local tier = spec.tier
		assert(tier == nil or TIERS[tier] == true, "Facet UI.Stat: tier must be primary or secondary")
		local inline = layout == "inline"
		local defaultIconRole = if tier == "secondary" then "neutral" else "accent"
		local iconSizeKind: "compact" | "regular" = if tier == "primary"
			then "regular"
			elseif tier == "secondary" or inline then "compact"
			else "regular"

		local function formatted(use: ComposeTypes.Use): string
			local raw = readStatValue(spec.value, use)
			local head = readString(spec.prefix, use) or ""
			local tail = readString(spec.suffix, use) or ""
			local body = if type(raw) == "number"
				then formatNumber(raw, mode, decimals)
				elseif raw ~= nil then tostring(raw)
				else ""
			return head .. body .. tail
		end

		local children: { ComposeTypes.Child } = {}
		if spec.icon ~= nil then
			local iconNode = ctx.icon(spec.icon, {
				Name = "Icon",
				Size = function(use: ComposeTypes.Use): UDim2
					local px = ctx.controlSize(iconSizeKind, "iconSize", use)
					return D2.fromOffset(px, px)
				end,
			})
			local statusValue = spec.status
			if statusValue ~= nil then
				local previousTag: string? = nil
				local function applyIconRole(use: ComposeTypes.Use?)
					local raw = readStatus(statusValue, use)
					local normalized = if raw == nil
						then defaultIconRole
						elseif raw == "danger" then "error"
						elseif ICON_ROLES[raw] then raw
						else defaultIconRole
					local nextTag = "facet-icon-" .. normalized
					if previousTag ~= nextTag then
						if previousTag then
							iconNode:RemoveTag(previousTag)
						end
						iconNode:AddTag(nextTag)
						previousTag = nextTag
					end
				end
				if ctx.Compose.isValue(statusValue) or type(statusValue) == "function" then
					ctx.Compose.watch(applyIconRole)
				else
					applyIconRole()
				end
			else
				iconNode:AddTag("facet-icon-" .. defaultIconRole)
			end
			table.insert(children, iconNode)
		end

		local valueNode = UI.Text "Value" {
			text = formatted,
			textRole = if tier == "primary" then "title" elseif tier == "secondary" then "strong" else "numeral",
			role = if tier == "secondary" then "secondary" else nil,
		}

		local labelNode: GuiObject? = nil
		if spec.label ~= nil then
			labelNode = UI.Text "Label" {
				text = function(use: ComposeTypes.Use): string
					return readString(spec.label, use) or ""
				end,
				textRole = "caption",
				role = "secondary",
				Visible = function(use: ComposeTypes.Use): boolean
					local current = readString(spec.label, use)
					return type(current) == "string" and current ~= ""
				end,
			}
		end

		if inline then
			table.insert(children, valueNode)
			if labelNode ~= nil then
				table.insert(children, labelNode)
			end
		elseif labelNode ~= nil then
			table.insert(
				children,
				UI.VStack "Readout" {
					gap = 0,
					align = "start",
					labelNode,
					valueNode,
				}
			)
		else
			table.insert(children, valueNode)
		end

		local overrides: LayoutProps.StackPropsInput = {
			gap = if inline then "xs" else "s",
			align = "center",
			surface = spec.surface,
			status = spec.status,
			padding = if spec.surface ~= nil
				then if inline
					then { top = "xs", bottom = "xs", left = "s", right = "s" }
					else { top = "xs", bottom = "xs", left = "m", right = "m" }
				else nil,
			accessibleLabel = function(use: ComposeTypes.Use): string
				local text = formatted(use)
				local caption = if spec.label ~= nil then readString(spec.label, use) else nil
				if type(caption) == "string" and caption ~= "" then
					return `{caption}: {text}`
				end
				return text
			end,
			table.unpack(children),
		}
		return UI.HStack(ctx.props(spec, STAT_KEYS, overrides))
	end)
end
