--!strict
type LiveRect = typeof(require("@repo/tools/typecheck/live").Rect)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)

type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type NumberMapCell = typeof(require("@repo/tools/typecheck/aliases").NumberMapCell)
type LapRowTableColumn = typeof(require("@repo/tools/typecheck/aliases").LapRowTableColumn)
type LapRowReadOnlyValue = typeof(require("@repo/tools/typecheck/aliases").LapRowReadOnlyValue)
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
type Use = <T>(ReadOnlyValue<T>) -> T
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type ColumnRects = { header: LiveRect, cell: LiveRect }
type TransitionFrame = { frame: number, mode: string, revision: number, columns: { [string]: ColumnRects } }
local cases: { Case } = {
	{
		id = "table-scrollbar-and-large-heading-resize",
		contracts = {},
		run = function(t)
			for _, theme in t.themes do
				if theme.name ~= "Neutral" and theme.name ~= "scifi_hud" then
					continue
				end
				for _, scale in { 0.75, 1.5 } do
					local widths: NumberMapCell
					local runtime: ComposeRuntime
					local Host: RobloxHost
					local container: Frame
					local stage = t.mount(function(UI: FacetControls, constructors, Compose: ComposeModule, env)
						local columns35: { LapRowTableColumn } = {
							{
								id = "name",
								label = "Driver",
								render = function(row: LapRowReadOnlyValue)
									return UI.Text {
										text = function(use: Use)
											return use(row).name
										end,
									}
								end,
							},
							{
								id = "laps",
								label = "Laps completed",
								render = function(row: LapRowReadOnlyValue)
									return UI.Text {
										text = function(use: Use)
											return tostring(use(row).laps)
										end,
									}
								end,
							},
						}
						runtime, Host = env.runtime, constructors
						widths = Compose.cell({ name = 140, laps = 72 })
						local rows: { { id: number, name: string, laps: number } } = {}
						for index = 1, 30 do
							table.insert(rows, { id = index, name = "Driver " .. index, laps = 3 })
						end
						container = Host.Frame {
							Size = UDim2.fromOffset(460, 300),
							Host.UIScale { Scale = scale },
							UI.Table "Results" {
								from = rows,
								key = function(row: { id: number, name: string, laps: number }): number
									return row.id
								end,
								widths = widths,
								columns = columns35,
							},
						}
						return container
					end, {
						theme = theme.package,
						size = Vector2.new(960, 720),
						environment = {
							preferredInput = "Gamepad",
							displaySize = "Large",
							preferredTextSize = "Largest",
						},
					})
					local tableNode = t.get(stage, "Results", "Frame")
					local body, header =
						t.get(tableNode, "Body", "ScrollingFrame"), t.get(tableNode, "Header", "ScrollingFrame")
					body.VerticalScrollBarInset = Enum.ScrollBarInset.Always
					body.ScrollBarThickness = 12
					local laps = t.get(header, "laps", "Frame")
					local heading = t.as(laps:FindFirstChild("Sort"), "TextButton")
					heading.TextSize = 48
					for _, width in { 72, 230, 90, 520, 300 } do
						widths:set({ name = 140, laps = width })
						t.settle(8)
						body.CanvasPosition = Vector2.new(if width > 300 then 60 else 0, 0)
						t.settle(3)
						local label = `{theme.name}/{scale}/{width}`
						t.check(
							label .. " large heading has vertical room",
							header.AbsoluteSize.Y >= heading.TextBounds.Y + 15 * scale
						)
						if width > 300 then
							t.near(label .. " canvas reaches the last column", body.CanvasSize.X.Offset, 140 + width, 1)
						end
						local row = body:FindFirstChild("1", true)
						local cell = row and row:FindFirstChild("laps", true)
						t.check(label .. " body column is present", cell ~= nil)
						if cell then
							t.near(
								label .. " scrolled heading aligns with its column",
								laps.AbsolutePosition.X,
								t.as(cell, "Frame").AbsolutePosition.X,
								1
							)
						end
						t.near(label .. " column accepts logical width", laps.AbsoluteSize.X, width * scale, 1)
						t.near(label .. " heading follows resized cell", heading.AbsoluteSize.X, laps.AbsoluteSize.X, 1)
						t.near(
							label .. " header band covers scrollbar",
							t.rect(t.as(tableNode:FindFirstChild("HeaderBand"), "Frame")).r,
							t.rect(body).r,
							1
						)
						local stop, fresh = runtime.mount(function()
							local padding = heading:FindFirstChildWhichIsA("UIPadding")
							local function inset(name: string): UDim
								return if padding
									then padding:GetStyled(name)
									else heading:GetStyled(name, "::UIPadding")
							end
							return Host.TextLabel "FreshHeading" {
								Text = heading.Text,
								TextSize = heading:GetStyled("TextSize"),
								FontFace = heading:GetStyled("FontFace"),
								TextWrapped = heading:GetStyled("TextWrapped"),
								TextTruncate = heading:GetStyled("TextTruncate"),
								LineHeight = heading:GetStyled("LineHeight"),
								RichText = heading:GetStyled("RichText"),
								Size = UDim2.fromOffset(heading.AbsoluteSize.X / scale, heading.AbsoluteSize.Y / scale),
								TextTransparency = 1,
								BackgroundTransparency = 1,
								Host.UIPadding {
									PaddingLeft = inset("PaddingLeft"),
									PaddingRight = inset("PaddingRight"),
									PaddingTop = inset("PaddingTop"),
									PaddingBottom = inset("PaddingBottom"),
								},
							}
						end, container)
						t.settle(3)
						assert(typeof(fresh) == "Instance" and fresh:IsA("TextLabel"))
						t.near(
							label .. " truncation matches freshly drawn text",
							heading.TextBounds.X,
							fresh.TextBounds.X,
							1
						)
						stop()
					end
					t.cleanup()
				end
			end
		end,
	},
	{
		id = "playlist-edit-done-frame-rects-390",
		contracts = {},
		keepGallery = false,
		run = function(t: LiveTest)
			t.device({ device = "iphone_14", orientation = Enum.ScreenOrientation.Portrait, frames = 30 })
			local input = game:GetService("UserInputService")
			local virtual = input:CreateVirtualInput()
			assert(virtual:IsA("VirtualInput"))
			if virtual == nil then
				t.check("native virtual pointer input is available", false)
				return
			end
			local stage = t.mount(function(UI: FacetControls, Host, Compose: ComposeModule, env)
				local ctx = t.context(UI, Host, Compose, env)
				local built = assert(ctx.load)("example", "02_playlist_table").build(ctx)
				assert(type(built) == "table")
				return built.screen()
			end, { size = Vector2.new(390, 844), motionLevel = "normal", environment = { preferredInput = "Touch" } })
			local inset = game:GetService("GuiService"):GetGuiInset()
			local shield = Instance.new("TextButton")
			shield.Size = UDim2.fromScale(1, 1)
			shield.BackgroundTransparency, shield.TextTransparency, shield.ZIndex = 1, 1, 10000
			shield.Parent = stage
			local seen: Vector3?
			local delivered: Enum.UserInputType?
			local observer = input.InputBegan:Connect(function(event)
				if
					event.UserInputType == Enum.UserInputType.Touch
					or event.UserInputType == Enum.UserInputType.MouseButton1
				then
					seen = event.Position
					delivered = event.UserInputType
				end
			end)
			local probe = (stage :: Frame).AbsolutePosition + Vector2.new(100, 100) + inset
			virtual:SendMousePosition(probe)
			virtual:SendMouseButton(probe, Enum.UserInputType.MouseButton1, true)
			t.settle(2)
			virtual:SendMouseButton(probe, Enum.UserInputType.MouseButton1, false)
			t.settle(2)
			observer:Disconnect()
			shield:Destroy()
			if seen == nil then
				t.check("calibration delivers real pointer input", false)
				return
			end
			t.check("phone calibration delivers real touch", delivered == Enum.UserInputType.Touch)
			t.note("delivered input", tostring(delivered))
			inset = probe - Vector2.new(seen.X, seen.Y)
			local tableNode = t.get(stage, "Tracks", "Frame")
			local edit = t.as(tableNode:FindFirstChild("Edit", true), "TextButton")
			local samples: { TransitionFrame } = {}
			local faults: { { frame: number, mode: string, message: string } } = {}
			local mode, revision = "Done", 0
			local function sample()
				local header, body =
					t.get(tableNode, "Header", "ScrollingFrame"), t.get(tableNode, "Body", "ScrollingFrame")
				local row = body:FindFirstChild("neon", true)
				local entry: TransitionFrame = { frame = #samples + 1, mode = mode, revision = revision, columns = {} }
				local function fault(message: string)
					if #faults < 20 then
						table.insert(faults, { frame = entry.frame, mode = mode, message = message })
					end
				end
				if row == nil then
					fault("the first row is absent")
				else
					local bodyRect = t.rect(body)
					local lastRight = bodyRect.x
					for _, id in { "name", "artist", "rating" } do
						local heading = t.maybe(header:FindFirstChild(id), "Frame")
						local cell = t.maybe(row:FindFirstChild(id, true), "Frame")
						if heading == nil or cell == nil then
							fault(id .. " is absent")
						elseif heading.Visible ~= cell.Visible then
							fault(id .. " header and cell visibility differ")
						elseif heading.Visible then
							local top, value = t.rect(heading), t.rect(cell)
							entry.columns[id] = { header = top, cell = value }
							if math.abs(top.x - value.x) > 1 or math.abs(top.w - value.w) > 1 then
								fault(id .. " header and cell rectangles differ")
							end
							if value.x < lastRight - 1 or value.r > bodyRect.r + 1 or value.w <= 0 then
								fault(id .. " overlaps or is clipped")
							end
							lastRight = value.r
						end
					end
					local name = t.maybe(row:FindFirstChild("name", true), "Frame")
					local mark = t.maybe(row:FindFirstChild("SelectMark", true), "Frame")
					if name and mark and mark.Visible and t.rect(mark).r > t.rect(name).x + 1 then
						fault("the selection mark overlaps Name")
					end
					if mode == "Edit" and name then
						local text = name:FindFirstChild("Value", true)
						if text and text:IsA("TextLabel") and not text.TextFits then
							fault("Neon Straightaway is truncated in Edit")
						end
					end
				end
				table.insert(samples, entry)
			end
			local watch = game:GetService("RunService").PreRender:Connect(sample)
			for _ = 1, 3 do
				for _, nextMode in { "Edit", "Done" } do
					revision += 1
					local point = edit.AbsolutePosition + edit.AbsoluteSize / 2 + inset
					virtual:SendMousePosition(point)
					virtual:SendMouseButton(point, Enum.UserInputType.MouseButton1, true)
					t.settle(2)
					virtual:SendMouseButton(point, Enum.UserInputType.MouseButton1, false)
					mode = nextMode
					t.settle(30)
					t.check(
						nextMode .. " changes the toolbar command",
						edit:GetAttribute("label") == (if nextMode == "Edit" then "Done" else "Edit")
					)
				end
			end
			watch:Disconnect()
			t.note("every rendered frame", samples)
			t.check("all six transitions were sampled on every rendered frame", #samples >= 180, #samples)
			t.check("header and first row stay aligned without overlap or clipped columns", #faults == 0, faults)
		end,
	},
}
return cases
