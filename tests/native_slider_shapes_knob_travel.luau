--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	local Compose = require("../src/vendor/compose/src/core")
	local Roblox = require("../src/vendor/compose/src/roblox")
	local engineLib = require("./lib/native_engine")
	local expect = require("./native_slider_shapes_fixtures").expect
	local find = require("./native_slider_shapes_fixtures").find
	type Band = { lower: number, upper: number }
	local world = require("./native_slider_shapes_fixtures").world
	local v = require("./native_slider_shapes_fixtures").v
	local drag = require("./native_slider_shapes_fixtures").drag
	local band = require("./native_slider_shapes_fixtures").band

	verifyHarness:suite("native Slider knob travel", function()
		local scenario = Cases.harness(verifyHarness, "native_slider_shapes::native Slider knob travel::")
		local function span(node: Frame, extent: number): (number, number)
			local centre = node.Position.X.Scale * 200 + node.Position.X.Offset
			return centre - extent / 2, centre + extent / 2
		end

		scenario("the default knob stops flush with each end of the rail and the fill ends under its centre", function()
			local w = world({ value = Compose.cell(0) })
			local thumb, fill = Nodes.as(find(w.track, "ThumbStop"), "Frame"), Nodes.as(find(w.track, "Fill"), "Frame")
			local left = span(thumb, 24)
			expect(left):toBeCloseTo(0, 1e-4)
			expect(fill.Size.X.Scale * 200 + fill.Size.X.Offset):toBeCloseTo(12, 1e-4)
			w.value:set(100)
			local _, right = span(thumb, 24)
			expect(right):toBeCloseTo(200, 1e-4)
			expect(fill.Size.X.Scale * 200 + fill.Size.X.Offset):toBeCloseTo(188, 1e-4)
			drag(w, w.track, v(w, 100, 22))
			expect((w.value:peek())):toBeCloseTo(50, 1e-4)
			drag(w, w.track, v(w, 12, 22))
			expect((w.value:peek())):toBeCloseTo(0, 1e-4)
			w.stop()
		end)

		scenario("each range handle travels by the size of its own art", function()
			local sides: { [string]: number } = { lower = 12, upper = 40 }
			local engine = engineLib.new()
			local w = world({
				range = true,
				value = Compose.cell({ lower = 0, upper = 100 }),
				thumbContent = function(info: { thumb: string })
					local art = engine.new("Frame")
					local side = sides[info.thumb]
					art.Name = "Art_" .. info.thumb
					engine.environment.poke(art, "AbsoluteSize", engine.types.Vector2.new(side, side))
					return art
				end,
			}, { engine = engine })
			local lower, upper =
				Nodes.as(find(w.track, "HandleLower"), "Frame"), Nodes.as(find(w.track, "HandleUpper"), "Frame")
			local lowerLeft = span(lower, sides.lower)
			local _, upperRight = span(upper, sides.upper)
			expect(lowerLeft):toBeCloseTo(0, 1e-4)
			expect(upperRight):toBeCloseTo(200, 1e-4)
			local fill = Nodes.as(find(w.track, "Fill"), "Frame")
			local fillLeft = fill.Position.X.Scale * 200 + fill.Position.X.Offset
			expect(fillLeft):toBeCloseTo(6, 1e-4)
			expect(fillLeft + fill.Size.X.Scale * 200 + fill.Size.X.Offset):toBeCloseTo(180, 1e-4)
			drag(w, upper, v(w, 180, 22), { v(w, 20 + 80, 22) })
			expect(band(w).upper):toBeCloseTo(50, 1e-4)
			drag(w, lower, v(w, 6, 22), { v(w, 6 + 188 * 0.25, 22) })
			expect(band(w).lower):toBeCloseTo(25, 1e-4)
			w.stop()
		end)

		scenario("a vertical and a rotated knob stop flush with the rail ends", function()
			local w = world({ axis = "y", value = Compose.cell(0) })
			local thumb = Nodes.as(find(w.track, "ThumbStop"), "Frame")
			local function centre(): number
				return thumb.Position.Y.Scale * 200 + thumb.Position.Y.Offset
			end
			expect(centre() + 12):toBeCloseTo(200, 1e-4)
			w.value:set(100)
			expect(centre() - 12):toBeCloseTo(0, 1e-4)
			drag(w, w.track, v(w, 22, 100))
			expect((w.value:peek())):toBeCloseTo(50, 1e-4)
			w.stop()
			local turned = world({ rotation = 90, value = Compose.cell(50) })
			drag(turned, turned.track, v(turned, 100, 22 + 88))
			expect((turned.value:peek())):toBeCloseTo(100, 1e-4)
			local _, right = span(Nodes.as(find(turned.track, "ThumbStop"), "Frame"), 24)
			expect(right):toBeCloseTo(200, 1e-4)
			turned.stop()
		end)
	end)

	verifyHarness:suite("native Slider controlSize", function()
		verifyHarness:case("building, driving and disposing a shaped slider leaves no connection behind", {
			id = "native_slider_shapes::native Slider controlSize::building, driving and disposing a shaped slider leaves no connection behind",
			run = function()
				local engine = engineLib.new()
				local runtime: ComposeRuntime = Roblox.createRuntime(engine)
				local UI = Facet.controls(runtime, { types = engine.types })
				local before = engine.census()
				local value = Compose.cell({ lower = 10, upper = 90 })
				local band: Facet.SliderRangeProps = {
					value = value,
					min = 0,
					max = 100,
					range = true,
					minGap = 5,
					thumb = "auto",
					rotation = 45,
					thumbContent = function(): Frame
						return engine.new("Frame")
					end,
				}
				local stop = runtime.mount(function()
					return UI.Slider "Band"(band)
				end, engine.new("ScreenGui"))
				value:set({ lower = 20, upper = 80 })
				stop()
				local after = engine.census()
				expect(after.connections):toBe(before.connections)
				runtime:dispose()
			end,
		})
	end)
end
