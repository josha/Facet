--!strict
local function cell(value: unknown): unknown
	assert(type(value) == "table" and type(value.peek) == "function")
	return value
end
return {
	catalog = function(source: unknown)
		assert(type(source) == "table" and type(source.PAGE_DATA) == "table")
		return source.PAGE_DATA
	end,
	sheetDemo = function(demo: ({}) -> unknown, context: {})
		return demo(context)
	end,
	design = function(source: unknown)
		assert(type(source) == "table" and type(source.Facet) == "table")
		return source
	end,
	controls = function(ui: unknown)
		assert(type(ui) == "table" and type(ui.Text) == "function")
		return ui
	end,
	textCell = cell,
	cell = cell,
	cachedCell = function(values: { [string]: unknown }, name: string, create: () -> unknown)
		values[name] = values[name] or create()
		return cell(values[name])
	end,
}
