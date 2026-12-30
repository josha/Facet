--!strict
local BrowserTypes = require("./browser_types")
type Page = BrowserTypes.Page
type PageState = BrowserTypes.PageState
type MountOpts = BrowserTypes.MountOpts
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Use = <T>(ReadOnlyValue<T>) -> T
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)
type TextProps = typeof(require("@repo/tools/typecheck/aliases").TextProps)
type TextValue = typeof(require("@repo/tools/typecheck/aliases").TextPropsText)
type StackProps = typeof(require("@repo/tools/typecheck/aliases").StackProps)
type ScrollViewProps = typeof(require("@repo/tools/typecheck/aliases").ScrollViewProps)
type DemoTabs = typeof(require("@repo/examples/gallery/scenarios/demo_tabs"))
local loadDemoTabs: (Instance) -> DemoTabs = require
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LOG_LINES = 8
local catalog = require("./catalog")
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type UnknownCell = typeof(require("@repo/tools/typecheck/aliases").UnknownCell)
type NavigationPathCell = typeof(require("@repo/tools/typecheck/aliases").NavigationPathCell)
type Value<T> = typeof(require("@repo/examples/types").Value<<T>>())
type Props = catalog.Properties
type Source = Props | (catalog.Context) -> Props
local NONE = catalog.NONE
local function list<T>(items: { T }?): { T }
	return items or {}
end

return function(opts: MountOpts)
	local Facet, app, ctx, cat, settings = opts.Facet, opts.app, opts.ctx, opts.catalog, opts.settings
	local UI, Compose: ComposeModule = app.UI, Facet.Compose
	local Host = (app.runtime.constructors :: unknown) :: RobloxHost
	local adaptive = Facet.adaptive
	local scenarios = ReplicatedStorage:WaitForChild("FacetScenarios")
	local demoTabs = loadDemoTabs(scenarios:WaitForChild("demo_tabs"))

	local top: StringCell = Compose.cell("catalog")
	local selected: StringCell = Compose.cell(cat.families[1].pages[1].id)
	local query: StringCell = Compose.cell("")
	local compactPath: NavigationPathCell = Compose.cell({})
	local expanded: { [string]: BooleanCell } = {}
	local pages: { [string]: PageState } = {}
	local errors: { [string]: { [string]: string } } = {}
	local state = {
		top = top,
		selected = selected,
		query = query,
		compactPath = compactPath,
		expanded = expanded,
		pages = pages,
		errors = errors,
	}
	for _, family in cat.families do
		state.expanded[family.id] = Compose.cell(true)
	end
	state.expanded.lab = Compose.cell(true)

	local env = UI.environment()

	local logical = Compose.cell({ width = 1280, height = 720 })
	local roomy = Compose.formula(function(use: Use)
		local size = use(logical)
		return adaptive.sizeClassAtLeast(adaptive.sizeClass(size.width), "regular")
			and adaptive.heightClass(size.height) ~= "short"
	end)
	local compact = Compose.formula(function(use: Use)
		return not use(roomy)
	end)

	local function wrapped(props: TextProps): GuiObject
		props.wrap = if props.wrap == nil then true else props.wrap
		props.Size = props.Size or UDim2.fromScale(1, 0)
		props.AutomaticSize = props.AutomaticSize or Enum.AutomaticSize.Y
		props.textAlign = props.textAlign or "start"
		return UI.Text(props)
	end
	local function caption(text: TextValue): GuiObject
		return wrapped({ text = text, textRole = "caption" })
	end
	local function heading(text: string): GuiObject
		return wrapped({ Name = "Heading", text = text, textRole = "heading" })
	end
	local function section(id: string, title: string, body: { Child }): GuiObject
		local children: StackProps = { Name = id, width = "fill", gap = "m", heading(title) }
		for _, child in body do
			children[#children + 1] = child
		end
		return UI.VStack(children)
	end
	local function scroller(id: string, children: ScrollViewProps): GuiObject
		children.Name = id
		children.width = "fill"
		children.height = "fill"
		children.gap = "xl"
		children.padding = { top = "m", left = "m", right = "m", bottom = "xl" }
		return UI.ScrollView(children)
	end
	local function when(condition: ReadOnlyValue<boolean> | (Use) -> boolean, view: () -> Child): Child
		return Compose.show(condition, view)
	end

	local function dropdown<V>(
		id: string,
		label: string,
		selected: Value<V>,
		values: { { value: V, label: string } },
		onChange: ((V) -> ())?,
		enabledFor: ((V) -> ReadOnlyValue<boolean>)?,
		row: boolean?
	): GuiObject
		local options: { typeof(require("@repo/tools/typecheck/aliases").PickerOption) } = {}
		for _, v in values do
			local option: typeof(require("@repo/tools/typecheck/aliases").PickerOption) = {
				id = string.gsub(tostring(v.value), "[^%w_%-]", "_"),
				value = v.value,
				label = v.label,
				enabled = if enabledFor then enabledFor(v.value) else nil,
			}
			table.insert(options, option)
		end
		return UI.Picker {
			Name = id,
			label = label,
			style = "menu",
			valueAlignment = if row then "end" else "start",
			sizing = if row then "fill" else "hug",
			controlSize = "compact",
			selected = selected,
			options = options,
			onChange = onChange,
		}
	end
	local function plain<V>(values: { V }): { { value: V, label: string } }
		local out: { { value: V, label: string } } = {}
		for _, v in values do
			table.insert(out, { value = v, label = tostring(v) })
		end
		return out
	end
	local function titled(values: { string }): { { value: string, label: string } }
		local out: { { value: string, label: string } } = {}
		for _, v in values do
			local label = if v == "tv" then "TV" else string.upper(string.sub(v, 1, 1)) .. string.sub(v, 2)
			table.insert(out, { value = v, label = label })
		end
		return out
	end

	local function pageState(page: Page): PageState
		local ps = state.pages[page.id]
		if ps ~= nil then
			return ps
		end
		local data = page.data
		ps = {
			examples = Compose.cell(false),
			axis = {},
			flags = {},
			values = {},
			version = Compose.cell(0),
			revision = Compose.cell(0),
			log = Compose.cell({}),
		}
		for _, axis in list(data.axes) do
			ps.axis[axis.key] = Compose.cell(axis.values[1])
		end
		for _, st in list(data.states) do
			ps.flags[st.name] = Compose.cell(false)
		end
		state.pages[page.id] = ps
		return ps
	end

	local function append(ps: PageState, line: string)
		local lines = table.clone(ps.log:peek())
		table.insert(lines, `{os.date("%H:%M:%S")} {line}`)
		while #lines > LOG_LINES do
			table.remove(lines, 1)
		end
		ps.log:set(lines)
	end

	local function contextFor(ps: PageState, persistent: boolean): catalog.Context
		local c = (
			{
				UI = UI,
				Compose = Compose,
				Facet = Facet,
				Host = Host,
				types = ctx.types,
				app = app,
				ctx = ctx,
				logical = logical,
			} :: unknown
		) :: catalog.Context
		function c.cell<T>(name: string, initial: T): Value<T>
			if not persistent then
				return Compose.cell(initial)
			end
			local value: Value<T>? = (ps.values[name] :: unknown) :: Value<T>?
			if value == nil then
				value = Compose.cell(initial)
				ps.values[name] = (value :: unknown) :: UnknownCell
				task.defer(function()
					ps.version:set(ps.version:peek() + 1)
				end)
			end
			return (value :: unknown) :: Value<T>
		end
		function c.log(name: string): (...unknown) -> ()
			return function(...)
				local parts = {}
				for i = 1, select("#", ...) do
					local v = select(i, ...)
					table.insert(parts, if type(v) == "table" then "{…}" else tostring(v))
				end
				append(ps, if #parts > 0 then `{name}({table.concat(parts, ", ")})` else name)
			end
		end
		return c
	end

	local function merge(into: Props, from: Source?, c: catalog.Context)
		local values: Props = if type(from) == "function" then from(c) else from or {}
		for key, value in values do
			into[key] = value
		end
	end

	local function finalProps(page: Page, c: catalog.Context, overrides: Props): Props
		local props = {}
		merge(props, page.data.base, c)
		for key, value in overrides do
			props[key] = if value == NONE or value == catalog.DEFAULT then nil else value
		end
		return props
	end

	local function configure(
		page: Page,
		c: catalog.Context,
		axisValues: { [string]: unknown },
		stateList: { catalog.State },
		context: Source?
	)
		local out: Props = {}
		for _, st in stateList do
			merge(out, st.props, c)
		end
		for key, value in axisValues do
			if out[key] == nil then
				out[key] = value
			end
		end
		local needs: { Source? } = { context }
		for _, axis in list(page.data.axes) do
			table.insert(needs, axis.implies and axis.implies[axisValues[axis.key] :: string])
		end
		for _, need in needs do
			local values: Props = if type(need) == "function" then need(c) else need or {}
			for key, value in values do
				if out[key] == nil then
					out[key] = value
				end
			end
		end
		return out
	end

	local ANY: unknown
	ANY = setmetatable({}, {
		__index = function()
			return ANY
		end,
		__call = function()
			return ANY
		end,
	})
	local DRY = (
		setmetatable({
			cell = function(_name: string, initial: unknown)
				return initial
			end,
			log = function()
				return function() end
			end,
		}, {
			__index = function()
				return ANY
			end,
		}) :: unknown
	) :: catalog.Context

	local function isValid(
		page: Page,
		axisValues: { [string]: unknown },
		stateList: { catalog.State },
		context: Source?
	): boolean
		local valid = page.data.valid
		if
			valid ~= nil
			and not valid(finalProps(page, DRY, configure(page, DRY, axisValues, stateList, context)) :: never)
		then
			return false
		end
		local refusal = app.refusal
		if page.data.make ~= nil or refusal == nil then
			return true
		end
		local ok, answer = pcall(function()
			local live = contextFor(pageState(page), false)
			return refusal(page.id, finalProps(page, live, configure(page, live, axisValues, stateList, context)))
		end)
		return not ok or answer == nil
	end

	return {
		Facet = Facet,
		app = app,
		ctx = ctx,
		cat = cat,
		settings = settings,
		UI = UI,
		Compose = Compose,
		Host = Host,
		scenarios = scenarios,
		demoTabs = demoTabs,
		top = top,
		selected = selected,
		query = query,
		compactPath = compactPath,
		state = state,
		env = env,
		logical = logical,
		roomy = roomy,
		compact = compact,
		wrapped = wrapped,
		caption = caption,
		section = section,
		scroller = scroller,
		when = when,
		dropdown = dropdown,
		plain = plain,
		titled = titled,
		pageState = pageState,
		append = append,
		contextFor = contextFor,
		finalProps = finalProps,
		configure = configure,
		isValid = isValid,
	}
end
