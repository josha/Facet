--!strict
local function traceback(message: unknown): string
	return debug.traceback(tostring(message), 2)
end

local function invoke<A...>(listener: (A...) -> (), ...: A...): unknown
	listener(...)
	return nil
end

local function call<A...>(failures: { string }?, listener: (A...) -> (), ...: A...): { string }?
	local ok, failure = xpcall(invoke, traceback, listener, ...)
	if ok then
		return failures
	end
	local list = failures or {}
	table.insert(list, tostring(failure))
	return list
end

local function each<A...>(list: { (A...) -> () }, failures: { string }?, ...: A...): { string }?
	local found = failures
	for _, listener in table.clone(list) do
		if table.find(list, listener) then
			found = call(found, listener, ...)
		end
	end
	return found
end

local function report(failures: { string }?): ()
	if failures and #failures > 0 then
		error(table.concat(failures, "\n"), 0)
	end
end

return table.freeze({ call = call, each = each, report = report })
