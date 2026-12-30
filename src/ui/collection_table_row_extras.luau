--!strict
local ControlTypes = require("./control_types")
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local CollectionTypes = require("./collection_types")

local function disclosure<V, K>(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	spec: CollectionTypes.TableShape<V, K>,
	current: ComposeTypes.ReadOnlyValue<V>,
	placement: ComposeTypes.ReadOnlyValue<ComposeTypes.Placement>,
	key: ComposeTypes.ReadOnlyValue<K>,
	collapsed: ComposeTypes.ReadOnlyValue<{ [string]: boolean }>,
	truncated: ComposeTypes.ReadOnlyValue<{ [string]: boolean }>,
	textOf: (V, CollectionTypes.TableColumn<V, K>) -> string
): Instance
	local Compose = ctx.Compose
	local readColumns = ctx.read<<{ CollectionTypes.TableColumn<V, K> }>>
	local D2, E = ctx.types.UDim2, ctx.types.Enum
	local open = Compose.cell(false)
	local trigger = UI.Button "Details" {
		icon = "status.info",
		name = "Show details",
		appearance = "utility",
		Size = D2.new(0, 48, 1, 0),
		Position = D2.new(1, -48, 0, 0),
		AutomaticSize = E.AutomaticSize.None,
	}
	assert(trigger:IsA("GuiButton"))
	return UI.Popover {
		isPresented = open,
		onPresentedChange = function(value: boolean)
			open:set(value)
		end,
		trigger = trigger,
		content = function(): Instance
			return ctx.column({
				Compose.keyed({
					from = function(use: ComposeTypes.Use)
						local hidden, result = use(collapsed), {}
						for _, column in readColumns(spec.columns, use) do
							if hidden[column.id] or use(truncated)[column.id] then
								table.insert(result, column)
							end
						end
						return result
					end,
					key = function(column: CollectionTypes.TableColumn<V, K>)
						return column.id
					end,
					render = function(
						column: ComposeTypes.ReadOnlyValue<CollectionTypes.TableColumn<V, K>>,
						index: ComposeTypes.ReadOnlyValue<number>
					)
						return ctx.column({
							ctx.text({
								Text = function(use: ComposeTypes.Use)
									return tostring(use(column).label or use(column).id)
								end,
								AutomaticSize = E.AutomaticSize.XY,
							}),
							if column:peek().detailRender
								then (assert(column:peek().detailRender))(current, placement, key)
								else ctx.text({
									Name = "FullValue",
									TextWrapped = true,
									Size = D2.new(1, 0, 0, 0),
									AutomaticSize = E.AutomaticSize.Y,
									Text = function(use: ComposeTypes.Use)
										local value = use(column)
										return textOf(use(current), value)
									end,
								}),
						}, {
							Name = column:peek().id,
							LayoutOrder = index,
							Size = D2.new(1, 0, 0, 0),
							AutomaticSize = E.AutomaticSize.Y,
						})
					end,
				}),
			}, { Size = D2.new(1, 0, 0, 0), AutomaticSize = E.AutomaticSize.Y })
		end,
	}
end

local function reserveActions<K>(
	ctx: Types.Context,
	actionButton: GuiObject,
	key: ComposeTypes.ReadOnlyValue<K>,
	actionGutters: ComposeTypes.Value<{ [K]: number }>,
	unitScale: ComposeTypes.ReadOnlyValue<number>
): ()
	local Compose = ctx.Compose
	local visible = ctx.observe.Visible(actionButton)
	local size = ctx.observe.AbsoluteSize(actionButton)
	Compose.watch(function(use: ComposeTypes.Use)
		local width = if use(visible) then use(size).X / use(unitScale) else 0
		if actionGutters:peek()[key:peek()] ~= width then
			local gutters = table.clone(actionGutters:peek())
			gutters[key:peek()] = width
			actionGutters:set(gutters)
		end
	end)
	Compose.cleanup(function()
		local gutters = table.clone(actionGutters:peek())
		gutters[key:peek()] = nil
		actionGutters:set(gutters)
	end)
end

return { disclosure = disclosure, reserveActions = reserveActions }
