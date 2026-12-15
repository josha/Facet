--!strict
local Types = require("./types")
local Content = require("./content_types")
local Nav = require("./navigation_types")
local ThemeTypes = require("./theme_types")
local ComposeTypes = require("../vendor/compose/src/core")
local values = require("./content_values")
local ContentProps = require("./content_props")
local ControlTypes = require("./control_types")
local InputProps = require("./input_props")
local reducedMotion = require("./motion").reduced

type Snapshot = { steps: { Content.Step }, current: string?, index: { [string]: number } }

local STATES: { [string]: string } =
	{ complete = "Complete", current = "Current", upcoming = "Upcoming", error = "Error" }
local STEP_KEYS: { [string]: boolean } =
	{ id = true, label = true, description = true, state = true, navigable = true, enabled = true }

return function(ctx: Types.Context, UI: ControlTypes.Controls): ()
	local Host, Compose, read, runtime = ctx.Host, ctx.Compose, ctx.read, ctx.runtime
	local E, D2, V2, D = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2, ctx.types.UDim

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

	UI.StepIndicator = ctx.construct("StepIndicator", function(spec: ContentProps.StepIndicatorSpec): Frame
		local initialSteps, initialCurrent = read<<{ Content.Step }>>(spec.steps), read<<string?>>(spec.current)
		local refusal = problem(initialSteps, initialCurrent)
		if refusal then
			error(`Facet UI.StepIndicator: {refusal}`, 0)
		end
		assert(
			spec.sizing == nil or spec.sizing == "fill" or spec.sizing == "hug",
			"Facet UI.StepIndicator: sizing is fill or hug"
		)
		assert(
			spec.onSelect == nil or type(spec.onSelect) == "function",
			"Facet UI.StepIndicator: onSelect must be a function"
		)
		assert(
			spec.listLabel == nil or type(spec.listLabel) == "string",
			"Facet UI.StepIndicator: listLabel must be a string"
		)
		local sizing = spec.sizing or "fill"
		local onSelect = spec.onSelect
		local checks = values(ctx, "StepIndicator")
		if spec.controls then
			spec.controls.diagnostics = checks.list
		end
		local last: Snapshot
		local function snapshot(steps: { Content.Step }, current: string?): Snapshot
			local index: { [string]: number } = {}
			for position, step in steps do
				index[step.id] = position
			end
			return { steps = steps, current = if current and index[current] then current else nil, index = index }
		end
		last = snapshot(initialSteps, initialCurrent)
		local refused = false
		local model = Compose.formula(function(use: ComposeTypes.Use): Snapshot
			local steps, current = read<<{ Content.Step }>>(spec.steps, use), read<<string?>>(spec.current, use)
			local reason = problem(steps, current)
			if reason == nil then
				last, refused = snapshot(steps, current), false
			elseif not refused then
				refused = true
				checks.note(`Facet UI.StepIndicator: {reason}; the last legal snapshot stays`)
			end
			return last
		end)
		local enabled = function(use: ComposeTypes.Use?): boolean
			return read(spec.enabled, use) ~= false
		end
		local function permitted(step: Content.Step): boolean
			return onSelect ~= nil and step.navigable == true and step.enabled ~= false
		end
		local function stateOf(step: Content.Step, current: string?): string
			return step.state or (if step.id == current then "current" else "upcoming")
		end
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
		local function propose(id: string)
			local m = model:peek()
			local position = m.index[id]
			if onSelect == nil or not enabled() or position == nil or id == m.current then
				return
			end
			if permitted(m.steps[position]) then
				onSelect(id)
			end
		end
		local stepById = function(id: string, use: ComposeTypes.Use?): Content.Step?
			local m = ctx.readSource(model, use)
			local position = m.index[id]
			return if position then m.steps[position] else nil
		end
		local cueSize = function(use: ComposeTypes.Use?): number
			return (ctx.controlSize(spec.controlSize, "iconSize", use))
		end
		local function inset(side: "left" | "right" | "top" | "bottom", use: ComposeTypes.Use?): number
			local package = read<<ThemeTypes.ReadOnlyThemePackage?>>(ctx.config.theme, use)
			local skin = package and package.chrome and package.chrome.control
			local insets: ThemeTypes.Insets = if skin then skin.contentInsets or {} else {}
			local floor = if side == "left" or side == "right"
				then ctx.controlSize(spec.controlSize, "paddingX", use)
				else ctx.metric("space.xs", use)
			local value = if side == "left"
				then insets.left
				elseif side == "right" then insets.right
				elseif side == "top" then insets.top
				else insets.bottom
			return math.max(floor, value or 0)
		end
		local function padding(side: "left" | "right" | "top" | "bottom")
			return function(use: ComposeTypes.Use): UDim
				return D.new(0, inset(side, use))
			end
		end
		local measures: ComposeTypes.Value<{ [string]: { ComposeTypes.ReadOnlyValue<Vector2> } }> = Compose.cell({})
		local cells: { [string]: GuiObject } = {}
		local cellMeasures: ComposeTypes.Value<{ [string]: { ComposeTypes.ReadOnlyValue<Vector2> } }> = Compose.cell({})
		local function content(id: string): { Types.Child }
			local numberLabel = ctx.text({
				Name = "Number",
				Text = function(use: ComposeTypes.Use): string
					return tostring(ctx.readSource(model, use).index[id] or "")
				end,
				AnchorPoint = V2.new(0.5, 0.5),
				Position = D2.fromScale(0.5, 0.5),
				AutomaticSize = E.AutomaticSize.XY,
			})
			local numberUnit = ctx.layoutUnit(numberLabel)
			local numberBounds = ctx.layoutBounds(numberLabel, numberUnit)
			local numberSize = ctx.observeStyled.TextSize(numberLabel)
			local numberExtent = ctx.observe.AbsoluteSize(numberLabel)
			local cue = Host.Frame "Cue" {
				LayoutOrder = 1,
				BackgroundTransparency = 1,
				Size = function(use: ComposeTypes.Use)
					local bounds = use(numberBounds)
					use(numberSize)
					use(numberExtent)
					local line = tonumber(numberLabel:GetStyled("TextSize")) or 0
					local side = math.max(cueSize(use), math.ceil(math.max(bounds.X, bounds.Y, line)) + 8)
					return D2.fromOffset(side, side)
				end,
				Host.UIAspectRatioConstraint { AspectRatio = 1 },
				ctx.styled(
					Host.Frame "Circle" {
						BackgroundTransparency = 1,
						Size = D2.fromScale(1, 1),
						Visible = function(use: ComposeTypes.Use): boolean
							local step = stepById(id, use)
							local state = if step then stateOf(step, ctx.readSource(model, use).current) else "upcoming"
							return state ~= "complete" and state ~= "error"
						end,
						Host.UICorner { CornerRadius = ctx.round },
						Host.UIStroke { ApplyStrokeMode = E.ApplyStrokeMode.Border },
						numberLabel,
					},
					"step-circle"
				),
				ctx.icon("checkmark", {
					Name = "Check",
					Size = D2.fromScale(1, 1),
					Visible = function(use: ComposeTypes.Use): boolean
						local step = stepById(id, use)
						return step ~= nil and stateOf(step, ctx.readSource(model, use).current) == "complete"
					end,
				}),
				ctx.icon("status.error", {
					Name = "Error",
					Size = D2.fromScale(1, 1),
					Visible = function(use: ComposeTypes.Use): boolean
						local step = stepById(id, use)
						return step ~= nil and stateOf(step, ctx.readSource(model, use).current) == "error"
					end,
				}),
			}
			local label = ctx.text({
				Name = "Label",
				LayoutOrder = 1,
				Text = function(use: ComposeTypes.Use): string
					local step = stepById(id, use)
					return if step then step.label else ""
				end,
				TextTruncate = E.TextTruncate.AtEnd,
				AutomaticSize = E.AutomaticSize.XY,
			})
			local state = ctx.text({
				Name = "State",
				LayoutOrder = 2,
				Text = function(use: ComposeTypes.Use): string
					local step = stepById(id, use)
					return if step then STATES[stateOf(step, ctx.readSource(model, use).current)] else ""
				end,
				AutomaticSize = E.AutomaticSize.XY,
			})
			ctx.textRole(state, "caption")
			state:AddTag("facet-secondary")
			local description = ctx.text({
				Name = "Description",
				LayoutOrder = 3,
				Text = function(use: ComposeTypes.Use): string
					local step = stepById(id, use)
					return if step then step.description or "" else ""
				end,
				Visible = function(use: ComposeTypes.Use): boolean
					local step = stepById(id, use)
					return step ~= nil and step.description ~= nil
				end,
				AutomaticSize = E.AutomaticSize.XY,
			})
			ctx.textRole(description, "caption")
			description:AddTag("facet-secondary")
			local copy = ctx.column({ label, state, description }, { Name = "Copy", LayoutOrder = 2 })
			local measure = ctx.text({
				Name = "Measure",
				Visible = false,
				Text = function(use: ComposeTypes.Use): string
					local step = stepById(id, use)
					return if step then step.label else ""
				end,
				AutomaticSize = E.AutomaticSize.XY,
			})
			local next = table.clone(measures:peek())
			next[id] = {
				ctx.observe.TextBounds(measure),
				ctx.observe.TextBounds(state),
				ctx.observe.TextBounds(description),
			}
			measures:set(next)
			Compose.cleanup(function()
				local remaining = table.clone(measures:peek())
				remaining[id] = nil
				measures:set(remaining)
			end)
			return {
				Host.UIListLayout {
					FillDirection = E.FillDirection.Horizontal,
					SortOrder = E.SortOrder.LayoutOrder,
					VerticalAlignment = E.VerticalAlignment.Top,
					Padding = function(use: ComposeTypes.Use)
						return D.new(0, ctx.metric("space.s", use))
					end,
				},
				Host.UIPadding {
					PaddingLeft = padding("left"),
					PaddingRight = padding("right"),
					PaddingTop = padding("top"),
					PaddingBottom = padding("bottom"),
				},
				cue,
				copy,
				measure,
			}
		end
		local rowItems = Compose.keyed({
			from = function(use: ComposeTypes.Use): { Content.Step }
				return use(model).steps
			end,
			key = function(step: Content.Step): string
				return step.id .. (if permitted(step) then ":button" else ":plain")
			end,
			render = function(
				source: ComposeTypes.ReadOnlyValue<Content.Step>,
				index: ComposeTypes.ReadOnlyValue<number>
			)
				local step = source:peek()
				local id = step.id
				local node: GuiObject
				local layout = {
					Name = `Step-{id}`,
					LayoutOrder = index,
					Size = D2.fromScale(0, 0),
					AutomaticSize = if sizing == "fill" then E.AutomaticSize.Y else E.AutomaticSize.XY,
				}
				if permitted(step) then
					local props: InputProps.ButtonProps = {
						Name = layout.Name,
						LayoutOrder = layout.LayoutOrder,
						Size = layout.Size,
						AutomaticSize = layout.AutomaticSize,
						label = "",
						name = function(use: ComposeTypes.Use): string
							local live = stepById(id, use)
							return if live then live.label else id
						end,
						enabled = enabled,
						selected = false,
						onActivate = function()
							propose(id)
						end,
					}
					for _, child in content(id) do
						props[#props + 1] = child
					end
					local button = UI.Button(props)
					node = button
				else
					local props: Types.FrameProps = {
						Name = layout.Name,
						LayoutOrder = layout.LayoutOrder,
						Size = layout.Size,
						AutomaticSize = layout.AutomaticSize,
						BackgroundTransparency = 1,
						Attributes = {
							label = function(use: ComposeTypes.Use): string
								local live = stepById(id, use)
								return if live then live.label else id
							end,
						},
					}
					for _, child in content(id) do
						props[#props + 1] = child
					end
					node = Host.Frame(props)
					Compose.watch(function(use: ComposeTypes.Use)
						local live = stepById(id, use)
						if live and live.enabled == false or not enabled(use) then
							node:AddTag("facet-disabled")
						elseif node:HasTag("facet-disabled") then
							node:RemoveTag("facet-disabled")
						end
					end)
				end
				cells[id] = node
				local next = table.clone(cellMeasures:peek())
				next[id] = { ctx.observe.AbsolutePosition(node), ctx.observe.AbsoluteSize(node) }
				cellMeasures:set(next)
				Compose.cleanup(function()
					if rawequal(cells[id], node) then
						cells[id] = nil
					end
					local remaining = table.clone(cellMeasures:peek())
					remaining[id] = nil
					cellMeasures:set(remaining)
				end)
				return node
			end,
		})
		local stripBox = Compose.cell({ x = 0, width = 0 })
		local reduced = reducedMotion(ctx)
		local target = Compose.formula(function(use: ComposeTypes.Use): { x: number, width: number, shown: boolean }
			local m = use(model)
			local measured: { ComposeTypes.ReadOnlyValue<Vector2> }? = if m.current
				then use(cellMeasures)[m.current]
				else nil
			local box = use(stripBox)
			if measured == nil or box.width <= 0 then
				return { x = 0, width = 0, shown = false }
			end
			local at: Vector2, size: Vector2 = use(measured[1]), use(measured[2])
			return { x = (at.X - box.x) / box.width, width = size.X / box.width, shown = true }
		end)
		local indicatorSpring = ctx.motionSpring("control")
		local springX = runtime.spring(function(use: ComposeTypes.Use)
			return use(target).x
		end, { period = indicatorSpring.period, damping = indicatorSpring.damping })
		local springWidth = runtime.spring(function(use: ComposeTypes.Use)
			return use(target).width
		end, { period = indicatorSpring.period, damping = indicatorSpring.damping })
		local rowLayout = Host.UIListLayout {
			FillDirection = E.FillDirection.Horizontal,
			SortOrder = E.SortOrder.LayoutOrder,
			VerticalAlignment = E.VerticalAlignment.Top,
			ItemLineAlignment = E.ItemLineAlignment.Stretch,
			HorizontalFlex = if sizing == "fill" then E.UIFlexAlignment.Fill else E.UIFlexAlignment.None,
			Padding = function(use: ComposeTypes.Use)
				return D.new(0, ctx.metric("space.m", use))
			end,
		}
		local laidOut = ctx.observe.AbsoluteContentSize(rowLayout)
		local row = Host.Frame "Row" {
			BackgroundTransparency = 1,
			Size = D2.fromScale(1, 0),
			AutomaticSize = E.AutomaticSize.Y,
			rowLayout,
			Host.UIPadding {
				PaddingBottom = function(use: ComposeTypes.Use)
					return D.new(0, ctx.metric("space.xs", use) + 2)
				end,
			},
			rowItems,
		}
		local underline = ctx.styled(
			Host.Frame {
				Name = "Underline",
				BorderSizePixel = 0,
				AnchorPoint = V2.new(0, 1),
				ZIndex = 2,
				Visible = function(use: ComposeTypes.Use): boolean
					return use(target).shown
				end,
				Position = function(use: ComposeTypes.Use)
					local x = if reduced(use) then use(target).x else use(springX)
					return D2.new(x, 0, 1, 0)
				end,
				Size = function(use: ComposeTypes.Use)
					local width = if reduced(use) then use(target).width else use(springWidth)
					return D2.new(width, 0, 0, 2)
				end,
			},
			"selection-indicator"
		)
		local strip = Host.Frame "Strip" {
			BackgroundTransparency = 1,
			Size = D2.fromScale(1, 0),
			AutomaticSize = E.AutomaticSize.Y,
			row,
			underline,
		}
		local stripPosition, stripSize = ctx.observe.AbsolutePosition(strip), ctx.observe.AbsoluteSize(strip)
		local unit = ctx.layoutUnit(strip)
		Compose.watch(function(use: ComposeTypes.Use)
			stripBox:set({ x = use(stripPosition).X, width = use(stripSize).X })
		end)
		local root: Frame
		local offered = Compose.cell(0)
		local form = Compose.formula(function(use: ComposeTypes.Use): "row" | "summary"
			local m = use(model)
			local width = use(offered)
			if #m.steps == 0 or width <= 0 then
				return "row"
			end
			if sizing == "hug" then
				return if use(laidOut).X / use(unit) <= width then "row" else "summary"
			end
			local gap, inner = ctx.metric("space.m", use), ctx.metric("space.s", use)
			local sides = inset("left", use) + inset("right", use)
			local all = use(measures)
			local widest = 0
			for _, step in m.steps do
				local copyWidth = 0
				local cellBounds: { ComposeTypes.ReadOnlyValue<Vector2> } = all[step.id] or {}
				for _, bounds in ipairs(cellBounds) do
					copyWidth = math.max(copyWidth, use(bounds).X / use(unit))
				end
				local cell = cueSize(use) + inner + copyWidth + sides
				widest = math.max(widest, cell)
			end
			return if widest * #m.steps + gap * (#m.steps - 1) <= width then "row" else "summary"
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
		root = Host.Frame(ctx.props(spec, {
			"steps",
			"current",
			"onSelect",
			"sizing",
			"listLabel",
			"controlSize",
			"enabled",
			"controls",
		}, {
			Name = "StepIndicator",
			BackgroundTransparency = 1,
			Size = D2.fromScale(1, 0),
			AutomaticSize = E.AutomaticSize.Y,
			Attributes = {
				FacetCurrent = function(use: ComposeTypes.Use)
					return use(model).current
				end,
				FacetSummary = summary,
				FacetForm = form,
				FacetListOpen = listOpen,
			},
			strip,
			compact,
		}))
		runtime.decorate(strip, {
			Visible = function(use: ComposeTypes.Use): boolean
				return use(form) == "row"
			end,
		})
		runtime.decorate(compact, {
			Visible = function(use: ComposeTypes.Use): boolean
				return use(form) == "summary"
			end,
		})
		local size = ctx.layoutSize(root, unit)
		Compose.watch(function(use: ComposeTypes.Use)
			offered:set(use(size).X)
		end)
		return root
	end)
end
