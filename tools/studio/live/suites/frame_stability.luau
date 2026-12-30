--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local storage = game:GetService("ReplicatedStorage")
local Observer = require(game:GetService("ReplicatedStorage").FacetLive.parts.frame_stability_observer)
local Resizes = require(game:GetService("ReplicatedStorage").FacetLive.parts.frame_stability_resizes)
local TextSizes = require(game:GetService("ReplicatedStorage").FacetLive.parts.frame_stability_text_sizes)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type FrameNativeProps = typeof(require("@repo/tools/typecheck/aliases").FrameNativeProps)
type StringPickerOption = typeof(require("@repo/tools/typecheck/aliases").StringPickerOption)
type Context = Observer.Context
type T = Observer.T
type Case = Resizes.Case

local visible = Observer.visible
local observe = Observer.observe
local cases: { Case } = Kit.joined({ Resizes.cases, TextSizes.cases })

local function add(case: Case)
	table.insert(cases, case)
end

type Page = { id: string, tab: string? }
type Entry = { id: string, kind: string, module: string }
type Fixture = { groups: { { id: string, tabs: { { id: string } } } }? }

local function pages(): { Page }
	local screen = (require :: (Instance) -> { list: () -> { Entry } })(
		storage:WaitForChild("Gallery"):WaitForChild("screen")
	)
	local listed = screen.list()
	local added = workspace:GetAttribute("Facet_Demos")
	if type(added) == "string" then
		for _, entry in HttpService:JSONDecode(added) :: { Entry } do
			table.insert(listed, entry)
		end
	end
	local out: { Page } = {}
	for _, entry in listed do
		local module = if entry.kind == "fixture" then storage.FacetScenarios:FindFirstChild(entry.module) else nil
		local fixture = if module then (require :: (Instance) -> Fixture)(module) else nil
		if fixture and fixture.groups then
			for _, group in fixture.groups do
				for _, tab in group.tabs do
					table.insert(out, { id = entry.id, tab = `{group.id}/{tab.id}` })
				end
			end
		else
			table.insert(out, { id = entry.id })
		end
	end
	return out
end

local viewports = {
	{ name = "phone", width = 390, height = 844 },
	{ name = "tablet", width = 768, height = 1024 },
	{ name = "desktop", width = 1440, height = 900 },
}
for _, viewport in viewports do
	add({
		id = `live-readouts-keep-neighbours/{viewport.name}`,
		contracts = {},
		keepGallery = false,
		run = function(t: T)
			local update: ((string, number, number) -> ())? = nil
			local rows: { { readout: GuiObject, neighbour: GuiObject } } = {}
			t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
				local words, progress = Compose.cell("88888"), Compose.cell(1)
				local now = 1
				update = function(text: string, value: number, at: number)
					words:set(text)
					progress:set(value)
					now = at
				end
				local children: { Instance } = {}
				local controls: { GuiObject } = {
					UI.Text { text = words },
					UI.Timer {
						deadline = 6000,
						now = function(): number
							return now
						end,
					},
					UI.ProgressView { value = progress, showValue = true, endLabel = "ready" },
					UI.Badge { label = words },
				}
				for index, control in controls do
					local neighbour = Host.Frame "Neighbour" { Size = UDim2.fromOffset(20, 20) }
					control.LayoutOrder, neighbour.LayoutOrder = 1, 2
					table.insert(rows, { readout = control, neighbour = neighbour :: GuiObject })
					table.insert(
						children,
						Host.Frame({
							Position = UDim2.fromOffset(0, (index - 1) * 60),
							AutomaticSize = Enum.AutomaticSize.XY,
							Size = UDim2.fromOffset(0, 0),
							Host.UIListLayout {
								FillDirection = Enum.FillDirection.Horizontal,
								SortOrder = Enum.SortOrder.LayoutOrder,
							},
							control,
							neighbour,
						} :: FrameNativeProps)
					)
				end
				return Host.Frame { Size = UDim2.fromScale(1, 1), table.unpack(children) }
			end, { size = Vector2.new(viewport.width, viewport.height), frames = 30 })
			local value = assert(rows[3].readout:FindFirstChild("Value", true)) :: TextLabel
			local ending = assert(rows[3].readout:FindFirstChild("EndLabel", true)) :: TextLabel
			table.insert(rows, { readout = value :: GuiObject, neighbour = ending :: GuiObject })
			local boxes: { { size: Vector2, position: Vector2 } } = {}
			for index, row in rows do
				boxes[index] = { size = row.readout.AbsoluteSize, position = row.neighbour.AbsolutePosition }
				if row.readout:IsA("TextLabel") then
					t.check(`readout {index} fits its initial text`, row.readout.TextFits, row.readout.TextBounds)
				end
			end
			local function texts(): { string }
				local out: { string } = {}
				for index, row in rows do
					out[index] = if row.readout:IsA("TextLabel") then row.readout.Text else ""
				end
				return out
			end
			for _, value in { "11111", "12345", "1", "111", "88888", "9" } do
				local before = texts()
				local faults: { [number]: { frame: number, size: Vector2, position: Vector2 } } = {}
				assert(update)(value, 0.09, 5999)
				RunService.PreRender:Wait()
				RunService.Heartbeat:Wait()
				local after = texts()
				local settled: { { size: Vector2, position: Vector2 } } = {}
				for index, row in rows do
					local sameLength = utf8.len(before[index]) == utf8.len(after[index])
					settled[index] = { size = row.readout.AbsoluteSize, position = row.neighbour.AbsolutePosition }
					if sameLength and settled[index].size ~= boxes[index].size then
						faults[index] = { frame = 1, size = settled[index].size, position = settled[index].position }
					end
				end
				for frame = 2, 30 do
					RunService.PreRender:Wait()
					RunService.Heartbeat:Wait()
					for index, row in rows do
						if
							faults[index] == nil
							and (
								row.readout.AbsoluteSize ~= settled[index].size
								or row.neighbour.AbsolutePosition ~= settled[index].position
							)
						then
							faults[index] = {
								frame = frame,
								size = row.readout.AbsoluteSize,
								position = row.neighbour.AbsolutePosition,
							}
						end
					end
				end
				for index in rows do
					t.check(
						`readout {index} keeps a same-length box and settles in one frame for {value}`,
						faults[index] == nil,
						faults[index]
					)
					boxes[index] = settled[index]
				end
			end
			t.check("text updates while its box stays reserved", (rows[1].readout :: TextLabel).Text == "9")
			t.check("timer updates while its box stays reserved", (rows[2].readout :: TextLabel).Text == "0:01")
			t.check("badge updates while its box stays reserved", (rows[4].readout :: TextLabel).Text == "9")
			t.check("progress updates while its box stays reserved", value.Text == "9%")
			t.cleanup()
		end,
	})
	for _, textSize in { "Medium", "Largest" } do
		add({
			id = `native-segment-caption/{viewport.name}/{textSize}`,
			contracts = {},
			keepGallery = false,
			run = function(t: T)
				local stage: GuiObject? = nil
				observe(t, "native segment caption", function()
					return stage
				end, function()
					stage = t.mount(function(UI: FacetControls, _Host: RobloxHost, Compose: ComposeModule)
						local options: { StringPickerOption } = {
							{ value = "a", label = "Device" },
							{ value = "b", label = "Theme" },
						}
						local picker = UI.Picker "CaptionEdges" {
							style = "segmented",
							selected = Compose.cell("a"),
							options = options,
						}
						for _, node in picker:GetDescendants() do
							if node:IsA("TextButton") and (node.Name == "a" or node.Name == "b") then
								local padding = assert(node:FindFirstChildWhichIsA("UIPadding"))
								padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 17), UDim.new(0, 19)
								padding.PaddingTop, padding.PaddingBottom = UDim.new(0, 0), UDim.new(0, 0)
							end
						end
						return picker
					end, {
						frames = 0,
						size = Vector2.new(viewport.width, viewport.height),
						environment = { preferredTextSize = textSize },
					})
				end)
				for _, node in (stage :: GuiObject):GetDescendants() do
					if node:IsA("TextButton") and (node.Name == "a" or node.Name == "b") then
						t.check(
							`{node.Name} reserves caption and both padding edges`,
							node.AbsoluteSize.X + 0.5 >= node.TextBounds.X + 36,
							{
								size = node.AbsoluteSize,
								text = node.TextBounds,
							}
						)
						t.check(`{node.Name} keeps its whole caption`, node.TextFits, node.Text)
					end
				end
				t.cleanup()
			end,
		})
		add({
			id = `native-feedback/{viewport.name}/{textSize}`,
			contracts = {},
			keepGallery = false,
			run = function(t: T)
				local stage: GuiObject? = nil
				observe(t, "native feedback", function()
					return stage
				end, function()
					stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
						local properties: FrameNativeProps = {
							Size = UDim2.fromScale(1, 1),
							BackgroundTransparency = 1,
							UI.Toast { message = "Saved", width = "hug", duration = 3600 },
							UI.Toast {
								message = "Your changes are saved. You can continue with the next task or review the collection before leaving.",
								width = "hug",
								duration = 3600,
							},
							UI.Toast { message = "Collection ready", duration = 3600 },
							UI.StatusIndicator "CustomCount" {
								count = 1,
								Size = UDim2.fromOffset(0, 36),
								Position = UDim2.fromOffset(16, 700),
							},
							UI.StatusIndicator "ScaledCount" {
								count = 1,
								Size = UDim2.new(0, 0, 0.05, 0),
								Position = UDim2.fromOffset(100, 700),
							},
							UI.Card {
								title = "Native aspect",
								Size = UDim2.fromOffset(320, 0),
								AutomaticSize = Enum.AutomaticSize.Y,
								Position = UDim2.fromOffset(16, 400),
								artwork = function(): GuiObject
									return Host.Frame { BackgroundTransparency = 1 }
								end,
							},
						}
						return Host.Frame(properties)
					end, {
						frames = 0,
						size = Vector2.new(viewport.width, viewport.height),
						environment = { preferredTextSize = textSize },
					})
				end)
				local rows: { GuiObject } = {}
				for _, node in (stage :: GuiObject):GetDescendants() do
					if node:IsA("GuiObject") and node.Name == "ToastRow" then
						table.insert(rows, node)
					end
					if node:IsA("GuiObject") and node.Name == "Artwork" then
						t.check(
							"artwork keeps native aspect",
							math.abs(node.AbsoluteSize.X / node.AbsoluteSize.Y - 16 / 9) < 0.01,
							node.AbsoluteSize
						)
					end
					if node:IsA("GuiObject") and (node.Name == "CustomCount" or node.Name == "ScaledCount") then
						local floor = node:FindFirstChild("CountWidthFloor") :: Frame?
						if floor then
							t.note(
								"count width floor",
								{ size = floor.Size, styled = floor:GetStyled("Size"), actual = floor.AbsoluteSize }
							)
						end
						t.check(
							`{node.Name} single count is square`,
							math.abs(node.AbsoluteSize.X - node.AbsoluteSize.Y) <= 0.5,
							node.AbsoluteSize
						)
					end
				end
				table.sort(rows, function(a: GuiObject, b: GuiObject)
					return a.AbsolutePosition.Y < b.AbsolutePosition.Y
				end)
				t.check("three toast rows are mounted", #rows == 3, #rows)
				if #rows == 3 then
					local cap = math.min(560, viewport.width - 32)
					t.check("short hug uses its natural width", rows[1].AbsoluteSize.X < cap - 1, rows[1].AbsoluteSize)
					t.check(
						"long hug uses available width",
						math.abs(rows[2].AbsoluteSize.X - cap) <= 0.5,
						rows[2].AbsoluteSize
					)
				end
				for index, row in rows do
					t.check(
						`row {index} stays within presentation width`,
						row.AbsoluteSize.X <= viewport.width - 32 + 0.5,
						row.AbsoluteSize
					)
					if index > 1 then
						local previous = rows[index - 1]
						local gap = row.AbsolutePosition.Y - previous.AbsolutePosition.Y - previous.AbsoluteSize.Y
						t.check(`row {index} has native stack spacing`, math.abs(gap - 8) <= 0.5, gap)
					end
					for _, text in row:GetDescendants() do
						if text:IsA("TextLabel") and text.Name == "Message" then
							local constraints: { { minimum: Vector2, maximum: Vector2, name: string } } = {}
							for _, child in text:GetChildren() do
								if child:IsA("UISizeConstraint") then
									table.insert(
										constraints,
										{ name = child.Name, minimum = child.MinSize, maximum = child.MaxSize }
									)
								end
							end
							t.note(`row {index} text layout`, {
								size = text.Size,
								styled = text:GetStyled("Size"),
								automatic = tostring(text:GetStyled("AutomaticSize")),
								constraints = constraints,
							})
							t.check(
								`row {index} fits message`,
								text.TextBounds.X <= text.AbsoluteSize.X + 0.5
									and text.AbsoluteSize.Y >= text.TextBounds.Y - 0.5
									and text.AbsoluteSize.Y < text.TextBounds.Y + 1,
								text.TextBounds
							)
						end
					end
				end
				t.cleanup()
			end,
		})
	end
end
local combos = {
	{ viewport = viewports[3], textSize = "Medium" },
	{ viewport = viewports[1], textSize = "Largest" },
}
for _, page in pages() do
	for _, combo in combos do
		local viewport, textSize = combo.viewport, combo.textSize
		add({
			id = `{page.id}/{page.tab or "root"}/{viewport.name}/{textSize}`,
			contracts = {},
			keepGallery = false,
			run = function(t: T)
				local stage: GuiObject? = nil
				local context: Context? = nil
				observe(t, "mount", function(): GuiObject?
					return stage
				end, function()
					stage, context = t.gallery({
						size = Vector2.new(viewport.width, viewport.height),
						demo = page.id,
						frames = 0,
						preferredTextSize = textSize,
					})
					if page.tab then
						local active = assert(context)
						active.dispatch("tab", string.split(page.tab, "/")[1])
						active.dispatch("tab", page.tab)
					end
				end)
				local loaded = assert(context)
				t.check(
					"requested page mounted",
					loaded.active:peek() == page.id and loaded.errorMessage:peek() == nil,
					{
						active = loaded.active:peek(),
						error = loaded.errorMessage:peek(),
					}
				)
				for _, node in (stage :: GuiObject):GetDescendants() do
					local parent = node.Parent
					if
						node:IsA("GuiObject")
						and node:GetAttribute("FacetPreparing") ~= nil
						and parent
						and parent:IsA("GuiObject")
						and visible(parent, stage :: GuiObject)
					then
						t.check(
							"layout preparation reveals " .. node:GetFullName(),
							node:GetAttribute("FacetPreparing") == false,
							node.AbsoluteSize
						)
					end
					if
						node:IsA("GuiObject")
						and node.Name == "Technique"
						and parent
						and parent:IsA("ScrollingFrame")
					then
						t.check(
							"ColorPicker technique fits the native scroll window",
							node.AbsoluteSize.X <= parent.AbsoluteWindowSize.X + 0.5,
							{
								size = node.AbsoluteSize,
								window = parent.AbsoluteWindowSize,
								visible = visible(node, stage :: GuiObject),
								path = node:GetFullName(),
							}
						)
					end
					if node:IsA("GuiObject") and node.Name == "Values" and parent and parent.Name == "Readout" then
						local tallest = 0
						for _, child in node:GetChildren() do
							if child:IsA("GuiObject") then
								tallest = math.max(tallest, child.AbsoluteSize.Y)
							end
						end
						t.check(
							"ColorPicker readout reserves its tallest format",
							math.abs(node.AbsoluteSize.Y - tallest) <= 0.5,
							{
								size = node.AbsoluteSize,
								tallest = tallest,
							}
						)
					end
				end
				if page.id == "ex02" then
					local tracks = assert((stage :: GuiObject):FindFirstChild("Tracks", true))
					local header = assert(tracks:FindFirstChild("Header", true))
					local first = assert(tracks:FindFirstChild("neon", true))
					local row = assert(first:FindFirstChild("Row", true))
					for _, column in header:GetChildren() do
						if column:IsA("GuiObject") and column.Visible then
							local cell = assert(row:FindFirstChild(column.Name)) :: GuiObject
							t.check(
								"Playlist column aligns " .. column.Name,
								math.abs(cell.AbsolutePosition.X - column.AbsolutePosition.X) <= 0.5
									and math.abs(cell.AbsoluteSize.X - column.AbsoluteSize.X) <= 0.5,
								{
									header = { column.AbsolutePosition.X, column.AbsoluteSize.X },
									row = { cell.AbsolutePosition.X, cell.AbsoluteSize.X },
								}
							)
						end
					end
				end
				t.cleanup()
			end,
		})
	end
end

return cases
