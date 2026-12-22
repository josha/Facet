--!strict

type DatasetItem = typeof(require("@repo/tools/typecheck/aliases").DatasetItem)
type DatasetModule = typeof(require("./dataset"))
type SensoryBuilder = typeof(require("./sensory"))
type RowsModule = typeof(require("./rows"))
type CaptureModule = typeof(require("./capture"))
type WorkloadsModule = typeof(require("./workloads"))

type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type StringReadOnlyValue = typeof(require("@repo/tools/typecheck/aliases").StringReadOnlyValue)
type FrameProps = typeof(require("@repo/tools/typecheck/aliases").FrameProps)
type NumberMapCell = typeof(require("@repo/tools/typecheck/aliases").NumberMapCell)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type StringPickerOption = typeof(require("@repo/tools/typecheck/aliases").StringPickerOption)
type NumberPickerOption = typeof(require("@repo/tools/typecheck/aliases").NumberPickerOption)
type CollectionBuilder = typeof(require("@repo/tools/typecheck/aliases").CollectionBuilder)
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
type Use = <T>(ReadOnlyValue<T>) -> T
type MountItem = { id: string, workload: string, count: number }
type QueueEntry = { id: string, rows: number }
type Context = typeof(require("@repo/examples/performance/lab/workload_types").Context)
type Workload = typeof(require("@repo/examples/performance/lab/workload_types").Workload)
export type CaptureRow = typeof(require("@repo/examples/performance/lab/workload_types").CaptureRow)
export type Probe = typeof(require("@repo/examples/performance/lab/workload_types").Probe)
type CollectionStatusCell = typeof(require("@repo/tools/typecheck/aliases").CollectionStatusCell)
type LabContext = typeof(require("@repo/examples/performance/lab/workload_types").LabContext)
type CollectionStatus = typeof(require("@repo/tools/typecheck/aliases").CollectionStatus)
local lab = {}
lab.VERSION = "native-performance-lab/1"
lab.WORKLOADS = {
	{ id = "idle-baseline", label = "Idle baseline", scene = "hud-binding-storm" },
	{ id = "mount-ramp", label = "Mount ramp", scene = "screen-lifecycle-churn" },
	{ id = "dense-scroll", label = "Dense scrolling", scene = "lab-dense-scroll" },
	{ id = "dense-scroll-native", label = "Native fully mounted list", scene = "lab-dense-scroll" },
	{ id = "collection-churn", label = "Collection churn", scene = "lab-collection-churn" },
	{ id = "layout-style-churn", label = "Layout and style churn", scene = "stylesheet-state-churn" },
	{ id = "resize-relayout", label = "Resize and relayout", scene = "lab-dense-scroll" },
	{ id = "large-text-overflow", label = "Large text and locale", scene = "locale-textsize-change" },
	{ id = "async-image-churn", label = "Async image churn", scene = "async-image-grid" },
	{ id = "motion-flight", label = "Motion flight", scene = "dense-motion" },
	{ id = "sensory-cascade", label = "Native feedback requests", scene = "stylesheet-state-churn" },
	{ id = "variable-extents", label = "Variable row extents", scene = "lab-dense-scroll" },
	{ id = "table-unified", label = "Table", scene = "collection-mutation" },
	{ id = "arrange-shapes", label = "Native layout shapes", scene = "dense-hud" },
	{ id = "edit-locality", label = "Text editing locality", scene = "control-motion" },
	{ id = "host-move", label = "Host movement", scene = "lab-dense-scroll" },
	{ id = "lifecycle-soak", label = "Lifecycle soak", scene = "screen-lifecycle-churn" },
	{ id = "adaptive-navigation", label = "Adaptive navigation", scene = "adaptive-navigation-images" },
	{ id = "transient-surfaces", label = "Transient surfaces", scene = "alert-present-dismiss" },
}

type Modules = {
	sensory: SensoryBuilder,
	dataset: DatasetModule,
	rows: RowsModule,
	capture: CaptureModule,
	workloads: WorkloadsModule,
}
function lab.build(ctx: LabContext, modules: Modules)
	local Compose: ComposeModule, Host, UI, T = ctx.Facet.Compose, ctx.Host, ctx.UI, ctx.types
	local selected, playing, rowCount = Compose.cell("dense-scroll"), Compose.cell(false), Compose.cell(2000)
	local captures, readout = {}, Compose.cell("Ready")
	local active: Workload? = nil
	local sequence = Compose.cell(0)
	local byId: { [string]: { id: string, label: string, scene: string } } = {}
	local choices: { StringPickerOption } = {}
	for _, entry in lab.WORKLOADS do
		byId[entry.id] = entry
		table.insert(choices, { value = entry.id, label = entry.label })
	end
	local samples, frameSamples, elapsed, iterations = {}, {}, 0, 0
	local queue: { QueueEntry } = {}
	local clean, cleanSamples = Compose.cell(false), false
	local function resetSamples()
		samples, frameSamples, elapsed, iterations = {}, {}, 0, 0
		cleanSamples = clean:peek()
	end
	local function reset()
		resetSamples()
		sequence:update(function(value)
			return value + 1
		end)
	end
	local function sample(dt: number)
		if not active or selected:peek() == "idle-baseline" or active.ready == false then
			return
		end
		if not clean:peek() then
			cleanSamples = false
		end
		local before = os.clock()
		active.step()
		table.insert(samples, (os.clock() - before) * 1000)
		table.insert(frameSamples, dt * 1000)
		if #samples > 1500 then
			table.remove(samples, 1)
			table.remove(frameSamples, 1)
		end
		elapsed += dt
		iterations += 1
		if iterations % 15 == 0 then
			local ordered = table.clone(samples)
			table.sort(ordered)
			readout:set(
				`{iterations} iterations · p50 {string.format("%.3f", ordered[math.ceil(#ordered * 0.5)])} ms · p95 {string.format(
					"%.3f",
					ordered[math.ceil(#ordered * 0.95)]
				)} ms`
			)
		end
	end
	local function capture(): CaptureRow
		local row = (table.clone(ctx.captureFacts()) :: unknown) :: CaptureRow
		row.schema = modules.capture.SCHEMA
		row.frameworkVersion = ctx.Facet.VERSION
		row.scenarioVersion = lab.VERSION
		row.datasetVersion = modules.dataset.VERSION
		row.rowVersion = modules.rows.VERSION
		row.scenario = selected:peek()
		row.rows, row.seed, row.content = rowCount:peek(), 1, "normal"
		row.implementation = if selected:peek() == "dense-scroll-native" then "native-all" else "compose-native"
		local themeName = ctx.themeName
		row.theme, row.resourceState = if themeName then themeName:peek() else "facet-neutral", "mixed"
		row.datasetDigest = modules.dataset.digest(modules.dataset.build({ count = row.rows, seed = 1 }))
		row.repeat_, row.warmupFrames, row.captureFrames = #captures + 1, 0, #frameSamples
		row.cleanCapture, row.profilerScopes = cleanSamples and #frameSamples > 0, false
		row.frame = {
			measured = #frameSamples > 0,
			samplesMs = table.clone(frameSamples),
			instrument = "Heartbeat intervals; not CPU or render work",
		}
		row.counters = {
			iterations = iterations,
			elapsedSeconds = elapsed,
			feedback = if active then active.counters else nil,
			preferredTextSize = row.preferredTextSize,
		}
		row.scopes = { measured = true, controlStepMs = table.clone(samples) }
		local problems = modules.capture.problems(row)
		assert(#problems == 0, table.concat(problems, "; "))
		table.insert(captures, row)
		local emitCapture = ctx.emitCapture
		if emitCapture then
			emitCapture(row)
		end
		readout:set(`Captured {#captures} · JSON written to the output`)
		return row
	end
	local function stop()
		playing:set(false)
		table.clear(queue)
	end
	local function sweep()
		stop()
		for _, entry in lab.WORKLOADS do
			table.insert(queue, { id = entry.id, rows = rowCount:peek() })
		end
		playing:set(true)
	end
	local function ramp()
		stop()
		for _, count in modules.dataset.RAMP_STEPS do
			table.insert(queue, { id = "mount-ramp", rows = count })
		end
		playing:set(true)
	end
	local function idle()
		stop()
		selected:set("idle-baseline")
		reset()
	end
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
	local mount = Host.Frame "Workload" {
		Size = T.UDim2.new(1, 0, 0, 0),
		LayoutOrder = 3,
		Host.UIFlexItem { FlexMode = T.Enum.UIFlexMode.Fill },
		BackgroundTransparency = 1,
		Compose.keyed({
			from = function(use: Use): { MountItem }
				return { { id = `{use(selected)}:{use(sequence)}`, workload = use(selected), count = use(rowCount) } }
			end,
			key = function(item: MountItem): string
				return item.id
			end,
			render = function(current: ReadOnlyValue<MountItem>): GuiObject
				local item = current:peek()
				local data = modules.dataset.build({ count = item.count, seed = 1 })
				local context: Context = {
					Facet = ctx.Facet,
					runtime = ctx.runtime,
					Host = Host,
					UI = UI,
					types = T,
					viewport = ctx.viewport,
					engine = ctx.engine,
					target = ctx.target,
					rowCount = item.count,
					rowBuilder = modules.rows.build,
					rowSize = modules.rows.estimate(ctx),
				}
				local workload: Workload = (
					modules.workloads.create(context, byId[item.workload].scene, modules.dataset) :: unknown
				) :: Workload
				local node
				if item.workload == "sensory-cascade" then
					workload = (modules.sensory(context) :: unknown) :: Workload
					node = workload.build()
				elseif item.workload == "dense-scroll-native" or item.workload == "mount-ramp" then
					local progressive = item.workload == "dense-scroll-native" and ctx.heartbeat ~= nil
					local rows = Compose.cell((if progressive then {} else data) :: { DatasetItem })
					local function fullList()
						return Host.ScrollingFrame {
							Size = T.UDim2.fromScale(1, 1),
							AutomaticCanvasSize = T.Enum.AutomaticSize.Y,
							Host.UIListLayout { Padding = T.UDim.new(0, 4) },
							workload.disclosure(),
							Compose.keyed({
								from = rows,
								key = function(row: DatasetItem): string
									return row.id
								end,
								render = function(row: ReadOnlyValue<DatasetItem>): GuiObject
									return modules.rows.build(context, row)
								end,
							}),
						}
					end
					if item.workload == "mount-ramp" then
						local container = Host.Frame { Size = T.UDim2.fromScale(1, 1) }
						node = container
						workload.step = function()
							local stop = ctx.runtime.mount(fullList, container)
							stop()
						end
					else
						local list = fullList()
						node = list
						workload.step = function()
							list.CanvasPosition += T.Vector2.new(0, 61)
						end
						if progressive then
							workload.ready = false
							local filling: RBXScriptConnection? = nil
							filling = ctx.heartbeat:Connect(function()
								local current = rows:peek()
								local nextRows = table.clone(current)
								for index = #current + 1, math.min(#data, #current + 100) do
									table.insert(nextRows, data[index])
								end
								rows:set(nextRows)
								if #nextRows >= #data then
									workload.ready = true
									assert(filling):Disconnect()
								end
							end)
							Compose.cleanup(function()
								assert(filling):Disconnect()
							end)
						end
					end
				elseif item.workload == "variable-extents" or item.workload == "edit-locality" then
					local extents: NumberMapCell = Compose.cell({})
					local values: { [string]: StringCell } = {}
					local rows = Compose.cell(data)
					for _, row in data do
						values[row.id] = Compose.cell(row.name)
					end
					local initialStatus: CollectionStatus = {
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
					}
					local status = Compose.cell(initialStatus)
					local buildList: CollectionBuilder = UI.VirtualList
					local list = buildList<<DatasetItem, string>> {
						from = rows,
						key = function(row: DatasetItem): string
							return row.id
						end,
						itemSize = 56,
						measured = extents,
						status = status,
						render = function(current: ReadOnlyValue<DatasetItem>): GuiObject
							if item.workload == "edit-locality" then
								return UI.TextInput {
									value = function(use: Use): string
										return use(values[use(current).id])
									end,
									onChange = function(next)
										values[current:peek().id]:set(next)
									end,
									Size = T.UDim2.new(1, 0, 0, 56),
								}
							end
							return Host.Frame {
								Size = function(use: Use)
									return T.UDim2.new(1, 0, 0, use(extents)[use(current).id] or 56)
								end,
								modules.rows.build(context, current),
							}
						end,
						Size = T.UDim2.fromScale(1, 1),
						if item.workload == "variable-extents" then workload.disclosure() else nil,
					}
					local engine = ctx.engine :: { environment: { poke: (Instance, string, unknown) -> () } }?
					if engine then
						engine.environment.poke(list, "AbsoluteWindowSize", T.Vector2.new(800, 400))
					end
					node = list
					workload.list, workload.status, workload.extents, workload.values = list, status, extents, values
					workload.step = function()
						workload.n = (workload.n or 0) + 1
						local at = math.clamp(status:peek().first or 1, 1, #data)
						if item.workload == "edit-locality" then
							values[data[at].id]:set(`Edited {assert(workload.n)}`)
						else
							local changed = table.clone(extents:peek())
							changed[data[at].id] = if assert(workload.n) % 2 == 0 then 56 else 112
							extents:set(changed)
							list.CanvasPosition += T.Vector2.new(0, 61)
						end
					end
				elseif item.workload == "arrange-shapes" then
					local children: FrameProps = { Host.UIGridLayout { CellSize = T.UDim2.new(0.5, -4, 0.5, -4) } }
					for shape = 1, 4 do
						local properties: FrameProps = {
							Host.UIListLayout {
								FillDirection = if shape % 2 == 0
									then T.Enum.FillDirection.Horizontal
									else T.Enum.FillDirection.Vertical,
								Wraps = shape > 2,
							},
						}
						for index = 1, math.min(item.count, 1000) do
							properties[#properties + 1] =
								UI.Text { text = `Row {index}`, Size = T.UDim2.fromOffset(60, 24) }
						end
						children[#children + 1] = Host.Frame(properties)
					end
					children.Size = T.UDim2.fromScale(1, 1)
					local grid = Host.Frame(children)
					node = grid
					workload.step = function()
						workload.n = (workload.n or 0) + 1
						grid.Size = T.UDim2.new(1, if assert(workload.n) % 2 == 0 then 0 else -100, 1, 0)
					end
				else
					local built = workload.build()
					node = built
					if item.workload == "host-move" then
						workload.step = function()
							workload.n = (workload.n or 0) + 1
							built.Position = T.UDim2.fromOffset(assert(workload.n) % 40, assert(workload.n) % 20)
						end
					elseif item.workload == "resize-relayout" then
						workload.step = function()
							workload.n = (workload.n or 0) + 1
							built.Size = T.UDim2.new(1, if assert(workload.n) % 2 == 0 then 0 else -180, 1, 0)
						end
					end
				end
				active = workload
				Compose.cleanup(function()
					if active == workload then
						active = nil
					end
				end)
				return node
			end,
		}),
	}
	local publish = ctx.probe
	if publish then
		local probe: Probe = {
			select = function(id, count)
				assert(byId[id], "Unknown workload")
				stop()
				selected:set(id)
				if count then
					rowCount:set(math.clamp(count, 1, modules.dataset.MAX_ROWS))
				end
				reset()
			end,
			step = sample,
			run = function()
				playing:set(true)
			end,
			stop = stop,
			reset = idle,
			capture = capture,
			clean = function(value)
				clean:set(value == true)
				resetSamples()
			end,
			theme = function(name)
				local setTheme = ctx.setTheme
				assert(setTheme, "this place has no theme packages")
				setTheme(name)
				resetSamples()
			end,
			sweep = sweep,
			ramp = ramp,
			state = function()
				return {
					selected = selected:peek(),
					playing = playing:peek(),
					rows = rowCount:peek(),
					iterations = iterations,
					queued = #queue,
					captures = #captures,
					active = active,
					ready = active ~= nil and active.ready ~= false,
				}
			end,
		}
		publish(probe)
	end
	local connection = ctx.heartbeat:Connect(function(dt)
		if playing:peek() then
			if #queue > 0 then
				local entry = table.remove(queue, 1)
				selected:set(assert(entry).id)
				rowCount:set(assert(entry).rows)
				reset()
				local ok, err = pcall(function(): boolean
					sample(dt)
					return true
				end)
				if ok then
					capture()
				else
					readout:set(tostring(err))
				end
				if #queue == 0 then
					playing:set(false)
				end
			else
				sample(dt)
			end
		end
	end)
	Compose.cleanup(function()
		connection:Disconnect()
	end)
	local root = Host.Frame "PerformanceLab" {
		Size = T.UDim2.fromScale(1, 1),
		Host.UIPadding {
			PaddingTop = T.UDim.new(0, 8),
			PaddingBottom = T.UDim.new(0, 8),
			PaddingLeft = T.UDim.new(0, 8),
			PaddingRight = T.UDim.new(0, 8),
		},
		Host.UIListLayout { SortOrder = T.Enum.SortOrder.LayoutOrder, Padding = T.UDim.new(0, 8) },
		toolbar,
		UI.Text {
			text = readout,
			LayoutOrder = 2,
			Size = T.UDim2.new(1, 0, 0, 40),
			TextWrapped = true,
			Visible = function(use: Use)
				return not use(clean)
			end,
		},
		mount,
	}
	root:AddTag("facet-surface")
	return root
end
return lab
