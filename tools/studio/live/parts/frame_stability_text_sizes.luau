--!strict
local RunService = game:GetService("RunService")
local Observer = require(game:GetService("ReplicatedStorage").FacetLive.parts.frame_stability_observer)
local Resizes = require(game:GetService("ReplicatedStorage").FacetLive.parts.frame_stability_resizes)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type CivilDate = typeof(require("@repo/tools/typecheck/aliases").CivilDate)
type NoticeSpec = typeof(require("@repo/tools/typecheck/aliases").NoticeSpec)
type MenuItem = typeof(require("@repo/tools/typecheck/aliases").MenuItem)
type T = Observer.T
type Case = Resizes.Case

local visible = Observer.visible
local observe = Observer.observe
local cases: { Case } = {}

local function add(case: Case)
	table.insert(cases, case)
end

add({
	id = "native-notice-insertion-keeps-first-visible-neighbours",
	contracts = {},
	keepGallery = false,
	run = function(t: T)
		local show: (() -> ())? = nil
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			local shown = Compose.cell(false)
			show = function()
				shown:set(true)
			end
			return Host.Frame {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 16) },
				UI.Text { text = "Updates", textRole = "heading", LayoutOrder = 1 },
				Compose.show(shown, function()
					local spec: NoticeSpec = {
						LayoutOrder = 2,
						appearance = "emphasis",
						title = "Update available",
						message = "A new track pack is ready to install.",
						link = { label = "Release notes", onActivate = function() end },
						actions = { { id = "Install", label = "Install", onActivate = function() end } },
						onDismiss = function() end,
					}
					return UI.Notice "Update"(spec)
				end),
				UI.Button "Below" { label = "Continue", LayoutOrder = 3 },
			}
		end, { size = Vector2.new(768, 1024), environment = { preferredTextSize = "Largest" }, frames = 60 })
		observe(t, "notice insertion", function()
			return stage
		end, assert(show))
		local notice = assert(stage:FindFirstChild("Update", true)) :: Frame
		local action = assert(notice:FindFirstChild("Install", true)) :: GuiObject
		t.check("the prepared notice is visible", visible(notice, stage))
		t.check("the notice action is visible and selectable", visible(action, stage) and action.Selectable)
		t.check("the notice has its full content height", notice.AbsoluteSize.Y > 44, notice.AbsoluteSize)
		t.cleanup()
	end,
})

for _, viewport in
	{ { name = "phone", size = Vector2.new(390, 844) }, { name = "desktop", size = Vector2.new(1280, 720) } }
do
	for _, corner in
		{ { name = "bottom-right", anchor = Vector2.new(1, 1) }, { name = "top-left", anchor = Vector2.new(0, 0) } }
	do
		for _, kind in { "menu", "popover", "picker", "callout" } do
			add({
				id = `overlay-first-frame/{kind}/{corner.name}/{viewport.name}`,
				contracts = {},
				keepGallery = false,
				run = function(t: T)
					local open: (() -> ())? = nil
					local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
						local presented = Compose.cell(false)
						open = function()
							presented:set(true)
						end
						local target = UI.Button "Target" { label = "Lap times" }
						local overlay = if kind == "picker"
							then UI.Picker "Corner" {
								isPresented = presented,
								selected = Compose.cell("street"),
								style = "menu",
								options = {
									{ value = "street", label = "Street" },
									{ value = "rally", label = "Rally" },
									{ value = "sport", label = "Sport" },
									{ value = "drift", label = "Drift" },
								},
							}
							elseif kind == "callout" then target
							elseif kind == "menu" then UI.Menu "Corner" {
								label = "Options",
								isPresented = presented,
								items = {
									{ id = "rename", label = "Rename", onSelect = function() end } :: MenuItem,
									{ id = "share", label = "Share", onSelect = function() end } :: MenuItem,
									{ id = "archive", label = "Archive", onSelect = function() end } :: MenuItem,
									{ id = "delete", label = "Delete", onSelect = function() end } :: MenuItem,
								},
							}
							else UI.Popover "Corner" {
								isPresented = presented,
								onPresentedChange = function(nextValue: boolean)
									presented:set(nextValue)
								end,
								trigger = UI.Button "Open" { label = "Details" },
								content = function(): Instance
									return UI.Text {
										text = "Lap times are saved after each race and synced to every device.",
										wrap = true,
									}
								end,
							}
						return Host.Frame {
							Size = UDim2.fromScale(1, 1),
							BackgroundTransparency = 1,
							Host.UIPadding {
								PaddingTop = UDim.new(0, 12),
								PaddingBottom = UDim.new(0, 12),
								PaddingLeft = UDim.new(0, 12),
								PaddingRight = UDim.new(0, 12),
							},
							Host.Frame "Anchor" {
								AnchorPoint = corner.anchor,
								Position = UDim2.fromScale(corner.anchor.X, corner.anchor.Y),
								Size = UDim2.fromOffset(0, 0),
								AutomaticSize = Enum.AutomaticSize.XY,
								BackgroundTransparency = 1,
								overlay,
							},
							if kind == "callout"
								then UI.Callout {
									anchor = target,
									isPresented = presented,
									onRetire = function()
										presented:set(false)
									end,
									content = function()
										return UI.Text { text = "Your best lap is saved after every race.", wrap = true }
									end,
								}
								else nil,
						}
					end, {
						size = viewport.size,
						frames = 30,
						motionLevel = if kind == "callout"
								or ((kind == "menu" or kind == "picker") and viewport.name == "phone")
							then "none"
							else "normal",
					})
					observe(t, `{kind} opens at the {corner.name}`, function()
						return stage
					end, assert(open))
					t.cleanup()
				end,
			})
		end
	end
end

for _, textSize in { "Medium", "Largest" } do
	add({
		id = "native-calendar-first-visible-glyphs/" .. textSize,
		contracts = {},
		keepGallery = false,
		run = function(t: T)
			local show: (() -> ())? = nil
			local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
				local shown = Compose.cell(false)
				local raceDay: CivilDate = { year = 2026, month = 10, day = 17 }
				show = function()
					shown:set(true)
				end
				return Host.Frame {
					BackgroundTransparency = 1,
					Position = UDim2.fromOffset(24, 24),
					Size = UDim2.fromOffset(360, 100),
					UI.DateTimePicker "Date" {
						label = "Race day",
						value = raceDay,
						isPresented = shown,
						onPresentedChange = function(value: boolean)
							shown:set(value)
						end,
						onChange = function() end,
					},
				}
			end, { size = Vector2.new(768, 1024), environment = { preferredTextSize = textSize }, frames = 60 })
			observe(t, "calendar insertion", function()
				return stage
			end, assert(show))
			local surface = assert(stage:FindFirstChild("CalendarSurface", true)) :: GuiObject
			t.check("the prepared calendar is visible", visible(surface, stage))
			local days = 0
			for _, node in surface:GetDescendants() do
				if node:IsA("TextLabel") and node.Name == "Day" and visible(node, stage) then
					days += 1
				end
			end
			t.check("the calendar paints its day grid", days >= 28, days)
			t.cleanup()
		end,
	})
	add({
		id = "native-calendar-time-validation-placement/" .. textSize,
		contracts = {},
		keepGallery = false,
		run = function(t: T)
			local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
				local start: CivilDate = { year = 2026, month = 10, day = 17, hour = 12, minute = 30 }
				return Host.Frame {
					Position = UDim2.fromOffset(24, 900),
					Size = UDim2.fromOffset(360, 100),
					UI.DateTimePicker "Date" {
						label = "Starts",
						value = start,
						onChange = function() end,
						time = true,
						isPresented = Compose.cell(true),
					},
				}
			end, { size = Vector2.new(768, 1024), environment = { preferredTextSize = textSize }, frames = 60 })
			local surface = assert(stage:FindFirstChild("CalendarSurface", true))
			local hour = assert(surface:FindFirstChild("Hour", true))
			local field = assert(hour:FindFirstChild("Field", true)) :: TextBox
			local live = (require :: (ModuleScript) -> { press: ({ string }, number?) -> string })(
				game:GetService("ReplicatedStorage").FacetLive :: ModuleScript
			)
			observe(t, "calendar time validation", function()
				return stage
			end, function()
				field:CaptureFocus()
				field.Text = "invalid"
				live.press({ "Return" })
			end)
			local validation = assert(hour:FindFirstChild("Validation", true)) :: TextLabel
			t.check("the calendar shows the invalid time message", validation.Text ~= "" and visible(validation, stage))
			t.cleanup()
		end,
	})
end

add({
	id = "negative-native-sample-errors-fail-the-observation",
	contracts = {},
	keepGallery = false,
	run = function(t: T)
		local stage = t.mount(function(_UI: FacetControls, Host: RobloxHost)
			return Host.Frame { Size = UDim2.fromOffset(80, 20) }
		end, { frames = 0 })
		local samples = 0
		local ok, problem = pcall(function()
			observe(t, "sample failure", function()
				samples += 1
				if samples == 2 then
					error("native sample failure")
				end
				return stage
			end, function() end)
		end)
		t.check(
			"a native sample error fails the observation",
			not ok and string.find(tostring(problem), "native sample failure", 1, true) ~= nil
		)
		t.cleanup()
	end,
})

add({
	id = "negative-gradient-mask-does-not-hide-a-late-visible-resize",
	contracts = {},
	keepGallery = false,
	run = function(t: T)
		local stage: GuiObject? = nil
		local fault: Frame? = nil
		local mask: UIGradient? = nil
		local tracker = observe(t, "gradient negative", function()
			return stage
		end, function()
			stage = t.mount(function(_UI: FacetControls, Host: RobloxHost)
				mask = Host.UIGradient { Transparency = NumberSequence.new(1) }
				fault = Host.Frame "Masked" { Size = UDim2.fromOffset(100, 20), mask :: UIGradient }
				return fault :: Frame
			end, { frames = 0 })
			RunService.PreRender:Wait()
			RunService.Heartbeat:Wait()
			local frame, gradient = assert(fault), assert(mask)
			frame.Size = UDim2.fromOffset(101, 20)
			RunService.PreRender:Wait()
			RunService.Heartbeat:Wait()
			gradient.Transparency = NumberSequence.new(0)
			RunService.PreRender:Wait()
			RunService.Heartbeat:Wait()
			frame.Size = UDim2.fromOffset(102, 20)
		end, true)
		t.check("only the visible resize fails", #tracker.faults == 1, tracker.faults)
		t.check(
			"the visible resize has one pixel delta",
			tracker.faults[1] ~= nil and tracker.faults[1].delta[3] == 1,
			tracker.faults
		)
		t.cleanup()
	end,
})
add({
	id = "zstack-hugging-alignment",
	contracts = {},
	keepGallery = false,
	run = function(t: T)
		local stage: GuiObject? = nil
		local pile: Frame? = nil
		observe(t, "hugging overlap", function()
			return stage
		end, function()
			stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
				local node = UI.ZStack "Overlap" {
					alignH = "end",
					alignV = "end",
					Host.Frame "Card" {
						Size = UDim2.fromOffset(60, 40),
					},
					Host.Frame "Dot" {
						Size = UDim2.fromOffset(16, 16),
					},
				}
				pile = node
				return node
			end, { frames = 0 })
		end)
		local node = assert(pile)
		t.check("overlap hugs its largest child", node.AbsoluteSize == Vector2.new(60, 40), node.AbsoluteSize)
		local dot = assert(node:FindFirstChild("Dot", true)) :: Frame
		t.check(
			"overlap aligns the smaller child",
			dot.AbsolutePosition - node.AbsolutePosition == Vector2.new(44, 24),
			dot.AbsolutePosition - node.AbsolutePosition
		)
		t.cleanup()
	end,
})

return { cases = cases }
