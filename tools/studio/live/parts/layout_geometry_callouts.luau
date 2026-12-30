--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
type UDim2Cell = typeof(require("@repo/tools/typecheck/aliases").UDim2Cell)
type CalloutEdgeCell = typeof(require("@repo/tools/typecheck/aliases").CalloutEdgeCell)
type NavigationPathCell = typeof(require("@repo/tools/typecheck/aliases").NavigationPathCell)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Destination = typeof(require("@repo/tools/typecheck/aliases").Destination)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local add = Kit.add(cases)

local function anchored(
	UI: FacetControls,
	Host: RobloxHost,
	Compose: ComposeModule,
	at: UDim2,
	edge: ("top" | "bottom" | "leading" | "trailing")?,
	pivot: Vector2
)
	local anchor = UI.Button "Anchor" { label = "Anchor", Position = at, AnchorPoint = pivot }
	return Host.Frame "Surface" {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		anchor,
		UI.Callout {
			anchor = anchor,
			edge = edge,
			isPresented = Compose.cell(true),
			onRetire = function() end,
			content = function()
				return UI.Text { text = "Start from a prompt, then edit it before you send." }
			end,
		},
	}
end

local SPOTS: {
	{
		name: string,
		at: typeof(UDim2.fromScale(0.5, 0.6))
			| typeof(UDim2.new(0, 8, 0.6, 0))
			| typeof(UDim2.new(1, -8, 0.6, 0))
			| typeof(UDim2.fromOffset(8, 12))
			| typeof(UDim2.new(1, -8, 1, -8)),
		edge: "top" | nil,
		pivot: typeof(Vector2.new(0.5, 0.5))
			| typeof(Vector2.new(0, 0.5))
			| typeof(Vector2.new(1, 0.5))
			| typeof(Vector2.zero)
			| typeof(Vector2.one),
	}
} =
	{
		{ name = "centre", at = UDim2.fromScale(0.5, 0.6), edge = "top" :: "top", pivot = Vector2.new(0.5, 0.5) },
		{ name = "left", at = UDim2.new(0, 8, 0.6, 0), edge = "top" :: "top", pivot = Vector2.new(0, 0.5) },
		{ name = "right", at = UDim2.new(1, -8, 0.6, 0), edge = "top" :: "top", pivot = Vector2.new(1, 0.5) },
		{ name = "top-left", at = UDim2.fromOffset(8, 12), edge = "top" :: "top", pivot = Vector2.zero },
		{ name = "bottom-right", at = UDim2.new(1, -8, 1, -8), edge = nil, pivot = Vector2.one },
	}

add("wrapped-text-in-a-hugging-row-stays-on-screen", {}, function(t)
	local stage = t.mount(function(UI: FacetControls)
		return UI.HStack "Hud" {
			gap = 8,
			UI.Text "Coins" { text = "1,250", wrap = true },
			UI.Text "Menu" { text = "Menu", wrap = true },
		}
	end, { size = Vector2.new(390, 844), frames = 20 })
	local hud, menu = t.get(stage, "Hud", "GuiObject"), t.get(stage, "Menu", "GuiObject")
	local s, m, h = t.rect(stage), t.rect(menu), t.rect(hud)
	t.check("Menu keeps one line", m.h <= (menu:GetStyled("TextSize") :: number) * 1.5 + 0.5, m)
	t.check("Menu stays inside the phone stage", m.x >= s.x - 0.5 and m.r <= s.r + 0.5, { menu = m, stage = s })
	t.check("the row hugs its text", h.w < s.w * 0.5, { row = h.w, stage = s.w })
	t.cleanup()
end)

add("callout-edge-gap-shift-clamp", {}, function(t)
	for _, spot in SPOTS do
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			return anchored(UI, Host, Compose, spot.at, spot.edge, spot.pivot)
		end)
		local anchor, panel =
			t.get(stage, "Anchor", "GuiObject"), t.maybe(t.find(assert(stage.Parent), "CalloutPanel"), "GuiObject")
		if not panel then
			t.check(spot.name .. " panel mounted", false)
			t.cleanup()
			continue
		end
		local screen = t.as(stage.Parent, "ScreenGui")
		local a, p, s = t.rect(anchor), t.rect(panel), t.rect(screen)
		local above = p.b <= a.y + 0.5
		local gap = if above then a.y - p.b else p.y - a.b
		local arrow = t.maybe(t.find(screen, "Arrow"), "Frame")
		local reach = if arrow then arrow.AbsoluteSize.Y * math.sqrt(2) / 2 else 0
		t.near(spot.name .. " gap off the anchor edge", gap - reach, 8, 1)
		t.check(spot.name .. " panel does not cover the anchor", p.b <= a.y + 0.5 or p.y >= a.b - 0.5, {
			panel = { p.y, p.b },
			anchor = { a.y, a.b },
		})
		if spot.name == "top-left" then
			t.check("top-left flips below when the top edge has no room", p.y >= a.b - 0.5, { panel = p.y })
		end
		t.inside(spot.name .. " panel inside the safe box with 8px gutter", p, {
			x = s.x + 8,
			y = s.y + 8,
			r = s.r - 8,
			b = s.b - 8,
			w = 0,
			h = 0,
		}, 1)
		local centred = a.x + a.w / 2 - p.w / 2
		t.note(spot.name .. " shift", p.x - centred)
		if spot.name == "centre" then
			t.near("centre panel centred on the anchor", p.x + p.w / 2, a.x + a.w / 2, 1)
		end
		t.cleanup()
	end
end)

add("callout-tail-centre-border-corners", {}, function(t)
	for _, spot in SPOTS do
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			return anchored(UI, Host, Compose, spot.at, spot.edge, spot.pivot)
		end)
		local screen = assert(stage.Parent)
		local anchor, panel, arrow =
			t.get(stage, "Anchor", "TextButton"),
			t.maybe(t.find(screen, "CalloutPanel"), "Frame"),
			t.maybe(t.find(screen, "Arrow"), "Frame")
		if not (panel and arrow) then
			t.check(spot.name .. " tail mounted", false)
			t.cleanup()
			continue
		end
		local a, p = t.rect(anchor), t.rect(panel)
		local centreX = arrow.AbsolutePosition.X + arrow.AbsoluteSize.X / 2
		local centreY = arrow.AbsolutePosition.Y + arrow.AbsoluteSize.Y / 2
		local border = if p.b <= a.y + 0.5 then p.b else p.y
		t.near(spot.name .. " tail rides the shared border", centreY, border, 1.5)
		t.check(
			spot.name .. " tail clears the panel corners",
			centreX >= p.x + 12 - 1 and centreX <= p.r - 12 + 1,
			{ centre = centreX, left = p.x, right = p.r }
		)
		local source = a.x + a.w / 2
		if source >= p.x + 12 and source <= p.r - 12 then
			t.near(spot.name .. " tail centres on the source", centreX, source, 1.5)
		end
		t.check(spot.name .. " tail paints behind the panel", arrow.ZIndex < panel.ZIndex, {
			arrow = arrow.ZIndex,
			panel = panel.ZIndex,
		})
		t.cleanup()
	end
end)

add("callout-themed-arrows-follow-edges-and-clamps", {}, function(t)
	for _, key in { "fantasy_ornate", "fantasy_parchment", "pixel_quest" } do
		local package
		for _, entry in t.themes do
			if entry.name == key then
				package = entry.package
			end
		end
		assert(package, key .. " must be installed")
		for _, size in { Vector2.new(1024, 768), Vector2.new(390, 844), Vector2.new(844, 390) } do
			local edge: CalloutEdgeCell
			local position: UDim2Cell
			local stage = t.as(
				t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
					edge, position =
						Compose.cell("bottom" :: "top" | "bottom" | "leading" | "trailing"),
						Compose.cell(UDim2.fromScale(0.5, 0.5))
					local anchor = UI.Button "Anchor" {
						label = "Anchor",
						Position = position,
						AnchorPoint = Vector2.new(0.5, 0.5),
					}
					return Host.Frame {
						BackgroundTransparency = 1,
						Size = UDim2.fromScale(1, 1),
						anchor,
						UI.Callout {
							anchor = anchor,
							edge = edge,
							isPresented = true,
							title = "A themed arrow",
							onRetire = function() end,
						},
					}
				end, { theme = package, size = size, frames = 20 }),
				"GuiBase2d"
			)
			local panel, arrow =
				t.maybe(t.find(assert(stage.Parent), "CalloutPanel"), "GuiBase2d"),
				t.maybe(t.find(assert(stage.Parent), "Arrow"), "GuiObject")
			assert(panel and arrow, "callout must mount")
			local artwork = t.get(panel, "ArrowArtwork", "GuiObject")
			assert(artwork, "arrow artwork must belong to the panel")
			local image = artwork:FindFirstChildWhichIsA("ImageLabel", true)
			assert(image, "arrow artwork must mount")
			game:GetService("ContentProvider"):PreloadAsync({ image })
			t.check(key .. " arrow image loads", image.IsLoaded)
			for _, side in { "bottom", "top", "leading", "trailing" } do
				edge:set(side :: "top" | "bottom" | "leading" | "trailing")
				for _, fraction in { 0.1, 0.5, 0.9 } do
					position:set(UDim2.fromScale(fraction, fraction))
					t.settle(8)
					local p, a = t.rect(panel), t.rect(arrow)
					local cx, cy = a.x + a.w / 2, a.y + a.h / 2
					local painted = t.rect(image)
					t.near("arrow image stays centred in its rotated bounds on X", painted.x + painted.w / 2, cx, 1)
					t.near("arrow image stays centred in its rotated bounds on Y", painted.y + painted.h / 2, cy, 1)
					local recipe = assert(package.chrome).panelTail
					local artSize, overhang, margin = recipe.size, assert(recipe.overhang), assert(recipe.margin)
					assert(type(artSize) == "table")
					local inward = artSize.h / 2 - overhang
					local label = `{key} {size} {side} {fraction}`
					local rotation = arrow.Rotation
					local vertical = rotation == 0 or rotation == 180
					local actual = if vertical then cy else cx
					local expected = if rotation == 0
						then p.y + inward
						elseif rotation == 180 then p.b - inward
						elseif rotation == 90 then p.r - inward
						else p.x + inward
					t.near(label .. " artwork overlaps its frame at the join", actual, expected, 1)
					local along, first, last =
						if vertical then cx else cy, if vertical then p.x else p.y, if vertical then p.r else p.b
					t.check(
						label .. " artwork clears both corners",
						along - a.w / 2 >= first + margin - 1 and along + a.w / 2 <= last - margin + 1
					)
					t.check(
						label .. " artwork stays beneath content",
						artwork.ZIndex == 0 and artwork:IsDescendantOf(panel)
					)
					for _, node in t.as(stage.Parent, "GuiBase2d"):GetDescendants() do
						if node:IsA("Path2D") and node.Name == "Outline" then
							t.check(label .. " has no extra native border", not node.Visible)
						end
					end
				end
			end
			t.cleanup()
		end
	end
end)

add("popover-themed-arrows-keep-the-frame-unclipped", {}, function(t)
	for _, theme in t.themes do
		if not table.find({ "fantasy_ornate", "fantasy_parchment", "pixel_quest" }, theme.name) then
			continue
		end
		for _, side in { "top", "bottom", "leading", "trailing" } do
			local stage = t.mount(function(UI: FacetControls)
				return UI.Popover {
					isPresented = true,
					edge = side :: "top" | "bottom" | "leading" | "trailing",
					maxWidth = 280,
					trigger = UI.Button "Anchor" { label = "About", Position = UDim2.fromScale(0.5, 0.5) },
					content = function()
						return UI.Text { text = "Anchored content with a tail.", wrap = true }
					end,
				}
			end, { theme = theme.package, size = Vector2.new(1024, 768), motionLevel = "normal", frames = 50 })
			local panel, arrow = t.find(assert(stage.Parent), "Panel"), t.find(assert(stage.Parent), "Tail")
			t.check(theme.name .. " " .. side .. " panel mounts", panel ~= nil)
			if panel then
				t.check("the settled frame has no clipping fade container", panel:FindFirstChild("Fade") == nil)
				local skin = t.maybe(panel:FindFirstChild("SkinBoundary", true), "Frame")
				t.check("the complete panel artwork remains mounted", skin ~= nil and t.visible(skin))
				local join = t.maybe(panel:FindFirstChild("TailChromeBoundary"), "Frame")
				local body = t.maybe(panel:FindFirstChild("Body", true), "ScrollingFrame")
				t.check(
					"the arrow join paints above the frame and below text",
					skin ~= nil
						and join ~= nil
						and body ~= nil
						and skin.ZIndex < join.ZIndex
						and join.ZIndex < body.ZIndex
				)
			end
			t.check("the themed arrow remains mounted", arrow ~= nil and t.visible(arrow))
			t.cleanup()
		end
	end
end)

add("navigation-stack-root-box-and-back-chrome", {}, function(t)
	local path: NavigationPathCell
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		path = Compose.cell({})
		return UI.NavigationStack {
			path = path,
			root = {
				content = function(): Instance
					return UI.Text "RootLabel" { text = "Root" }
				end,
			},
			destinations = {
				detail = {
					title = "Detail",
					content = function(): Instance
						return UI.Text "DetailLabel" { text = "Detail" }
					end,
				} :: Destination,
			},
		}
	end, { size = Vector2.new(480, 320) })
	local stack = t.as(t.find(stage, "NavigationStack"), "Frame")
	local rootDestination = t.get(t.find(stack, "@root") or stack, "Destination", "Frame")
	local s, d = t.rect(stack), t.rect(rootDestination)
	t.near("untitled root keeps the full width", d.w, s.w, 0.5)
	t.near("untitled root keeps the full height", d.h, s.h, 0.5)
	t.near("untitled root starts at the top", d.y, s.y, 0.5)
	path:set({ { id = "detail" } })
	t.settle(12)
	local page = assert(t.find(stack, "detail"))
	local destination, back, bar =
		t.get(page, "Destination", "Frame"),
		t.as(t.find(page, "Back"), "TextButton"),
		t.as(t.find(page, "NavigationBar"), "Frame")
	local pd, pb = t.rect(destination), t.rect(back)
	t.near("destination box is reduced by the Back chrome", pd.h, s.h - t.rect(bar).h, 0.5)
	t.check("destination starts below the navigation bar", pd.y >= t.rect(bar).b - 0.5, { destination = pd.y })
	t.near("destination keeps the stack bottom", pd.b, s.b, 0.5)
	t.inside("Back sits inside the navigation bar", pb, bar, 1)
	t.check("Back is visible", t.visible(back))
	t.note("navigation bar height", t.rect(bar).h)
	local title = t.get(bar, "Title", "TextLabel")
	t.check("title fits its bar", title.TextFits, { bounds = title.TextBounds, size = title.AbsoluteSize })
end)

return { cases = cases }
