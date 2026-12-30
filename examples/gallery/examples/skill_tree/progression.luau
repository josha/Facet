--!strict
type Context = typeof(require("@repo/examples/types").Context)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)
type ZoomControls = typeof(require("@repo/tools/typecheck/aliases").ZoomControls)
type Role = "caption" | "label" | "body" | "heading" | "title" | "control" | "strong" | "numeral"
local model = require("./model")
type Node = model.Node
local source = require("./copy")

return function(ctx: Context)
	local UI, Host, C, runtime = ctx.UI, ctx.Host, ctx.Compose, ctx.runtime
	local D2, V2, C3, E = ctx.types.UDim2, ctx.types.Vector2, ctx.types.Color3, ctx.types.Enum
	local theme: ReadOnlyValue<ThemePackage> = ctx.theme or C.cell(ctx.Facet.themes.neutralPackage())
	local mode: ReadOnlyValue<string> = ctx.themeMode or C.cell(theme:peek().style.defaultTheme)
	local LocalizationTable = ((Host :: unknown) :: {
		LocalizationTable: (string) -> ({ SourceLocaleId: string }) -> LocalizationTable,
	}).LocalizationTable
	local translations = LocalizationTable "AscentStrings" { SourceLocaleId = "en-us" }
	local entries = {}
	for key, value in source do
		table.insert(entries, { Key = "Ascent." .. key, Source = value, Values = { ["en-us"] = value } })
	end
	translations:SetEntries(entries)
	local translator = translations:GetTranslator(if ctx.player then ctx.player.LocaleId else "en-us")
	local function text(key: string, args: { [string]: string }?): string
		assert(source[key], "Missing Ascent localization key: " .. key)
		return translator:FormatByKey("Ascent." .. key, args or {})
	end
	local function color(role: string, use: Use): Color3
		local package = use(theme)
		local palette = package.style.themes[1]
		for _, candidate in package.style.themes do
			if candidate.name == use(mode) then
				palette = candidate
				break
			end
		end
		local rgb = assert(palette.colors[role], "Missing palette color: " .. role)
		return C3.new(rgb.r, rgb.g, rgb.b)
	end
	local state = C.cell(model.initial())
	local height = C.cell(700)
	local short = C.formula(function(use: Use)
		return use(height) < 420
	end)
	local zoom, focus = C.cell(0.85), C.cell(V2.new(600, 630))
	local camera: ZoomControls = {}
	local notice = C.cell(text("ready"))
	local last, flash = C.cell(""), C.cell(0)
	local nodes: { [string]: TextButton } = {}
	local viewport: { map: ScrollingFrame? } = {}
	local reduced = ctx.reducedMotion or C.cell(false)
	local env = UI.environment()
	local sequence = UI.sequence {
		steps = {
			{
				duration = "travel",
				sample = function(progress: number)
					flash:set(math.sin(progress * math.pi))
				end,
			},
		},
	}
	local function select(id: string): boolean
		local node = model.byId[id]
		if not node or not model.visible(state:peek(), node) then
			return false
		end
		if state:peek().selected ~= id then
			notice:set(text("ready"))
		end
		local nextState = table.clone(state:peek())
		nextState.selected = id
		state:set(nextState)
		return true
	end
	local function reveal(id: string)
		local view, button = viewport.map, nodes[id]
		local zoomTo = camera.zoomTo
		if not view or not button or not zoomTo then
			return
		end
		local area = view.AbsoluteWindowSize
		if area.X <= 0 or area.Y <= 0 then
			return
		end
		local offset = button.AbsolutePosition - view.AbsolutePosition
		if
			offset.X >= 0
			and offset.Y >= 0
			and offset.X + button.AbsoluteSize.X <= area.X
			and offset.Y + button.AbsoluteSize.Y <= area.Y
		then
			return
		end
		local scale = if ctx.previewScale then ctx.previewScale:peek() else 1
		local size = area / math.max(0.01, scale) / zoom:peek()
		local node = model.byId[id]
		zoomTo({ x = node.x - size.X / 2, y = node.y - size.Y / 2, w = size.X, h = size.Y })
	end
	local function buy()
		local before = state:peek()
		local node = model.byId[before.selected]
		local after, result = model.purchase(before, node.id)
		runtime:batch(function()
			state:set(after)
			if result == "unlocked" then
				last:set(node.id)
				notice:set(text("unlocked", { name = text(node.id .. "Name") }))
			elseif result == "insufficient" then
				notice:set(text("insufficient", { missing = tostring(node.cost - before.points) }))
			elseif result == "locked" then
				notice:set(text("lockedMessage", { name = text(assert(node.parent) .. "Name") }))
			else
				notice:set(text("ownedMessage"))
			end
		end)
		if result == "unlocked" then
			sequence.play()
			UI.feedback("success")
		else
			UI.feedback("warning")
		end
	end
	local function label(
		name: string,
		value: string | ReadOnlyValue<string> | (Use) -> string,
		role: Role?,
		secondary: boolean?,
		visibleWhen: ((Use) -> boolean)?
	): GuiObject
		return UI.Text(name)({
			Visible = visibleWhen,
			text = value,
			textRole = role or "body",
			wrap = true,
			Size = D2.new(1, 0, 0, 0),
			AutomaticSize = E.AutomaticSize.Y,
			role = if secondary then "secondary" else "content",
			AutoLocalize = false,
		})
	end
	local visible = C.formula(function(use: Use): { Node }
		local result: { Node } = {}
		for _, node in model.nodes do
			if model.visible(use(state), node) then
				table.insert(result, node)
			end
		end
		return result
	end)
	local function boardSize(): Vector2
		local x, y = 0, 0
		for _, node in model.nodes do
			x = math.max(x, node.x + 110)
			y = math.max(y, node.y + 110)
		end
		return V2.new(x, y)
	end

	return {
		UI = UI,
		Host = Host,
		C = C,
		runtime = runtime,
		D2 = D2,
		V2 = V2,
		theme = theme,
		text = text,
		color = color,
		state = state,
		height = height,
		short = short,
		zoom = zoom,
		focus = focus,
		camera = camera,
		notice = notice,
		last = last,
		flash = flash,
		nodes = nodes,
		viewport = viewport,
		reduced = reduced,
		env = env,
		sequence = sequence,
		select = select,
		reveal = reveal,
		buy = buy,
		label = label,
		visible = visible,
		boardSize = boardSize,
	}
end
