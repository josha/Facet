--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local clipping = require(game:GetService("ReplicatedStorage").FacetLive.text_clipping)
local geometry = require(game:GetService("ReplicatedStorage").FacetLive.overlay_geometry)
local Checker = require(game:GetService("ReplicatedStorage").FacetLive.parts.motion_continuity_checker)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type StringPickerSpec = typeof(require("@repo/tools/typecheck/aliases").StringPickerSpec)
type MenuSpec = typeof(require("@repo/tools/typecheck/aliases").MenuSpec)
type DialogAction = typeof(require("@repo/tools/typecheck/aliases").DialogAction)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type AlertAction = typeof(require("@repo/tools/typecheck/aliases").AlertAction)
type MenuItem = typeof(require("@repo/tools/typecheck/aliases").MenuItem)
type SheetDetent = typeof(require("@repo/tools/typecheck/aliases").SheetDetent)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local TEXT = Checker.TEXT
local snapshot = Checker.snapshot
local checkFrames = Checker.checkFrames
local cases: { Case } = Kit.joined({ Checker.cases })

local function menu(UI: FacetControls, spec: MenuSpec): GuiObject
	return UI.Menu(spec)
end

local function picker(UI: FacetControls, spec: StringPickerSpec): GuiObject
	return UI.Picker(spec)
end

local function rendered(t: LiveTest)
	t.settle(1)
	task.defer(coroutine.running())
	coroutine.yield()
end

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
