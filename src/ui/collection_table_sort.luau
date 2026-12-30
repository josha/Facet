--!strict
--!native
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local CollectionTypes = require("./collection_types")

return function<V, K>(
	ctx: Types.Context,
	spec: CollectionTypes.TableShape<V, K>,
	sort: ComposeTypes.Value<CollectionTypes.Sort?>,
	field: (V, CollectionTypes.TableColumn<V, K>) -> unknown
): ({ V }, ComposeTypes.Use) -> { V }
	local read = ctx.read
	local ascending: {
		rows: { V },
		column: CollectionTypes.TableColumn<V, K>,
		items: { V },
		values: { unknown },
	}? =
		nil
	return function(rows: { V }, use: ComposeTypes.Use): { V }
		local order = use(sort)
		if order == nil then
			return rows
		end
		local column: CollectionTypes.TableColumn<V, K>?
		for _, candidate in read<<{ CollectionTypes.TableColumn<V, K> }>>(spec.columns, use) do
			if candidate.id == order.column then
				column = candidate
				break
			end
		end
		if column == nil then
			return rows
		end
		local items: { V }, values: { unknown }
		local cached = ascending
		if cached ~= nil and cached.rows == rows and cached.column == column then
			items = cached.items
			values = cached.values
		else
			local count = #rows
			local order = table.create<<number>>(count)
			local rawValues = table.create<<unknown>>(count)
			local numValues = table.create<<number>>(count)
			local allNumbers = true
			for index = 1, count do
				order[index] = index
				local value = field(rows[index], column)
				rawValues[index] = value
				if type(value) == "number" then
					numValues[index] = value
				else
					allNumbers = false
				end
			end
			if allNumbers then
				table.sort(order, function(a: number, b: number): boolean
					local va, vb = numValues[a], numValues[b]
					if va == vb then
						return a < b
					end
					return va < vb
				end)
			else
				local texts: { [number]: string } = {}
				for index = 1, count do
					local value = rawValues[index]
					if value ~= nil and type(value) ~= "number" then
						texts[index] = if type(value) == "string" then value else tostring(value)
					end
				end
				table.sort(order, function(a: number, b: number): boolean
					local va, vb = rawValues[a], rawValues[b]
					if va == vb then
						return a < b
					end
					if va == nil then
						return true
					elseif vb == nil then
						return false
					end
					if type(va) == "number" and type(vb) == "number" then
						return va < vb
					end
					local la = texts[a] or tostring(va)
					local lb = texts[b] or tostring(vb)
					return la < lb
				end)
			end
			items = table.create<<V>>(count)
			values = table.create<<unknown>>(count)
			for index = 1, count do
				local src = order[index]
				items[index], values[index] = rows[src], rawValues[src]
			end
			ascending = { rows = rows, column = column, items = items, values = values }
		end
		if order.direction ~= "descending" then
			return table.clone(items)
		end
		local result: { V } = table.create(#items)
		local stop = #items
		while stop >= 1 do
			local first = stop
			while first > 1 and values[first - 1] == values[stop] do
				first -= 1
			end
			table.move(items, first, stop, #result + 1, result)
			stop = first - 1
		end
		return result
	end
end
