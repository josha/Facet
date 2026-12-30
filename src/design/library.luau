--!strict

local Compose = require("../vendor/compose/src/core")
local Design = require("../vendor/compose/src/design")
local Types = require("./types")
local controls = require("./controls")
local derived = require("./fields")
local behaviors = require("./library_behaviors")
local fieldKit = require("./library_fields")
local Motion = require("./motion")
local robloxTypes = require("../ui/roblox_types")
local updateStyleTags = require("../ui/style_tags")
local visualTarget = require("../ui/visual_target")

type Literal = Design.Literal
type Resolved = Design.Resolved
type Record = { [unknown]: unknown }
type Construct = (props: Record, name: string?) -> unknown

export type Context = Types.Context
export type Dependencies = {
	core: typeof(Compose),
	design: typeof(Design),
	roblox3DSchema: () -> Design.Library,
}

local function bundledRoblox3DSchema(): Design.Library
	return require("../vendor/compose/src/design/roblox-3d-library").schema()
end

local BUNDLED: Dependencies = { core = Compose, design = Design, roblox3DSchema = bundledRoblox3DSchema }

local noop, refine = behaviors.noop, behaviors.refine
local ICONS, plainFields, fieldsOf, seeds = fieldKit.ICONS, fieldKit.plainFields, fieldKit.fieldsOf, fieldKit.seeds

local function copy(value: unknown): unknown
	if type(value) ~= "table" then
		return value
	end
	local result: Record = {}
	for key, item in value do
		result[key] = copy(item)
	end
	return result
end

local function record(value: unknown): Record?
	return if type(value) == "table" then value :: Record else nil
end

local function actions(items: unknown, handler: string)
	local list = record(items)
	if list == nil then
		return
	end
	for _, item in list do
		local entry = record(item)
		if entry ~= nil then
			if entry.children ~= nil then
				actions(entry.children, handler)
			elseif not entry.divider and entry[handler] == nil then
				entry[handler] = noop
			end
		end
	end
end

local SUPERSEDED_BY: { [string]: string } = { textRole = "textSize", actionLabel = "actions" }

local function color(types: Types.RobloxTypes, value: unknown): unknown
	if type(value) == "string" and string.match(value, "^#%x%x%x%x%x%x$") then
		return types.Color3.fromHex(value)
	end
	return value
end

local function create(context: Context, dependencies: Dependencies?): Design.Library
	local using = dependencies or BUNDLED
	local Core, DesignModule = using.core, using.design
	local UI = context.UI :: { [string]: Construct }
	local types = context.types or robloxTypes()

	local function convert(datatype: string, literal: Literal): unknown
		return if datatype == "Color3" then color(types, literal) else fieldKit.convert(types, datatype, literal)
	end

	local function binding(resolved: Resolved, datatype: string?): unknown
		local source = resolved.readable
		if source ~= nil and datatype ~= nil then
			return function(use: Compose.Use): unknown
				local current = use(source)
				return if current ~= nil then convert(datatype, current) else nil
			end
		end
		return source or resolved.callback or resolved.node or resolved.slot
	end

	local function resolve(resolved: Resolved, datatype: string?): unknown
		local literal = resolved.literal
		if resolved.value ~= nil then
			return resolved.value
		elseif literal ~= nil then
			return if datatype then convert(datatype, literal) else copy(literal)
		end
		return binding(resolved, datatype)
	end

	local function stack(children: { unknown }): unknown
		local props: Record = { gap = "s", width = "fill" }
		for _, child in children do
			props[#props + 1] = child
		end
		return UI.VStack(props, "Content")
	end

	local function content(children: { unknown }): () -> unknown
		return function(): unknown
			return if #children == 1 then children[1] else stack(children)
		end
	end

	local kinds: { [string]: Design.Kind } = {}
	for name, spec in controls do
		local contentKey = spec.content
		local behavior = behaviors.kinds[name] or behaviors.plain
		local templated = behavior.template == true
		local bound = templated or name == "Table"
		local kindFields = refine(name, fieldsOf(name, spec))
		kinds[name] = {
			fields = kindFields,
			defaults = spec.defaults,
			seeds = if spec.seeds ~= nil or contentKey ~= nil then seeds(name) else nil,
			children = if bound
				then "template"
				elseif contentKey ~= nil then "slot"
				elseif spec.container then "list"
				else "none",
			slot = contentKey,
			leaf = if spec.container and spec.category ~= "Layout" then true else nil,
			category = spec.category,
			source = if bound then "from" else nil,
			template = if templated then "render" else nil,
			key = if bound then "key" else nil,
			call = "UI." .. name,
			selectionTarget = if name == "Sheet"
					or name == "Dialog"
					or name == "Toast"
				then visualTarget.resolve
				else nil,
			build = function(props: { [string]: Resolved }, children: { unknown }, nodeName: string): unknown
				local values: Record = {}
				local live: Record = {}
				local entry = derived.controls[name]
				local typed = if entry then entry.fields else nil
				for key, value in spec.defaults do
					local authored = SUPERSEDED_BY[key]
					if authored == nil or props[authored] == nil then
						local declared = if typed then typed[key] else nil
						local datatype = if declared and spec.fields[key] == nil then declared.datatype else nil
						values[key] = if datatype ~= nil then convert(datatype, value) else copy(value)
					end
				end
				for key, resolved in props do
					local field = kindFields[key]
					local datatype = if field then field.datatype else nil
					local target = if resolved.value ~= nil or resolved.literal ~= nil then values else live
					target[key] = resolve(resolved, datatype)
				end
				local states: { [string]: Compose.Value<unknown> } = {}
				local function child(index: unknown): () -> unknown
					local found = if type(index) == "number" then children[index] else nil
					return content(if found ~= nil then { found } else {})
				end
				local stateKey, seedState = spec.state, behavior.initial
				for _, key in spec.states or (if stateKey ~= nil then { stateKey } else {}) do
					local initial = values[key]
					if spec.fields[key].format == "color" then
						initial = color(types, initial)
					elseif seedState then
						initial = seedState(initial, values, record)
					end
					local state = Core.cell(initial)
					states[key] = state
					values[key] = state
				end
				for key, field in spec.fields do
					if field.format == "color" and states[key] == nil and values[key] ~= nil then
						values[key] = color(types, values[key])
					end
				end
				local setter = behavior.setter
				if setter ~= nil then
					local state = states[setter.key]
					if state ~= nil then
						local constant = setter.constant
						values[setter.property] = function(value: unknown)
							state:set(if constant ~= nil then constant else value)
						end
					end
				end
				if behavior.sized or (spec.nativeSize and (values.width ~= nil or values.height ~= nil)) then
					local width, height = values.width, values.height
					local tall = if type(height) == "number" then height else 140
					values.Size = if width == "fill"
						then types.UDim2.new(1, 0, 0, tall)
						else types.UDim2.fromOffset(if type(width) == "number" then width else 240, tall)
					values.width, values.height = nil, nil
				end
				local handled: { [string]: string } = behavior.actions or {}
				for list, handler in handled do
					actions(values[list], handler)
				end
				if contentKey ~= nil then
					local slot = props[contentKey]
					local builder = if slot ~= nil then slot.slot else nil
					if builder ~= nil then
						local build = builder
						values[contentKey] = build
						if name == "Card" then
							values.image = nil
						end
					elseif name ~= "Card" then
						values[contentKey] = content({})
					end
				end
				local paged = behavior.paged
				if paged ~= nil then
					local pages = record(values[paged])
					if pages ~= nil then
						for index, page in pages do
							local entry = record(page)
							if entry ~= nil and type(entry.content) ~= "function" then
								entry.content = child(index)
							end
						end
					end
				end
				if behavior.prepare then
					behavior.prepare({
						values = values,
						live = live,
						props = props,
						states = states,
						defaults = spec.defaults,
						cell = function(value: unknown): Compose.Value<unknown>
							return Core.cell(value)
						end,
						record = record,
						actions = actions,
						child = child,
						children = function()
							return content(children)
						end,
					})
				end
				local rows = props.from
				if bound and rows ~= nil and rows.rows ~= nil then
					values.from = rows.rows
					if rows.key ~= nil then
						values.key = rows.key
					end
				end
				if templated then
					local row = props.render
					local template = if row ~= nil then row.template else nil
					if template ~= nil then
						values.render = template
					else
						values.render = function(current: Compose.ReadOnlyValue<Record>): unknown
							return UI.Text({
								text = function(use: Compose.Use): string
									local item = use(current)
									return tostring(item.label or item.name or item.id or "Item")
								end,
								TextWrapped = true,
							}, "RowLabel")
						end
					end
				end
				for key, value in live do
					values[key] = value
				end
				if templated or (contentKey == nil and spec.container and not behavior.ownChildren) then
					for _, item in children do
						values[#values + 1] = item
					end
				end
				local anchorKey = spec.anchor
				if anchorKey ~= nil then
					local label = values.anchorLabel or spec.defaults.anchorLabel or "Open"
					values.anchorLabel = nil
					local resolved = props[anchorKey]
					if resolved ~= nil and resolved.node ~= nil then
						values[anchorKey] = Core.sample(resolved.node :: Compose.ReadOnlyValue<unknown>)
					end
					if values[anchorKey] == nil then
						local presented = states.isPresented
						local trigger = UI.Button({
							label = label,
							onActivate = function()
								if presented ~= nil then
									presented:set(true)
								end
							end,
						}, name .. "Anchor")
						values[anchorKey] = trigger
						return UI.VStack({ gap = "s", trigger, UI[name](values, nodeName) }, nodeName .. "Host")
					end
				end
				return UI[name](values, nodeName)
			end,
		}
	end
	local function generic(
		source: { [string]: Types.DerivedField },
		build: (nodeName: string, props: Record) -> unknown
	): (props: { [string]: Resolved }, children: { unknown }, nodeName: string) -> unknown
		return function(props: { [string]: Resolved }, children: { unknown }, nodeName: string): unknown
			local values: Record = {}
			for key, resolved in props do
				local field = source[key]
				local datatype = if field and field.type == "color"
					then "Color3"
					elseif field then field.datatype
					else nil
				values[key] = resolve(resolved, datatype)
			end
			for _, child in children do
				values[#values + 1] = child
			end
			return build(nodeName, values)
		end
	end

	for name, entry in derived.controls do
		if kinds[name] == nil then
			kinds[name] = {
				fields = refine(name, plainFields(entry.fields)),
				children = if entry.children then "list" else "none",
				category = "More",
				call = "UI." .. name,
				build = generic(entry.fields, function(nodeName: string, values: Record): unknown
					return UI[name](values, nodeName)
				end),
			}
		end
	end

	local host = context.host
	if host ~= nil then
		local hostKinds = table.clone(derived.host)
		for className, entry in fieldKit.native3dKinds(using.roblox3DSchema()) do
			hostKinds[className] = entry
		end
		for className, entry in hostKinds do
			if kinds[className] == nil then
				kinds[className] = {
					fields = plainFields(entry.fields),
					children = if entry.children then "list" else "none",
					category = "Roblox",
					call = "Host." .. className,
					build = generic(entry.fields, function(nodeName: string, values: Record): unknown
						return host(className, nodeName, values)
					end),
				}
			end
		end
	end

	local tokens = context.tokens
	local registered = fieldKit.iconOptions(context.theme)
	for _, kind in kinds do
		for _, field in kind.fields do
			if field.options == ICONS then
				field.options = registered
				if tokens ~= nil then
					field.tokens = true
				end
			end
		end
	end
	if tokens ~= nil then
		fieldKit.markTokens(kinds)
	end
	local prelude = { 'local Facet = require(game:GetService("ReplicatedStorage").Facet)' }
	if tokens ~= nil then
		table.insert(prelude, tokens.require)
	end
	local appliedTags: { [Instance]: { [string]: true } } = setmetatable({}, { __mode = "ks" })
	local library: Design.Library = {
		name = "Facet",
		parameter = "UI",
		parameterType = "Facet.Controls",
		prelude = prelude,
		token = if tokens ~= nil then tokens.path else nil,
		returnType = if context.space == "3d" then "Instance" else "GuiObject",
		readable = "Facet.ReadOnlyValue",
		cell = "Facet.Value",
		newCell = "Facet.Compose.cell",
		show = "Facet.Compose.show",
		tags = {
			call = "Facet.tag",
			apply = function(built: unknown, tags: { string })
				if typeof(built) == "Instance" then
					appliedTags[built] = updateStyleTags(built, tags, appliedTags[built])
				end
			end,
		},
		keyed = "Facet.Compose.keyed",
		motion = {
			call = "UI.follow",
			roles = Motion.roles,
			animate = if context.motion then context.motion.animate else nil,
		},
		sequence = {
			call = "UI.sequence",
			toward = "UI.toward",
			build = if context.motion then context.motion.sequence else nil,
		},
		space = context.space or "2d",
		containerKind = if context.space == "3d" then "Model" else nil,
		provide = context.provide,
		contentKind = "HStack",
		categories = {
			"Layout",
			"Content",
			"Input",
			"Collections",
			"Navigation",
			"Overlays",
			"Status",
			"More",
			"Roblox",
		},
		kinds = kinds,
	}
	local registrations: { [string]: Types.RegisteredDesign } = context.designs or {}
	for name, registered in registrations do
		local fields, defaults = fieldKit.registeredFields(registered)
		local kind: Design.Kind = {
			fields = fields,
			defaults = defaults,
			children = "none",
			category = registered.category or "Game",
			call = registered.call,
			build = function(props: { [string]: Resolved }, _children: { unknown }, nodeName: string): unknown
				local values: { [string]: unknown } = {}
				for key, resolved in props do
					local field = fields[key]
					local datatype = if field then field.datatype else nil
					values[key] = resolve(resolved, datatype)
				end
				for _, input in registered.contract.inputs do
					local resolved = props[input.id]
					if input.kind ~= "value" and resolved ~= nil and resolved.literal ~= nil then
						values[input.id] = Core.cell(values[input.id])
					end
				end
				return registered.build(context.UI, values, nodeName)
			end,
		}
		library = DesignModule.extend(library, { kinds = { [name] = kind }, prelude = registered.prelude })
	end
	return if context.extension ~= nil then DesignModule.extend(library, context.extension) else library
end

return {
	create = create,
	controls = controls,
	seeds = seeds,
}
