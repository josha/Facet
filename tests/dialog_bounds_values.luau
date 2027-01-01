--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Facet = require("../src")
local Compose = require("../src/vendor/compose/src/core")
local OverlayProps = require("../src/ui/overlay_props")
local Types = require("../src/ui/types")
local world = require("./lib/overlay_world")
local act = require("./native_dialog_fixtures").act
local btn = require("./native_dialog_fixtures").btn
local listOf = require("./native_dialog_fixtures").listOf
local typed = require("./lib/typed")
local Vector2 = require("./lib/native_engine").types.Vector2

return function(harness: Verify.Harness)
	local function open(t: Verify.Context, spec: OverlayProps.DialogSpec, x: number, y: number, options: Types.Config?)
		spec.closeButton = false
		local config: Types.Config = options or {}
		config.motionLevel = "none"
		local w = world.new(function(UI)
			return UI.Dialog(spec)
		end, config, { size = Vector2.new(x, y) })
		t:defer(w.stop)
		return w
	end

	for _, sample in
		typed<<{ { key: "width" | "align", good: unknown, bad: unknown } }>>({
			{ key = "width", good = 320, bad = -1 },
			{ key = "width", good = 320, bad = 0 },
			{ key = "width", good = 320, bad = math.nan },
			{ key = "width", good = 320, bad = math.huge },
			{ key = "width", good = 320, bad = "huge" },
			{ key = "width", good = 320, bad = false },
			{ key = "align", good = "end", bad = "left" },
			{ key = "align", good = "end", bad = false },
		})
	do
		harness:case(`a bound Dialog {sample.key} of {tostring(sample.bad)} is refused`, {
			id = `dialog-bounds-refuses-{sample.key}-{tostring(sample.bad)}`,
			run = function(t: Verify.Context)
				local function spec(value: unknown, shown: boolean): (OverlayProps.DialogSpec, Compose.Value<unknown>)
					local cell = Compose.cell<<unknown>>(value)
					local fields: OverlayProps.DialogSpec = { isPresented = Compose.cell(shown), title = "Leave?" }
					Nodes.merge(fields, { [sample.key] = cell })
					return fields, cell
				end
				local function refuses(body: () -> ())
					local ok, why = pcall(body)
					t:expect(ok):toBe(false)
					t:expect(string.find(tostring(why), `UI.Dialog: {sample.key} must be`, 1, true) ~= nil):toBe(true)
				end
				refuses(function()
					open(t, (spec(sample.bad, false)), 1200, 700)
				end)
				local fields, cell = spec(sample.good, true)
				local w = open(t, fields, 1200, 700)
				local panel = w.get("Panel", "Frame")
				local size, position = panel.Size, panel.Position
				refuses(function()
					cell:set(sample.bad)
				end)
				t:expect(panel.Size):toEqual(size)
				t:expect(panel.Position):toEqual(position)
				cell:set(sample.good)
				t:expect(panel.Size):toEqual(size)
				t:expect(panel.Position):toEqual(position)
			end,
		})
	end

	harness:case("a readable Dialog width or align of nil takes the default", {
		id = "dialog-bounds-nil-values",
		run = function(t: Verify.Context)
			local width = Compose.cell<<number?>>(nil)
			local align = Compose.cell<<("start" | "center" | "end")?>>("start")
			local w =
				open(t, { isPresented = Compose.cell(true), title = "Leave?", width = width, align = align }, 1200, 700)
			local panel = w.get("Panel", "Frame")
			local automatic = panel.Size.X.Offset
			width:set(320)
			t:expect(panel.Size.X.Offset):toBe(320)
			width:set(nil)
			t:expect(panel.Size.X.Offset):toBe(automatic)
			t:expect(panel.Position.X.Offset < 0):toBe(true)
			align:set(nil)
			t:expect(panel.Position.X.Offset):toBe(0)
			t:expect(panel.AnchorPoint.Y):toBe(0.5)
		end,
	})

	harness:case("Dialog actions stack when their row is wider than the room inside the panel", {
		id = "dialog-bounds-action-room",
		run = function(t: Verify.Context)
			local package = Facet.themes.neutralPackage()
			package.chrome = { panel = { kind = "native", contentInsets = { left = 24, right = 40 } } }
			local width = Compose.cell(320)
			local w = open(t, {
				isPresented = Compose.cell(true),
				title = "Leave?",
				width = width,
				actions = { act("Stay", "cancel"), act("Leave", "default") },
			}, 1200, 700, { theme = package })
			for _, id in { "Stay", "Leave" } do
				w.engine.environment.poke(btn(w, id), "TextBounds", Vector2.new(110, 20))
			end
			local direction = w.Enum.FillDirection
			for _, step in
				{
					{ width = 320, runs = direction.Vertical },
					{ width = 340, runs = direction.Horizontal },
					{ width = 339, runs = direction.Vertical },
				}
			do
				width:set(step.width)
				t:expect(listOf(w).FillDirection):toBe(step.runs)
			end
		end,
	})

	harness:case("a side Dialog that covers the layer centers, and returns to its side", {
		id = "dialog-bounds-align-cover",
		run = function(t: Verify.Context)
			local w = world.new(function(UI)
				return UI.Dialog {
					isPresented = Compose.cell(true),
					closeButton = false,
					width = 320,
					align = "end",
					bodyHeight = 240,
					content = function()
						return UI.ScrollView { height = "fill", width = "fill" }
					end,
				}
			end, { motionLevel = "none" }, { size = Vector2.new(1201, 700) })
			t:defer(w.stop)
			local panel = w.get("Panel", "Frame")
			local side = panel.Position
			t:expect(side.X.Offset > 0):toBe(true)
			w.size(w.screen, 1201, 180)
			t:expect(panel.Position.X.Offset):toBe(0)
			t:expect(panel.AnchorPoint.Y):toBe(0.5)
			t:expect(panel.Size.X.Offset):toBe(1201)
			w.size(w.screen, 1201, 700)
			t:expect(panel.Position):toEqual(side)
			t:expect(panel.Size.X.Offset):toBe(320)
		end,
	})
end
