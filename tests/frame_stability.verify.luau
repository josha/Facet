--!strict
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local stability = require("../tools/studio/live/frame_stability")
local clipping = require("../tools/studio/live/text_clipping")
local engineLib = require("./lib/native_engine")
local Lute = require("@verify/src/lute")

local function inspector(engine: engineLib.Engine): typeof(clipping)
	local globals: { [string]: unknown } = { Vector2 = engine.types.Vector2, Enum = engine.types.Enum }
	return (
		Lute.loader.new({ globals = globals }).require("tools/studio/live/text_clipping") :: unknown
	) :: typeof(clipping)
end

return function(harness: Verify.Harness)
	harness:case(
		"native text editing permits a scrolling draft and retains viewport and caption clipping checks",
		function(t)
			local engine = engineLib.new()
			local clipping = inspector(engine)
			local root = engine.new("Frame")
			engine.environment.poke(root, "AbsoluteSize", engine.types.Vector2.new(100, 100))
			root.ClipsDescendants = true
			local field = engine.new("TextBox")
			field.Parent = root
			field.Text = "A draft longer than its editing viewport"
			engine.environment.poke(field, "AbsoluteSize", engine.types.Vector2.new(80, 20))
			engine.environment.poke(field, "TextBounds", engine.types.Vector2.new(200, 20))
			engine.environment.poke(field, "TextFits", false)
			field.TextTruncate = engine.types.Enum.TextTruncate.None
			t:expect(#clipping.inspect(root)):toBe(0)
			engine.environment.poke(field, "AbsolutePosition", engine.types.Vector2.new(40, 0))
			local faults = clipping.inspect(root)
			t:expect(#faults):toBe(1)
			t:expect(faults[1].ancestor):toBe(root:GetFullName())
			engine.environment.poke(field, "AbsolutePosition", engine.types.Vector2.zero)
			local label = engine.new("TextLabel")
			label.Parent = root
			label.Text = field.Text
			engine.environment.poke(label, "AbsoluteSize", field.AbsoluteSize)
			engine.environment.poke(label, "TextBounds", field.TextBounds)
			engine.environment.poke(label, "TextFits", false)
			label.TextTruncate = engine.types.Enum.TextTruncate.None
			faults = clipping.inspect(root)
			t:expect(#faults):toBe(1)
			t:expect(faults[1].element):toBe(label:GetFullName())
			t:expect(faults[1].reason):toBe("TextFits is false")
			root:Destroy()
		end
	)
	harness:case("deliberate ellipsis permits text overflow but retains ancestor clipping checks", function(t)
		local engine = engineLib.new()
		local clipping = inspector(engine)
		local root = engine.new("Frame")
		engine.environment.poke(root, "AbsoluteSize", engine.types.Vector2.new(100, 100))
		root.ClipsDescendants = true
		local label = engine.new("TextLabel")
		label.Parent = root
		label.Text = "Deliberately truncated caption"
		engine.environment.poke(label, "AbsoluteSize", engine.types.Vector2.new(80, 20))
		engine.environment.poke(label, "TextBounds", engine.types.Vector2.new(200, 20))
		engine.environment.poke(label, "TextFits", false)
		label.TextTruncate = engine.types.Enum.TextTruncate.AtEnd
		t:expect(#clipping.inspect(root)):toBe(0)
		label.TextTruncate = engine.types.Enum.TextTruncate.None
		t:expect(clipping.inspect(root)[1].reason):toBe("TextFits is false")
		label.TextTruncate = engine.types.Enum.TextTruncate.AtEnd
		engine.environment.poke(label, "AbsolutePosition", engine.types.Vector2.new(40, 0))
		local faults = clipping.inspect(root)
		t:expect(#faults):toBe(1)
		t:expect(faults[1].ancestor):toBe(root:GetFullName())
		root:Destroy()
	end)
	harness:case("scroll viewport clipping permits partial rows but retains text and other ancestor faults", function(t)
		local engine = engineLib.new()
		local clipping = inspector(engine)
		local root = engine.new("Frame")
		engine.environment.poke(root, "AbsoluteSize", engine.types.Vector2.new(200, 200))
		root.ClipsDescendants = true
		local scroll = engine.new("ScrollingFrame")
		scroll.Parent = root
		engine.environment.poke(scroll, "AbsoluteSize", engine.types.Vector2.new(100, 100))
		scroll.ClipsDescendants = true
		local group = engine.new("CanvasGroup")
		group.Parent = scroll
		engine.environment.poke(group, "AbsoluteSize", engine.types.Vector2.new(200, 200))
		local label = engine.new("TextLabel")
		label.Parent = group
		label.Text = "Partly visible row"
		engine.environment.poke(label, "TextFits", true)
		engine.environment.poke(label, "AbsolutePosition", engine.types.Vector2.new(0, 90))
		engine.environment.poke(label, "AbsoluteSize", engine.types.Vector2.new(80, 20))
		t:expect(#clipping.inspect(root)):toBe(0)
		engine.environment.poke(label, "TextFits", false)
		t:expect(clipping.inspect(root)[1].reason):toBe("TextFits is false")
		engine.environment.poke(label, "TextFits", true)
		engine.environment.poke(root, "AbsoluteSize", engine.types.Vector2.new(100, 100))
		t:expect(#clipping.inspect(root)):toBe(0)
		engine.environment.poke(group, "AbsoluteSize", engine.types.Vector2.new(100, 100))
		t:expect(#clipping.inspect(root)):toBe(0)
		engine.environment.poke(group, "AbsoluteSize", engine.types.Vector2.new(100, 95))
		t:expect(clipping.inspect(root)[1].ancestor):toBe(group:GetFullName())
		engine.environment.poke(root, "AbsoluteSize", engine.types.Vector2.new(100, 95))
		local faults = clipping.inspect(root)
		t:expect(#faults):toBe(2)
		t:expect(faults[1].ancestor):toBe(group:GetFullName())
		t:expect(faults[2].ancestor):toBe(root:GetFullName())
		root:Destroy()
	end)
	harness:case("padded unwrapped glyphs prove fit while real padding overflow still fails", function(t)
		local engine = engineLib.new()
		local clipping = inspector(engine)
		local label = engine.new("TextButton")
		label.Text = "A padded caption"
		engine.environment.poke(FixtureRoblox.assertInstance(label), "TextFits", false)
		engine.environment.poke(label, "AbsoluteSize", engine.types.Vector2.new(100, 30))
		engine.environment.poke(label, "TextBounds", engine.types.Vector2.new(75, 20))
		local padding = engine.new("UIPadding")
		padding.PaddingLeft, padding.PaddingRight = engine.types.UDim.new(0, 10), engine.types.UDim.new(0, 10)
		padding.Parent = label
		t:expect(#clipping.inspect(label)):toBe(0)
		padding.PaddingLeft = engine.types.UDim.new(0, 26)
		t:expect(clipping.inspect(label)[1].reason):toBe("TextFits is false")
		padding.PaddingLeft = engine.types.UDim.new(0, 10)
		label.TextWrapped = true
		t:expect(clipping.inspect(label)[1].reason):toBe("TextFits is false")
		label.TextWrapped = false
		local scale = engine.new("UIScale")
		scale.Scale, scale.Parent = 2, label
		engine.environment.poke(label, "AbsoluteSize", engine.types.Vector2.new(200, 60))
		engine.environment.poke(label, "TextBounds", engine.types.Vector2.new(150, 40))
		t:expect(#clipping.inspect(label)):toBe(0)
		padding.PaddingRight = engine.types.UDim.new(0.1, 16)
		t:expect(clipping.inspect(label)[1].reason):toBe("TextFits is false")
		label:Destroy()
	end)
	harness:case("wrapped text counts as cut unless a measurement shows that it fits", function(t)
		local engine = engineLib.new()
		local lines, measures = 1, true
		local clipping = inspector(engine)
		local function measure(node: TextLabel | TextButton | TextBox, width: number): Vector2
			assert(measures, "no measurement")
			return engine.types.Vector2.new(width, lines * node.TextSize)
		end
		local label = engine.new("TextLabel")
		label.Text, label.TextWrapped, label.TextSize = "40 credits", true, 18
		engine.environment.poke(label, "TextFits", false)
		engine.environment.poke(label, "AbsoluteSize", engine.types.Vector2.new(68, 18))
		t:expect(#clipping.inspect(label, measure)):toBe(0)
		lines = 2
		t:expect(clipping.inspect(label, measure)[1].reason):toBe("TextFits is false")
		lines, measures = 1, false
		t:expect(clipping.inspect(label, measure)[1].reason):toBe("TextFits is false")
		label:Destroy()
	end)
	harness:case("explicit state changes start a new baseline and retain earlier faults", function(t)
		local tracker = stability.new()
		stability.push(tracker, { { path = "Value", rect = { 0, 0, 100, 20 } } })
		stability.push(tracker, { { path = "Value", rect = { 0, 0, 101, 20 } } })
		stability.stateChange(tracker)
		stability.push(tracker, { { path = "Value", rect = { 0, 0, 120, 20 } } })
		t:expect(#tracker.faults):toBe(1)
		stability.push(tracker, { { path = "Value", rect = { 0, 0, 121, 20 } } })
		t:expect(#tracker.faults):toBe(2)
		t:expect(tracker.faults[2].firstFrame):toBe(3)
	end)
	harness:case("frame stability catches a one-frame-late resize", function(t)
		local tracker = stability.new()
		stability.push(tracker, { { path = "Stage/Late", rect = { 0, 0, 100, 20 } } })
		stability.push(tracker, { { path = "Stage/Late", rect = { 0, 0, 101, 20 } } })
		t:expect(#tracker.faults):toBe(1)
		t:expect(tracker.faults[1].frame):toBe(2)
		t:expect(tracker.faults[1].delta[3]):toBe(1)
		for _ = 1, 30 do
			stability.push(tracker, { { path = "Stage/Late", rect = { 0, 0, 101, 20 } } })
		end
		t:expect(tracker.quiet):toBe(30)
		t:expect(#tracker.faults):toBe(1)
	end)
	harness:case("frame stability compares cumulative drift with first visibility and catches text changes", function(t)
		local tracker = stability.new()
		for _, x in { 0, 0.3, 0.6 } do
			stability.push(tracker, { { path = "Text", rect = { x, 0, 100, 20 }, text = { 40, 16 } } })
		end
		t:expect(#tracker.faults):toBe(1)
		stability.push(tracker, { { path = "Text", rect = { 0.6, 0, 100, 20 }, text = { 41, 16 } } })
		t:expect(#tracker.faults):toBe(2)
		t:expect(tracker.faults[2].textDelta):toEqual({ 1, 0 })
	end)
	harness:case("new state epochs permit input and include late appearing elements", function(t)
		local tracker = stability.new()
		stability.push(tracker, {})
		stability.push(tracker, { { path = "Panel", rect = { 8, 8, 200, 100 } } })
		stability.push(tracker, { { path = "Panel", rect = { 8.5, 8, 200, 100 } } })
		t:expect(#tracker.faults):toBe(0)
		t:expect(tracker.first.Panel.frame):toBe(2)
		t:expect(tracker.quiet):toBe(0)
	end)
end
