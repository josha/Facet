--!strict
local function traceback(message: unknown): string
	return debug.traceback(tostring(message), 2)
end

local function call<A...>(failures: { string }, listener: (A...) -> (), ...: A...): ()
	local failure: string? = nil
	local ok = xpcall(listener, function(message: unknown): string
		local trace = traceback(message)
		failure = trace
		return trace
	end, ...)
	if not ok then
		table.insert(failures, failure or "a listener failed")
	end
end

local function each<A...>(list: { (A...) -> () }, failures: { string }, ...: A...): ()
	for _, listener in table.clone(list) do
		if table.find(list, listener) then
			call(failures, listener, ...)
		end
	end
end

local function report(failures: { string }): ()
	if #failures > 0 then
		error(table.concat(failures, "\n"), 0)
	end
end

return table.freeze({ call = call, each = each, report = report })
