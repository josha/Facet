--!strict
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type AlertAction = typeof(require("@repo/tools/typecheck/aliases").AlertAction)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Value<T> = typeof(require("@repo/examples/types").Value<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type FrameProps = typeof(require("@repo/tools/typecheck/aliases").FrameProps)
type ExampleContext = typeof(require("@repo/examples/types").Context)
local copy = require("./hud_copy")
local ORDER = { "Strip", "Rounds", "Tasks", "Health", "Feed", "Clock", "Rail", "Readout", "Actions", "Weapon", "Radio" }

return function(ctx: ExampleContext, formsByRegion: { [string]: { string } })
	local Host, UI, Compose: ComposeModule, Facet = ctx.Host, ctx.UI, ctx.Compose, ctx.Facet
	local D, D2, V2, E = ctx.types.UDim, ctx.types.UDim2, ctx.types.Vector2, ctx.types.Enum
	local health, roundLeft, seconds = Compose.cell(0.84), Compose.cell(0.62), Compose.cell(134)
	local tasks = { Compose.cell(0.2), Compose.cell(0.4), Compose.cell(0.6) }
	local urlBar, ride, overflow, reportOpen =
		Compose.cell(false), Compose.cell(true), Compose.cell(false), Compose.cell(false)
	local noNotice: string? = nil
	local notice: Value<string?> = Compose.cell(noNotice)
	local selectedWeapon = Compose.cell(1)
	local reportActions: { AlertAction } = {
		{ id = "close", label = "Done", role = "cancel" },
	}
	local chosen: { [string]: Value<number> } = {}
	for _, id in ORDER do
		chosen[id] = Compose.cell(1)
	end
	local forms = Compose.formula(function(use: Use)
		local named = {}
		for _, id in ORDER do
			local index = use(chosen[id])
			named[id] = if index == 0 then "hidden" else formsByRegion[id][index] or "reveal"
		end
		return named
	end)
	local unshown = Compose.formula(function(use: Use)
		local result: { string } = {}
		for _, id in ORDER do
			if use(chosen[id]) ~= 1 and id ~= "Rounds" then
				table.insert(result, id)
			end
		end
		return result
	end)
	local short = Compose.formula(function(use: Use)
		local viewport = if ctx.viewport then use(ctx.viewport) else nil
		return viewport ~= nil and viewport.height < 480
	end)
	local function row(
		name: string,
		children: { GuiObject },
		gap: number?,
		vertical: boolean?,
		align: Enum.HorizontalAlignment?
	): Frame
		local fields: FrameProps = {
			Name = name,
			BackgroundTransparency = 1,
			Size = D2.new(),
			AutomaticSize = E.AutomaticSize.XY,
			Host.UIListLayout {
				FillDirection = if vertical then E.FillDirection.Vertical else E.FillDirection.Horizontal,
				HorizontalAlignment = align or E.HorizontalAlignment.Left,
				VerticalAlignment = E.VerticalAlignment.Center,
				Padding = D.new(0, gap or 6),
				SortOrder = E.SortOrder.LayoutOrder,
			},
		}
		for index, child in children do
			child.LayoutOrder = index
			fields[#fields + 1] = child
		end
		return Host.Frame(fields)
	end
	local function plate(name: string, slot: string, content: GuiObject, padX: number, padY: number): Frame
		local node = Host.Frame(name)({
			Size = D2.new(),
			AutomaticSize = E.AutomaticSize.XY,
			Host.UICorner {},
			Host.UIPadding {},
			Host.Frame "Inset" {
				BackgroundTransparency = 1,
				Size = D2.new(),
				AutomaticSize = E.AutomaticSize.XY,
				Host.UIPadding {
					PaddingLeft = D.new(0, padX),
					PaddingRight = D.new(0, padX),
					PaddingTop = D.new(0, padY),
					PaddingBottom = D.new(0, padY),
				},
				content,
			},
		})
		node:AddTag("facet-" .. slot)
		local theme = ctx.theme
		if theme then
			local target: GuiObject = node
			Compose.cleanup((ctx.runtime.mount(function()
				return Facet.themes.skin(ctx.runtime, theme, slot, { types = ctx.types, target = target })
			end, node)))
		end
		return node
	end
	local function text(
		name: string,
		label: string | ((Use) -> string),
		role: ("caption" | "label" | "body" | "heading" | "title" | "control" | "strong" | "numeral")?
	): GuiObject
		return UI.Text {
			Name = name,
			text = label,
			textRole = role or "caption",
			Size = D2.new(),
			AutomaticSize = E.AutomaticSize.XY,
		}
	end
	local function pill(
		name: string,
		label: string | (Use) -> string,
		role: ("caption" | "label" | "body" | "heading" | "title" | "control" | "strong" | "numeral")?
	): Frame
		return plate(name, "control", text(name .. "Text", label, role), 10, 4)
	end
	local function disc(
		name: string,
		label: string,
		icon: string,
		onActivate: ((InputObject?, number?) -> ())?,
		side: ReadOnlyValue<number>?
	): TextButton
		return UI.Button {
			Name = name,
			label = "",
			name = label,
			icon = icon,
			shape = "circle",
			Size = if side
				then function(use: Use): UDim2
					local edge = math.floor(use(side) + 0.5)
					return D2.fromOffset(edge, edge)
				end
				else D2.fromOffset(44, 44),
			onActivate = onActivate,
		}
	end
	local function showNotice(message: string)
		notice:set(message)
	end
	local steps = {
		takeDamage = function()
			health:set(math.max(0, health:peek() - 0.25))
			return { fraction = health:peek() }
		end,
		heal = function()
			health:set(1)
			return { fraction = 1 }
		end,
		tickRound = function()
			seconds:set(math.max(0, seconds:peek() - 10))
			roundLeft:set(math.max(0, roundLeft:peek() - 0.05))
			return { fraction = roundLeft:peek() }
		end,
		openUrlBar = function()
			urlBar:set(true)
		end,
		closeUrlBar = function()
			urlBar:set(false)
		end,
		rideStrip = function(on)
			ride:set(on ~= false)
		end,
		openOverflow = function()
			overflow:set(true)
			return { open = true }
		end,
		closeOverflow = function()
			overflow:set(false)
		end,
		notify = function()
			showNotice("Supplies delivered")
		end,
		clearNotice = function()
			notice:set(nil)
		end,
		advanceTask = function(index: number, value: number)
			tasks[index]:set(math.clamp(value, 0, 1))
		end,
	}
	local function timerText(style: string, use: Use)
		local value = use(seconds)
		if style == "short" then
			return tostring(math.floor(value / 60)) .. "m"
		end
		return string.format("%d:%02d", math.floor(value / 60), value % 60)
	end
	local function bar(name: string, value: ReadOnlyValue<number>, width: number, segments: number?): Frame
		return UI.ProgressView {
			Name = name,
			value = value,
			segments = segments,
			trail = if segments then { delay = 0.2, duration = 0.3 } else nil,
			Size = D2.fromOffset(width, 8),
		}
	end
	local function taskRow(index: number)
		local mark = Host.Frame {
			Name = "Mark" .. index,
			Size = D2.fromOffset(8, 8),
			BorderSizePixel = 0,
			Host.UICorner { CornerRadius = D.new(1, 0) },
		}
		mark:AddTag("facet-accent")
		return row("TaskRow" .. index, {
			mark,
			text("TaskName" .. index, copy["task" .. index]),
			bar("Task" .. index, tasks[index], 72),
			UI.Badge { Name = "Reward" .. index, label = copy["reward" .. index] },
		})
	end

	return {
		Host = Host,
		UI = UI,
		Compose = Compose,
		D = D,
		D2 = D2,
		V2 = V2,
		E = E,
		health = health,
		roundLeft = roundLeft,
		seconds = seconds,
		tasks = tasks,
		urlBar = urlBar,
		ride = ride,
		overflow = overflow,
		reportOpen = reportOpen,
		notice = notice,
		selectedWeapon = selectedWeapon,
		reportActions = reportActions,
		chosen = chosen,
		forms = forms,
		unshown = unshown,
		short = short,
		row = row,
		plate = plate,
		text = text,
		pill = pill,
		disc = disc,
		showNotice = showNotice,
		steps = steps,
		timerText = timerText,
		bar = bar,
		taskRow = taskRow,
	}
end
