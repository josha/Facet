--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local Rows = require("./collection_row_types")
local State = require("./collection_state")

local function halt<K>(glide: Rows.Glide<K>)
	local stop = glide.stop
	if stop then
		glide.stop = nil
		stop()
	end
end

local function create<V, K>(
	ctx: Types.Context,
	view: State.View<V, K>,
	reposition: (Rows.Row<V, K>) -> ()
): ((Rows.Row<V, K>, ComposeTypes.Placement, K) -> (), (Rows.Row<V, K>, K) -> ())
	local function shift(row: Rows.Row<V, K>, value: number)
		local glide = row.glide
		if glide and glide.offset ~= value then
			glide.offset = value
			reposition(row)
		end
	end
	local function move(row: Rows.Row<V, K>, at: ComposeTypes.Placement, now: K)
		local glide = row.glide
		if glide == nil then
			return
		end
		local previous = glide.previous
		local delta = previous.offset + glide.offset - at.offset
		local kept = now == glide.key
		local moved = at.index ~= previous.index and kept
		if not kept then
			halt(glide)
			glide.offset = 0
		end
		glide.previous, glide.key = at, now
		if not moved or math.abs(delta) > view.viewport:peek().size or view.reduced() then
			return
		end
		halt(glide)
		local elapsed = 0
		local seconds = ctx.metric("motion.durations.glide")
		local present = ctx.motionEase("present")
		glide.offset = delta
		glide.stop = view.frames.onFrame(function(step: number)
			elapsed = math.min(seconds, elapsed + step)
			shift(row, delta * (1 - present(elapsed / seconds)))
			if elapsed >= seconds then
				halt(glide)
			end
		end)
	end
	local function rekey(row: Rows.Row<V, K>, now: K)
		local glide = row.glide
		if glide and now ~= glide.key then
			glide.key = now
			halt(glide)
			shift(row, 0)
		end
	end
	return move, rekey
end

return { create = create, halt = halt }
