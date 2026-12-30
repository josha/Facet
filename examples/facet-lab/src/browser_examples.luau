--!strict
local BrowserTypes = require("./browser_types")
type Page = BrowserTypes.Page
type MountOpts = BrowserTypes.MountOpts
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Use = <T>(ReadOnlyValue<T>) -> T
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)
type StackProps = typeof(require("@repo/tools/typecheck/aliases").StackProps)
local catalog = require("./catalog")
type Controls = typeof(require("@repo/tools/typecheck/aliases").Controls)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type Props = catalog.Properties
type Source = Props | (catalog.Context) -> Props
type MatrixEntry = { label: string, axis: { [string]: unknown }?, state: catalog.State?, context: Source? }
local variantCell = require("./variant_cell")
local matrixRow = require("./matrix_row")
local matrixWidth = require("./matrix_width")
local matrixLimit = require("./matrix_limit")
local renderResult = require("./render_result")
local SIZE_KEYS: { [string]: boolean } = { controlSize = true, starSize = true, segmentSize = true }

local function list<T>(items: { T }?): { T }
	return items or {}
end

return function(opts: MountOpts)
	local session = require("./browser_state")(opts)
	local app = session.app
	local ctx = session.ctx
	local UI = session.UI
	local Compose = session.Compose
	local Host = session.Host
	local state = session.state
	local wrapped = session.wrapped
	local caption = session.caption
	local section = session.section
	local dropdown = session.dropdown
	local plain = session.plain
	local pageState = session.pageState
	local append = session.append
	local contextFor = session.contextFor
	local finalProps = session.finalProps
	local configure = session.configure
	local isValid = session.isValid
	local function recordError(pageId: string, where: string, err: unknown)
		state.errors[pageId] = state.errors[pageId] or {}
		state.errors[pageId][where] = string.sub(tostring(err), 1, 240)
	end

	local function render(
		page: Page,
		c: catalog.Context,
		overrides: Props,
		where: string,
		tall: boolean?,
		available: ReadOnlyValue<number>?
	)
		local data = page.data
		return UI.ErrorBoundary "Live" {
			width = if data.cellWidth then "fill" else "hug",
			height = if tall then "fill" else "hug",
			view = function()
				local props = finalProps(page, c, overrides)
				local node = renderResult(state.errors, page.id, where, function()
					return if data.make then data.make(UI, props :: never, c) else app.construct(page.id, props)
				end)
				if available and page.kind == "control" and node:IsA("GuiObject") then
					matrixLimit(Compose, Host, node, available)
				end
				return node
			end,
			fallback = function(failure)
				recordError(page.id, where, failure)
				local message = string.gsub(tostring(failure), "^.-:%d+: ", "")
				return UI.Text "Refused" {
					text = `Refused: {string.sub(message, 1, 220)}`,
					textRole = "caption",
					wrap = true,
					Size = UDim2.fromOffset(240, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					textAlign = "start",
					ref = function(label)
						label:AddTag("facet-validation")
					end,
				}
			end,
			onError = function() end,
			if tall then UI.fill() else nil,
		}
	end

	local function cells(page: Page, id: string, title: string?, entries: { MatrixEntry }): GuiObject?
		local data, c = page.data, contextFor(pageState(page), false)
		local available: NumberCell = Compose.cell(0)
		local row: StackProps = { Name = "Cells", width = "fill", wrap = true, gap = "m" }
		for i, entry in entries do
			local states = if entry.state then { entry.state } else {}
			if not isValid(page, entry.axis or {}, states, entry.context) then
				continue
			end
			local width = (entry.state and entry.state.cellWidth) or data.cellWidth
			local overrides = matrixWidth(
				Compose,
				configure(page, c, entry.axis or {}, states, entry.context),
				available,
				page.kind == "control",
				ctx.types,
				entry.state ~= nil and entry.state.name == "long text",
				if type(width) == "number" then width else nil
			)
			local height = if entry.state and entry.state.cellHeight then entry.state.cellHeight else data.cellHeight
			row[#row + 1] = variantCell(UI, {
				Name = `C{i}`,
				gap = "xs",
				width = (entry.state and entry.state.cellWidth) or data.cellWidth or "hug",
				height = height or "hug",
				UI.Text "Label" { text = entry.label, textRole = "caption", wrap = width ~= nil },
				render(page, c, overrides, `{id}C{i}`, height ~= nil, available),
			}, available)
		end
		if #row == 0 then
			return nil
		end
		local children: StackProps = { Name = id, width = "fill", gap = "s" }
		if title then
			children[#children + 1] = wrapped({ Name = "Title", text = title, textRole = "body" })
		end
		children[#children + 1] = matrixRow(UI, Compose, row, available)
		return UI.VStack(children)
	end

	local function axisCells(axis: catalog.Axis, st: catalog.State?): { MatrixEntry }
		local entries: { MatrixEntry } = {}
		for _, value in axis.values do
			table.insert(
				entries,
				{ label = tostring(value), axis = { [axis.key] = value }, state = st, context = axis.props }
			)
		end
		return entries
	end

	local function Controls(page: Page): GuiObject
		local data, ps = page.data, pageState(page)
		local axes, states = list(data.axes), list(data.states)
		local row: StackProps = { Name = "Options", width = "fill", wrap = true, gap = "m", align = "center" }

		local function current(
			use: Use,
			key: string?,
			value: unknown,
			extra: catalog.State?
		): ({ [string]: unknown }, { catalog.State })
			local values, list = {}, {}
			for _, axis in axes do
				values[axis.key] = if axis.key == key then value else use(ps.axis[axis.key])
			end
			for _, st in states do
				if st == extra or use(ps.flags[st.name]) then
					table.insert(list, st)
				end
			end
			return values, list
		end
		local checked = data.valid ~= nil or app.refusal ~= nil
		for _, axis in axes do
			row[#row + 1] = dropdown(
				`Axis_{axis.key}`,
				axis.key,
				ps.axis[axis.key],
				plain(axis.values),
				nil,
				if checked
					then function(value)
						return Compose.formula(function(use: Use)
							return isValid(page, current(use, axis.key, value))
						end)
					end
					else nil
			)
		end
		for _, st in states do
			if st.matrixOnly then
				continue
			end
			row[#row + 1] = UI.Toggle {
				Name = `State_{st.name}`,
				label = st.name,
				presentation = "checkbox",
				appearance = "plain",
				controlSize = "compact",
				textSize = "label",
				value = ps.flags[st.name],

				enabled = if checked
					then Compose.formula(function(use: Use)
						return use(ps.flags[st.name]) or isValid(page, current(use, nil, nil, st))
					end)
					else nil,
			}
		end
		row[#row + 1] = UI.Button "Reset" {
			label = "Reset",
			textSize = "label",
			controlSize = "compact",
			onActivate = function()
				app.runtime:batch(function()
					for _, axis in axes do
						ps.axis[axis.key]:set(axis.values[1])
					end
					for _, st in states do
						ps.flags[st.name]:set(false)
					end
					ps.values = {}
					ps.revision:set(ps.revision:peek() + 1)
					ps.version:set(ps.version:peek() + 1)
					ps.log:set({})
				end)
			end,
		}
		return section("Controls", "Controls", { caption("Configuration options for the playground"), UI.HStack(row) })
	end

	local function show(v: unknown): string
		if type(v) == "table" and #(v :: { unknown }) > 0 then
			return `{#(v :: { unknown })} items`
		elseif type(v) == "table" then
			local parts = {}
			for k, x in v :: { [unknown]: unknown } do
				table.insert(parts, `{k}={tostring(x)}`)
			end
			table.sort(parts)
			return `\{{table.concat(parts, ", ")}\}`
		end
		return tostring(v)
	end

	local function Playground(page: Page): GuiObject
		local data, ps = page.data, pageState(page)
		local axes, states = list(data.axes), list(data.states)

		local signature = Compose.formula(function(use: Use)
			local parts = {}
			for _, axis in axes do
				table.insert(parts, `{axis.key}={use(ps.axis[axis.key])}`)
			end
			for _, st in states do
				if use(ps.flags[st.name]) then
					table.insert(parts, st.name)
				end
			end
			return { { id = table.concat(parts, " · ") } }
		end)
		local c = contextFor(ps, true)
		local cellHeight = Compose.formula(function(use: Use): number | "hug" | "fill"
			for _, st in states do
				if st.cellHeight and use(ps.flags[st.name]) then
					return st.cellHeight
				end
			end
			return data.cellHeight or "hug"
		end)
		local available = Compose.cell(0)
		local liveControl = UI.VStack "Live" {

			width = "fill",
			maxWidth = if data.cellWidth and not data.fills then data.cellWidth else nil,
			height = function(use: Use)
				return use(cellHeight) :: number | "hug" | "fill"
			end,
			padding = { top = "l", bottom = "l", left = "m", right = "m" },
			Compose.keyed({
				from = signature,
				key = function(item: { id: string }): string
					return item.id
				end,
				render = function(): GuiObject
					local values: { [string]: unknown } = {}
					local list: { catalog.State } = {}
					for _, axis in axes do
						values[axis.key] = ps.axis[axis.key]:peek()
					end
					for _, st in states do
						if ps.flags[st.name]:peek() then
							table.insert(list, st)
						end
					end
					local props = matrixWidth(
						Compose,
						configure(page, c, values, list),
						available,
						page.kind == "control",
						ctx.types,
						ps.flags["long text"] ~= nil and ps.flags["long text"]:peek()
					)
					return render(page, c, props, "playground", cellHeight:peek() ~= "hug", available)
				end,
			}),
		}

		local room = UI.environment(liveControl)
		Compose.watch(function(use: Use)
			available:set(use(room.viewportSize).X)
		end)
		local seen: { [string]: string } = {}
		Compose.watch(function(use: Use)
			use(ps.version)
			for name, cell in ps.values do
				local now = show(use(cell))
				if seen[name] ~= nil and seen[name] ~= now then
					append(ps, `{name} → {now}`)
				end
				seen[name] = now
			end
		end)
		local values = Compose.formula(function(use: Use)
			use(ps.version)
			local out = {}
			for name, cell in ps.values do
				table.insert(out, `{name} = {show(use(cell))}`)
			end
			table.sort(out)
			return if #out == 0 then "(no controlled values yet)" else table.concat(out, " · ")
		end)
		return section("Playground", "Playground", {
			liveControl,
			caption(function(use: Use)
				return `Configuration: {use(signature)[1].id}\nValues: {use(values)}`
			end),
			caption(function(use: Use)
				local lines = use(ps.log)
				return if #lines == 0 then "Event log: (interact with the control)" else table.concat(lines, "\n")
			end),
		})
	end

	local function Examples(page: Page): { Child }
		local data = page.data
		local axes = list(data.axes)
		local variants: { Child } = {}
		local sizing: { Child } = {}
		local states: { Child } = {}
		if data.matrix == false then
			if #axes == 0 and #list(data.states) == 0 then
				return {}
			end
			return {
				section("Examples", "Examples", {
					caption("One presents at a time: set it up in Controls and open it in the Playground."),
				}),
			}
		end
		local shown: { catalog.Axis } = {}
		local first: catalog.Axis? = nil
		for _, axis in axes do
			if axis.matrix ~= false then
				table.insert(shown, axis)
				if axis.key == data.stateAxis then
					first = axis
				end
			end
		end
		first = first or shown[1]
		for a, axis in shown do
			local view = cells(page, `A{a}`, axis.key, axisCells(axis))
			if view then
				table.insert(if SIZE_KEYS[axis.key] then sizing else variants, view)
			end
		end
		for s, st in list(data.states) do
			local across: catalog.Axis? = first
			for _, axis in shown do
				if axis.key == st.across then
					across = axis
				end
			end
			if st.across == false then
				across = nil
			end
			local entries: { MatrixEntry } = if across
				then axisCells(across, st)
				else { { label = st.name, state = st } }
			local view = cells(page, `S{s}`, st.name, entries)
			if view then
				table.insert(states, view)
			end
		end
		if #variants == 0 and #sizing == 0 then
			local rest = cells(page, "Rest", nil, { { label = "rest" } })
			if rest then
				table.insert(variants, rest)
			end
		end
		local out: { Child } = {}
		if #variants > 0 then
			table.insert(out, section("Variants", "Variants", variants))
		end
		if #sizing > 0 then
			table.insert(out, section("Sizing", "Sizing", sizing))
		end
		if #states > 0 then
			table.insert(out, section("States", "States", states))
		end
		return out
	end

	return {
		session = session,
		recordError = recordError,
		render = render,
		cells = cells,
		Controls = Controls,
		show = show,
		Playground = Playground,
		Examples = Examples,
	}
end
