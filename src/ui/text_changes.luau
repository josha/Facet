--!strict
local Types = require("./types")

type Listener = (string) -> ()
type Entry = {
	first: Listener?,
	second: Listener?,
	extra: { Listener }?,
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

return function(ctx: Types.Context, label: Instance, listener: Listener, onStop: (() -> ())?): () -> ()
	local entry = entries[label]
	if entry == nil then
		local created: Entry = { first = listener }
		created.connection = label.Changed:Connect(function(property: string)
			if WATCHED[property] == nil then
				return
			end
			local first, second, extra = created.first, created.second, created.extra
			if first ~= nil then
				first(property)
			end
			if second ~= nil and (created.second == second or created.first == second) then
				second(property)
			end
			if extra ~= nil then
				for index = 1, #extra do
					local callback = extra[index]
					if
						callback ~= nil
						and (
							created.first == callback
							or created.second == callback
							or (created.extra ~= nil and table.find(created.extra, callback) ~= nil)
						)
					then
						callback(property)
					end
				end
			end
		end)
		entry = created
		entries[label] = created
	else
		if entry.first ~= listener and entry.second ~= listener then
			if entry.first == nil then
				entry.first = listener
			elseif entry.second == nil then
				entry.second = listener
			else
				local extra = entry.extra
				if extra == nil then
					extra = { listener }
					entry.extra = extra
				elseif table.find(extra, listener) == nil then
					local copy = table.clone(extra)
					table.insert(copy, listener)
					entry.extra = copy
				end
			end
		end
	end
	local held = entry
	return ctx.Compose.cleanup(function()
		if held.first == listener then
			held.first = nil
		elseif held.second == listener then
			held.second = nil
		elseif held.extra ~= nil then
			local found = table.find(held.extra, listener)
			if found ~= nil then
				local copy = table.clone(held.extra)
				table.remove(copy, found)
				held.extra = if #copy > 0 then copy else nil
			end
		end
		if held.first == nil and held.second == nil and held.extra == nil then
			if held.connection then
				held.connection:Disconnect()
				held.connection = nil
			end
			entries[label] = nil
		end
		if onStop then
			onStop()
		end
	end)
end
