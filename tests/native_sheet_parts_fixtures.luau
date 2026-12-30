--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
type OverlayAction = typeof(require("@repo/tools/typecheck/aliases").OverlayAction)
local Compose = require("../src/vendor/compose/src/core")
local Facet = require("../src")
local overlay = require("./lib/overlay_world")
local bindThemes = require("../src/ui/themes")
local themes = bindThemes(Compose)
local V2 = require("./lib/native_engine").types.Vector2
local expect = Verify.expect
local LONG = string.rep("A long line of body copy that wraps across the sheet. ", 40)
local noop = function() end
local builders: { [unknown]: (Facet.Controls, Facet.Host) -> unknown } = setmetatable({}, { __mode = "k" })
type MountOptions = {
	read detent: string?,
	read shown: Compose.Value<boolean>?,
	read room: Vector2?,
	read unsettled: boolean?,
	read motionLevel: ("normal" | "limited" | "none")?,
	read theme: Facet.Input<Facet.ReadOnlyThemePackage>?,
	read environment: typeof(require("@repo/tools/typecheck/aliases").ControlOptions.environment),
}
type Mounted = overlay.World & {
	detent: Compose.Value<string>,
	shown: Compose.Value<boolean>,
	builds: () -> number,
	poke: (node: Instance, key: string, value: unknown) -> (),
	panel: () -> Frame,
	grabber: () -> TextButton,
	close: () -> TextButton,
	room: () -> ScrollingFrame,
	body: () -> ScrollingFrame,
	press: (name: string, root: Instance?) -> (),
	selected: () -> string,
	prefer: (kind: Enum.PreferredInput) -> (),
	kb: (height: number, visible: boolean, width: number?) -> (),
}
local function built(fn: (Facet.Controls, Facet.Host) -> unknown): unknown
	local token = {}
	builders[token] = fn
	return token
end
local function act(
	id: string,
	role: ("default" | "cancel" | "destructive")?,
	fn: (() -> ())?,
	label: string?
): OverlayAction
	return { id = id, label = label or id, role = role, onActivate = fn or noop }
end
local function mount(extra: {}?, options: MountOptions?, setup: overlay.Setup?): Mounted
	local o: MountOptions = options or {}
	local detent, shown, builds = Compose.cell(o.detent or "medium"), o.shown or Compose.cell(true), 0
	local w = overlay.new(function(UI, Host)
		local spec: Facet.SheetSpec = {
			isPresented = shown,
			detent = detent,
			title = "Race details",
			content = function(): Instance
				builds += 1
				return Host.TextLabel "Copy" { Text = LONG, TextWrapped = true }
			end,
		}
		local parts: { [string]: unknown } = {}
		for key, value in extra or {} do
			local build = builders[value]
			parts[key] = if build then build(UI, Host) else value
		end
		Nodes.merge(spec, parts)
		return UI.Sheet "Sheet"(spec)
	end, { motionLevel = o.motionLevel, theme = o.theme, environment = o.environment }, setup)
	local modal = w.find("Modal")
	if modal then
		w.engine.environment.poke(modal, "AbsoluteSize", o.room or V2.new(800, 600))
	end
	if not o.unsettled then
		w.advance(1 / 300, 2)
	end
	local function poke(node: Instance, key: string, value: unknown)
		w.engine.environment.poke(node, key, value)
	end
	return Nodes.extend(w, {
		detent = detent,
		shown = shown,
		builds = function(): number
			return builds
		end,
		poke = poke,
		panel = function(): Frame
			return w.get("SheetPanel", "Frame")
		end,
		grabber = function(): TextButton
			return w.get("Grabber", "TextButton")
		end,
		close = function(): TextButton
			return w.get("Close", "TextButton")
		end,
		room = function(): ScrollingFrame
			return w.get("Room", "ScrollingFrame")
		end,
		body = function(): ScrollingFrame
			return w.get("SheetContent", "ScrollingFrame")
		end,
		press = function(name: string, root: Instance?)
			Nodes.fire(w.get(name, "TextButton", root).Activated)
		end,
		selected = function(): string
			return if w.gui.SelectedObject then w.gui.SelectedObject.Name else "nil"
		end,
		prefer = function(kind: Enum.PreferredInput)
			poke(w.input, "PreferredInput", kind)
		end,
		kb = function(height: number, visible: boolean, width: number?)
			if visible or height == 0 then
				poke(w.input, "OnScreenKeyboardSize", V2.new(width or 800, height))
			end
			poke(w.input, "OnScreenKeyboardVisible", visible)
		end,
	})
end
local function content(w: Mounted, height: number)
	w.poke(
		assert(w.get("SheetFlow", "Frame"):FindFirstChildWhichIsA("UIListLayout")),
		"AbsoluteContentSize",
		V2.new(500, height - 16)
	)
end
local function sheetInsets(w: Mounted): { left: number, top: number, right: number, bottom: number }
	local room, panel = w.room(), w.panel()
	return {
		left = room.Position.X.Offset,
		top = room.Position.Y.Offset,
		right = -room.Size.X.Offset - room.Position.X.Offset,
		bottom = panel.Size.Y.Offset - room.Size.Y.Offset - room.Position.Y.Offset,
	}
end
local function insetSides(w: Mounted): string
	local inset = sheetInsets(w)
	return `{inset.top} {inset.right} {inset.bottom} {inset.left}`
end
local function sides(padding: UIPadding): string
	return `{padding.PaddingTop.Offset} {padding.PaddingRight.Offset} {padding.PaddingBottom.Offset} {padding.PaddingLeft.Offset}`
end
local function refuseAll(changes: { {} }, opts: MountOptions?)
	for _, change in changes do
		expect((pcall(function()
			mount(change, opts).stop()
		end))):toBe(false)
	end
end
local function dragMove(w: Mounted, drag: UIDragDetector, x0: number, y0: number, x1: number, y1: number, dt: number?)
	Nodes.fire(drag.DragStart, V2.new(x0, y0))
	if dt then
		w.tick(dt)
	end
	Nodes.fire(drag.DragContinue, V2.new(x1, y1))
	if dt then
		w.tick(dt)
	end
	Nodes.fire(drag.DragEnd)
end

return {
	themes = themes,
	expect = expect,
	LONG = LONG,
	noop = noop,
	builders = builders,
	built = built,
	act = act,
	mount = mount,
	content = content,
	sheetInsets = sheetInsets,
	insetSides = insetSides,
	sides = sides,
	refuseAll = refuseAll,
	dragMove = dragMove,
}
