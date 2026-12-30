--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local selectedName = Kit.selectedName
local Lists = require(game:GetService("ReplicatedStorage").FacetLive.parts.needs_live_input_lists)
local Modals = require(game:GetService("ReplicatedStorage").FacetLive.parts.needs_live_input_modals)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type RunContext = Lists.RunContext

local t_visible = Lists.t_visible
local within = Modals.within
local modalFixture = Modals.modalFixture
local panelOf = Modals.panelOf
local cases: { Case } = Kit.joined({ Lists.cases, Modals.cases })

local function register(case: Case)
	table.insert(cases, case)
end

register({
	id = "sheet-native-selection-order",
	contracts = {},
	run = function(t: RunContext)
		local value = modalFixture(t.mount, true, {})
		value.alert:set(false)
		t.settle(30)
		local panel = panelOf(value)
		t.check("the sheet panel mounts", panel ~= nil)
		if not panel then
			return
		end
		local handle = panel:FindFirstChild("DragHandle", true)
		t.note("passive sheet parts", { pill = panel:FindFirstChild("Pill", true), handle = handle })
		t.check("the drag handle is a passive frame", handle ~= nil and handle:IsA("Frame") and not handle.Selectable)
		for _, name in { "Grabber", "First", "Second", "Third" } do
			local target = panel:FindFirstChild(name, true)
			t.check(name .. " mounts", target ~= nil)
			assert(target and target:IsA("GuiObject"))
			GuiService.SelectedObject = target
			t.settle(2)
			t.check(name .. " keeps native selection inside the panel", within(GuiService.SelectedObject, panel))
			t.check(name .. " is visible", target ~= nil and t_visible(target))
		end
		local close = panel:FindFirstChild("Close", true)
		t.check("a docked Sheet with a grabber shows no Close", close == nil or not t_visible(close))
		local grabber = panel:FindFirstChild("Grabber", true)
		local first = panel:FindFirstChild("First", true)
		t.check(
			"the grabber links Down to the first task entry",
			grabber ~= nil and grabber:IsA("GuiObject") and grabber.NextSelectionDown == first
		)
		local watched = (value) :: { connection: RBXScriptConnection }
		watched.connection:Disconnect()
		GuiService.SelectedObject = nil
	end,
})

for _, scenario in { "replacement", "ancestor-detached", "nested" } do
	register({
		id = "sheet-content-" .. scenario,
		contracts = {},
		keepGallery = false,
		run = function(t: RunContext)
			t.device({ device = "xbox", input = Enum.PreferredInput.Gamepad })
			local Compose: ComposeModule = t.Facet.Compose
			local opened, child, detail, ready =
				Compose.cell(false), Compose.cell(false), Compose.cell(false), Compose.cell(true)
			local tracked: GuiObject? = nil
			local history: { { selected: string, formerParent: string, size: Vector2 } } = {}
			local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
				local connection = GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
					local selected = GuiService.SelectedObject
					table.insert(history, {
						selected = if selected then selected:GetFullName() else "nil",
						formerParent = if tracked and tracked.Parent then tracked.Parent:GetFullName() else "nil",
						size = if selected then selected.AbsoluteSize else Vector2.zero,
					})
				end)
				Compose.cleanup(function()
					connection:Disconnect()
				end)
				return Host.Frame "Base" {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					UI.Button "Opener" { label = "Open equipment" },
					UI.Sheet {
						isPresented = opened,
						title = "Equipment",
						placement = "center",
						content = function()
							return Host.Frame "Body" {
								Size = UDim2.new(1, 0, 0, 0),
								AutomaticSize = Enum.AutomaticSize.Y,
								BackgroundTransparency = 1,
								Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder },
								Compose.show(ready, function()
									return Compose.show(detail, function()
										return UI.Button "Equip" { label = "Equip" }
									end, function()
										return Host.Frame "Branch" {
											Size = UDim2.new(1, 0, 0, 44),
											BackgroundTransparency = 1,
											UI.Button "Inspect" { label = "Inspect", Size = UDim2.fromScale(1, 1) },
										}
									end)
								end),
								Compose.show(function()
									return scenario == "ancestor-detached"
								end, function()
									return UI.Button "Spare" { label = "Spare", LayoutOrder = 2 }
								end),
								UI.Sheet {
									isPresented = child,
									title = "Details",
									placement = "center",
									content = function()
										return UI.Button "ChildAction" { label = "Continue" }
									end,
								},
							}
						end,
					},
				}
			end)
			local gui = assert(stage:FindFirstAncestorWhichIsA("LayerCollector"))
			local opener = t.get(stage, "Opener", "TextButton")
			GuiService.SelectedObject = opener
			opened:set(true)
			t.settle(20)
			local panel = t.find(gui, "SheetPanel")
			local errors: { string } = {}
			for _, node in stage:GetDescendants() do
				local problem = node:GetAttribute("FacetError")
				if problem then
					table.insert(errors, `{node:GetFullName()}: {tostring(problem)}`)
				end
			end
			t.check("the parent panel is mounted", panel ~= nil, errors)
			if not panel then
				return
			end
			local removed = t.get(panel, "Inspect", "TextButton")
			tracked = removed
			GuiService.SelectedObject = removed
			t.settle(2)
			t.note("before replacement", {
				selected = GuiService.SelectedObject,
				parent = removed.Parent,
				panel = panel,
				bounds = t.rect(removed),
			})
			t.check(
				"the original target is selected in the retained panel",
				GuiService.SelectedObject == removed and within(removed, panel)
			)
			local nested: GuiObject? = nil
			if scenario == "nested" then
				child:set(true)
				t.settle(20)
				nested = t.get(gui, "ChildAction", "TextButton")
				t.check(
					"the child owns selection",
					GuiService.SelectedObject == nested and nested ~= nil,
					selectedName()
				)
			end
			if scenario == "ancestor-detached" then
				local branch = assert(removed.Parent)
				branch.Parent = nil
				t.check(
					"the selected control stays parented to its detached ancestor",
					removed.Parent == branch and branch.Parent == nil
				)
			else
				detail:set(true)
				t.check("the selected branch is disposed", removed.Parent == nil)
			end
			t.settle(20)
			local candidate = t.maybe(t.find(panel, "Equip"), "TextButton")
			t.note("replacement candidate", {
				candidate = candidate,
				bounds = candidate and t.rect(candidate),
				selectable = candidate and candidate.Selectable,
				interactable = candidate and candidate.Interactable,
				visible = candidate and t_visible(candidate),
			})
			t.note("selection history", history)
			t.note("after replacement", {
				selected = GuiService.SelectedObject,
				removedParent = removed.Parent,
				retainedPanel = panel.Parent ~= nil,
			})
			if scenario == "nested" then
				t.check(
					"parent content replacement does not steal child focus",
					GuiService.SelectedObject == nested,
					selectedName()
				)
				child:set(false)
				t.settle(20)
			end
			local expected = if scenario == "ancestor-detached" then "Spare" else "Equip"
			local selected = GuiService.SelectedObject
			t.note(
				"recovered selection",
				{ selected = selected, parent = selected and selected.Parent, bounds = selected and t.rect(selected) }
			)
			t.check("the same parent panel is retained", t.find(gui, "SheetPanel") == panel)
			t.check(
				"selection reaches the available body action",
				selected ~= nil and selected.Name == expected,
				selectedName()
			)
			t.check(
				"the recovered target belongs to the panel and has native bounds",
				selected ~= nil
					and within(selected, panel)
					and selected.Selectable
					and selected.Interactable
					and t_visible(selected)
					and selected.AbsoluteSize.X > 0
					and selected.AbsoluteSize.Y > 0
			)
			if scenario == "replacement" then
				ready:set(false)
				t.settle(20)
				t.check("an empty body falls back to Close", selectedName() == "Close", selectedName())
				ready:set(true)
				t.settle(20)
				t.check(
					"late content replaces the provisional Close selection",
					selectedName() == "Equip",
					selectedName()
				)
			end
			opened:set(false)
			t.settle(20)
			t.note("after close", { selected = GuiService.SelectedObject, opener = opener })
			t.check("closing restores the original opener", GuiService.SelectedObject == opener, selectedName())
			GuiService.SelectedObject = nil
		end,
	})
end

register({
	id = "demo-strip-native-selection-axis",
	contracts = {},
	keepGallery = true,
	run = function(t: RunContext)
		t.device({ device = "xbox", input = Enum.PreferredInput.Gamepad })
		local api = assert(workspace:WaitForChild("FacetShowcaseAPI"))
		t.invoke(api, "show", "all-controls")
		t.invoke(api, "panel", "demos")
		t.settle(10)
		local gui = Players.LocalPlayer.PlayerGui:WaitForChild("FacetGallery")
		local tabs = gui:FindFirstChild("DemoList", true)
		local tab = tabs and tabs:FindFirstChild("Demo-all-controls", true)
		local peer = tabs and tabs:FindFirstChild("Demo-collections", true)
		t.check("both demo tabs mount", tab ~= nil and peer ~= nil)
		if not tab or not peer then
			return
		end
		assert(tab:IsA("GuiObject") and peer:IsA("GuiObject"))
		local across = peer.AbsolutePosition.X > tab.AbsolutePosition.X + tab.AbsoluteSize.X / 2
		t.note("demo strip geometry", {
			first = t.rect(tab),
			next = t.rect(peer),
			across = across,
			down = tab.NextSelectionDown,
			right = tab.NextSelectionRight,
		})
		GuiService.SelectedObject = tab
		t.settle(2)
		t.note(
			"selection before move",
			{ selected = GuiService.SelectedObject, expected = tab, clipped = t.clipped(tab) }
		)
		GuiService.SelectedObject = peer
		for frame = 1, 4 do
			t.settle(1)
			local ancestors = {}
			local at = peer.Parent
			while at and not at:IsA("LayerCollector") do
				if at:IsA("GuiObject") then
					table.insert(ancestors, {
						name = at.Name,
						rect = t.rect(at),
						visible = at.Visible,
						canvas = if at:IsA("ScrollingFrame") then at.AbsoluteCanvasSize else nil,
						window = if at:IsA("ScrollingFrame") then at.AbsoluteWindowSize else nil,
						offset = if at:IsA("ScrollingFrame") then at.CanvasPosition else nil,
					})
				end
				at = at.Parent
			end
			t.note("collections frame " .. frame, {
				ancestors = ancestors,
				rect = t.rect(peer),
				clipped = t.clipped(peer),
				selected = GuiService.SelectedObject,
			})
			t.check(
				"the collections tab stays selected on frame " .. frame,
				GuiService.SelectedObject == peer and t_visible(peer) and t.clipped(peer) ~= nil
			)
		end
		GuiService.SelectedObject = nil
	end,
})

register({
	id = "sidebar-selection-setup-keeps-open-panel",
	contracts = {},
	keepGallery = true,
	run = function(t: RunContext)
		local api = assert(workspace:WaitForChild("FacetShowcaseAPI"))
		local before = t.invoke(api, "report")
		if before.panel ~= "demos" then
			t.invoke(api, "panel", "demos")
		end
		t.settle(30)
		t.check("the Demos panel is already open before setup", t.invoke(api, "report").panel == "demos")
		for _, case in cases do
			if case.id == "sidebar-dpad-to-collections" then
				assert(case.setup)(t)
				break
			end
		end
		t.check("sidebar setup keeps the Demos panel open", t.invoke(api, "report").panel == "demos")
		t.settle(30)
		local selected = GuiService.SelectedObject
		t.note("selection after repeated setup", selected)
		t.check(
			"the initial row stays selected after the panel settles",
			selected ~= nil and selected.Name == "Demo-all-controls" and t_visible(selected)
		)
		GuiService.SelectedObject = nil
	end,
})

return cases
