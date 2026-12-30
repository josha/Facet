--!strict
local T = require("./catalog_types")

export type Context = T.Context
export type Properties = T.Properties
export type Builder = T.Builder
export type Source = T.Source
export type Axis = T.Axis
export type State = T.State
type FacetControls = T.FacetControls
type Use = T.Use
type ReadOnlyValue<T> = T.ReadOnlyValue<T>
type Value<T> = T.Value<T>
type StackProps = T.StackProps
type FieldGroupProps = {
	layout: ("column" | "wrap")?,
	controlSize: T.ControlSize?,
	indicatorPosition: ("leading" | "trailing")?,
	hints: boolean?,
	enabled: boolean?,
}
type Row = { id: string, name: string, laps: number }

type Native = {
	UDim2: typeof(UDim2),
	Enum: typeof(Enum),
	Color3: typeof(Color3),
	Vector2: typeof(Vector2),
	ColorSequence: typeof(ColorSequence),
	ColorSequenceKeypoint: typeof(ColorSequenceKeypoint),
	Vector3: typeof(Vector3),
	CFrame: typeof(CFrame),
	Instance: typeof(Instance),
	game: typeof(game),
	workspace: typeof(workspace),
	task: typeof(task),
}
local function create(native: Native)
	local UDim2, Enum = native.UDim2, native.Enum
	local catalog = {}
	local empty: Properties = {}
	catalog.NONE = table.freeze(empty)
	local NONE = catalog.NONE
	catalog.DEFAULT = "(default)"
	local DEFAULT = catalog.DEFAULT
	local ART = "rbxassetid://75342910516929"
	local LONG = "A deliberately long label that has to wrap or truncate honestly in every theme"
	local VIRTUAL_DEMOS =
		{ "selectionFrom", "selectionIndicator", "rowActions", "minColumnWidth", "minColumns", "slots", "slotControls" }
	local ROWS: { Row } = {
		{ id = "1", name = "Coastal Circuit", laps = 3 },
		{ id = "2", name = "Canyon Run", laps = 5 },
		{ id = "3", name = "City Loop", laps = 4 },
		{ id = "4", name = "Glacier Pass", laps = 2 },
		{ id = "5", name = "Harbour Sprint", laps = 6 },
		{ id = "6", name = "Desert Dunes", laps = 3 },
	}

	local function EMPTY(): Properties
		return {}
	end
	local function axis(
		key: string,
		values: { unknown },
		matrix: boolean?,
		props: Source?,
		implies: { [string]: Source }?
	): Axis
		return { key = key, values = values, matrix = matrix, props = props, implies = implies }
	end
	local function state(
		name: string,
		props: Properties,
		across: (string | boolean)?,
		cw: number?,
		ch: number?,
		matrixOnly: boolean?
	): State
		return { name = name, props = props, across = across, cellWidth = cw, cellHeight = ch, matrixOnly = matrixOnly }
	end
	local function liveState(name: string, fn: Builder, across: (string | boolean)?, cw: number?, ch: number?): State
		return { name = name, props = fn, across = across, cellWidth = cw, cellHeight = ch }
	end
	local function cellState(
		name: string,
		prop: string,
		key: string,
		init: unknown,
		extra: Properties?,
		across: (string | boolean)?
	): State
		return liveState(name, function(c)
			local out: Properties = if extra then table.clone(extra) else {}
			out[prop] = c.cell(key, init)
			return out
		end, across)
	end
	local function logState(name: string, events: { string }, extra: Properties?): State
		return liveState(name, function(c)
			local out: Properties = if extra then table.clone(extra) else {}
			for _, event in events do
				out[event] = c.log(event)
			end
			return out
		end)
	end
	local function changeState(
		name: string,
		cb: string,
		key: string,
		init: unknown,
		prop: string?,
		extra: Properties?
	): State
		return liveState(name, function(c)
			local cell = c.cell(key, init)
			local out: Properties = if extra then table.clone(extra) else {}
			if prop then
				out[prop] = cell
			end
			out[cb] = function(v: unknown)
				cell:set(v)
				c.log(cb)(v)
			end
			return out
		end)
	end
	local function items(list: { Properties }): { Properties }
		return list
	end
	local function fixed(w: number, h: number?): Properties
		return {
			Size = UDim2.fromOffset(w, h or 0),
			AutomaticSize = if h then Enum.AutomaticSize.None else Enum.AutomaticSize.Y,
		}
	end
	local function merged(a: Properties, b: Properties): Properties
		local out = table.clone(a)
		for k, v in b do
			out[k] = v
		end
		return out
	end
	local function plate(c: Context, tag: string, w: number, h: number): Frame
		local node = c.Host.Frame { Size = UDim2.fromOffset(w, h), BorderSizePixel = 0 }
		node:AddTag(tag)
		return node
	end
	local function wrapText(
		UI: FacetControls,
		text: string,
		role: T.TextRole?,
		rich: boolean?,
		textAlign: ("start" | "center")?
	): GuiObject
		return UI.Text {
			text = text,
			role = role,
			textAlign = textAlign,
			rich = rich,
			wrap = true,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
		}
	end
	local function stackDemo(c: Context, props: Properties): Properties
		props.gap, props.padding = props.gap or "s", props.padding or "s"
		for _, size in { { 40, 24 }, { 72, 48 }, { 56, 32 } } do
			props[#props + 1] = plate(c, "facet-control", size[1], size[2])
		end
		props.ref = function(node: Instance)
			node:AddTag("facet-panel")
		end
		return props
	end
	local function menuItems(c: Context): { Properties }
		return {
			{ id = "edit", label = "Edit", icon = "edit", onSelect = c.log("onSelect edit") },
			{ id = "flag", label = "Report", icon = "flag", onSelect = c.log("onSelect flag") },
			{ id = "d1", divider = true },
			{
				id = "delete",
				label = "Delete",
				icon = "trash",
				role = "destructive",
				onSelect = c.log("onSelect delete"),
			},
		}
	end
	local function trigger(c: Context, label: string, overlay: (T.BooleanCell) -> Instance): Instance
		local open = c.cell("open", false)
		local body: StackProps = {
			gap = "xs",
			c.UI.Button {
				label = label,
				onActivate = function()
					open:set(true)
				end,
			},
			overlay(open),
		}
		return c.UI.VStack(body)
	end
	local function presentedState(cellName: string): State
		return liveState("presented by the caller", function(c: Context)
			local open = c.cell(cellName, false)
			return {
				isPresented = open,
				onPresentedChange = function(v)
					open:set(v)
				end,
				onDismiss = c.log("onDismiss"),
			}
		end)
	end
	local function sharedResourceState(extra: Properties?): State
		return liveState("shared resource", function(c: Context)
			local out: Properties = if extra then table.clone(extra) else {}
			out.resource = c.Compose.createSharedResource(function()
				return { value = c.Compose.cell(ART), state = c.Compose.cell("ready") }, nil
			end)
			return out
		end)
	end
	local function reorderRows(c: Context, rows: Value<{ Row }>)
		return function(keys: { string }, slot: number)
			local remaining: { Row }, moved: { Row } = {}, {}
			for _, row in rows:peek() do
				table.insert(if table.find(keys, row.id) then moved else remaining, row)
			end
			for index, row in moved do
				table.insert(remaining, slot + index, row)
			end
			rows:set(remaining)
			c.log("onReorder")(keys, slot)
		end
	end
	local function deleteRows(c: Context, rows: Value<{ Row }>)
		return function(keys: { string })
			local gone: { [string]: boolean }, kept: { Row } = {}, {}
			for _, key in keys do
				gone[key] = true
			end
			for _, r in rows:peek() do
				if not gone[r.id] then
					table.insert(kept, r)
				end
			end
			rows:set(kept)
			c.log("onDelete")()
		end
	end
	local function transferState(c: Context): Properties
		return require("./collection_transfer_state")(c, ROWS)
	end
	local function rowDropState(c: Context): Properties
		local rows: Value<{ Row }> = c.cell("lapCopies", ROWS)
		local function rowLabel(item: Row): string
			return `{item.name} · {item.laps} laps`
		end
		return {
			from = rows,
			rowLabel = rowLabel,
			render = function(current: ReadOnlyValue<Row>)
				return c.UI.Text {
					text = function(use: Use)
						return rowLabel(use(current))
					end,
					Size = UDim2.fromScale(1, 1),
					wrap = true,
				}
			end,
			drag = function(list: { Row })
				return { payload = { route = list[1] }, operations = { "apply" } }
			end,
			rowDrop = function(current: ReadOnlyValue<Row>, key: string)
				return {
					label = function(use: Use)
						return use(current).name
					end,
					operation = "apply",
					accepts = function(payload)
						return type(payload) == "table" and payload.route ~= nil and payload.route.id ~= key
					end,
					onDrop = function(payload)
						local nextRows = table.clone(rows:peek())
						for index, item in nextRows do
							if item.id == key then
								nextRows[index] = { id = key, name = item.name, laps = payload.route.laps }
							end
						end
						rows:set(nextRows)
						c.log("copiedLaps")(key, payload.route.laps)
						return true
					end,
				}
			end,
		}
	end
	local function emptyStatus(c: Context)
		return c.cell("status", {
			mode = "windowed",
			direction = "vertical",
			total = 0,
			retained = 0,
			first = 0,
			last = 0,
			firstRow = 0,
			lastRow = 0,
			rowCount = 0,
			extent = 0,
			following = false,
			measured = 0,
		})
	end
	local function fieldGroup(
		UI: FacetControls,
		p: FieldGroupProps,
		c: Context,
		presentation: "checkbox" | "switch"
	): Instance
		local group: StackProps =
			{ width = "fill", gap = if p.layout == "wrap" then "s" else "xs", wrap = p.layout == "wrap" }
		for i, label in { "Tire wear", "Fuel use", "Damage" } do
			local spec: T.ToggleCellProps = {
				label = label,
				presentation = presentation,
				value = c.cell(`{presentation}{i}`, i == 1),
				controlSize = p.controlSize,
				indicatorPosition = p.indicatorPosition,
				hint = if p.hints then "Shown in the pit panel" else nil,
				enabled = p.enabled,
				Size = if p.layout == "wrap" then nil else UDim2.fromScale(1, 0),
			}
			group[#group + 1] = UI.Toggle(spec)
		end
		return UI.VStack {
			width = 260,
			gap = "xs",
			UI.Text { text = "Show in race", textRole = "label", role = "secondary" },
			if p.layout == "wrap" then UI.HStack(group) else UI.VStack(group),
		}
	end
	local function renderSlider(UI: FacetControls, p: T.SliderProps): Frame
		return if p.range == true then UI.Slider(p) elseif p.onChange then UI.Slider(p) else UI.Slider(p)
	end

	catalog.FAMILIES = table.freeze({
		{ id = "actions", label = "Actions" },
		{ id = "inputs", label = "Inputs" },
		{ id = "selection", label = "Selection" },
		{ id = "status", label = "Status & identity" },
		{ id = "overlays", label = "Overlays" },
		{ id = "navigation", label = "Navigation" },
		{ id = "collections", label = "Collections" },
		{ id = "layout", label = "Layout & primitives" },
		{ id = "facet", label = "Facet capabilities" },
	})

	local SIZES = axis("controlSize", { DEFAULT, "xsmall", "compact", "regular", "large" })
	local CORNERS = axis("corners", { DEFAULT, "pill", "square" })
	local FIELD_APPEARANCE = axis("appearance", { "standard", "contrast", "utility" })
	local DISABLED = state("disabled", { enabled = false })
	local ALIGN = axis("align", { "start", "center", "end", "stretch" })
	local DISTRIBUTE = axis("distribute", { "start", "center", "end", "spaceBetween", "spaceAround", "spaceEvenly" })
	local GAP = axis("gap", { "xs", "s", "m", "l", "xl" })

	local nativeGlyph = require("./native_glyph")
	local splitBack = require("./split_back_demo")
	local panes = require("./split_panes")
	local hintPages = require("./hint_pages")({ sizes = SIZES, none = NONE, state = state, liveState = liveState })
	local strips = require("./strip_overflow")(NONE)

	return {
		native = native,
		catalog = catalog,

		NONE = NONE,
		DEFAULT = DEFAULT,
		ART = ART,
		LONG = LONG,
		VIRTUAL_DEMOS = VIRTUAL_DEMOS,
		ROWS = ROWS,
		EMPTY = EMPTY,
		axis = axis,
		state = state,
		liveState = liveState,
		cellState = cellState,
		logState = logState,
		changeState = changeState,
		items = items,
		fixed = fixed,
		merged = merged,
		plate = plate,
		wrapText = wrapText,
		stackDemo = stackDemo,
		menuItems = menuItems,
		trigger = trigger,
		presentedState = presentedState,
		sharedResourceState = sharedResourceState,
		reorderRows = reorderRows,
		deleteRows = deleteRows,
		transferState = transferState,
		rowDropState = rowDropState,
		emptyStatus = emptyStatus,
		fieldGroup = fieldGroup,
		renderSlider = renderSlider,
		SIZES = SIZES,
		CORNERS = CORNERS,
		FIELD_APPEARANCE = FIELD_APPEARANCE,
		DISABLED = DISABLED,
		ALIGN = ALIGN,
		DISTRIBUTE = DISTRIBUTE,
		GAP = GAP,
		nativeGlyph = nativeGlyph,
		splitBack = splitBack,
		panes = panes,
		hintPages = hintPages,
		strips = strips,
	}
end

export type Helpers = typeof(create({
	UDim2 = UDim2,
	Enum = Enum,
	Color3 = Color3,
	Vector2 = Vector2,
	ColorSequence = ColorSequence,
	ColorSequenceKeypoint = ColorSequenceKeypoint,
	Vector3 = Vector3,
	CFrame = CFrame,
	Instance = Instance,
	game = game,
	workspace = workspace,
	task = task,
}))
return create
