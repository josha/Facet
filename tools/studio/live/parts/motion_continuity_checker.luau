--!strict
local clipping = require(game:GetService("ReplicatedStorage").FacetLive.text_clipping)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

type Use = <T>(ReadOnlyValue<T>) -> T
local TEXT = "Your selected driver is ready."

local function visible(node: GuiObject, root: Instance): boolean
	local at: Instance? = node
	while at and at ~= root do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		end
		at = at.Parent
	end
	return true
end

type FrameSample = {
	texts: { [Instance]: { number } },
	scrolls: { [Instance]: boolean },
	shown: boolean?,
	panel: { number }?,
}
type FrameChecks = { read check: (string, boolean?, unknown?) -> (), read note: (string, unknown) -> () }

local function snapshot(root: Instance, fixed: boolean?): FrameSample
	local texts: { [Instance]: { number } }, scrolls: { [Instance]: boolean } = {}, {}
	for _, node in root:GetDescendants() do
		if
			(node:IsA("TextLabel") or node:IsA("TextButton"))
			and visible(node, root)
			and node.TextTransparency < 1
			and node.Text ~= ""
		then
			local position = node.AbsolutePosition
				- (if fixed then Vector2.zero else (root :: GuiObject).AbsolutePosition)
			texts[node] = {
				node.TextBounds.X,
				node.TextBounds.Y,
				node.AbsoluteSize.X,
				node.AbsoluteSize.Y,
				position.X,
				position.Y,
			}
		elseif node:IsA("ScrollingFrame") then
			scrolls[node] = node.ScrollingEnabled
				and node.ScrollBarThickness > 0
				and node.AbsoluteCanvasSize.Y > node.AbsoluteWindowSize.Y + 1
		end
	end
	return { texts = texts, scrolls = scrolls }
end

local function checkFrames(t: FrameChecks, name: string, frames: { FrameSample })
	t.check(name .. " sampled visible frames", #frames >= 3, #frames)
	if #frames < 3 then
		return
	end
	local final = frames[#frames]
	local largest, shift, flash, count, missing = 0, 0, false, 0, false
	local example, boundsExample
	for _ in final.texts do
		count += 1
	end
	for at, frame in frames do
		for node, before in frame.texts do
			local after = final.texts[node]
			if after then
				for index = 5, 6 do
					local delta = math.abs(before[index] - after[index])
					if delta > shift then
						shift = delta
						example = { node = node.Name, before = before, after = after, frame = at, shown = frame.shown }
					end
				end
				for index = 1, 4 do
					local delta = math.abs(before[index] - after[index])
					if delta > largest then
						largest = delta
						boundsExample =
							{ node = node.Name, before = before, after = after, frame = at, shown = frame.shown }
					end
				end
			else
				missing = true
			end
		end
		for node in final.texts do
			missing = missing or frame.texts[node] == nil
		end
		for node, scrolling in frame.scrolls do
			flash = flash or (scrolling and final.scrolls[node] == false)
		end
	end
	t.check(name .. " visible text was sampled throughout", count > 0 and not missing, count)
	t.check(name .. " text keeps final bounds while visible", largest <= 1, largest)
	t.check(name .. " text keeps final position while visible", shift <= 0.5, shift)
	t.check(name .. " no temporary vertical scrollbar", not flash)
	t.note(name .. " frames", #frames)
	local samples = {}
	for _, frame in frames do
		local sample = { panel = frame.panel, shown = frame.shown, texts = {} }
		for node, bounds in frame.texts do
			sample.texts[node.Name] = bounds
		end
		table.insert(samples, sample)
	end
	t.note(name .. " frame samples", samples)
	if largest > 1 then
		t.note(name .. " bounds", boundsExample)
	end
	if shift > 0.5 then
		t.note(name .. " shift", example)
	end
	if largest > 1 or shift > 0.5 then
		local trace = {}
		for at = 1, math.min(#frames, 16) do
			trace[at] = frames[at].panel
		end
		t.note(name .. " panel trace", trace)
	end
end

local checkerCase1: Case = {
	id = "clipping-checker-rejects-label-and-canvasgroup-overflow",
	contracts = {},
	run = function(t: LiveTest)
		local stage = t.mount(function(_UI: FacetControls, Host: RobloxHost)
			return Host.Frame "ClippingFault" {
				Size = UDim2.fromOffset(180, 100),
				ClipsDescendants = true,
				Host.CanvasGroup "ClippingGroup" {
					Size = UDim2.fromOffset(160, 80),
					Host.TextLabel "AncestorOverflow" {
						Size = UDim2.fromOffset(170, 40),
						Position = UDim2.fromOffset(20, 70),
						Text = "Clipped",
						TextSize = 24,
					},
					Host.TextLabel "TextOverflow" {
						Size = UDim2.fromOffset(20, 20),
						Text = "This label cannot fit",
						TextSize = 24,
					},
					Host.TextLabel "WrappedOverflow" {
						Size = UDim2.fromOffset(120, 24),
						Text = "This wrapped label needs more than one line",
						TextWrapped = true,
						TextSize = 24,
					},
				},
			}
		end)
		local faults = clipping.inspect(stage)
		local groupPath = t.get(stage, "ClippingGroup", "CanvasGroup"):GetFullName()
		local framePath = t.get(stage, "ClippingFault", "Frame"):GetFullName()
		local label, wrapped, group, frame = false, false, false, false
		for _, fault in faults do
			wrapped = wrapped
				or (
					fault.reason == "TextFits is false"
					and string.find(fault.element, "WrappedOverflow", 1, true) ~= nil
				)
			label = label or string.find(fault.element, "TextOverflow", 1, true) ~= nil
			group = group or fault.ancestor == groupPath
			frame = frame or fault.ancestor == framePath
		end
		t.check("rejects text that does not fit", label, faults)
		t.check("rejects wrapped text that is cut", wrapped, faults)
		t.check("rejects CanvasGroup clipping", group, faults)
		t.check("rejects ClipsDescendants clipping", frame, faults)
		t.cleanup()
	end,
}
table.insert(cases, checkerCase1)

local checkerCase2: Case = {
	id = "continuity-checker-rejects-text-pop-shift-and-scrollbar-flash",
	contracts = {},
	run = function(t: LiveTest)
		local factor: NumberCell
		local extent: NumberCell
		local label: GuiObject
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			factor, extent = Compose.cell(0.94), Compose.cell(80)
			label = UI.Text { text = TEXT, TextSize = 24 }
			return Host.Frame "Fault" {
				Size = UDim2.fromOffset(300, 100),
				Host.UIScale { Scale = factor },
				label,
				Host.ScrollingFrame {
					Size = UDim2.fromOffset(300, 40),
					CanvasSize = function(use: Use)
						return UDim2.fromOffset(0, use(extent))
					end,
					ScrollBarThickness = 12,
				},
			}
		end)
		local frames = { snapshot(stage), snapshot(stage) }
		factor:set(1)
		extent:set(0)
		t.settle(4)
		table.insert(frames, snapshot(stage))
		local rejected: { [string]: boolean } = {}
		checkFrames({
			check = function(name: string, ok: boolean?)
				rejected[name] = not ok
			end,
			note = function(_name: string, _value: unknown) end,
		}, "injected", frames)
		t.check("detects an injected native text-scale pop", rejected["injected text keeps final bounds while visible"])
		t.check("detects an injected temporary scrollbar", rejected["injected no temporary vertical scrollbar"])
		label.Position = UDim2.fromOffset(1, 1)
		t.settle(2)
		local shifted = { snapshot(stage), snapshot(stage) }
		label.Position = UDim2.fromOffset(0, 0)
		t.settle(2)
		table.insert(shifted, snapshot(stage))
		checkFrames({
			check = function(name: string, ok: boolean?)
				rejected[name] = not ok
			end,
			note = function(_name: string, _value: unknown) end,
		}, "shifted", shifted)
		t.check("detects a one-pixel position shift", rejected["shifted text keeps final position while visible"])
		t.check(
			"position control keeps text bounds stable",
			not rejected["shifted text keeps final bounds while visible"]
		)
		t.cleanup()
	end,
}
table.insert(cases, checkerCase2)

return { TEXT = TEXT, cases = cases, checkFrames = checkFrames, snapshot = snapshot }
