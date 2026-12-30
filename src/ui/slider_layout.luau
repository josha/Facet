--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local InputTypes = require("./input_types")
local inputKit = require("./input_kit")
local valueModel = require("./input_value")

type Spec = InputTypes.SliderImplementationProps
type Range = InputTypes.SliderRange

local SLIDER_KEYS = {
	"value",
	"min",
	"max",
	"step",
	"format",
	"enabled",
	"onChange",
	"onCommit",
	"label",
	"tapToPosition",
	"row",
	"thumbImage",
	"trackImage",
	"axis",
	"range",
	"minGap",
	"thumb",
	"thumbContent",
	"trackContent",
	"rotation",
	"controlSize",
	"contained",
}
local VALUE_SAMPLES = 11
local KNOB = 24

return function(ctx: Shared.Context, kit: inputKit.Kit)
	local runtime, Host, read = ctx.runtime, ctx.Host, ctx.read
	local D2, E = ctx.types.UDim2, ctx.types.Enum
	local dynamic = kit.dynamic
	local function check(spec: Spec, fields: { [unknown]: unknown })
		for _, key in { "axis", "range", "minGap", "thumb", "tapToPosition" } do
			local source = fields[key]
			if dynamic(source) then
				error(`Facet UI.Slider: {key} is decided at construction; pass a plain value`, 0)
			end
		end
		assert(spec.axis == nil or spec.axis == "x" or spec.axis == "y", "Facet UI.Slider: axis must be x or y")
		assert(
			spec.thumb == nil or spec.thumb == "always" or spec.thumb == "auto" or spec.thumb == "none",
			"Facet UI.Slider: thumb must be always | auto | none"
		)
		assert(spec.range == nil or type(spec.range) == "boolean", "Facet UI.Slider: range must be a boolean")
		assert(
			spec.thumbContent == nil or type(spec.thumbContent) == "function",
			"Facet UI.Slider: thumbContent must be a function"
		)
		assert(
			spec.trackContent == nil or type(spec.trackContent) == "function",
			"Facet UI.Slider: trackContent must be a function"
		)
		if spec.thumbContent and spec.thumbImage then
			error("Facet UI.Slider: thumbImage and thumbContent both draw the handle; pass one", 0)
		end
		if spec.trackContent and spec.trackImage then
			error("Facet UI.Slider: trackImage and trackContent both draw the track; pass one", 0)
		end
		if spec.controlSize ~= nil then
			ctx.controlSize(spec.controlSize, "height")
		end
	end
	local function layout(
		spec: Spec,
		model: valueModel.Model,
		isRange: boolean,
		vertical: boolean,
		pair: (ComposeTypes.Use?) -> Range,
		trackSlot: Frame
	): (Frame, TextLabel)
		local function longestText(use: ComposeTypes.Use?): string
			local span = model.max - model.min
			local increment = read<<number?>>(spec.step, use) or span / 97
			local steps = math.floor(span / increment)
			local first, second, firstLength, secondLength = "", "", 0, 0
			local function consider(value: number)
				local text = model.format(model.quantize(value))
				local length = utf8.len(text) or #text
				if length > firstLength then
					second, secondLength = first, firstLength
					first, firstLength = text, length
				elseif length > secondLength and text ~= first then
					second, secondLength = text, length
				end
			end
			for sample = 0, VALUE_SAMPLES do
				consider(model.min + math.floor(steps * sample / VALUE_SAMPLES) * increment)
			end
			consider(model.max - increment)
			consider(model.max)
			return (string.gsub(if isRange then `{second} – {first}` else first, "%d", "0"))
		end
		local readout = ctx.text({
			Name = "Value",
			Text = if isRange
				then function(use: ComposeTypes.Use)
					local current = pair(use)
					return `{model.format(current.lower)} – {model.format(current.upper)}`
				end
				else "",
			AutomaticSize = E.AutomaticSize.XY,
		})
		local valueCell: GuiObject = readout
		if not spec.row and not vertical then
			local longest = longestText()
			local reserves = (utf8.len(longest) or #longest) > 5
			runtime.decorate(readout, {
				Size = if reserves then D2.fromScale(1, 0) else D2.fromOffset(44, 0),
				AutomaticSize = E.AutomaticSize.XY,
				TextXAlignment = E.TextXAlignment.Right,
			})
			if reserves then
				valueCell = Host.Frame "ValueRoom" {
					BackgroundTransparency = 1,
					Size = D2.fromOffset(44, 0),
					AutomaticSize = E.AutomaticSize.XY,
					ctx.text({
						Name = "LongestValue",
						Text = if type(spec.step) == "number" or spec.step == nil then longest else longestText,
						TextTransparency = 1,
						AutomaticSize = E.AutomaticSize.XY,
					}),
					readout,
				}
			end
		end
		local parts: { ComposeTypes.Child } = {}
		local captions: { GuiObject } = {}
		if spec.row then
			local row = spec.row
			local header: { ComposeTypes.Child } = { readout }
			if spec.label or row.title then
				table.insert(
					header,
					1,
					ctx.text({
						Name = "Title",
						Text = row.title or spec.label,
						Size = D2.fromOffset(0, 0),
						AutomaticSize = E.AutomaticSize.Y,
						TextWrapped = true,
						Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill },
					})
				)
			end
			if row.icon then
				table.insert(header, 1, ctx.icon(row.icon, { Name = "LeadingIcon" }))
			end
			local heading =
				ctx.row(header, { Name = "Header", Size = D2.new(1, 0, 0, 0), AutomaticSize = E.AutomaticSize.Y })
			assert(heading:FindFirstChildWhichIsA("UIListLayout")).VerticalAlignment = E.VerticalAlignment.Center
			table.insert(captions, heading)
			if row.description then
				table.insert(
					captions,
					ctx.text({
						Name = "Description",
						Text = row.description,
						Size = D2.new(1, 0, 0, 0),
						AutomaticSize = E.AutomaticSize.Y,
						TextWrapped = true,
					})
				)
			end
			table.insert(captions, trackSlot)
		else
			if spec.label then
				table.insert(
					parts,
					ctx.text({
						Name = "Label",
						Text = spec.label,
						TextTruncate = E.TextTruncate.AtEnd,
						Host.UIFlexItem { FlexMode = E.UIFlexMode.Shrink },
						Host.UIPadding { PaddingRight = ctx.types.UDim.new(0, KNOB / 2 + 8) },
						AutomaticSize = E.AutomaticSize.XY,
					})
				)
			end
			if not vertical then
				runtime.decorate(trackSlot, { Size = D2.fromOffset(0, 44) })
			end
			runtime.mount(function()
				return Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill }
			end, trackSlot)
			table.insert(parts, trackSlot)
			table.insert(parts, valueCell)
		end
		local native = ctx.props(spec, SLIDER_KEYS, {
			BackgroundTransparency = 1,
			Selectable = function(use: ComposeTypes.Use): boolean
				return kit.stopEnabled(spec, use)
			end,
			Size = if vertical then D2.new(0, 0, 1, 0) else D2.new(1, 0, 0, 0),
			AutomaticSize = if vertical then E.AutomaticSize.X else E.AutomaticSize.Y,
		})
		local node: Frame
		if spec.row and not vertical then
			local content, size, mark = ctx.listRow({
				captions = captions,
				described = true,
				controlSize = spec.controlSize,
			})
			if spec.Size == nil then
				native.Size = size
				native.AutomaticSize = spec.AutomaticSize or E.AutomaticSize.Y
			end
			native[#native + 1] = content
			native[#native + 1] = Host.UIPadding {}
			node = ctx.styled(Host.Frame(native), "slider")
			mark(node)
			node:AddTag("facet-slider-settings")
		else
			node = ctx.styled(
				if spec.row
					then ctx.column(captions, native)
					elseif vertical then ctx.column(parts, native)
					else ctx.row(parts, native),
				"slider"
			)
		end
		if vertical then
			assert(node:FindFirstChildWhichIsA("UIListLayout")).HorizontalAlignment = E.HorizontalAlignment.Center
		elseif not spec.row then
			assert(node:FindFirstChildWhichIsA("UIListLayout")).VerticalAlignment = E.VerticalAlignment.Center
		end
		return node, readout
	end
	return { check = check, layout = layout }
end
