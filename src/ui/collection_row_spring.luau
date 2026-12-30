--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local State = require("./collection_state")
local reorder = require("./collection_reorder")
local travelEngine = require("./travel_engine")

return function<V, K>(
	ctx: Types.Context,
	view: State.View<V, K>,
	editor: reorder.Editor<V, K>?,
	placement: ComposeTypes.ReadOnlyValue<ComposeTypes.Placement>,
	keyCell: ComposeTypes.ReadOnlyValue<K>
): ComposeTypes.ReadOnlyValue<Vector2>
	local Compose, V2 = ctx.Compose, ctx.types.Vector2
	local spec, tree, reduced = view.spec, view.tree, view.reduced
	local position = Compose.cell(V2.new(placement:peek().crossOffset, placement:peek().offset))
	local target: ComposeTypes.ReadOnlyValue<ComposeTypes.Placement> = placement
	if editor and (spec.drag or spec.drop) then
		local activeEditor = editor
		target = Compose.formula(function(use: ComposeTypes.Use): ComposeTypes.Placement
			return activeEditor.placement(use(keyCell), use(placement), use)
		end)
	end
	local engine = travelEngine(ctx, {
		initial = { placement:peek().crossOffset, placement:peek().offset },
		target = function(): { number }
			local at = target:peek()
			return { at.crossOffset, at.offset }
		end,
		sample = function(values: { number })
			position:set(V2.new(values[1], values[2]))
		end,
		reduced = function(): boolean
			return reduced() or (tree ~= nil and not tree.settled:peek())
		end,
		motion = "spring",
		duration = ctx.metric("motion.durations.travel"),
		ease = ctx.motionEase("travel"),
		spring = ctx.motionSpring("travel"),
	})
	Compose.watch(function(use: ComposeTypes.Use)
		use(target)
		engine.retarget()
	end)
	return position
end
