--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
type StringPickerSpec = typeof(require("@repo/tools/typecheck/aliases").StringPickerSpec)
type StringPickerOption = typeof(require("@repo/tools/typecheck/aliases").StringPickerOption)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local add = Kit.add(cases)

add("vertical-segments-stack-share-width-floor", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local spec: StringPickerSpec = {
			style = "segmented" :: "segmented",
			axis = "y" :: "y",
			selected = Compose.cell("a"),
			options = {
				{ value = "a", label = "Alpha" } :: StringPickerOption,
				{ value = "b", label = "Beta with a longer label" } :: StringPickerOption,
				{ value = "c", label = "C" } :: StringPickerOption,
			},
		}
		return UI.Picker "Rail"(spec)
	end, { size = Vector2.new(480, 400) })
	local segments: { { x: number, y: number, w: number, h: number, r: number, b: number } } = {}
	for _, value in { "a", "b", "c" } do
		local node = t.find(stage, value)
		if node and node:IsA("GuiObject") then
			local rect: { x: number, y: number, w: number, h: number, r: number, b: number } = t.rect(node)
			table.insert(segments, rect)
		end
	end
	t.check("three segments mounted", #segments == 3, #segments)
	for index, rect in segments do
		t.check(`segment {index} meets the 44px floor on X`, rect.w >= 44 - 0.5, rect.w)
		t.check(`segment {index} meets the 44px floor on Y`, rect.h >= 44 - 0.5, rect.h)
		if index > 1 then
			t.check(`segment {index} stacks below segment {index - 1}`, rect.y >= segments[index - 1].b - 0.5, {
				top = rect.y,
				previousBottom = segments[index - 1].b,
			})
			t.near(`segment {index} shares the rail width`, rect.w, segments[1].w, 0.5)
			t.near(`segment {index} shares the rail x`, rect.x, segments[1].x, 0.5)
		end
	end
end)

add("tab-head-accessory-above-rail", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return UI.TabView {
			selection = Compose.cell("one"),
			style = "sidebarAdaptable" :: "sidebarAdaptable",
			placement = "sidebar" :: "sidebar",
			tabs = {
				{
					id = "one",
					label = "One",
					content = function()
						return Host.Frame { BackgroundTransparency = 1 }
					end,
				} :: Tab,
				{
					id = "two",
					label = "Two",
					content = function()
						return Host.Frame { BackgroundTransparency = 1 }
					end,
				} :: Tab,
			},
			accessories = {
				head = function(): Instance?
					return UI.Text "HeadLabel" { text = "Profile header" }
				end,
				foot = function(): Instance?
					return UI.Button "FootButton" { label = "Settings" }
				end,
			},
		}
	end, { size = Vector2.new(1000, 600) })
	local head, tabs =
		t.maybe(t.find(stage, "Accessory-head"), "GuiObject"), t.maybe(t.find(stage, "Tabs"), "GuiObject")
	local foot = t.maybe(t.find(stage, "Accessory-foot"), "Frame")
	if not (head and tabs and foot) then
		t.check("rail slots mounted", false, { head = head ~= nil, tabs = tabs ~= nil, foot = foot ~= nil })
		return
	end
	local h, s, f, root = t.rect(head), t.rect(tabs), t.rect(foot), t.rect(stage)
	t.check("head sits above the strip", h.b <= s.y + 0.5, { head = h.b, strip = s.y })
	t.check("head height is measured", h.h > 0, h.h)
	local railWidth = t.rect(t.get(stage, "Content", "Frame")).x - root.x
	t.near("head spans the rail width", h.w, railWidth, 0.5)
	t.near("head starts at the rail edge", h.x, root.x, 0.5)
	t.check(
		"the strip sits inside the rail",
		s.x >= root.x - 0.5 and s.r <= root.x + railWidth + 0.5,
		{ strip = s, railWidth = railWidth }
	)
	t.check("head inside the TabView", h.x >= root.x - 0.5 and h.y >= root.y - 0.5, h)
	t.near("foot is pinned to the rail bottom", f.b, root.b, 0.5)
	t.check("strip ends above the foot", s.b <= f.y + 0.5, { strip = s.b, foot = f.y })
	t.check("rail inside the TabView width", s.r <= root.r + 0.5, { strip = s.r, root = root.r })
end)

add("tab-rail-items-inside-track", {}, function(t)
	for _, theme in t.themes do
		for _, width in { 140, 220, 330, 0 } do
			for _, textSize in { "Medium", "Largest" } do
				local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
					local function page(): Instance
						return Host.Frame { BackgroundTransparency = 1 }
					end
					return UI.TabView "Rail" {
						selection = Compose.cell("home"),
						style = "sidebarAdaptable" :: "sidebarAdaptable",
						placement = "sidebar" :: "sidebar",
						railWidth = if width > 0 then width else nil,
						controlSize = if width > 0 then "large" :: "large" else nil,
						iconOnly = false,
						tabs = {
							{ id = "home", label = "Home", icon = "star", content = page } :: Tab,
							{ id = "games", label = "Games", icon = "view.grid", content = page } :: Tab,
							{ id = "profile", label = "Profile", icon = "person", content = page } :: Tab,
						},
					}
				end, {
					size = Vector2.new(1280, 720),
					theme = theme.package,
					environment = { preferredTextSize = textSize },
				})
				local label = `{theme.name} rail {if width > 0 then width else "automatic"} text {textSize}`
				local track, content =
					t.maybe(t.find(stage, "Track"), "Frame"), t.maybe(t.find(stage, "Content"), "Frame")
				if not (track and content) then
					t.check(`{label}: rail mounted`, false, { track = track ~= nil, content = content ~= nil })
					t.cleanup()
					continue
				end
				local rail, page = t.rect(track), t.rect(content)
				t.check(`{label}: track ends before the page`, rail.r <= page.x + 0.5, { track = rail, page = page.x })
				for _, id in { "home", "games", "profile" } do
					local item = t.maybe(t.find(stage, id), "TextButton")
					if not item then
						t.check(`{label}: {id} mounted`, false)
						continue
					end
					local box = t.rect(item)
					if width == 0 then
						t.check(
							`{label}: {id} label fits`,
							item.TextFits,
							{ text = item.Text, size = item.TextSize, item = box }
						)
					end
					t.check(
						`{label}: {id} sits inside the track`,
						box.x >= rail.x - 0.5 and box.r <= rail.r + 0.5 and box.y >= rail.y - 0.5,
						{ item = box, track = rail }
					)
					for _, part in item:GetDescendants() do
						if part:IsA("GuiObject") and part.Visible and part.BackgroundTransparency < 1 then
							local fill = t.rect(part)
							t.check(
								`{label}: {id} fill {part.Name} sits inside the track`,
								fill.x >= rail.x - 0.5 and fill.r <= rail.r + 0.5,
								{ fill = fill, track = rail }
							)
						end
					end
				end
				t.cleanup()
			end
		end
	end
end)

add("touch-icon-buttons-keep-their-plate", {}, function(t)
	t.device({ device = "iphone_14", input = Enum.PreferredInput.Touch, restore = "xbox" })
	local devices = game:GetService("UserInputService")
	for _ = 1, 180 do
		if devices.TouchEnabled and not devices.MouseEnabled then
			break
		end
		t.settle(1)
	end
	t.settle(10)
	local stage = t.mount(function(UI: FacetControls)
		return UI.HStack "Row" {
			gap = "s",
			align = "center",
			UI.Button "Board" { name = "Scoreboard", icon = "close", controlSize = "compact" },
			UI.badged(UI.Button "Chat" { name = "Quick chat", icon = "close", controlSize = "compact" }, 3),
			UI.Button "Menu" { name = "Menu", icon = "close", controlSize = "compact" },
		}
	end, { size = Vector2.new(300, 200), frames = 0 })
	local names = { "Board", "Chat", "Menu" }
	local sizes: { [string]: { string } } = {}
	for _ = 1, 30 do
		t.settle(1)
		for _, name in names do
			local seen = sizes[name] or {}
			sizes[name] = seen
			local size = tostring(t.get(stage, name, "TextButton").AbsoluteSize)
			if seen[#seen] ~= size then
				table.insert(seen, size)
			end
		end
	end
	for _, name in names do
		local node = t.get(stage, name, "TextButton")
		local plate = t.rect(node)
		t.check(`{name} keeps one size in the first 30 frames`, #sizes[name] == 1, sizes[name])
		t.near(`{name} keeps the height of a compact plate`, plate.h, 36, 0.5)
		local top, trailing =
			t.maybe(node:FindFirstChild("HitTop", true), "TextButton"),
			t.maybe(node:FindFirstChild("HitTrailing", true), "TextButton")
		t.check(`{name} has a hit target on touch`, top ~= nil and trailing ~= nil)
		if top and trailing then
			local above, beside = t.rect(top), t.rect(trailing)
			t.near(`{name} hit target is 44 pixels wide`, above.w, 44, 0.5)
			t.near(`{name} hit target starts 22 pixels above the centre`, plate.y + plate.h / 2 - above.y, 22, 0.5)
			t.near(`{name} hit target begins at the edge of the plate`, beside.x, plate.r, 0.5)
		end
	end
end)

add("size-signals-see-the-whole-layout", { "UI.VirtualGrid" }, function(t)
	local stage = t.mount(function(_UI: FacetControls, Host: RobloxHost)
		return Host.Frame "Slot" {
			Size = UDim2.fromOffset(200, 300),
			BackgroundTransparency = 1,
			Host.Frame "Tile" {
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				Host.UIPadding { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10) },
				Host.Frame "Plate" {
					Size = UDim2.fromScale(1, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					Host.UIListLayout {},
					Host.Frame "Content" { Size = UDim2.new(1, 0, 0, 40) },
				},
			},
		}
	end, { size = Vector2.new(300, 400), frames = 6 })
	local tile, plate, content =
		t.maybe(t.find(stage, "Tile"), "Frame"), t.get(stage, "Plate", "Frame"), t.get(stage, "Content", "Frame")
	local seen: { { from: string, tile: number, plate: number } } = {}
	local probe, immediate = Instance.new("BindableEvent"), false
	probe.Event:Once(function()
		immediate = true
	end)
	probe:Fire()
	local signals = if immediate then "immediate" else "deferred"
	local connections: { RBXScriptConnection } = {}
	for _, node in { tile, plate } do
		local connection = node:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			table.insert(seen, { from = node.Name, tile = assert(tile).AbsoluteSize.Y, plate = plate.AbsoluteSize.Y })
		end)
		table.insert(connections, connection)
	end
	for _, height in { 120, 30, 200 } do
		content.Size = UDim2.new(1, 0, 0, height)
		t.settle(3)
		t.near(`the plate follows its content at {height}`, plate.AbsoluteSize.Y, height, 0.5)
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	probe:Destroy()
	t.note("sizes read in the size signals", { signals = signals, seen = seen })
	t.check("the tile and the plate both report their sizes", #seen >= 6, seen)
	local whole = true
	for _, read in seen do
		whole = whole and math.abs(read.tile - read.plate - 20) <= 0.5
	end
	t.check("a size signal never shows one box of a layout without the other", whole, seen)
end)

add("circle-button-authored-axes", {}, function(t)
	for _, rung in { "compact", "regular", "large" } :: { "compact" | "large" | "regular" } do
		local stage = t.mount(function(UI: FacetControls)
			return UI.Button "Circle" {
				label = "Close",
				icon = "close",
				shape = "circle" :: "circle",
				controlSize = rung :: "compact" | "large" | "regular",
			}
		end, { size = Vector2.new(300, 200) })
		local node = t.get(stage, "Circle", "TextButton")
		local r = t.rect(node)
		t.near(`{rung} circle is round`, r.w, r.h, 0.5)
		t.check(`{rung} circle is not empty`, r.w > 0, r.w)
		t.note(`{rung} diameter`, r.w)
		t.cleanup()
	end
	for _, axis in { "width", "height" } do
		local size = if axis == "width" then UDim2.fromOffset(32, 0) else UDim2.fromOffset(0, 72)
		local stage = t.mount(function(UI: FacetControls)
			return UI.Button "Circle" {
				label = "Close",
				icon = "close",
				shape = "circle" :: "circle",
				controlSize = "compact" :: "compact",
				Size = size,
			}
		end, { size = Vector2.new(300, 200) })
		local r = t.rect(t.get(stage, "Circle", "TextButton"))
		local expected = if axis == "width" then 32 else 72
		t.near(`authored {axis} circle keeps its authored {axis}`, if axis == "width" then r.w else r.h, expected, 0.5)
		t.near(`authored {axis} circle is round`, r.w, r.h, 0.5)
		t.cleanup()
	end
end)

return { cases = cases }
