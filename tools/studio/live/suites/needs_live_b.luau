--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local visibleNamed = Kit.visibleNamed
local Controls = require(game:GetService("ReplicatedStorage").FacetLive.parts.needs_live_b_controls)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type MenuItem = typeof(require("@repo/tools/typecheck/aliases").MenuItem)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = Kit.joined({ Controls.cases })

local add = Kit.add(cases)

type Rect = { x: number, y: number, w: number, h: number, r: number, b: number }
type Use = <T>(ReadOnlyValue<T>) -> T

add("toast-wide-and-fit", {}, function(t)
	local stage, built = t.openScenario("sponsor_toast", { size = Vector2.new(390, 700), frames = 16 })
	local layer = stage:FindFirstAncestorWhichIsA("LayerCollector") or stage
	local function rows(): { GuiObject }
		local found: { GuiObject } = {}
		for _, node in layer:GetDescendants() do
			if node:IsA("GuiObject") and node.Name == "ToastRow" and t.visible(node) then
				table.insert(found, node)
			end
		end
		return found
	end
	built.width:set("fill")
	built.show("Supply drop", "A sponsor sent a crate to the garage.", { duration = 3600 })
	t.settle(30)
	local toast = rows()[1]
	if toast then
		local title = t.maybe(t.find(toast, "Title"), "GuiBase2d")
		t.check("wide toast is wider than 200 px", toast.AbsoluteSize.X > 200, toast.AbsoluteSize)
		t.check(
			"wide toast title is wider than 50 px",
			title ~= nil and title.AbsoluteSize.X > 50,
			title and title.AbsoluteSize
		)
	else
		t.check("wide toast shown", false)
	end
	built.dismiss()
	t.settle(30)
	built.width:set("hug")
	built.show("Notice", "A single transient message", { duration = 3600 })
	t.settle(30)
	local short = rows()[1]
	local detail = short and t.find(short, "Detail")
	local detailSize = detail and t.as(detail, "TextLabel"):GetStyled("TextSize")
	t.check(
		"fit toast widens before it wraps: its detail is one line",
		detail ~= nil and t.as(detail, "TextLabel").TextBounds.Y <= detailSize * 1.5,
		detail and t.as(detail, "TextLabel").TextBounds
	)
	built.show(
		"A very long sponsor message",
		string.rep("The crate holds tyres, fuel and a new livery. ", 4),
		{ duration = 3600 }
	)
	t.settle(30)
	local found: { Rect } = {}
	for _, node in rows() do
		found[#found + 1] = t.rect(node)
	end
	if #found >= 2 then
		local s = t.rect(stage)
		for index, r in found do
			t.near(`fit toast {index} centred on the screen`, r.x + r.w / 2, s.x + s.w / 2, 1)
			t.check(`fit toast {index} at most 560 wide`, r.w <= 560.5, r.w)
		end
		local long: GuiObject? = nil
		for _, node in rows() do
			local title = t.maybe(t.find(node, "Title"), "TextLabel")
			if title and title.Text == "A very long sponsor message" then
				long = node
			end
		end
		t.check(
			"long toast is taller than the short one",
			short ~= nil and long ~= nil and long.AbsoluteSize.Y > short.AbsoluteSize.Y,
			{ short = short and short.AbsoluteSize, long = long and long.AbsoluteSize }
		)
	else
		t.check("two fit toasts found", false, { toasts = #found })
	end
end)

add("text-degrade-sort-label", {}, function(t)
	local stage, built = t.openScenario("text_degrade", { size = Vector2.new(600, 700), frames = 16 })
	for _, stop in { "roomy", "snug", "tight", "impossible" } do
		built.steps.setStop(built, stop)
		t.settle(10)
		local sort = t.maybe(visibleNamed(t, stage, "Sort"), "TextButton")
		if not sort then
			t.check(stop .. " Sort found", false)
			continue
		end
		local text = if sort:IsA("TextButton") then sort.ContentText else sort.Text
		t.note(
			stop .. " Sort",
			{ text = text, fits = sort.TextFits, size = sort.AbsoluteSize, bounds = sort.TextBounds }
		)
		t.check(
			stop .. " Sort text fits",
			t.fits(sort),
			{ text = text, bounds = sort.TextBounds, size = sort.AbsoluteSize }
		)
		if stop == "roomy" then
			t.check("roomy shows the full word", text == "Sorting", text)
		end
	end
end)

add("compact-label-single-line", {}, function(t)
	local width: NumberCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		width = Compose.cell(300)
		return Host.Frame "Box" {
			Size = function(use: Use)
				return UDim2.fromOffset(use(width), 60)
			end,
			BackgroundTransparency = 1,
			Host.UIListLayout { FillDirection = Enum.FillDirection.Horizontal },
			UI.Button "Go" {
				label = "Continue to checkout",
				compactLabel = "Continue",
				Host.UIFlexItem { FlexMode = Enum.UIFlexMode.Fill },
			},
		}
	end, { size = Vector2.new(400, 200) })
	local button = t.get(stage, "Go", "GuiButton")
	local lineHeight: number? = nil
	local labels = {}
	for w = 300, 90, -15 do
		width:set(w)
		t.settle(2)
		local caption = if button:IsA("TextButton")
			then button
			else assert(button:FindFirstChildWhichIsA("TextLabel", true))
		lineHeight = lineHeight or caption.TextBounds.Y
		labels[caption.ContentText] = true
		t.check(
			`{w} caption does not wrap`,
			caption:GetStyled("TextWrapped") == false,
			caption:GetStyled("TextWrapped")
		)
		t.near(`{w} caption is one line`, caption.TextBounds.Y, lineHeight :: number, 1)
	end
	t.check("the compact label appears", labels["Continue"] == true, labels)
end)

add("progress-skin-under-scale", {}, function(t)
	local packages = {}
	for _, theme in t.themes do
		local chrome = theme.package.chrome
		if chrome and chrome.barFill then
			table.insert(packages, theme)
		end
	end
	t.note("packages with barFill art", #packages)
	for _, theme in packages do
		for _, factor in { 2, 0.5 } do
			local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame "Scaled" {
					Size = UDim2.fromOffset(200, 60),
					BackgroundTransparency = 1,
					Host.UIScale { Scale = factor },
					UI.ProgressView "Bar" { value = 0.5, Size = UDim2.fromOffset(180, 12) },
				}
			end, { theme = theme.package, size = Vector2.new(500, 300) })
			local fill = t.maybe(t.find(stage, "Fill1"), "Frame")
			local boundary = fill and t.find(fill, "SkinBoundary")
			local where = `{theme.name} x{factor}`
			if not (fill and boundary) then
				t.check(where .. " fill art found", false)
				t.cleanup()
				continue
			end
			local bounds = t.find(boundary, "SkinBounds") or boundary:FindFirstChildWhichIsA("GuiObject", true)
			t.near(where .. " boundary is one scaled pixel", t.as(boundary, "Frame").AbsoluteSize.X, factor, 0.05)
			if bounds then
				t.near(
					where .. " art covers the painted fill",
					t.as(bounds, "Frame").AbsoluteSize.X,
					fill.AbsoluteSize.X,
					1
				)
			end
			t.cleanup()
		end
	end
	t.check("at least one package has barFill art", #packages > 0, #packages)
end)

add("skinned-checkbox-stroke", {}, function(t)
	local neutral = t.Facet.themes.neutralPackage()
	local assets = neutral.assets or {}
	neutral.assets = assets
	assets.boxArt = { content = "rbxasset://textures/ui/GuiImagePlaceholder.png" }
	local chrome = neutral.chrome or {}
	neutral.chrome = chrome
	chrome.toggleTrack = { kind = "nineSlice" :: "nineSlice", asset = "boxArt" }
	chrome.panel = { kind = "nineSlice" :: "nineSlice", asset = "boxArt" }
	local skinned = assert((t.Facet.themes.define(neutral)))
	local function rules(stage: Instance): { [string]: StyleRule }
		local found = {}
		local gui = stage:FindFirstAncestorWhichIsA("LayerCollector")
		local link: StyleLink? = if gui then gui:FindFirstChildWhichIsA("StyleLink") :: StyleLink? else nil
		local sheet: Instance? = if link and link.StyleSheet
			then link.StyleSheet
			elseif gui then gui:FindFirstChildWhichIsA("StyleSheet")
			else nil
		local descendants: { Instance } = if sheet then sheet:GetDescendants() else {}
		for _, node in descendants do
			if node:IsA("StyleRule") then
				for part in string.gmatch(node.Selector, "[^,]+") do
					local selector = assert(string.match(part, "^%s*(.-)%s*$"))
					found[selector] = node
				end
			end
		end
		return found
	end
	for _, entry in
		{
			{ name = "skinned", package = skinned, hidden = true },
			{ name = "plain", package = t.themes[1].package, hidden = false },
		}
	do
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			return Host.Frame {
				Size = UDim2.fromOffset(400, 300),
				BackgroundTransparency = 1,
				Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder },
				UI.Toggle "Box" {
					value = Compose.cell(true),
					label = "Box",
					presentation = "checkbox" :: "checkbox",
				},
				UI.Toggle "Switch" { value = Compose.cell(true), label = "Switch" },
				UI.Menu "Actions" {
					label = "Actions",
					isPresented = Compose.cell(true),
					items = {
						{ id = "a", label = "Archive", onSelect = function() end } :: MenuItem,
					},
				},
			}
		end, { theme = entry.package, size = Vector2.new(400, 300), frames = 20 })
		local indicator = t.find(assert(t.find(stage, "Box")), "Indicator")
		local track = t.find(assert(t.find(stage, "Switch")), "Indicator")
		local found = rules(stage)
		local base: StyleRule? = found[".facet-toggle-checkbox::UIStroke"]
		local over: StyleRule? = found[".facet-toggle-checkbox.facet-skinned::UIStroke"]
		local menuOver: StyleRule? = found[".facet-menu.facet-skinned::UIStroke"]
		t.check(entry.name .. " checkbox indicator found", indicator ~= nil)
		t.check(
			entry.name .. " base stroke rule shows an outline",
			base ~= nil and (base:GetProperty("Transparency") :: number) < 1,
			base and base:GetProperties()
		)
		if entry.hidden then
			t.check(
				entry.name .. " skinned stroke rule hides the outline at a higher priority",
				base ~= nil and over ~= nil and over.Priority > base.Priority and over:GetProperty("Transparency") == 1,
				{ base = base and base.Priority, skinned = over and over.Priority }
			)
			t.check(
				entry.name .. " skinned menu stroke rule hides the hairline",
				menuOver ~= nil and menuOver:GetProperty("Transparency") == 1
			)
		else
			t.check(
				entry.name .. " an unskinned stage mounts no skinned stroke rules",
				over == nil and menuOver == nil,
				{ skinned = over and over.Priority, menu = menuOver and menuOver.Priority }
			)
		end
		if indicator then
			t.check(
				entry.name .. " indicator carries the checkbox tag",
				indicator:HasTag("facet-toggle-checkbox"),
				indicator:GetTags()
			)
			t.check(
				entry.name .. " checkbox indicator never takes the switch track art",
				not indicator:HasTag("facet-skinned") and indicator:FindFirstChild("SkinBoundary", true) == nil,
				indicator:GetTags()
			)
		end
		t.check(
			entry.name .. " switch indicator is skinned only with art",
			track ~= nil and track:HasTag("facet-skinned") == entry.hidden,
			track and track:GetTags()
		)
		local panel: GuiObject?
		for _, node: Instance in stage:GetDescendants() do
			if node:IsA("GuiObject") and node:HasTag("facet-menu") and t.visible(node) then
				panel = node
			end
		end
		t.check(
			entry.name .. " open menu panel is skinned only with art",
			panel ~= nil and panel:HasTag("facet-skinned") == entry.hidden,
			panel and panel:GetTags()
		)
		t.cleanup()
	end
end)

add("playlist-and-grid-panes", {}, function(t)
	local stage, built = t.openScenario("virtual_grid", { size = Vector2.new(1000, 700), frames = 16 })
	local collection = t.maybe(t.find(stage, "Collection"), "ScrollingFrame")
	if collection then
		t.near("grid window equals its pane", collection.AbsoluteWindowSize.Y, collection.AbsoluteSize.Y, 1)
		local before = built.report().status.first
		collection.CanvasPosition = Vector2.new(0, 1800)
		t.settle(10)
		local status = built.report().status
		t.check(
			"status.first changes after an 1800 px scroll",
			status.first ~= before,
			{ before = before, after = status.first }
		)
		t.check("retained stays under 100", status.retained < 100, status.retained)
	else
		t.check("grid found", false)
	end
	t.cleanup()
	local page, extents = t.openScenario("variable_extents", { size = Vector2.new(320, 640), frames = 16 })
	local list = t.get(page, "Collection", "ScrollingFrame")
	local function hosts()
		local out: { { post: GuiObject, host: GuiObject } } = {}
		for _, node in list:GetDescendants() do
			local key = string.match(node.Name, "^Post_(.+)$")
			if key and node:IsA("GuiObject") and t.visible(node) then
				local host = node.Parent
				assert(host and host:IsA("GuiObject"))
				table.insert(out, { post = node, host = host })
			end
		end
		return out
	end
	local variable = hosts()
	for index, entry in variable do
		t.check(
			`variable post {index} fits its row host`,
			entry.post.AbsoluteSize.Y <= entry.host.AbsoluteSize.Y + 0.5,
			{
				post = entry.post.AbsoluteSize.Y,
				host = entry.host.AbsoluteSize.Y,
			}
		)
	end
	table.sort(variable, function(a: { post: GuiObject, host: GuiObject }, b: { post: GuiObject, host: GuiObject })
		return a.host.AbsolutePosition.Y < b.host.AbsolutePosition.Y
	end)
	for index = 2, #variable do
		local previous, current = variable[index - 1].host, variable[index].host
		t.check(
			`variable row hosts {index - 1} and {index} do not overlap`,
			previous.AbsolutePosition.Y + previous.AbsoluteSize.Y <= current.AbsolutePosition.Y + 0.5,
			index
		)
	end
	local report = extents.report()
	t.note("variable mode", report.variable)
	t.check("variable rows found", #variable > 0, #variable)
end)

return cases
