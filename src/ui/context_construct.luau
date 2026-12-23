--!strict
local Shared = require("./types")
local tag = require("./tag")
local themeSupport = require("./theme_support")

local FAMILY: { [string]: { string } } = {}
for _, family in { { "label", "title", "text" }, { "status", "tone", "severity" } } do
	for _, name in family do
		FAMILY[name] = family
	end
end

local function kin(key: string, known: { [string]: boolean }): string?
	local family = FAMILY[key]
	if family == nil or known[key] then
		return nil
	end
	local found: string? = nil
	for _, name in family do
		if known[name] then
			if found then
				return nil
			end
			found = name
		end
	end
	return found
end

return function(ctx: Shared.Context): ((Instance) -> ()) -> ()
	local Compose = ctx.Compose
	local building: string? = nil
	local current: unknown = nil
	local accepted: { [string]: boolean }? = nil
	local track: ((Instance) -> ())? = nil
	local metatableOf: (unknown) -> unknown = getmetatable
	local native: { [unknown]: boolean } = {}
	native[metatableOf(Compose.cell(nil))] = true
	native[metatableOf(Compose.sharedCell(nil))] = true
	local probe = Compose.formula(function()
		return nil
	end)
	native[metatableOf(probe)] = true
	probe:dispose()
	local function reject(key: string?)
		local option = if key then ` option '{key}'` else " a value"
		error(
			`Facet UI.{building or "control"}:{option} is a readable from another Compose instance. `
				.. "Facet cannot track it. Bind Facet to that Compose with Facet.bind(Compose, Roblox).",
			0
		)
	end
	local function distance(a: string, b: string): number
		local previous: { number } = {}
		for j = 0, #b do
			previous[j] = j
		end
		for i = 1, #a do
			local current: { number } = { [0] = i }
			for j = 1, #b do
				local cost = if string.byte(a, i) == string.byte(b, j) then 0 else 1
				current[j] = math.min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
			end
			previous = current
		end
		return previous[#b]
	end
	local function unknownOption(key: string, known: { [string]: boolean }): string
		if key == "width" or key == "height" then
			return `Facet UI.{building or "control"}: unknown option '{key}'. `
				.. "Use native Size and AutomaticSize on this control, or size its layout container. "
				.. "Read Layout-options for leaf sizing."
		end
		local related = kin(key, known)
		if related then
			return `Facet UI.{building or "control"}: unknown option '{key}'. Did you mean '{related}'?`
		end
		local best: string? = nil
		local bestDistance = 3
		for name in known do
			if name ~= "ref" then
				local d = distance(key, name)
				if d < bestDistance or (d == bestDistance and best ~= nil and name < best) then
					best, bestDistance = name, d
				end
			end
		end
		if best then
			return `Facet UI.{building or "control"}: unknown option '{key}'. Did you mean '{best}'?`
		end
		local names: { string } = {}
		for name in known do
			if name ~= "ref" then
				table.insert(names, name)
			end
		end
		table.sort(names)
		local contract = if #names == 0
			then ""
			elseif #names <= 14 then ` Its options include {table.concat(names, ", ")}.`
			else ` Read the {building or "control"} reference for its options.`
		local plate = if key == "surface"
			then " A plate belongs to a VStack, an HStack or a Screen: put this control in one that has the surface."
			else ""
		return `Facet UI.{building or "control"}: unknown option '{key}'.{contract}{plate}`
	end
	local consumedSets: { [unknown]: { [string]: boolean } } = setmetatable({}, { __mode = "ks" })
	local function consumedFor(behavioralKeys: { string } | { [string]: boolean }?): { [string]: boolean }
		local frozen = behavioralKeys ~= nil and table.isfrozen(behavioralKeys)
		local cached = if frozen then consumedSets[behavioralKeys] else nil
		if cached then
			return cached
		end
		local consumed: { [string]: boolean } = { ref = true }
		for key, value in (behavioralKeys or {}) do
			if type(key) == "number" then
				assert(type(value) == "string")
				consumed[value] = true
			elseif type(key) == "string" then
				consumed[key] = true
			end
		end
		if frozen then
			consumedSets[behavioralKeys] = consumed
		end
		return consumed
	end
	local function strictNow(): boolean
		local mode = ctx.config.buildMode
		if mode then
			return mode.strict
		end
		return ctx.config.strictBuild ~= false
	end
	ctx.skinSlots = setmetatable({}, { __mode = "ks" }) :: { [unknown]: string }
	function ctx.recover(message: string): boolean
		if strictNow() then
			return false
		end
		if ctx.config.onError then
			ctx.config.onError(message)
		elseif task and task.spawn then
			task.spawn(error, `Facet recovered from an option error: {message}`, 0)
		end
		return true
	end
	function ctx.props<P>(spec: P, behavioralKeys: { string } | { [string]: boolean }?, defaults: unknown?): P
		local result: { [unknown]: unknown } = if type(defaults) == "table"
			then table.clone(defaults :: { [unknown]: unknown })
			else {}
		local consumed = consumedFor(behavioralKeys)
		if not strictNow() and (spec :: unknown) == current then
			local known = accepted
			if known == nil then
				accepted = consumed
			elseif known ~= consumed then
				local merged = table.clone(known)
				for key in consumed do
					merged[key] = true
				end
				accepted = merged
			end
		end
		local unknown: { string }? = nil
		for key, value in (spec :: unknown) :: { [unknown]: unknown } do
			if type(key) == "number" then
				result[#result + 1] = value
			elseif type(key) ~= "string" or not consumed[key] then
				if type(key) == "string" then
					local first = string.byte(key, 1)
					if first ~= nil and first >= 97 and first <= 122 then
						local list = unknown or {}
						unknown = list
						table.insert(list, key)
					end
				end
				result[key] = value
			end
		end
		if unknown then
			table.sort(unknown)
			local messages: { string } = {}
			for _, key in unknown do
				table.insert(messages, unknownOption(key, consumed))
			end
			local text = table.concat(messages, "\n")
			if not ctx.recover(text) then
				error(text, 0)
			end
			for _, key in unknown do
				result[key] = nil
			end
		end
		return (result :: unknown) :: P
	end

	local function failedControl(control: string, failure: unknown): Instance
		local message = string.sub((string.gsub(tostring(failure), "^[%w%._]+:%d+: ", "")), 1, 400)
		if ctx.config.onError then
			ctx.config.onError(failure)
		elseif task and task.spawn then
			task.spawn(error, `Facet UI.{control} failed to build and shows a placeholder: {message}`, 0)
		end
		local types = ctx.types
		local label = ctx.Host.TextLabel {
			Name = `FacetFailed{control}`,
			Text = `Facet UI.{control} failed: {message}`,
			TextWrapped = true,
			TextXAlignment = types.Enum.TextXAlignment.Left,
			BackgroundTransparency = 0,
			Size = types.UDim2.new(1, 0, 0, 0),
			AutomaticSize = types.Enum.AutomaticSize.Y,
		}
		tag(label, "type-caption")
		tag(label, "role-destructive")
		label:SetAttribute("FacetError", message)
		return label
	end
	local function adopted(
		control: string,
		fields: { [unknown]: unknown },
		known: { [string]: boolean }
	): { [unknown]: unknown }?
		local repaired: { [unknown]: unknown }? = nil
		for key, value in fields do
			local related = if type(key) == "string" then kin(key, known) else nil
			if related and fields[related] == nil and (repaired == nil or repaired[related] == nil) then
				local copy = repaired or table.clone(fields)
				repaired = copy
				copy[related] = value
				copy[key] = nil
				ctx.recover(
					`Facet UI.{control}: unknown option '{tostring(key)}'. Did you mean '{related}'? `
						.. `This {control} uses it as '{related}'.`
				)
			end
		end
		return repaired
	end
	function ctx.build<P>(control: string, build: (P) -> Instance, spec: P?, name: string?): Instance
		if spec ~= nil and type(spec) ~= "table" then
			error(`Facet UI.{control}: expected a property table, got {typeof(spec)}`, 0)
		end
		local fields = ((spec or {}) :: unknown) :: { [unknown]: unknown }
		if name then
			if type(fields.insert) == "function" and type(fields.moveTo) == "function" and fields.host ~= nil then
				error(
					('Facet UI.%s: missing props table for "%s". Use UI.%s(expression) {} for a computed name.'):format(
						control,
						name,
						control
					),
					0
				)
			end
			fields = table.clone(fields)
			assert(fields.Name == nil, "Facet: supply either a constructor name or Name")
			fields.Name = name
		end
		local outer = building
		building = control
		if Compose.currentOwner() == nil then
			building = outer
			error(
				`Facet UI.{control}: no owner from Facet's Compose is active. Build controls inside app.mount or runtime.mount. `
					.. "If the runtime comes from another Compose instance, "
					.. "bind Facet to that instance with Facet.bind(Compose, Roblox).",
				0
			)
		end
		local lenient = not strictNow()
		local familial = false
		for key, value in fields do
			if type(key) == "string" then
				if lenient and FAMILY[key] then
					familial = true
				end
				if type(value) == "table" then
					local valueMeta = metatableOf(value)
					if valueMeta ~= nil then
						if not native[valueMeta] and Compose.isValue(value) then
							reject(key)
						end
					else
						for _, entry in value do
							if type(entry) == "table" then
								local entryMeta = metatableOf(entry)
								if entryMeta ~= nil then
									if not native[entryMeta] and Compose.isValue(entry) then
										reject(key)
									end
								else
									for field, inner in entry do
										if type(inner) == "table" then
											local innerMeta = metatableOf(inner)
											if
												innerMeta ~= nil
												and not native[innerMeta]
												and Compose.isValue(inner)
											then
												reject(`{key}.{tostring(field)}`)
											end
										end
									end
								end
							end
						end
					end
				end
			end
		end
		local held, heldAccepted = current, accepted
		current, accepted = fields, nil
		local built, node = pcall(build, (fields :: unknown) :: P)
		local known = accepted
		local repaired = if familial and known then adopted(control, fields, known) else nil
		if repaired then
			if built then
				local first = node
				pcall(function()
					first:Destroy()
				end)
			end
			fields = repaired
			current, accepted = fields, nil
			built, node = pcall(build, (fields :: unknown) :: P)
		end
		current, accepted = held, heldAccepted
		building = outer
		if not built then
			if strictNow() then
				error(node, 0)
			end
			node = failedControl(control, node)
		end
		if track and (type(node) == "userdata" or type(node) == "table") then
			track(node)
		end
		if game == nil and (type(node) == "userdata" or type(node) == "table") then
			themeSupport.noteTagsOn(ctx.runtime, node)
		end
		if fields.ref then
			assert(type(fields.ref) == "function")
			local ref = fields.ref :: (unknown) -> ()
			ref(node)
		end
		return node
	end
	local function construct<P>(control: string, build: (P) -> Instance)
		return function(spec: P | string, name: string?): Instance | ((P) -> Instance)
			if type(spec) == "string" then
				return function(fields: P): Instance
					return ctx.build(control, build, fields, spec)
				end
			end
			return ctx.build(control, build, spec, name)
		end
	end
	ctx.construct = (construct :: unknown) :: typeof(ctx.construct)
	ctx.styled = tag
	return function(tracker: (Instance) -> ())
		track = tracker
	end
end
