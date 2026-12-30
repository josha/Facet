--!strict
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type StringPickerOption = typeof(require("@repo/tools/typecheck/aliases").StringPickerOption)
type NumberPickerOption = typeof(require("@repo/tools/typecheck/aliases").NumberPickerOption)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Use = <T>(ReadOnlyValue<T>) -> T
type Workload = typeof(require("@repo/examples/performance/lab/workload_types").Workload)
export type CaptureRow = typeof(require("@repo/examples/performance/lab/workload_types").CaptureRow)
type LabContext = typeof(require("@repo/examples/performance/lab/workload_types").LabContext)

return function(
	ctx: LabContext,
	selected: StringCell,
	playing: BooleanCell,
	rowCount: NumberCell,
	clean: BooleanCell,
	choices: { StringPickerOption },
	reset: () -> (),
	sample: (number) -> (),
	idle: (InputObject?, number?) -> (),
	sweep: (InputObject?, number?) -> (),
	ramp: (InputObject?, number?) -> (),
	stop: (InputObject?, number?) -> (),
	capture: () -> CaptureRow
)
	local Host, UI, T = ctx.Host, ctx.UI, ctx.types
	local rowChoices: { NumberPickerOption } = {
		{ value = 100, label = "100 rows" },
		{ value = 500, label = "500 rows" },
		{ value = 2000, label = "2000 rows" },
		{ value = 10000, label = "10000 rows" },
		{ value = 40000, label = "40000 rows" },
	}
	local toolbar = Host.Frame "Toolbar" {
		LayoutOrder = 1,
		Visible = function(use: Use)
			return not use(clean)
		end,
		Size = T.UDim2.new(1, 0, 0, 0),
		AutomaticSize = T.Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Host.UIListLayout { FillDirection = T.Enum.FillDirection.Horizontal, Padding = T.UDim.new(0, 8), Wraps = true },
		UI.Picker {
			label = "Workload",
			Size = T.UDim2.fromOffset(210, 40),
			selected = selected,
			options = choices,
			style = "menu",
			onChange = function(value)
				selected:set(value)
				reset()
			end,
		},
		UI.Picker {
			label = "Rows",
			Size = T.UDim2.fromOffset(130, 40),
			selected = rowCount,
			options = rowChoices,
			style = "menu",
			onChange = function(value)
				rowCount:set(value)
				reset()
			end,
		},
		UI.Button {
			Size = T.UDim2.fromOffset(70, 40),
			label = function(use: Use)
				return if use(playing) then "Pause" else "Run"
			end,
			onActivate = function()
				playing:set(not playing:peek())
			end,
		},
		UI.Button {
			label = "Step",
			Size = T.UDim2.fromOffset(70, 40),
			onActivate = function()
				sample(1 / 60)
			end,
		},
		UI.Button { label = "Reset", Size = T.UDim2.fromOffset(80, 40), onActivate = idle },
		UI.Button { label = "Run all", Size = T.UDim2.fromOffset(80, 40), onActivate = sweep },
		UI.Button { label = "Ramp", Size = T.UDim2.fromOffset(80, 40), onActivate = ramp },
		UI.Button { label = "Stop", Size = T.UDim2.fromOffset(80, 40), onActivate = stop },
		UI.Button {
			label = "Capture",
			Size = T.UDim2.fromOffset(80, 40),
			onActivate = function()
				capture()
			end,
		},
	}
	return toolbar
end
