--!strict

local Host = require "./host"
local Owner = require "./ownership/owner"
local Reactor = require "./reactive/reactor"

local function share(frames: Host.Frames, reactor: Reactor.Reactor): Host.Frames
	local listeners: { { live: boolean, body: (number) -> () } } = {}
	local stop: Host.Unsubscribe? = nil
	local active = 0
	local stale = 0
	local function compact()
		if active > 0 or stale == 0 then
			return
		end
		stale = 0
		local write = 0
		for _, entry in listeners do
			if entry.live then
				write += 1
				listeners[write] = entry
			end
		end
		for index = #listeners, write + 1, -1 do
			listeners[index] = nil
		end
		if write == 0 and stop then
			local release = stop
			stop = nil
			release()
		end
	end
	local function dispatch(delta: number, failures: { unknown })
		local snapshot = table.clone(listeners)
		local position = 0
		local function sweep()
			while position < #snapshot do
				position += 1
				local current = snapshot[position]
				if current.live then
					current.body(delta)
				end
			end
		end
		while true do
			local ran, problem: unknown = pcall(sweep)
			if ran then
				break
			end
			table.insert(failures, problem)
		end
	end
	return {
		now = frames.now,
		onFrame = function(body: (number) -> ()): Host.Unsubscribe
			local entry = { live = true, body = body }
			table.insert(listeners, entry)
			if stop == nil then
				stop = frames.onFrame(function(delta)
					local failures: { unknown } = {}
					active += 1
					local ok, failure: unknown = pcall(function()
						Reactor.batch(reactor, function()
							dispatch(delta, failures)
						end)
					end)
					active -= 1
					compact()
					if not ok then
						table.insert(failures, failure)
					end
					Owner.raiseAll(failures)
				end)
			end
			return function()
				if entry.live then
					entry.live = false
					stale += 1
				end
				compact()
			end
		end,
	}
end

return share
