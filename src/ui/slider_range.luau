--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local InputTypes = require("./input_types")
local inputKit = require("./input_kit")
local valueModel = require("./input_value")

type Spec = InputTypes.SliderImplementationProps
type Range = InputTypes.SliderRange
type Thumb = InputTypes.SliderThumb

return function(
	ctx: Shared.Context,
	kit: inputKit.Kit,
	spec: Spec,
	adjustment: InputTypes.AdjustmentState,
	node: Frame,
	handles: { [Thumb]: Frame },
	model: valueModel.Model,
	vertical: boolean,
	legal: ComposeTypes.ReadOnlyValue<Range?>,
	diagnostics: { string },
	selection: ComposeTypes.ReadOnlyValue<GuiObject?>?,
	pair: (ComposeTypes.Use?) -> Range,
	endOf: (Thumb, ComposeTypes.Use?) -> number,
	moveThumb: (Thumb, number) -> boolean,
	commit: (Thumb) -> (),
	cancel: () -> (),
	relative: (Instance) -> string
): ()
	local Compose, read, E = ctx.Compose, ctx.read, ctx.types.Enum
	local function thumbLabel(use: ComposeTypes.Use, thumb: string): string
		local named = read(spec.label, use)
		return ctx.phrase(
			"Facet.RangeThumb",
			"{range} {thumb}",
			{ range = if named and named ~= "" then named else "Range", thumb = thumb },
			use
		)
	end
	local adjusting = Compose.cell<<Thumb>>("lower")
	if selection then
		local observed = selection
		Compose.watch(function(use: ComposeTypes.Use)
			if use(observed) ~= node then
				adjusting:set("lower")
			end
		end)
	end
	Compose.watch(function(use: ComposeTypes.Use)
		local thumb = use(adjusting)
		node:SetAttribute("adjusting", thumb)
		node:SetAttribute("FacetFocusPart", relative(handles[thumb]))
	end)
	kit.attributes(node, {
		AccessibleLabel = function(use: ComposeTypes.Use): string
			return thumbLabel(use, use(adjusting))
		end,
	})
	kit.adjustment(
		node,
		adjustment,
		function(direction)
			local thumb: Thumb = adjusting:peek()
			if moveThumb(thumb, model.stepped(endOf(thumb), direction)) then
				commit(thumb)
			end
		end,
		cancel,
		model.min,
		model.max,
		{
			vertical = vertical,
			guard = true,
			arrows = function(use: ComposeTypes.Use, direction: number): boolean
				local base = endOf(use(adjusting), use)
				return if direction < 0 then base > model.min else base < model.max
			end,
			extra = function(active: (ComposeTypes.Use) -> boolean)
				ctx.action(node, "SwitchThumb", { E.KeyCode.ButtonA, E.KeyCode.Return }, active, function()
					local keyboard = ctx.config.services.UserInputService
					if keyboard and keyboard.GetFocusedTextBox and keyboard:GetFocusedTextBox() then
						return
					end
					adjusting:set(if adjusting:peek() == "lower" then "upper" else "lower")
				end, { priority = 5000 })
			end,
		}
	)
	for index = 1, 2 do
		local thumb: Thumb = if index == 1 then "lower" else "upper"
		kit.attributes(handles[thumb], {
			AccessibleLabel = function(use: ComposeTypes.Use): string
				return thumbLabel(use, thumb)
			end,
			value = function(use: ComposeTypes.Use): number
				return endOf(thumb, use)
			end,
			minimum = model.min,
			maximum = model.max,
		})
	end
	kit.attributes(node, {
		lower = function(use: ComposeTypes.Use)
			return pair(use).lower
		end,
		upper = function(use: ComposeTypes.Use)
			return pair(use).upper
		end,
		minimum = model.min,
		maximum = model.max,
		semanticValue = function(use: ComposeTypes.Use)
			local current = pair(use)
			return `{model.format(current.lower)} to {model.format(current.upper)} of {model.min} to {model.max}`
		end,
		diagnostics = function(use: ComposeTypes.Use)
			use(legal)
			read(spec.value, use)
			return table.concat(diagnostics, "\n")
		end,
	})
end
