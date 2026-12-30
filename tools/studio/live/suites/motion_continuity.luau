--!strict
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type StringPickerSpec = typeof(require("@repo/tools/typecheck/aliases").StringPickerSpec)
type MenuSpec = typeof(require("@repo/tools/typecheck/aliases").MenuSpec)
type DialogAction = typeof(require("@repo/tools/typecheck/aliases").DialogAction)

type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type AlertAction = typeof(require("@repo/tools/typecheck/aliases").AlertAction)
type OverlayAction = typeof(require("@repo/tools/typecheck/aliases").OverlayAction)
type MenuItem = typeof(require("@repo/tools/typecheck/aliases").MenuItem)
type SheetDetent = typeof(require("@repo/tools/typecheck/aliases").SheetDetent)
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
type Use = <T>(ReadOnlyValue<T>) -> T
type Case = typeof(require("@repo/tools/typecheck/live").Case)
local cases: { Case } = {}
local function menu(UI: FacetControls, spec: MenuSpec): GuiObject
	return UI.Menu(spec)
end
local function picker(UI: FacetControls, spec: StringPickerSpec): GuiObject
	return UI.Picker(spec)
end
local TEXT = "Your selected driver is ready."
local clipping = require(game:GetService("ReplicatedStorage").FacetLive.text_clipping)
local geometry = require(game:GetService("ReplicatedStorage").FacetLive.overlay_geometry)

local function rendered(t: LiveTest)
	t.settle(1)
	task.defer(coroutine.running())
	coroutine.yield()
end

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

for _, kind in
	{ "Alert", "Dialog", "Menu", "Popover", "Callout", "Help", "Sheet", "CollapsibleView", "Toast" } :: { "Alert" | "Callout" | "CollapsibleView" | "Dialog" | "Help" | "Menu" | "Popover" | "Sheet" | "Toast" }
do
	local case: Case = {
		id = string.lower(kind) .. "-entrance-continuity",
		contracts = {},
		run = function(t: LiveTest)
			for _, motion in { "normal", "limited", "none" } do
				for _, shape in { Vector2.new(960, 720), Vector2.new(390, 720) } do
					for _, textSize in { "Medium", "Large", "Larger", "Largest" } do
						local large = textSize ~= "Medium"
						local copy = if large
							then TEXT .. " Please confirm the selected driver and race details before continuing."
							else TEXT
						local theme = t.themes[1]
						if large then
							for _, entry in t.themes do
								if entry.name == "scifi_hud" then
									theme = entry
								end
							end
						end
						local open: BooleanCell
						local trigger: GuiObject
						local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
							open = Compose.cell(false)
							local function content(): Instance
								return UI.Text "Copy" {
									text = copy,
									TextSize = if large then 36 else 24,
									TextWrapped = true,
									Size = UDim2.new(1, 0, 0, 0),
									AutomaticSize = Enum.AutomaticSize.Y,
								}
							end
							local function change(value: boolean)
								open:set(value)
							end
							trigger = UI.Button "Anchor" {
								label = "Open",
								Position = UDim2.fromOffset(40, 100),
								help = if kind == "Help" then copy else nil,
							}
							local overlay: GuiObject?
							if kind == "Alert" then
								overlay = UI.Alert {
									isPresented = open,
									title = "Start this race?",
									message = copy,
									actions = {
										{
											id = "Cancel",
											label = "Cancel",
											role = "cancel" :: "cancel",
											onActivate = function()
												open:set(false)
											end,
										} :: AlertAction,
									},
								}
							elseif kind == "Dialog" then
								overlay = UI.Dialog {
									isPresented = open,
									onPresentedChange = change,
									title = "Start this race?",
									content = content,
									actions = {
										{
											id = "Cancel",
											label = "Cancel",
											role = "cancel" :: "cancel",
											onActivate = function()
												open:set(false)
											end,
										} :: DialogAction,
									},
								}
							elseif kind == "Menu" then
								overlay = menu(UI, {
									isPresented = open,
									label = "Options",
									Position = UDim2.fromOffset(40, shape.Y - 80),
									presentation = if shape.X < 600 then "sheet" :: "sheet" else "menu" :: "menu",
									items = {
										{ id = "Start", label = copy, onSelect = function() end } :: MenuItem,
									},
								})
							elseif kind == "Popover" then
								overlay = UI.Popover {
									isPresented = open,
									onPresentedChange = change,
									trigger = trigger :: GuiButton,
									content = content,
									maxWidth = 340,
								}
							elseif kind == "Callout" then
								overlay = UI.Callout {
									isPresented = open,
									anchor = trigger :: GuiObject,
									content = content,
									onRetire = function()
										open:set(false)
									end,
								}
							elseif kind == "Sheet" then
								overlay = UI.Sheet {
									isPresented = open,
									detent = Compose.cell("hug"),
									detents = { "hug" } :: { SheetDetent },
									content = content,
									title = "Details",
								}
							elseif kind == "CollapsibleView" then
								overlay = UI.CollapsibleView { label = copy, expanded = open, content = content }
							elseif kind == "Toast" then
								overlay = UI.Toast {
									isPresented = open,
									onPresentedChange = change,
									message = copy,
									duration = 10,
								}
							end
							return Host.Frame {
								Size = UDim2.fromScale(1, 1),
								BackgroundTransparency = 1,
								overlay or trigger,
								if kind ~= "Popover" and overlay then trigger else nil,
							}
						end, {
							size = shape,
							theme = theme.package,
							motionLevel = motion,
							environment = {
								preferredInput = "Gamepad",
								displaySize = "Large",
								preferredTextSize = textSize,
							},
						})
						local layer = stage:FindFirstAncestorWhichIsA("LayerCollector")
						if kind == "Help" then
							game:GetService("GuiService").SelectedObject = trigger
						else
							open:set(true)
						end
						local names = {
							Alert = "AlertPanel",
							Dialog = "Panel",
							Menu = "MenuPanel",
							Popover = "Panel",
							Callout = "CalloutPanel",
							Help = "Help",
							Sheet = "SheetPanel",
							CollapsibleView = "Expanded",
							Toast = "ToastRow",
						}
						local frames = {}
						local started = os.clock()
						local firstVisible: number? = nil
						while os.clock() - started < 10 and (firstVisible == nil or os.clock() - firstVisible < 1.2) do
							rendered(t)
							local panel = t.find(assert(layer), names[kind])
							if panel and panel:IsA("GuiObject") then
								local fade = panel:FindFirstChild("FadePaint")
									or panel:FindFirstChild("PresentationFade")
								local alpha = if fade
									then t.as(fade, "UIGradient").Transparency.Keypoints[1].Value
									else 0
								local _, sampled = clipping.inspect(panel)
								if alpha < 0.95 and t.visible(panel) and sampled > 0 then
									firstVisible = firstVisible or os.clock()
									local frame = snapshot(
										panel,
										kind ~= "Sheet"
											and (kind ~= "Menu" or shape.X >= 600)
											and kind ~= "Toast"
											and kind ~= "CollapsibleView"
									)
									frame.shown = t.visible(panel)
									frame.panel = {
										panel.AbsolutePosition.X,
										panel.AbsolutePosition.Y,
										panel.AbsoluteSize.X,
										panel.AbsoluteSize.Y,
										alpha,
									}
									table.insert(frames, frame)
								end
							end
						end
						t.note(
							`{kind}/{motion}/{shape.X}/{theme.name}/{textSize} first visible text after seconds`,
							if firstVisible then firstVisible - started else nil
						)
						if kind == "Toast" then
							local row = t.maybe(t.find(assert(layer), "ToastRow"), "Frame")
							local message = row and t.find(row, "Message")
							t.check(
								`Toast/{motion}/{shape.X}/{theme.name} fits its presentation width`,
								row and row.AbsoluteSize.X <= shape.X - 31,
								row and row.AbsoluteSize.X
							)
							t.check(
								`Toast/{motion}/{shape.X}/{theme.name} message fits`,
								message and t.as(message, "TextLabel").TextFits
							)
						end
						local finalPanel = t.maybe(t.find(assert(layer), names[kind]), "Frame")
						t.check("settled panel exists", finalPanel ~= nil)
						if finalPanel then
							local faults, sampled = clipping.inspect(finalPanel)
							t.check("settled panel has visible text", sampled > 0, sampled)
							if sampled == 0 then
								local hidden = {}
								local at: Instance? = finalPanel
								while at do
									if at:IsA("GuiObject") then
										table.insert(hidden, {
											path = at:GetFullName(),
											visible = at.Visible,
											size = tostring(at.AbsoluteSize),
											position = tostring(at.AbsolutePosition),
											transparency = if at:IsA("CanvasGroup") then at.GroupTransparency else nil,
										})
									end
									at = at.Parent
								end
								t.note(`{kind}/{motion}/{shape.X}/{theme.name}/{textSize} hidden panel`, hidden)
							end
							t.check(`{kind}/{motion}/{shape.X}/{textSize} text is not clipped`, #faults == 0, faults)
							if
								kind == "Help"
								or kind == "Callout"
								or kind == "Popover"
								or (kind == "Menu" and shape.X >= 600)
							then
								local anchored = if kind == "Menu" then t.find(stage, "Trigger") else trigger
								local tail = t.maybe(
									t.find(
										assert(layer),
										if kind == "Help"
											then "HelpTail"
											elseif kind == "Callout" then "Arrow"
											else "Tail"
									),
									"GuiObject"
								)
								local gap = if kind == "Menu"
									then 4
									else (if kind == "Help" then 6 else 8) + theme.package.metrics.space.m * math.sqrt(
										2
									) / 2
								geometry.attachment(
									t,
									finalPanel,
									t.as(anchored, "TextButton"),
									t.get(stage, "Screen", "Frame"),
									gap,
									tail
								)
							end
						end
						checkFrames(t, `{kind}/{motion}/{shape.X}/{theme.name}/{textSize}`, frames)
						if textSize == "Largest" and motion == "normal" then
							if kind == "Help" then
								game:GetService("GuiService").SelectedObject = nil
							else
								open:set(false)
							end
							local lag, closing = 0, os.clock()
							while os.clock() - closing < 1 do
								t.settle(1)
								local panel = t.find(assert(layer), names[kind])
								if panel == nil then
									break
								end
								local paint = t.maybe(panel:FindFirstChild("FadePaint"), "UIGradient")
								if paint then
									for _, child in panel:GetChildren() do
										if child:IsA("UIShadow") and child.Enabled then
											lag = math.max(
												lag,
												paint.Transparency.Keypoints[1].Value - child.Transparency
											)
										end
									end
								end
							end
							t.check(`{kind}/{shape.X} shadow fades with the panel`, lag <= 0.01, lag)
						end
						t.cleanup()
					end
				end
			end
		end,
	}
	table.insert(cases, case)
end
for _, kind in { "Help", "Callout", "Popover", "Menu", "Picker" } do
	local case: Case = {
		id = string.lower(kind) .. "-settled-attachment",
		contracts = {},
		run = function(t: LiveTest)
			for _, preference in Enum.PreferredTextSize:GetEnumItems() do
				for _, width in { 960, 390 } do
					for _, location in { Vector2.new(8, 8), Vector2.new(width - 100, 320), Vector2.new(40, 600) } do
						local opened: BooleanCell
						local anchor: GuiObject
						local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
							opened = Compose.cell(false)
							local copy = TEXT
								.. " Please confirm the selected driver and race details before continuing."
							anchor = UI.Button "Anchor" {
								label = "Open",
								Position = UDim2.fromOffset(location.X, location.Y),
								help = if kind == "Help" then copy else nil,
							}
							local function content(): Instance
								return UI.Text "Copy" {
									text = copy,
									TextSize = 36,
									TextWrapped = true,
									Size = UDim2.new(1, 0, 0, 0),
									AutomaticSize = Enum.AutomaticSize.Y,
								}
							end
							local overlay: GuiObject? = nil
							if kind == "Popover" then
								overlay = UI.Popover {
									isPresented = opened,
									trigger = anchor,
									content = content,
									compact = "popover",
									maxWidth = 280,
									onPresentedChange = function(value: boolean)
										opened:set(value)
									end,
								}
							elseif kind == "Callout" then
								overlay = UI.Callout {
									isPresented = opened,
									anchor = anchor,
									content = content,
									onRetire = function()
										opened:set(false)
									end,
								}
							elseif kind == "Menu" then
								overlay = menu(UI, {
									isPresented = opened,
									trigger = function()
										return t.as(anchor, "TextButton")
									end,
									presentation = "menu",
									items = {
										{ id = "Ready", label = copy, onSelect = function() end } :: MenuItem,
									},
								})
							elseif kind == "Picker" then
								overlay = picker(UI, {
									isPresented = opened,
									selected = Compose.cell("ready"),
									style = "menu",
									Position = UDim2.fromOffset(location.X, location.Y),
									options = {
										{ value = "ready", label = "Ready" },
										{ value = "details", label = copy },
									},
								})
							end
							return Host.Frame {
								Size = UDim2.fromScale(1, 1),
								BackgroundTransparency = 1,
								overlay or anchor,
								if overlay
										and kind ~= "Popover"
										and kind ~= "Menu"
										and kind ~= "Picker"
									then anchor
									else nil,
							}
						end, {
							size = Vector2.new(width, 720),
							environment = { preferredTextSize = preference.Name },
							motionLevel = "normal",
						})
						local layer = stage:FindFirstAncestorWhichIsA("LayerCollector")
						if kind == "Picker" then
							anchor = t.get(stage, "Trigger", "TextButton")
						end
						if kind == "Help" then
							game:GetService("GuiService").SelectedObject = t.as(anchor, "TextButton")
						else
							opened:set(true)
						end
						local name = if kind == "Help"
							then "Help"
							elseif kind == "Callout" then "CalloutPanel"
							elseif kind == "Popover" then "Panel"
							else "MenuPanel"
						local panel
						local started = os.clock()
						repeat
							t.settle(1)
							panel = t.find(assert(layer), name)
						until (panel and os.clock() - started >= 1.2 and select(2, clipping.inspect(panel)) > 0)
							or os.clock() - started >= 10
						if panel then
							t.stable(t.as(panel, "Frame"), 8)
						end
						local note: (string, unknown) -> () = t.note
						note(
							"attachment variant",
							{ kind = kind, width = width, preference = preference.Name, x = location.X, y = location.Y }
						)
						t.check("anchored panel is visible", panel ~= nil and t.visible(panel) == true)
						if panel then
							local tailName = if kind == "Help"
								then "HelpTail"
								elseif kind == "Callout" then "Arrow"
								else "Tail"
							local tail = t.maybe(t.find(assert(layer), tailName), "GuiObject")
							local side: number = t.themes[1].package.metrics.space.m
							local gap = if kind == "Menu" or kind == "Picker"
								then 4
								else (if kind == "Help" then 6 else 8) + side * math.sqrt(2) / 2
							local variant = `{kind}/{width}/{preference.Name}/{location.X}/{location.Y}`
							if kind == "Picker" and width < 600 then
								t.note(variant .. " presentation", "adaptive sheet")
								t.inside(
									variant .. " sheet stays inside safe area",
									t.as(panel, "GuiBase2d"),
									t.rect(t.get(stage, "Screen", "GuiBase2d")),
									0.5
								)
							else
								geometry.attachment(
									{
										check = function(name: string, ok: boolean, detail: unknown?)
											t.check(variant .. " " .. name, ok, detail)
										end,
									},
									t.as(panel, "Frame"),
									t.as(anchor, "TextButton"),
									t.as(t.find(stage, "Screen"), "Frame"),
									gap,
									tail
								)
							end
							local faults = clipping.inspect(panel)
							t.check("anchored overlay text is not clipped", #faults == 0, faults)
						end
						t.cleanup()
					end
				end
			end
		end,
	}
	table.insert(cases, case)
end
return cases
