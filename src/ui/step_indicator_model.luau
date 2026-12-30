--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local Content = require("./content_types")
local ContentProps = require("./content_props")
local ControlTypes = require("./control_types")
local Nav = require("./navigation_types")

export type Snapshot = { steps: { Content.Step }, current: string?, index: { [string]: number } }

local STATES: { [string]: string } =
	{ complete = "Complete", current = "Current", upcoming = "Upcoming", error = "Error" }
local STEP_KEYS: { [string]: boolean } =
	{ id = true, label = true, description = true, state = true, navigable = true, enabled = true }

local function problem(steps: { Content.Step }, current: string?): string?
	if type(steps) ~= "table" then
		return "steps must be an array of steps"
	end
	if current ~= nil and type(current) ~= "string" then
		return "current must be a step id or nil"
	end
	local seen: { [string]: boolean } = {}
	for index, step in steps do
		if type(step) ~= "table" then
			return `step {index} must be a table`
		end
		local fields: unknown = step
		assert(type(fields) == "table")
		for key in fields do
			if type(key) ~= "string" or not STEP_KEYS[key] then
				return `step {index} has the unknown field '{tostring(key)}'`
			end
		end
		local entry = step
		if type(entry.id) ~= "string" or entry.id == "" then
			return `step {index} needs a nonempty string id`
		end
		if seen[entry.id] then
			return `two steps share the id '{entry.id}'`
		end
		seen[entry.id] = true
		if type(entry.label) ~= "string" or string.find(entry.label, "%S") == nil then
			return `step '{entry.id}' needs a nonempty label`
		end
		if entry.description ~= nil and type(entry.description) ~= "string" then
			return `step '{entry.id}' description must be a string`
		end
		if entry.state ~= nil and STATES[entry.state] == nil then
			return `step '{entry.id}' state must be complete, current, upcoming or error`
		end
		if entry.state == "current" and entry.id ~= current then
			return `step '{entry.id}' is marked current, but current names '{tostring(current)}'`
		end
		if entry.navigable ~= nil and type(entry.navigable) ~= "boolean" then
			return `step '{entry.id}' navigable must be a boolean`
		end
		if entry.enabled ~= nil and type(entry.enabled) ~= "boolean" then
			return `step '{entry.id}' enabled must be a boolean`
		end
	end
	return nil
end

local function snapshot(steps: { Content.Step }, current: string?): Snapshot
	local index: { [string]: number } = {}
	for position, step in steps do
		index[step.id] = position
	end
	return { steps = steps, current = if current and index[current] then current else nil, index = index }
end

local function stateOf(step: Content.Step, current: string?): string
	return step.state or (if step.id == current then "current" else "upcoming")
end

local function compactSummary(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	spec: ContentProps.StepIndicatorSpec,
	model: ComposeTypes.ReadOnlyValue<Snapshot>,
	enabled: (ComposeTypes.Use?) -> boolean,
	permitted: (Content.Step) -> boolean,
	propose: (string) -> ()
): (Frame, ComposeTypes.ReadOnlyValue<string>, ComposeTypes.ReadOnlyValue<boolean>)
	local Compose, E = ctx.Compose, ctx.types.Enum
	local summary = Compose.formula(function(use: ComposeTypes.Use): string
		local m = use(model)
		if #m.steps == 0 then
			return "No steps"
		end
		if m.current == nil then
			return "No current step"
		end
		local position = m.index[m.current]
		return ctx.phrase(
			"Facet.StepOf",
			"Step {current} of {count} — {label}",
			{ current = position, count = #m.steps, label = m.steps[position].label },
			use
		)
	end)
	local listOpen = Compose.cell(false)
	Compose.watch(function(use: ComposeTypes.Use)
		use(model)
		if listOpen:peek() then
			listOpen:set(false)
		end
	end)
	local compact = ctx.row({
		ctx.text({
			Name = "Summary",
			Text = summary,
			TextTruncate = E.TextTruncate.AtEnd,
			AutomaticSize = E.AutomaticSize.XY,
		}),
		Compose.show(function(use: ComposeTypes.Use): boolean
			return #use(model).steps > 0
		end, function()
			return UI.Menu {
				Name = "ShowSteps",
				label = spec.listLabel or "Steps",
				isPresented = listOpen,
				enabled = enabled,
				items = function(use: ComposeTypes.Use): { Nav.MenuItem<string> }
					local items: { Nav.MenuItem<string> } = {}
					local m = use(model)
					for _, step in m.steps do
						local id = step.id
						local item: Nav.MenuCommand = {
							id = `Item-{id}`,
							label = step.label,
							description = STATES[stateOf(step, m.current)],
							marked = id == m.current,
							enabled = permitted(step),
							dismiss = false,
							onSelect = function()
								propose(id)
							end,
						}
						table.insert(items, item)
					end
					return items
				end,
			}
		end),
	}, { Name = "SummaryRow" })
	return compact, summary, listOpen
end

return {
	STATES = STATES,
	problem = problem,
	snapshot = snapshot,
	stateOf = stateOf,
	compactSummary = compactSummary,
}
