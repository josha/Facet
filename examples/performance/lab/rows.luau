--!strict

type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
type Use = <T>(ReadOnlyValue<T>) -> T
type Context = typeof(require("@repo/examples/performance/lab/workload_types").Context)
type Row = typeof(require("@repo/examples/performance/lab/workload_types").Row)
type FrameProps = typeof(require("@repo/tools/typecheck/aliases").FrameProps)
local rows = { VERSION = "native-perf-rows/2", ITEM_SIZE = 56, COMPACT_ITEM_SIZE = 152 }
function rows.estimate(ctx: { read viewport: { read w: number }? }): number
	return if ctx.viewport and ctx.viewport.w < 720 then rows.COMPACT_ITEM_SIZE else rows.ITEM_SIZE
end
function rows.build(ctx: Context, current: ReadOnlyValue<Row>, options: { full: boolean }?): GuiObject
	local Compose: ComposeModule, Host, UI, T = ctx.Facet.Compose, ctx.Host, ctx.UI, ctx.types
	local D2, E = T.UDim2, T.Enum
	local full = not options or options.full ~= false
	local item = current:peek()
	local models = ctx.rowModels or { values = {}, toggles = {} }
	ctx.rowModels = models
	models.values[item.id] = models.values[item.id] or Compose.cell(item.value or 0.5)
	models.toggles[item.id] = models.toggles[item.id] or Compose.cell(item.enabled == true)
	local checked, value = if full then models.toggles[item.id] else Compose.cell(false), models.values[item.id]
	local minimum = Compose.cell(if full then rows.estimate(ctx) else rows.ITEM_SIZE)
	local function source(use: Use): string?
		return use(current).imageKey
	end
	local function load(content: string, resolve: (string?) -> ()): (() -> ())?
		resolve(content)
		return nil
	end
	local children: FrameProps = {
		Size = function(use: Use)
			return D2.new(1, 0, 0, use(minimum))
		end,
		AutomaticSize = E.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Host.UIListLayout {
			FillDirection = E.FillDirection.Horizontal,
			VerticalAlignment = E.VerticalAlignment.Center,
			SortOrder = E.SortOrder.LayoutOrder,
			Wraps = true,
			Padding = T.UDim.new(0, 8),
		},
		if full
			then UI.AsyncImage {
				Name = "Portrait",
				LayoutOrder = 1,
				Size = D2.fromOffset(40, 40),
				BackgroundTransparency = 1,
				source = source,
				loader = if ctx.engine then load else nil,
			}
			else Host.ImageLabel {
				Name = "Portrait",
				LayoutOrder = 1,
				Size = D2.fromOffset(40, 40),
				BackgroundTransparency = 1,
				Image = function(use: Use): string
					return use(current).imageKey or ""
				end,
			},
		Host.Frame "Copy" {
			LayoutOrder = 2,
			Size = D2.fromOffset(0, 0),
			AutomaticSize = E.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Host.UISizeConstraint { MinSize = T.Vector2.new(120, 40) },
			Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill },
			Host.UIListLayout { SortOrder = E.SortOrder.LayoutOrder, Padding = T.UDim.new(0, 2) },
			UI.Text "Title" {
				TextSize = if full then nil else 16,
				LayoutOrder = 1,
				text = function(use: Use)
					return use(current).name
				end,
				Size = D2.new(1, 0, 0, 0),
				AutomaticSize = E.AutomaticSize.Y,
				textAlign = "start",
				TextTruncate = E.TextTruncate.AtEnd,
			},
			UI.Text "Detail" {
				TextSize = if full then nil else 13,
				LayoutOrder = 2,
				text = function(use: Use)
					return use(current).detail or "Lap 1"
				end,
				Size = D2.new(1, 0, 0, 0),
				AutomaticSize = E.AutomaticSize.Y,
				textAlign = "start",
				TextTruncate = E.TextTruncate.AtEnd,
			},
		},
		UI.Toggle "Ready" {
			LayoutOrder = 3,
			label = if full then "Ready" else "Favourite",
			value = checked,
		},
	}
	if full then
		local rate = UI.Stepper "Rate" {
			LayoutOrder = 4,
			label = "Rate",
			value = value,
			min = 0,
			max = 1,
			step = 0.05,
			format = function(next: number)
				return string.format("%d%%", math.floor(next * 100 + 0.5))
			end,
		}
		children[#children + 1] = rate
		local open = UI.Button "Open" {
			LayoutOrder = 5,
			label = "Open",
			onActivate = function()
				local onRowActivate = ctx.onRowActivate
				if onRowActivate then
					onRowActivate(current:peek())
				end
			end,
		}
		children[#children + 1] = open
	end
	local node = Host.Frame(children)
	if full then
		local connection = node:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			local width = node.AbsoluteSize.X
			if width > 0 then
				minimum:set(if width < 720 then rows.COMPACT_ITEM_SIZE else rows.ITEM_SIZE)
			end
		end)
		Compose.cleanup(function()
			connection:Disconnect()
		end)
	end
	return node
end
return rows
