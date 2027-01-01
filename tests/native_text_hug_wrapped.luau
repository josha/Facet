--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")
local ControlTypes = require("../src/ui/control_types")
local MediaProps = require("../src/ui/media_props")
local engineLib = require("./lib/native_engine")

local NATURAL: { [string]: number } = { Slicks = 66, Normalmotor = 160 }

return function(harness: Verify.Harness)
	local function loose(t: Verify.Context, spec: MediaProps.TextProps)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local V2, E = engine.types.Vector2, engine.types.Enum
		local service: TextService = engine.new("TextService")
		local wrappedCalls = { [false] = 0, [true] = 0 }
		engine.environment.fake("TextService.GetTextBoundsAsync", function(_self: unknown, params: GetTextBoundsParams)
			if params.Width > 0 then
				wrappedCalls[params.RichText] += 1
				return V2.new(math.min(params.Width, 60), 2 * params.Size)
			end
			return V2.new(NATURAL[params.Text] or 900, params.Size)
		end)
		local UI: ControlTypes.Controls =
			Facet.controls(runtime, { types = engine.types, services = { TextService = service } })
		local mounted: GuiObject? = nil
		local stop = runtime.mount(function()
			local Host = runtime.constructors
			spec.TextSize = 17
			mounted = UI.Text(spec)
			return Host.Frame { AutomaticSize = E.AutomaticSize.XY, mounted }
		end, engine.new("ScreenGui"))
		t:defer(function()
			stop()
			runtime:dispose()
			t:expect(engine.environment.errors):toEqual({})
			t:expect(engine.census().connections):toBe(0)
		end)
		local label = Nodes.as(mounted, "TextLabel")
		local function geometry(width: number, glyphHeight: number)
			local target = VerifyRoblox.assertInstance(label)
			engine.environment.poke(target, "AbsoluteSize", V2.new(width, 34))
			engine.environment.poke(target, "TextBounds", V2.new(60, glyphHeight))
		end
		return label, E, geometry, wrappedCalls
	end

	harness:case("wrapped text follows its words while the height floor really holds it", function(t)
		local words = Facet.Compose.cell("Slicks")
		local label, E, geometry = loose(t, { text = words, wrap = true })
		t:expect(label.Size.X.Offset):toBe(67)
		geometry(67, 80)
		t:expect(label.AutomaticSize):toBe(E.AutomaticSize.None)
		for _, step in
			{
				{ words = "Normalmotor", width = 161 },
				{ words = "A caption that is far too long for one line", width = 320 },
				{ words = "Slicks", width = 67 },
			}
		do
			words:set(step.words)
			t:expect(label.Size.X.Offset):toBe(step.width)
			geometry(step.width, 80)
			t:expect(label.AutomaticSize):toBe(E.AutomaticSize.None)
		end
		words:set("")
		t:expect(label.AutomaticSize):toBe(E.AutomaticSize.Y)
	end)

	harness:case("an AutomaticSize the author sets on wrapped text stays, and its width stays with it", function(t)
		for _, name in { "None", "X" } do
			local words = Facet.Compose.cell("Slicks")
			local label, E = loose(t, { text = words, wrap = true })
			local mode = assert(E.AutomaticSize:FromName(name))
			label.AutomaticSize = mode
			words:set("Normalmotor")
			t:expect(label.Size.X.Offset):toBe(67)
			t:expect(label.AutomaticSize):toBe(mode)
		end
	end)

	harness:case("wrapped text that starts to truncate lets go of its held height", function(t)
		local label, E, geometry = loose(t, { text = "Slicks", wrap = true })
		geometry(67, 80)
		t:expect(label.AutomaticSize):toBe(E.AutomaticSize.None)
		label.TextTruncate = E.TextTruncate.AtEnd
		t:expect(label.AutomaticSize):toBe(E.AutomaticSize.Y)
	end)

	harness:case("wrapped text is measured again when only its rich text setting changes", function(t)
		local label, _, geometry, calls = loose(t, { text = "Slicks", wrap = true })
		geometry(67, 34)
		t:expect(calls[true]):toBe(0)
		label.RichText = true
		t:expect(calls[true] > 0):toBe(true)
	end)

	for _, kind in { "cell", "function" } do
		harness:case(`a {kind} that turns wrap on and off sizes text as a literal does`, function(t)
			local words, wrap = Facet.Compose.cell("Normalmotor"), Facet.Compose.cell(true)
			local label, E, geometry = loose(t, {
				text = words,
				wrap = if kind == "cell"
					then wrap
					else function(use: Facet.Use): boolean
						return use(wrap)
					end,
			})
			for _ = 1, 3 do
				t:expect(label.Size.X.Offset):toBe(161)
				t:expect(label.AutomaticSize):toBe(E.AutomaticSize.Y)
				geometry(161, 80)
				t:expect(label.AutomaticSize):toBe(E.AutomaticSize.None)
				wrap:set(false)
				t:expect(label.Size.X.Offset):toBe(0)
				t:expect(label.AutomaticSize):toBe(E.AutomaticSize.XY)
				geometry(161, 34)
				wrap:set(true)
			end
			words:set("Slicks")
			t:expect(label.Size.X.Offset):toBe(67)
		end)
	end
end
