--!strict
return function(target: unknown): { [string]: unknown }
	assert(type(target) == "function", "give a function that the module returns")
	return getfenv(target)
end
