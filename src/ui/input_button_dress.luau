--!strict
local Shared = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local InputProps = require("./input_props")
local InputTypes = require("./input_types")
local inputKit = require("./input_kit")

return function(ctx: Shared.Context, kit: inputKit.Kit)
	local runtime, Compose, read, dynamic = ctx.runtime, ctx.Compose, ctx.read, kit.dynamic
	local D2, V2, E = ctx.types.UDim2, ctx.types.Vector2, ctx.types.Enum
	local function addCaption(node: TextButton, spec: InputProps.ButtonProps)
		local caption = ctx.text({
			Name = "Caption",
			Text = spec.caption,
			AutomaticSize = E.AutomaticSize.XY,
			AnchorPoint = V2.new(0.5, 0),
			Position = function(use: ComposeTypes.Use): UDim2
				return D2.new(0.5, 0, 1, ctx.metric("space.xs", use))
			end,
		})
		ctx.textRole(caption, "caption")
		caption:AddTag("facet-button-outside")
		node.ClipsDescendants = false
		caption.Parent = node
	end
	local function haptic(node: TextButton, spec: InputProps.ButtonProps)
		local appliedHaptic: HapticEffect? = nil
		local hapticApplied = false
		Compose.watch(function(use: ComposeTypes.Use)
			local effect = ctx.haptic(read(spec.haptic, use))
			if not hapticApplied or effect ~= appliedHaptic then
				hapticApplied, appliedHaptic = true, effect
				runtime.host.render.setProperty(node, "PressHapticEffect", effect)
			end
		end)
	end
	local function described(node: TextButton, spec: InputProps.ButtonProps)
		local row: InputTypes.Row = spec.row or {}
		local words = row.description or spec.subtitle or spec.hint
		Compose.watch(function(use: ComposeTypes.Use)
			if kit.hasText(words, use) then
				node:AddTag("facet-button-described")
			else
				node:RemoveTag("facet-button-described")
			end
		end)
	end
	local function addSkin(node: TextButton, spec: InputProps.ButtonProps, isEnabled: (ComposeTypes.Use?) -> boolean)
		local function skin(use: ComposeTypes.Use?)
			ctx.skin(node, ctx.skinSlots[spec] or "control", {
				emphasis = read(spec.appearance, use) == "emphasis",
				selected = spec.selected,
				disabled = function(use: ComposeTypes.Use)
					return not isEnabled(use)
				end,
			})
		end
		local function plated(use: ComposeTypes.Use?): boolean
			local appearance = read<<string?>>(spec.appearance, use)
			return appearance ~= "utility"
				and appearance ~= "link"
				and appearance ~= "bare"
				and read(spec.BackgroundTransparency, use) ~= 1
		end
		if dynamic(spec.appearance) or dynamic(spec.BackgroundTransparency) then
			Compose.watch(function(use: ComposeTypes.Use)
				if plated(use) then
					skin(use)
				end
			end)
		elseif plated() then
			skin()
		end
	end
	return { caption = addCaption, haptic = haptic, described = described, skin = addSkin }
end
