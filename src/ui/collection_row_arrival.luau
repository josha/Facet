--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local Rows = require("./collection_row_types")
local State = require("./collection_state")

export type Arrivals<K> = {
	arrived: (K) -> boolean,
	animate: (ComposeTypes.Value<number>, ComposeTypes.ReadOnlyValue<boolean>, boolean) -> (K) -> (),
}

return function<V, K>(ctx: Types.Context, view: State.View<V, K>, keysOf: ({ V }) -> Rows.Keyed<K>): Arrivals<K>
	local Compose, read, peek = ctx.Compose, ctx.read, State.peek
	local spec, source, reduced = view.spec, view.source, view.reduced
	local latestRows: { V }? = source(peek)
	local fresh: { [K]: boolean } = {}
	local clearFresh: (() -> ())? = nil
	local function stopClearing()
		if clearFresh then
			clearFresh()
			clearFresh = nil
		end
	end
	local function syncArrivals(rows: { V }): ()
		local previous = latestRows
		if previous == nil or rows == previous then
			return
		end
		latestRows = rows
		local known = keysOf(previous).index
		for _, key in keysOf(rows).keys do
			if known[key] == nil then
				fresh[key] = true
			end
		end
		if clearFresh == nil and next(fresh) ~= nil then
			clearFresh = view.frames.onFrame(function()
				table.clear(fresh)
				stopClearing()
			end)
		end
	end
	Compose.watch(function(use: ComposeTypes.Use)
		syncArrivals(source(use))
	end)
	Compose.cleanup(stopClearing)
	local function arrived(key: K): boolean
		syncArrivals(source(peek))
		local entering = fresh[key] == true
		fresh[key] = nil
		return entering and read(spec.arrival) == "rise" and not reduced()
	end
	local function begin(
		cell: ComposeTypes.Value<number>,
		visible: ComposeTypes.ReadOnlyValue<boolean>,
		entering: boolean
	): (K) -> ()
		local stopArrival: (() -> ())? = nil
		local function settle(): ()
			if stopArrival then
				stopArrival()
				stopArrival = nil
			end
			cell:set(1)
		end
		Compose.cleanup(settle)
		local function animate(): ()
			local elapsed = 0
			local seconds = ctx.metric("motion.durations.rowArrival")
			local present = ctx.motionEase("present")
			stopArrival = view.frames.onFrame(function(step: number)
				if not visible:peek() then
					return
				end
				elapsed = math.min(seconds, elapsed + step)
				cell:set(present(elapsed / seconds))
				if elapsed >= seconds then
					settle()
				end
			end)
		end
		if entering then
			animate()
		end
		return function(key: K): ()
			settle()
			if arrived(key) then
				cell:set(0)
				animate()
			end
		end
	end
	return { arrived = arrived, animate = begin }
end
