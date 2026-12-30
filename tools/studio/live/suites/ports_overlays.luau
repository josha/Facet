--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local geometry = require(game:GetService("ReplicatedStorage").FacetLive.overlay_geometry)
local selectedName = Kit.selectedName
local visibleNamed = Kit.visibleNamed
local layerOf = Kit.layerOf
local Callouts = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_overlays_callouts)
local Dialogs = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_overlays_dialogs)
local Notices = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_overlays_notices)
local Snackbars = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_overlays_snackbars)
local Menus = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_overlays_menus)
type Typography = typeof(require("@repo/tools/typecheck/aliases").TypographyPatch)
type ThemeDefinition = typeof(require("@repo/tools/typecheck/aliases").ThemeDefinition)
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type RadialItem = typeof(require("@repo/tools/typecheck/aliases").RadialItem)
type ThemeCell = typeof(require("@repo/tools/typecheck/aliases").ThemeCell)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type MenuSpec = typeof(require("@repo/tools/typecheck/aliases").MenuSpec)
type StringPickerSpec = typeof(require("@repo/tools/typecheck/aliases").StringPickerSpec)
type MenuCommand = typeof(require("@repo/tools/typecheck/aliases").MenuCommand)
type RadialAction = typeof(require("@repo/tools/typecheck/aliases").StringRadialAction)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type OverlayAction = typeof(require("@repo/tools/typecheck/aliases").OverlayAction)
type SheetDetent = typeof(require("@repo/tools/typecheck/aliases").SheetDetent)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local shrink = Callouts.shrink
local whole = Callouts.whole
local lowestAction = Menus.lowestAction
local cases: { Case } = Kit.joined({ Callouts.cases, Dialogs.cases, Notices.cases, Snackbars.cases, Menus.cases })

local function register(case: Case)
	table.insert(cases, case)
end

local add = Kit.add(cases)

local interactive = Kit.planned(cases)

interactive("sheet-short-room-pad-walk", {}, "press DPadDown until Join is selected, then step walked", function(t)
	local value = {}
	local stage, built = t.openScenario("sheet", { size = Vector2.new(640, 120) })
	built.steps.lobby()
	t.settle(30)
	value.panel = visibleNamed(t, stage, "SheetPanel")
	value.room = value.panel and t.find(value.panel, "Room")
	t.check(
		"the short sheet shows with a scrolling room",
		value.room ~= nil and t.as(value.room, "ScrollingFrame").ScrollingEnabled
	)
	t.check(
		"the room is never a selection stop",
		value.room ~= nil and t.as(value.room, "ScrollingFrame").Selectable == false
	)
	t.note("first selection", selectedName())
	return value
end, {
	walked = function(t, value)
		t.settle(10)
		local last = lowestAction(value.panel, { "NotNow", "Join" })
		t.check("the pad reached the last action", GuiService.SelectedObject == last, selectedName())
		t.check(
			"the room scrolled",
			t.as(value.room, "ScrollingFrame").CanvasPosition.Y > 0,
			t.as(value.room, "ScrollingFrame").CanvasPosition
		)
		t.check(
			"the last action is in view inside the room",
			last ~= nil and whole(t, last),
			last and { t.rect(last), t.clipped(last), t.rect(value.room) }
		)
	end,
})

add("popover-capped-follows-a-shrinking-window", {}, function(t)
	local size = t.Facet.Compose.cell(Vector2.new(1280, 720))
	local opened: BooleanCell?
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		opened = Compose.cell(false)
		local rows: { TextButton } = {}
		for index = 1, 30 do
			table.insert(rows, UI.Button(`Row{index}`)({ label = `Row {index}`, LayoutOrder = index }))
		end
		return Host.Frame "Board" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Host.Frame "Spot" {
				Position = UDim2.fromOffset(100, 20),
				Size = UDim2.fromOffset(0, 0),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 1,
				UI.Popover "Capped" {
					isPresented = opened,
					onPresentedChange = function(nextValue: boolean)
						assert(opened):set(nextValue)
					end,
					trigger = UI.Button "CappedButton" { label = "Rows" },
					maxWidth = 220,
					maxHeight = 180,
					content = function(): Instance
						return Host.Frame "Rows" {
							BackgroundTransparency = 1,
							Size = UDim2.fromOffset(0, 0),
							AutomaticSize = Enum.AutomaticSize.XY,
							Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder },
							table.unpack(rows),
						}
					end,
				},
			},
		}
	end, { size = size, frames = 20 })
	assert(opened):set(true)
	t.settle(20)
	local modal = stage:FindFirstChild("CappedModal", true)
	local panel = modal and modal:FindFirstChild("Panel", true)
	t.check("the capped popover shows", panel ~= nil)
	if not panel then
		return
	end
	t.stable(t.as(panel, "Frame"))
	local p = t.rect(t.as(panel, "Frame"))
	t.check("the whole panel is at most 220 wide", p.w <= 220.5, p.w)
	t.check("the whole panel is at most 180 tall", p.h <= 180.5, p.h)
	local body = t.maybe(panel:FindFirstChild("Body", true), "ScrollingFrame")
	t.check(
		"the capped body scrolls",
		body ~= nil and body.ScrollingEnabled and body.AbsoluteCanvasSize.Y > body.AbsoluteWindowSize.Y + 1,
		body and { body.AbsoluteCanvasSize, body.AbsoluteWindowSize }
	)
	for _, width in { 600, 300 } do
		size:set(Vector2.new(width, 720))
		t.settle(20)
		t.stable(t.as(panel, "Frame"))
		local safe = shrink(t.rect(stage), 8, 8, 8, 8)
		t.check(`at {width} px the popover is still open`, assert(opened):peek() == true and panel.Parent ~= nil)
		t.inside(`at {width} px the capped panel stays inside the new safe box`, t.as(panel, "Frame"), safe, 1)
		t.check(
			`at {width} px the panel keeps its caps`,
			t.as(panel, "Frame").AbsoluteSize.X <= 220.5 and t.as(panel, "Frame").AbsoluteSize.Y <= 180.5,
			t.as(panel, "Frame").AbsoluteSize
		)
	end
end)

local function grown(t: LiveTest, base: LiveTheme, offset: number): LiveTheme
	local typography: { [string]: Typography } = {}
	for _, role in t.Facet.themes.TYPE_ROLES do
		local entry = base.metrics.typography[role]
		if entry then
			typography[role] = { size = entry.size + offset, font = entry.font, lineHeight = entry.lineHeight }
		end
	end
	local definition: ThemeDefinition = {
		base = base,
		identity = { id = `{base.identity.id}-plus-{offset}` },
		metrics = { typography = typography },
	}
	local package, report = t.Facet.themes.define(definition)
	return assert(package, report.errors[1] and report.errors[1].message)
end

add("sheet-hug-follows-live-copy", {}, function(t)
	t.device({ device = "hd_1080" })
	local copy: StringCell?
	local builds = 0
	local themeCell: ThemeCell?
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule, env)
		themeCell = env.theme
		copy = Compose.cell("Two short lines.")
		return Host.Frame "Board" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			UI.Sheet "Hug" {
				title = "Lobby",
				isPresented = Compose.cell(true),
				detent = Compose.cell("hug"),
				detents = { "hug", "large" } :: { SheetDetent },
				content = function(): Instance
					builds += 1
					return UI.Text {
						Name = "Copy",
						text = assert(copy),
						TextWrapped = true,
						Size = UDim2.fromOffset(420, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
					}
				end,
				actions = {
					{ id = "Go", label = "Go", onActivate = function(): () end } :: OverlayAction,
				},
			},
		}
	end, { size = Vector2.new(1280, 720), frames = 30 })
	local panel = visibleNamed(t, stage, "SheetPanel")
	t.check("the hug sheet shows", panel ~= nil)
	if not panel then
		return
	end
	t.stable(panel)
	local body = t.maybe(t.find(panel, "SheetContent"), "ScrollingFrame")
	local function fitsWhole(where: string)
		t.check(
			where .. ": the body shows its whole copy without scrolling",
			body ~= nil and body.AbsoluteCanvasSize.Y <= body.AbsoluteWindowSize.Y + 1,
			body and { body.AbsoluteCanvasSize, body.AbsoluteWindowSize }
		)
		local text = t.maybe(t.find(panel, "Copy"), "TextLabel")
		t.check(
			where .. ": the copy is not cut",
			text ~= nil and t.fits(text) and whole(t, text),
			text and text.TextBounds
		)
		local go = t.maybe(t.find(panel, "Go"), "TextButton")
		t.check(where .. ": the action shows in full", go ~= nil and whole(t, go))
	end
	local short = panel.AbsoluteSize.Y
	t.check("the hug sheet is shorter than the large detent", short < 720 * 0.95 - 1, short)
	fitsWhole("short copy")
	assert(copy):set(string.rep("Longer copy that wraps onto several lines. ", 8))
	t.settle(20)
	t.stable(panel)
	local tall = panel.AbsoluteSize.Y
	t.check("longer copy grows the sheet", tall > short + 10, { short, tall })
	fitsWhole("long copy")
	assert(copy):set("Two short lines.")
	t.settle(20)
	t.stable(panel)
	t.near("shorter copy shrinks it back", panel.AbsoluteSize.Y, short, 0.5)
	for cycle = 1, 2 do
		assert(copy):set(string.rep("Longer copy that wraps onto several lines. ", 8))
		t.settle(20)
		t.stable(panel)
		t.near(`growth cycle {cycle} restores the tall height`, panel.AbsoluteSize.Y, tall, 0.5)
		assert(copy):set("Two short lines.")
		t.settle(20)
		t.stable(panel)
		t.near(`shrink cycle {cycle} restores the short height`, panel.AbsoluteSize.Y, short, 0.5)
	end
	local text = t.find(panel, "Copy") :: TextLabel
	local idleReflows = 0
	local idleWatch = text:GetPropertyChangedSignal("AutomaticSize"):Connect(function()
		idleReflows += 1
	end)
	t.settle(60)
	idleWatch:Disconnect()
	t.check("resting copy does not reflow again", idleReflows == 0, idleReflows)
	assert(copy):set(string.rep("Longer copy that wraps onto several lines. ", 8))
	t.settle(20)
	t.stable(panel)
	local above = panel.AbsoluteSize.Y
	t.check("the longer copy lifts the hug sheet off its minimum height", above > short + 10, { short, above })
	assert(themeCell):set(grown(t, assert(themeCell):peek(), 14))
	t.settle(20)
	t.stable(panel)
	t.check("larger text re-measures the hug sheet taller", panel.AbsoluteSize.Y > above + 1, {
		above,
		panel.AbsoluteSize.Y,
	})
	fitsWhole("larger text")
	t.check("the content was built once", builds == 1, builds)
end)

for _, device in { "desktop", "iphone_14", "xbox" } do
	for _, kind in
		{
			"Alert",
			"Dialog",
			"Sheet",
			"Menu",
			"Popover",
			"Picker",
			"ColorPicker",
			"DateTimePicker",
			"CollapsibleView",
			"RadialMenu",
		}
	do
		register({
			id = `modal-scrim-safe-insets/{device}/{kind}`,
			contracts = {},
			run = function(t: LiveTest)
				if device ~= "desktop" then
					t.device({ device = device })
				end
				local opened: BooleanCell?
				local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule): GuiObject
					opened = Compose.cell(false)
					local function content(): Instance
						return UI.Text "Copy" {
							text = "Confirm the selected driver and race details before continuing.",
							TextWrapped = true,
							Size = UDim2.new(1, 0, 0, 0),
							AutomaticSize = Enum.AutomaticSize.Y,
						}
					end
					if kind == "Alert" then
						return UI.Alert {
							isPresented = opened,
							title = "Confirm driver",
							message = "Review the race details.",
							actions = {
								{
									id = "Cancel",
									label = "Cancel",
									role = "cancel" :: "cancel",
									onActivate = function()
										assert(opened):set(false)
									end,
								},
							},
						}
					elseif kind == "Dialog" then
						return UI.Dialog {
							isPresented = opened,
							title = "Confirm driver",
							content = content,
							onPresentedChange = function(value: boolean)
								assert(opened):set(value)
							end,
						}
					elseif kind == "Sheet" then
						return UI.Sheet {
							isPresented = opened,
							title = "Confirm driver",
							content = content,
							detent = Compose.cell("hug"),
							detents = { "hug" } :: { SheetDetent },
						}
					elseif kind == "Menu" then
						local item: MenuCommand =
							{ id = "Review", label = "Review driver", onSelect = function(): () end }
						local options: MenuSpec = {
							isPresented = opened,
							label = "Options",
							presentation = "sheet",
							items = { item },
						}
						return UI.Menu(options)
					end
					if kind == "ColorPicker" then
						return UI.ColorPicker {
							value = Color3.fromRGB(40, 100, 180),
							onChange = function(): () end,
							isPresented = opened,
							onPresentedChange = function(value: boolean)
								assert(opened):set(value)
							end,
						}
					elseif kind == "Picker" then
						local options: StringPickerSpec = {
							style = "menu",
							selected = Compose.cell("ready"),
							isPresented = opened,
							options = {
								{ value = "ready", label = "Ready" },
								{ value = "review", label = "Review driver" },
							},
						}
						return UI.Picker(options)
					elseif kind == "DateTimePicker" then
						return UI.DateTimePicker {
							value = { year = 2026, month = 10, day = 15 },
							onChange = function(): () end,
							isPresented = opened,
							onPresentedChange = function(value: boolean)
								assert(opened):set(value)
							end,
						}
					elseif kind == "CollapsibleView" then
						return UI.CollapsibleView { label = "Review driver", expanded = opened, content = content }
					elseif kind == "RadialMenu" then
						local review: RadialAction = { id = "Review", label = "Review", onSelect = function(): () end }
						local confirm: RadialAction =
							{ id = "Confirm", label = "Confirm", onSelect = function(): () end }
						local items: { RadialItem } = { review, confirm }
						return UI.RadialMenu "RadialMenu" {
							label = "Race actions",
							isPresented = opened,
							items = items,
						}
					end
					local anchor = UI.Button { label = "Details", Position = UDim2.fromOffset(40, 100) }
					return UI.Popover {
						isPresented = opened,
						trigger = anchor,
						content = content,
						compact = "popover",
						maxWidth = 280,
						onPresentedChange = function(value: boolean)
							assert(opened):set(value)
						end,
					}
				end, { emulate = false, motionLevel = "normal", environment = { preferredTextSize = "Largest" } })
				local playerGui = game:GetService("Players").LocalPlayer.PlayerGui
				local function reference(name: string, insets: Enum.ScreenInsets): (ScreenGui, Frame)
					local screen = Instance.new("ScreenGui")
					screen.Name, screen.ScreenInsets = name, insets
					screen.ClipToDeviceSafeArea = false
					screen.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
					local frame = Instance.new("Frame")
					frame.BackgroundTransparency, frame.Size, frame.Parent = 1, UDim2.fromScale(1, 1), screen
					screen.Parent = playerGui
					return screen, frame
				end
				local full, viewport = reference("FullViewport", Enum.ScreenInsets.None)
				local core, safe = reference("CoreSafe", Enum.ScreenInsets.CoreUISafeInsets)
				local host = stage:FindFirstAncestorWhichIsA("ScreenGui")
				local clipped = assert(host).ClipToDeviceSafeArea
				assert(opened):set(true)
				t.settle(90)
				local layer = layerOf(stage)
				local catcher = t.maybe(t.find(assert(layer), "DismissTarget"), "TextButton")
				local scrim = t.maybe(t.find(assert(layer), "Scrim"), "ScrollingFrame")
				local panel = t.maybe(
					t.find(
						assert(layer),
						if kind == "Alert"
							then "AlertPanel"
							elseif kind == "Sheet" then "SheetPanel"
							elseif kind == "Menu" or kind == "Picker" then "MenuPanel"
							elseif kind == "DateTimePicker" then "CalendarSurface"
							elseif kind == "CollapsibleView" then "Expanded"
							elseif kind == "RadialMenu" then "RadialPanel"
							else "Panel"
					),
					"GuiObject"
				)
				t.check(
					"modal panel and scrim are presented",
					catcher ~= nil and panel ~= nil and t.visible(panel) == true
				)
				if catcher and panel then
					geometry.scrim(t, assert(scrim), viewport, safe, panel, kind == "Sheet")
					if kind == "Sheet" then
						local copy = t.maybe(t.find(panel, "Copy"), "TextLabel")
						local check: (string, boolean, unknown?) -> () = t.check
						check(
							"bottom sheet content stays inside core and device safe insets",
							copy ~= nil
								and copy.AbsolutePosition.Y >= safe.AbsolutePosition.Y - 1
								and copy.AbsolutePosition.Y + copy.AbsoluteSize.Y
									<= safe.AbsolutePosition.Y + safe.AbsoluteSize.Y + 1,
							copy and { copy.AbsolutePosition.Y, copy.AbsoluteSize.Y }
						)
					end
					t.check(
						"dismissal input stays inside safe bounds",
						catcher.AbsolutePosition.Y >= safe.AbsolutePosition.Y - 1
					)
					t.check(
						"fullscreen scrim blocks input without dismissing",
						scrim ~= nil and scrim.Active and not scrim:IsA("GuiButton")
					)
					t.check(
						"scrim can paint into device unsafe areas",
						assert(host).ScreenInsets == Enum.ScreenInsets.None or not host.ClipToDeviceSafeArea
					)
				end
				assert(opened):set(false)
				t.settle(60)
				t.check("closing restores device clipping policy", assert(host).ClipToDeviceSafeArea == clipped)
				full:Destroy()
				core:Destroy()
				t.cleanup()
			end,
		})
	end
end
return cases
