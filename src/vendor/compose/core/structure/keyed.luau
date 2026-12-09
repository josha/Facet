--!strict
--!native

local StructureTypes = require "../types"
local Children = require "../runtime/children"
local Support = require "./support"
local cellModule = require "../reactive/cell"
local keyedRows = require "./keyed-rows"

export type Render<V, K> = StructureTypes.KeyedRender<V, K>

export type Source<V> = StructureTypes.KeyedSource<V>

export type Options<V, K = V> = StructureTypes.KeyedOptions<V, K>

local UNREAD_INDEX = cellModule.cell(0)
local KNOWN_FIELDS: { [string]: true } = { from = true, key = true, render = true }

local function keyed<V, K>(options: Options<V, K>): Children.Directive
	local settings = Support.optionsOf(options, "keyed", "from = ..., key = ..., render = ...")
	Support.noUnknownFields(settings, "keyed", KNOWN_FIELDS)
	local render = Support.builderOf(settings.render, "keyed", "render")
	local arity, variadic = debug.info(render, "a")
	local readsIndex = variadic or arity >= 2
	local shared = if readsIndex then nil else UNREAD_INDEX
	if settings.key == nil then
		return keyedRows(
			settings.from,
			render,
			function(list: { V }, _wanted: number, _keys: { V }, indices: { number })
				return indices, list
			end,
			shared,
			nil,
			nil,
			true
		)
	end
	local key = Support.builderOf(settings.key, "keyed", "key")
	return keyedRows(settings.from, render, function(list: { V }, wanted: number, keys: { K }, indices: { number })
		for index = 1, wanted do
			keys[index] = key(list[index], index)
		end
		return indices, keys
	end, shared, nil, key, true)
end

return keyed
