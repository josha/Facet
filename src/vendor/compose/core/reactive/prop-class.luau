--!strict
--!native
local Types = require "./types"
local Weak = require "../weak"

export type Write = (subject: {}, key: string, value: unknown) -> ()
export type Read = (subject: {}, key: string) -> unknown

type Class = { liveRead: Read?, unwritten: unknown }
type Factory = (Types.Reactor, Write, Read?, unknown) -> Class

local function cached(make: Factory): Factory
	local classes: { [Types.Reactor]: { [Write]: Class } } = {}
	Weak.keys(classes)
	return function(reactor, write, liveRead, unwritten)
		local writers = classes[reactor]
		if writers == nil then
			local fresh: { [Write]: Class } = {}
			Weak.entries(fresh)
			classes[reactor] = fresh
			writers = fresh
		end
		local class = writers[write]
		if class == nil or class.liveRead ~= liveRead or class.unwritten ~= unwritten then
			class = make(reactor, write, liveRead, unwritten)
			class.liveRead = liveRead
			class.unwritten = unwritten
			writers[write] = class
		end
		return class
	end
end

local function unchanged(
	written: unknown,
	current: unknown,
	unwritten: unknown,
	liveRead: Read?,
	node: {},
	key: string
): boolean
	if written ~= unwritten and current == written and liveRead ~= nil then
		local ok, live = pcall(liveRead, node, key)
		return ok and live == current
	end
	return false
end

return { cached = cached, unchanged = unchanged }
