--!strict
local Facet = require("../src")
type FrameProps = typeof(require("@repo/tools/typecheck/aliases").FrameProps)

type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type OrderedControls = typeof(require("@repo/tools/typecheck/aliases").OrderedControls)
type ReadOnlyValue<T> = Facet.ReadOnlyValue<T>
type Use = <T>(ReadOnlyValue<T>) -> T
local nodes = require("../tests/lib/nodes")
local Compose: ComposeModule = Facet.Compose
local nativeApp = require("./native_app")
type BenchRow = { id: string, name: string }
type BenchSort = { column: string, direction: "ascending" | "descending" }

return function(add: (
	string,
	() -> { read run: () -> (), read dispose: () -> () },
	{ requirement: string?, samples: number?, warmup: number? }?
) -> ())
	local function rampTree(Host: RobloxHost, depth: number, index: number): GuiObject
		if depth == 0 then
			return Host.TextLabel { Name = `T{index}`, Text = "leaf" }
		end
		local children: FrameProps = { Name = `V{index}`, Host.UIListLayout {} }
		for child = 1, 3 do
			children[child + 1] = rampTree(Host, depth - 1, child)
		end
		return Host.Frame(children)
	end
	local function rampSetup(): nativeApp.State
		return nativeApp()
	end
	for _, inherited in { false, true } do
		add(if inherited then "mount-ramp-inherited" else "mount-ramp", function()
			local state = rampSetup()
			return {
				dispose = state.dispose,
				run = function()
					local stop = state.runtime.mount(function(): ScreenGui
						local color = if inherited
							then state.types.Color3.fromRGB(119, 190, 255)
							else state.types.Color3.new(1, 1, 1)
						local group: CanvasGroup = state.Host.CanvasGroup {
							Interactable = not inherited,
							GroupColor3 = color,
							rampTree(state.Host, 7, 1),
						}
						return state.Host.ScreenGui { group }
					end, state.target)
					stop()
					state.frame()
					assert(#state.target:GetChildren() == 0, "mount ramp leaked a screen")
				end,
			}
		end, { samples = 60, warmup = 5 })
	end

	local function tableState(resizing: boolean)
		local world = nativeApp({ viewport = { w = 800, h = 600 } })
		local items: { BenchRow } = {}
		for index = 1, 8 do
			items[index] = { id = `r{index}`, name = `Racer {index}` }
		end
		local none: { [string]: boolean } = {}
		local initialWidths: { [string]: number } = { name = 600, n = 48 }
		local rows, selected, widths = Compose.cell(items), Compose.cell(none), Compose.cell(initialWidths)
		local mounted: Frame? = nil
		world.runtime.mount(function()
			local columns: { Facet.TableColumn<BenchRow, string> } = {
				{
					id = "name",
					label = "Racer",
					minWidth = 80,
					resizable = true,
					render = function(current: ReadOnlyValue<BenchRow>): GuiObject
						return world.Host.TextLabel {
							TextSize = 14,
							Text = function(use: Use)
								return use(current).name
							end,
						}
					end,
				},
				{
					id = "n",
					label = "N",
					width = 48,
					render = function(current: ReadOnlyValue<BenchRow>): GuiObject
						return world.Host.TextLabel {
							TextSize = 14,
							Text = function(use: Use)
								return use(current).name
							end,
						}
					end,
				},
			}
			local spec: Facet.KeyedTableSpec<BenchRow, string> = {
				from = rows,
				key = function(item: BenchRow): string
					return item.id
				end,
				columns = columns,
				itemSize = 40,
				header = resizing == true,
				selectionMode = if resizing then "none" else "multiple",
				selection = selected,
				widths = widths,
			}
			local tableNode = world.UI.Table(spec)
			mounted = tableNode
			return world.Host.ScreenGui { tableNode }
		end, world.target)
		local tableNode = assert(mounted)
		world.engine.environment.poke(tableNode, "AbsoluteSize", world.types.Vector2.new(800, 600))
		for _, child in tableNode:GetChildren() do
			if child.Name == "Body" then
				world.engine.environment.poke(child, "AbsoluteWindowSize", world.types.Vector2.new(800, 600))
			end
		end
		world.frame()
		return {
			rows = rows,
			selected = selected,
			widths = widths,
			tableNode = tableNode,
			n = if resizing then 0 else 8,
			engine = world.engine,
			types = world.types,
			frame = world.frame,
			dispose = world.dispose,
		}
	end
	add("table-mutation", function()
		local state = tableState(false)
		return {
			dispose = state.dispose,
			run = function()
				state.n += 1
				local current: { BenchRow } = state.rows:peek()
				local items = table.clone(current)
				local key = `r{state.n}`
				items[((state.n - 1) % 8) + 1] = { id = key, name = `Racer {state.n}` }
				state.rows:set(items)
				state.selected:update(function(previous)
					local next = table.clone(previous)
					next[key] = if next[key] then nil else true
					return next
				end)
				state.frame()
			end,
		}
	end)

	local function sortableTable()
		local world = nativeApp()
		local items: { BenchRow } = {}
		for index = 1, 512 do
			items[index] = { id = `r{index}`, name = string.format("Racer %04d", index) }
		end
		local initialSort: BenchSort? = nil
		local sort: Facet.Value<BenchSort?> = Compose.cell(initialSort)
		local rows = Compose.cell(items)
		local controls: OrderedControls = {}
		local label: TextLabel? = nil
		local Host = world.Host
		world.runtime.mount(function()
			local columns: { Facet.TableColumn<BenchRow, string> } = {
				{
					id = "name",
					value = function(item: BenchRow): string
						return string.lower(item.name)
					end,
					render = function(current: ReadOnlyValue<BenchRow>): GuiObject
						local node = Host.TextLabel {
							Text = function(use: Use): string
								return use(current).name
							end,
						}
						if current:peek().id == "r1" then
							label = node
						end
						return node
					end,
				},
			}
			local spec: Facet.KeyedTableSpec<BenchRow, string> = {
				Name = "BenchTable",
				from = rows,
				key = function(item: BenchRow): string
					return item.id
				end,
				columns = columns,
				itemSize = 40,
				sort = sort,
				controls = controls,
			}
			return world.UI.Table(spec)
		end, world.target)
		local tableNode = assert(world.target:FindFirstChild("BenchTable"))
		world.engine.environment.poke(
			assert(tableNode:FindFirstChild("Body")),
			"AbsoluteWindowSize",
			world.types.Vector2.new(800, 160)
		)
		world.frame()
		return {
			rows = rows,
			sort = sort,
			controls = controls,
			label = assert(label),
			n = 0,
			frame = world.frame,
			dispose = world.dispose,
		}
	end

	add("table-sort-values", function()
		local state = sortableTable()
		return {
			dispose = state.dispose,
			run = function()
				state.n += 1
				local descending = state.n % 2 == 0
				state.sort:set({ column = "name", direction = if descending then "descending" else "ascending" })
				state.frame()
				assert(
					assert(state.controls.indexOfKey)("r1") == (if descending then 512 else 1),
					"table sort lost its row order"
				)
			end,
		}
	end, { requirement = "UI-RUNTIME-002", samples = 500, warmup = 50 })

	add("table-source-refresh", function()
		local state = sortableTable()
		return {
			dispose = state.dispose,
			run = function()
				state.n += 1
				local current: { BenchRow } = state.rows:peek()
				local rows = table.clone(current)
				local name = `Racer {state.n}`
				rows[1] = { id = "r1", name = name }
				state.rows:set(rows)
				state.frame()
				assert(
					state.label.Text == name and assert(state.controls.indexOfKey)("r1") == 1,
					"table refresh lost its updated row"
				)
			end,
		}
	end, { requirement = "UI-RUNTIME-002", samples = 500, warmup = 50 })

	local function dragDetector(node: Instance): UIDragDetector?
		for _, child in node:GetChildren() do
			if child:IsA("UIDragDetector") then
				return child
			end
			local found = dragDetector(child)
			if found then
				return found
			end
		end
		return nil
	end
	add("table-resize-drag", function()
		local world = tableState(true)
		local drag = assert(dragDetector(world.tableNode), "Table resize detector is missing")
		local header = assert(assert(drag.Parent).Parent)
		world.engine.environment.poke(header, "AbsoluteSize", world.types.Vector2.new(600, 40))
		local state = {
			drag = drag,
			header = header,
			widths = world.widths,
			n = world.n,
			engine = world.engine,
			types = world.types,
			frame = world.frame,
			dispose = world.dispose,
		}
		return {
			dispose = state.dispose,
			run = function()
				state.n += 1
				local direction = if state.n % 2 == 0 then 1 else -1
				local initialWidth = state.widths:peek().name
				state.engine.environment.poke(state.header, "AbsoluteSize", state.types.Vector2.new(initialWidth, 40))
				nodes.fire(state.drag.DragStart, state.types.Vector2.new(600, 10))
				for index = 1, 8 do
					nodes.fire(state.drag.DragContinue, state.types.Vector2.new(600 + direction * index * 5, 10))
					state.frame()
				end
				nodes.fire(state.drag.DragEnd, state.types.Vector2.new(600 + direction * 40, 10))
				assert(
					state.widths:peek().name == initialWidth + direction * 40,
					"resize workload did not update its column"
				)
				state.frame()
			end,
		}
	end)
end
