--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")

type Listener = (string) -> ()
type Stop = () -> ()
type Entry = {
	first: Listener?,
	second: Listener?,
	extra: { Listener }?,
	firstStop: Stop?,
	secondStop: Stop?,
	owner: ComposeTypes.Owner?,
	connection: RBXScriptConnection?,
}
local entries: { [Instance]: Entry } = setmetatable({}, { __mode = "ks" })
local WATCHED: { [string]: true } = {
	Text = true,
	AbsoluteSize = true,
	TextBounds = true,
	TextFits = true,
	FontFace = true,
	TextSize = true,
	AutomaticSize = true,
	Size = true,
	TextWrapped = true,
	TextTruncate = true,
	LineHeight = true,
	RichText = true,
	Parent = true,
}

local function notify(entry: Entry, property: string)
	local first, second, extra = entry.first, entry.second, entry.extra
	if first ~= nil then
		first(property)
	end
	if second ~= nil and (entry.second == second or entry.first == second) then
		second(property)
	end
	if extra ~= nil then
		for index = 1, #extra do
			local callback = extra[index]
			if
				callback ~= nil
				and (
					entry.first == callback
					or entry.second == callback
					or (entry.extra ~= nil and table.find(entry.extra, callback) ~= nil)
				)
			then
				callback(property)
			end
		end
	end
end

local function close(label: Instance, entry: Entry)
	if entry.first == nil and entry.second == nil and entry.extra == nil then
		local connection = entry.connection
		if connection then
			connection:Disconnect()
			entry.connection = nil
		end
		if entries[label] == entry then
			entries[label] = nil
		end
	end
end

local function detach(label: Instance, entry: Entry, listener: Listener)
	local stop: Stop? = nil
	if entry.first == listener then
		stop = entry.firstStop
		entry.first, entry.firstStop = nil, nil
	elseif entry.second == listener then
		stop = entry.secondStop
		entry.second, entry.secondStop = nil, nil
	else
		return
	end
	close(label, entry)
	if stop then
		stop()
	end
end

local function release(label: Instance, entry: Entry)
	local second, first = entry.second, entry.first
	if second then
		detach(label, entry, second)
	end
	if first then
		detach(label, entry, first)
	end
	entry.owner = nil
end

local function addExtra(ctx: Types.Context, label: Instance, entry: Entry, listener: Listener, onStop: Stop?): () -> ()
	local extra = table.clone(entry.extra or {})
	table.insert(extra, listener)
	entry.extra = extra
	return ctx.Compose.cleanup(function()
		local held = entry.extra
		local found = if held then table.find(held, listener) else nil
		if held and found then
			local copy = table.clone(held)
			table.remove(copy, found)
			entry.extra = if #copy > 0 then copy else nil
		end
		close(label, entry)
		if onStop then
			onStop()
		end
	end)
end

return function(ctx: Types.Context, label: Instance, listener: Listener, onStop: Stop?): () -> ()
	local owner = ctx.Compose.currentOwner()
	local entry = entries[label]
	if entry == nil then
		local created: Entry = { first = listener, firstStop = onStop, owner = owner }
		created.connection = label.Changed:Connect(function(property: string)
			if WATCHED[property] then
				notify(created, property)
			end
		end)
		entry = created
		entries[label] = created
		ctx.Compose.cleanup(function()
			release(label, created)
		end)
	elseif entry.owner == owner and entry.first == nil then
		entry.first, entry.firstStop = listener, onStop
	elseif entry.owner == owner and entry.second == nil then
		entry.second, entry.secondStop = listener, onStop
	else
		return addExtra(ctx, label, entry, listener, onStop)
	end
	local held = entry
	return function()
		detach(label, held, listener)
	end
end
