--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")
local context = require("../src/ui/context")
local measure = require("../src/ui/text_measure")
local engineLib = require("./lib/native_engine")
local Shared = require("../src/ui/types")
local ComposeTypes = require("../src/vendor/compose/src/core")

return function(harness: Verify.Harness)
	harness:case("native metric floors do not schedule a reflow for each live readout", function(t)
		local engine = engineLib.new({
			getStyled = function(node: Instance, property: string): unknown
				return if property == "TextSize" then 24 else Nodes.double(node)[property]
			end,
		})
		local runtime = Facet.Roblox.createRuntime(engine)
		local service = {
			GetTextBoundsAsync = function(_self: unknown, params: GetTextBoundsParams): Vector2
				return engine.types.Vector2.new(#params.Text * params.Size, params.Size)
			end,
		}
		local ctx = context(
			Facet.Compose,
			runtime,
			typed<<Shared.Config>>({
				types = engine.types,
				services = {
					TextService = Nodes.service(service, "TextService"),
					RunService = Nodes.service({ Heartbeat = engine.heartbeat }, "RunService"),
				},
			})
		)
		local label: TextLabel? = nil
		local stop = runtime.mount(function()
			label = ctx.text { Text = "Coins 100", TextSize = 16, AutomaticSize = engine.types.Enum.AutomaticSize.XY }
			return label
		end, engine.new("ScreenGui"))
		engine.heartbeat:Fire(1 / 60)
		local node = assert(label)
		local initialFloor = Nodes.as(assert(node:FindFirstChild("TextBoundsFloor")), "UISizeConstraint")
		t:expect(initialFloor.MinSize.X):toBe(216)
		t:expect(initialFloor.MaxSize.X):toBe(216)
		local writes = 0
		local connection = engine.onWrite(function(target: Instance, property: string, _value: unknown)
			if target == node and property == "AutomaticSize" then
				writes += 1
			end
		end)
		node.Text = "Coins 101"
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(216, 24))
		engine.environment.poke(VerifyRoblox.assertInstance(node), "TextBounds", engine.types.Vector2.new(9000, 999))
		engine.heartbeat:Fire(1 / 60)
		t:expect(writes):toBe(0)
		t:expect((Nodes.as(assert(node:FindFirstChild("TextBoundsFloor")), "UISizeConstraint")).MinSize.X):toBe(216)
		local Host = Facet.host(runtime)
		local stopOverride = runtime.mount(function()
			return Host.UISizeConstraint { Name = "Authored" }
		end, node)
		writes = 0
		node.Text = "Coins 102"
		engine.heartbeat:Fire(1 / 60)
		t:expect(writes):toBe(2)
		stopOverride()
		connection:Disconnect()
		stop()
		runtime:dispose()
		t:expect(engine.census().connections):toBe(0)
	end)

	harness:case("text updates retain the measured floor until replacement metrics arrive", function(t)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local service = {
			GetTextBoundsAsync = function(_self: unknown, params: GetTextBoundsParams): Vector2
				return engine.types.Vector2.new(80, if params.Width > 0 then 32 else 16)
			end,
		}
		local ctx = context(
			Facet.Compose,
			runtime,
			typed<<Shared.Config>>({
				types = engine.types,
				services = { TextService = Nodes.service(service, "TextService") },
			})
		)
		local labels: { TextLabel } = {}
		local stop = runtime.mount(function()
			local Host = Facet.host(runtime)
			for _, wrapped in { false, true } do
				local label = ctx.text {
					Text = "Coins 100",
					TextWrapped = wrapped,
					TextSize = 16,
					Size = engine.types.UDim2.fromOffset(if wrapped then 120 else 0, 0),
					AutomaticSize = if wrapped
						then engine.types.Enum.AutomaticSize.Y
						else engine.types.Enum.AutomaticSize.XY,
				}
				engine.environment.poke(
					VerifyRoblox.assertInstance(label),
					"AbsoluteSize",
					engine.types.Vector2.new(120, 32)
				)
				table.insert(labels, label)
			end
			return Host.Frame { table.unpack(labels) }
		end, engine.new("ScreenGui"))
		for _, label in labels do
			label.Text = "Coins 102"
		end
		local writes = 0
		local connection = engine.onWrite(function(node: Instance, property: string, _value: unknown)
			if node.Name == "TextBoundsFloor" and (property == "MinSize" or property == "MaxSize") then
				writes += 1
			end
		end)
		for _, label in labels do
			label.Text = "Coins 101"
		end
		t:expect(writes == 0):toBeTrueWith(`equal-length replacements made {writes} floor writes`)
		connection:Disconnect()
		stop()
		runtime:dispose()
		t:expect(engine.census().connections):toBe(0)
	end)

	harness:case("wrapped glyph floors use native width and preserve fractional heights", function(t)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local height = 47.2
		local service = {
			GetTextBoundsAsync = function(_self: unknown, params: GetTextBoundsParams): Vector2
				return engine.types.Vector2.new(80, if params.Width > 0 then height else 16)
			end,
		}
		local ctx = context(
			Facet.Compose,
			runtime,
			typed<<Shared.Config>>({
				types = engine.types,
				services = { TextService = Nodes.service(service, "TextService") },
			})
		)
		local observeSize = ctx.observe.AbsoluteSize
		local stale = Facet.Compose.cell(engine.types.Vector2.zero)
		ctx.observe.AbsoluteSize = function(node: GuiBase2d)
			return if node.Name == "WrappedCaption" then stale else observeSize(node)
		end
		local mounted: TextLabel? = nil
		local stop = runtime.mount(function()
			local node = ctx.text {
				Name = "WrappedCaption",
				Text = "Wrapped caption",
				TextSize = 16,
				TextWrapped = true,
				Size = engine.types.UDim2.fromOffset(120, 0),
				AutomaticSize = engine.types.Enum.AutomaticSize.Y,
			}
			mounted = node
			return node
		end, engine.new("ScreenGui"))
		local node = assert(mounted)
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteSize",
			engine.types.Vector2.new(120, height)
		)
		local floor = Nodes.as(assert(node:FindFirstChild("TextBoundsFloor")), "UISizeConstraint")
		t:expect(floor.MinSize.Y):toBe(engine.types.Vector2.new(0, height).Y)
		height = 19.2
		node.Text = "Short"
		t:expect(floor.MinSize.Y):toBe(engine.types.Vector2.new(0, height).Y)
		t:expect(stale:peek()):toBe(engine.types.Vector2.zero)
		stop()
		runtime:dispose()
		t:expect(engine.census().connections):toBe(0)
	end)

	harness:case("wrapped text and width share a frame before publishing a height floor", function(t)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local words = Facet.Compose.cell("Small")
		local size = Facet.Compose.cell(engine.types.Vector2.new(80, 18))
		local observe = runtime.observe
		runtime.observe = function(node, property, options): Facet.ReadOnlyValue<unknown>
			if (Nodes.as(node, "Instance")).Name == "Wallet" then
				if property == "Text" then
					return words
				elseif property == "AbsoluteSize" then
					return size
				end
			end
			return observe(node, property, options)
		end
		local service = {
			GetTextBoundsAsync = function(_self: unknown, params: GetTextBoundsParams): Vector2
				local width = if params.Text == "Small" then 80 else 96
				return engine.types.Vector2.new(width, if params.Width > 0 and params.Width < width then 40 else 18)
			end,
		}
		local ctx = context(
			Facet.Compose,
			runtime,
			typed<<Shared.Config>>({
				types = engine.types,
				services = { TextService = Nodes.service(service, "TextService") },
			})
		)
		local label: TextLabel? = nil
		local stop = runtime.mount(function()
			local node = ctx.text {
				Name = "Wallet",
				Text = "Small",
				TextWrapped = true,
				AutomaticSize = engine.types.Enum.AutomaticSize.XY,
			}
			label = node
			return node
		end, engine.new("ScreenGui"))
		local node = assert(label)
		local floor = Nodes.as(assert(node:FindFirstChild("TextBoundsFloor")), "UISizeConstraint")
		local tall = 0
		engine.onWrite(function(target, property, value)
			if target == floor and property == "MinSize" and typeof(value) == "Vector2" and value.Y == 40 then
				tall += 1
			end
		end)
		node.Text = "Larger"
		t:expect(floor.MinSize.Y):toBe(18)
		runtime:batch(function()
			words:set("Larger")
			size:set(engine.types.Vector2.new(96, 18))
		end)
		t:expect(tall):toBe(0)
		t:expect(floor.MinSize.Y):toBe(18)
		stop()
		runtime:dispose()
		t:expect(engine.census().connections):toBe(0)
	end)

	harness:case("text readiness retains every outstanding measurement", function(t)
		local engine = engineLib.new()
		local label = engine.new("TextLabel")
		local first, second = measure.hold(label), measure.hold(label)
		t:expect(measure.pending(label)):toBe(true)
		first()
		first()
		t:expect(measure.pending(label)):toBe(true)
		second()
		t:expect(measure.pending(label)):toBe(false)
	end)

	harness:case("glyph constraints use font metrics while rendered bounds lag, with no unit probe", function(t)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local service = {
			GetTextBoundsAsync = function(_self: unknown, params: GetTextBoundsParams): Vector2
				return engine.types.Vector2.new(#params.Text * params.Size, params.Size)
			end,
		}
		local ctx = context(
			Facet.Compose,
			runtime,
			typed<<Shared.Config>>({
				types = engine.types,
				services = { TextService = Nodes.service(service, "TextService") },
			})
		)
		local label: TextLabel? = nil
		local stop = runtime.mount(function()
			local node = ctx.text { Text = "Saved", TextSize = 16, AutomaticSize = engine.types.Enum.AutomaticSize.XY }
			label = node
			return node
		end, engine.new("ScreenGui"))
		local node = assert(label)
		t:expect(node:FindFirstChild("TextBoundsFloor")):toBeNil()
		node.Text = "Saved!"
		node.Text = "Saved"
		local floor = Nodes.as(assert(node:FindFirstChild("TextBoundsFloor")), "UISizeConstraint")
		t:expect(node:FindFirstChild("TextBoundsUnit")):toBeNil()
		t:expect(floor.MinSize):toEqual(engine.types.Vector2.new(80, 16))
		engine.environment.poke(VerifyRoblox.assertInstance(node), "TextBounds", engine.types.Vector2.new(9000, 999))
		t:expect(floor.MinSize):toEqual(engine.types.Vector2.new(80, 16))
		t:expect(floor.MaxSize):toEqual(engine.types.Vector2.new(80, 16))
		node.TextSize = 24
		t:expect(floor.MinSize):toEqual(engine.types.Vector2.new(120, 24))
		node.LineHeight = 1.5
		t:expect(floor.MaxSize.Y):toBe(math.huge)
		stop()
		runtime:dispose()
		t:expect(engine.census().connections):toBe(0)
	end)

	harness:case("wrapped line spacing rounds its native height floor up", function(t)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local service = {
			GetTextBoundsAsync = function(_self: unknown, params: GetTextBoundsParams): Vector2
				return engine.types.Vector2.new(219, if params.Width > 0 then 360 else 36)
			end,
		}
		local ctx = context(
			Facet.Compose,
			runtime,
			typed<<Shared.Config>>({
				types = engine.types,
				services = { TextService = Nodes.service(service, "TextService") },
			})
		)
		local label: TextLabel? = nil
		local stop = runtime.mount(function()
			label = ctx.text {
				Text = "Wrapped body copy",
				TextSize = 36,
				LineHeight = 1.45,
				TextWrapped = true,
				Size = engine.types.UDim2.new(1, 0, 0, 0),
				AutomaticSize = engine.types.Enum.AutomaticSize.Y,
			}
			return label
		end, engine.new("ScreenGui"))
		local node = assert(label)
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(228, 20))
		local floor = Nodes.as(assert(node:FindFirstChild("TextBoundsFloor")), "UISizeConstraint")
		t:expect(floor.MinSize.Y):toBe(506)
		stop()
		runtime:dispose()
		t:expect(engine.census().connections):toBe(0)
	end)

	harness:case("wrapped text height is pending until its native measurement completes", function(t)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local calls, blocked = 0, 0
		local label: TextLabel? = nil
		local service = {
			GetTextBoundsAsync = function(_self: unknown, params: GetTextBoundsParams): Vector2
				if params.Width == 0 then
					return engine.types.Vector2.new(#params.Text * params.Size, params.Size)
				end
				calls += 1
				if label and measure.pending(label) then
					blocked += 1
				end
				t:expect(params.Width > 0):toBe(true)
				return engine.types.Vector2.new(90, 144)
			end,
		}
		local ctx = context(
			Facet.Compose,
			runtime,
			typed<<Shared.Config>>({
				types = engine.types,
				services = { TextService = Nodes.service(service, "TextService") },
			})
		)
		local stop = runtime.mount(function()
			label = ctx.text {
				Text = "Wrapped body copy",
				TextWrapped = true,
				Size = engine.types.UDim2.new(1, 0, 0, 0),
				AutomaticSize = engine.types.Enum.AutomaticSize.Y,
			}
			return label
		end, engine.new("ScreenGui"))
		local node = assert(label)
		engine.environment.poke(VerifyRoblox.assertInstance(node), "TextFits", false)
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(100, 20))
		t:expect(calls > 0):toBe(true)
		t:expect(blocked):toBe(calls)
		t:expect(measure.pending(node)):toBe(false)
		t:expect(node.TextFits):toBe(false)
		t:expect((Nodes.as(assert(node:FindFirstChild("TextBoundsFloor")), "UISizeConstraint")).MinSize.Y):toBe(144)
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(100, 144))
		engine.environment.poke(VerifyRoblox.assertInstance(node), "TextFits", true)
		t:expect(measure.pending(node)):toBe(false)
		stop()
		runtime:dispose()
	end)

	harness:case("completed wrapped measurements stay complete through native fit and geometry changes", function(t)
		local engine = engineLib.new()
		local node = engine.new("TextLabel")
		node.Text = "Saved"
		node.TextWrapped = true
		node.AutomaticSize = engine.types.Enum.AutomaticSize.Y
		engine.environment.poke(VerifyRoblox.assertInstance(node), "TextFits", false)
		engine.environment.poke(VerifyRoblox.assertInstance(node), "TextBounds", engine.types.Vector2.new(90, 14))
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(100, 14))
		t:expect(measure.pending(node)):toBe(false)
		local floor = engine.new("UISizeConstraint")
		floor.Name = "TextBoundsFloor"
		floor.MinSize = engine.types.Vector2.new(0, 14)
		floor.Parent = node
		t:expect(measure.pending(node)):toBe(false)
		local release = measure.hold(node)
		t:expect(measure.pending(node)):toBe(true)
		release()
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(100, 13))
		t:expect(measure.pending(node)):toBe(false)
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(80, 14))
		t:expect(measure.pending(node)):toBe(false)
		local unit = engine.new("Frame")
		unit.Name = "TextBoundsUnit"
		engine.environment.poke(VerifyRoblox.assertInstance(unit), "AbsoluteSize", engine.types.Vector2.new(200, 2))
		unit.Parent = node
		engine.environment.poke(VerifyRoblox.assertInstance(node), "TextBounds", engine.types.Vector2.new(180, 28))
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(200, 28))
		t:expect(measure.pending(node)):toBe(false)
		floor.MinSize = engine.types.Vector2.new(0, 28)
		t:expect(measure.pending(node)):toBe(false)
		t:expect(node.TextFits):toBe(false)
	end)

	harness:case("natural text metrics use native font inputs and ignore rendered geometry", function(t)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local calls, blocked = 0, 0
		local label: TextLabel? = nil
		local service = {
			GetTextBoundsAsync = function(_self: unknown, params: GetTextBoundsParams): Vector2
				calls += 1
				if label and measure.pending(label) then
					blocked += 1
				end
				t:expect(params.Width):toBe(0)
				return engine.types.Vector2.new(#params.Text * params.Size, params.Size)
			end,
		}
		local ctx = context(
			Facet.Compose,
			runtime,
			typed<<Shared.Config>>({
				types = engine.types,
				services = { TextService = Nodes.service(service, "TextService") },
			})
		)
		local result: ComposeTypes.ReadOnlyValue<Vector2>? = nil
		local stop = runtime.mount(function()
			local Host = Facet.host(runtime)
			local node = Host.TextLabel { Text = "Saved", TextSize = 16 }
			label = node
			result = measure.natural(ctx, node)
			t:expect(measure.natural(ctx, node)):toBe(result)
			return node
		end, engine.new("ScreenGui"))
		local node = assert(label)
		local metrics = assert(result)
		t:expect(metrics:peek().X):toBe(80)
		t:expect(blocked):toBe(calls)
		t:expect(measure.pending(node)):toBe(false)
		local before = calls
		engine.environment.poke(VerifyRoblox.assertInstance(node), "TextBounds", engine.types.Vector2.new(9000, 999))
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(200, 50))
		t:expect(calls):toBe(before)
		t:expect(metrics:peek().X):toBe(80)
		node.Text = "Updated"
		t:expect(metrics:peek().X):toBe(112)
		stop()
		runtime:dispose()
		t:expect(measure.pending(node)):toBe(false)
	end)
end
