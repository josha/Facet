--!strict
local fieldChrome = require("./field_chrome")
local Shared = require("./types")
local Nav = require("./navigation_types")
local InputProps = require("./input_props")
local ComposeTypes = require("../vendor/compose/src/core")
local Parts = require("./date_time_parts")
local readOptions = require("./date_time_options")
local createState = require("./date_time_state")
local createCalendar = require("./date_time_calendar")
local createPanel = require("./date_time_panel")
local createField = require("./date_time_field")

type Spec = InputProps.DateTimePickerProps
type Use = ComposeTypes.Use
type Deps = Parts.Deps

local KEYS = {
	"selection",
	"value",
	"onChange",
	"onCommit",
	"range",
	"onRangeChange",
	"onRangeCommit",
	"time",
	"minuteStep",
	"hourCycle",
	"min",
	"max",
	"isDateDisabled",
	"weekStart",
	"locale",
	"clock",
	"referenceDate",
	"presets",
	"draft",
	"style",
	"format",
	"placeholder",
	"isPresented",
	"onPresentedChange",
	"onDismiss",
	"enabled",
	"readOnly",
	"label",
	"requiredMark",
	"hint",
	"errorText",
	"controlSize",
	"appearance",
	"corners",
}

return function(ctx: Shared.Context, UI: Deps, surfaces: Nav.Surfaces): ()
	local Compose, runtime = ctx.Compose, ctx.runtime
	local chrome = fieldChrome(ctx)
	local parts = Parts.new(ctx)
	local gui = parts.gui

	local function build(spec: Spec): Frame
		local rootProps = ctx.props(spec, KEYS, { Name = "DateTimePicker" })
		local options = readOptions(ctx, chrome, spec)
		local state = createState(ctx, parts, spec, options)
		local calendar = createCalendar(ctx, UI, parts, options, state)
		local panelView = createPanel(ctx, UI, parts, spec, options, state, calendar)
		local overlay = options.overlay
		local landing = calendar.landing

		local chromeSpec: fieldChrome.Options = {
			label = spec.label,
			requiredMark = spec.requiredMark,
			hint = spec.hint,
			errorText = spec.errorText,
			controlSize = if overlay then spec.controlSize else nil,
			appearance = spec.appearance,
			corners = spec.corners,
		}
		local root: Frame
		local routeCell = Compose.cell(if overlay then "popover" else "inline")
		if not overlay then
			local panel = panelView(function(): string
				return "inline"
			end)
			root = chrome.wrap({
				control = "DateTimePicker",
				spec = chromeSpec,
				plate = panel,
				focus = function()
					local list = calendar.cells[1]
					if gui and list and list[landing()] then
						ctx.selection.set(list[landing()])
					end
				end,
				enabled = state.enabled,
				message = state.typedError,
				native = rootProps,
			})
			local size = ctx.observe.AbsoluteSize(root)
			Compose.watch(function(use: Use)
				state.room:set(use(size).X)
			end)
		else
			root = createField(
				ctx,
				UI,
				surfaces,
				parts,
				chrome,
				spec,
				options,
				state,
				calendar,
				panelView,
				chromeSpec,
				rootProps,
				routeCell
			)
		end
		runtime.decorate(root, {
			Attributes = {
				month = function(use: Use): string
					local m = use(state.viewMonth)
					return string.format("%04d-%02d", m.year, m.month)
				end,
				dual = state.dual,
				route = routeCell,
				presented = state.presented,
				text = state.valueText,
				typedError = state.typedError,
				diagnostics = function(use: Use): number
					return #use(state.diagnostics)
				end,
			},
		})
		root:AddTag("facet-date-time-picker")
		return root
	end

	UI.DateTimePicker = ctx.construct("DateTimePicker", build)
end
