--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local storage = game:GetService("ReplicatedStorage")
local VerifyRoblox = (require :: (Instance) -> typeof(require("@verify/src/roblox")))(
	storage:WaitForChild("FacetVerify"):WaitForChild("roblox")
)
local HudView = (require :: (Instance) -> typeof(require("../hud_view")))(
	storage:WaitForChild("FacetLive"):WaitForChild("hud_view")
)
type LiveEnvironmentPreview = typeof(require("@repo/tools/typecheck/live").MountOptions.environment)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type AlertAction = typeof(require("@repo/tools/typecheck/aliases").AlertAction)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local add = Kit.add(cases)

local HUD_DEVICES: { { name: string, size: Vector2, environment: LiveEnvironmentPreview } } = {
	{ name = "desktop", size = Vector2.new(1542, 1009), environment = { preferredInput = "KeyboardAndMouse" } },
	{ name = "phone-portrait", size = Vector2.new(389, 704), environment = { preferredInput = "Touch" } },
	{ name = "phone-landscape", size = Vector2.new(800, 360), environment = { preferredInput = "Touch" } },
	{ name = "tablet", size = Vector2.new(1024, 768), environment = { preferredInput = "Touch" } },
	{
		name = "console",
		size = Vector2.new(1920, 1080),
		environment = { preferredInput = "Gamepad", viewingDistance = "ten-foot" },
	},
}

local function goalsHud(UI: FacetControls, ordering: boolean)
	local env = UI.environment()
	local function bar(name: string, value: number, words: string, width: number)
		return UI.ProgressView(name)({
			value = value,
			endLabel = words,
			Size = function(use: Use)
				return UDim2.fromOffset(use(env.scaled(width)), 0)
			end,
		})
	end
	local function order(compact: boolean): Frame?
		if not ordering then
			return nil
		end
		return UI.HStack "Order" {
			gap = "s",
			align = "center",
			UI.Text "Title" { text = "Bear's Big Order", textRole = "strong" },
			if compact then UI.Text "Count" { text = "0/12" } else bar("Bales", 0, "0/12", 120),
			UI.Text "Clock" { text = "2:26", textRole = "label" },
		}
	end
	local edge = { top = "xs", bottom = "xs", left = "m", right = "m" }
	return UI.Composition "Hud" {
		topbar = false,
		UI.Region "Wallet" {
			zone = "topLeft",
			rank = 1,
			UI.VStack "WalletFull" {
				gap = "xs",
				align = "stretch",
				UI.HStack "Coins" {
					surface = "panel",
					padding = "s",
					gap = "m",
					UI.Text "Count" { text = "1,234,567", textRole = "numeral" },
					UI.Text "Unit" { text = "coins", textRole = "caption" },
				},
				UI.Button "Upgrades" { label = "Upgrades", controlSize = "compact" },
			},
		},
		UI.Region "Goals" {
			zone = "top",
			rank = 2,
			mayDrop = false,
			reveal = false,
			UI.HStack "GoalsWide" {
				surface = "panel",
				padding = edge,
				gap = "s",
				align = "center",
				UI.Text "Name" { text = "Green Meadows", textRole = "strong" },
				bar("Mowed", 0, "0%", 150),
				order(false),
			},
			UI.HStack "GoalsLine" {
				surface = "panel",
				padding = edge,
				gap = "s",
				align = "center",
				UI.Text "Name" { text = "Green Meadows", textRole = "strong" },
				UI.Text "Pct" { text = "0%" },
				order(true),
			},
			UI.VStack "GoalsTall" {
				surface = "panel",
				padding = edge,
				gap = "xs",
				UI.HStack "Meadow" {
					gap = "s",
					align = "center",
					UI.Text "Name" { text = "Green Meadows", textRole = "strong" },
					UI.Text "Pct" { text = "0%" },
				},
				order(true),
			},
		},
		UI.Region "Boost" {
			zone = "action",
			rank = 1,
			UI.Button "Boost" { label = "Boost", shape = "circle", target = "thumb", controlSize = "large" },
		},
	}
end

add("hud-goals-card-fits-every-device", {}, function(t)
	local studio = game:GetService("RunService"):IsStudio()
	for _, device in HUD_DEVICES do
		for _, ordering in { false, true } do
			local where = `{device.name}{if ordering then " with the order" else ""}`
			local stage = t.mount(function(UI: FacetControls)
				return goalsHud(UI, ordering)
			end, { size = device.size, environment = device.environment, frames = 30 })
			local audit = VerifyRoblox.uiAudit.analyze(VerifyRoblox.uiAudit.collect { roots = { stage }, game = game })
			local blocking = {}
			for _, violation in audit.violations do
				local measured = studio
					or string.match(violation.path, "%.EndLabel$") ~= nil
					or string.match(violation.path, "%.Value$") ~= nil
				if
					violation.rule == "text-truncated" and measured
					or violation.rule == "text-clipped"
					or violation.rule == "offscreen"
				then
					table.insert(blocking, violation)
				end
			end
			t.check(where .. ": the HUD text fits and stays on screen", #blocking == 0, blocking)
			local zones: { { path: string, rect: { x: number, y: number, width: number, height: number }, visible: boolean } } =
				{}
			for _, element in VerifyRoblox.uiAudit.collect({ roots = { stage }, game = game }).elements do
				table.insert(zones, { path = element.path, rect = element.rect, visible = element.visible })
			end
			local covered = HudView.problems(zones)
			t.check(where .. ": no HUD zone moves into the play view", #covered == 0, covered)
			local goals = t.maybe(t.find(stage, "Goals"), "Frame")
			t.check(where .. ": the goals card shows", goals ~= nil and t.visible(goals), goals and goals.AbsoluteSize)
			t.note(where .. " goals form", goals and goals:GetAttribute("FacetForm"))
			t.cleanup()
		end
	end
end)

add("progress-short-end-label-keeps-its-text", {}, function(t)
	for _, theme in t.themes do
		for _, width in { 150, 120 } do
			for _, words in { "0%", "100%", "0/12" } do
				local where = `{theme.name} {width} {words}`
				local stage = t.mount(function(UI: FacetControls)
					return UI.ProgressView "Bar" { value = 0.3, endLabel = words, Size = UDim2.fromOffset(width, 0) }
				end, { theme = theme.package, size = Vector2.new(300, 120) })
				local ending = t.find(stage, "EndLabel") :: TextLabel?
				local track = t.find(stage, "Track") :: Frame?
				if not (ending and track) then
					t.check(where .. " bar mounted", false)
					t.cleanup()
					continue
				end
				local limit = track:FindFirstChildWhichIsA("UISizeConstraint")
				local floor = if limit then limit.MinSize.X else 0
				local giving = track.AbsoluteSize.X > floor + 0.5
				t.check(
					where .. " the end label shows all its text while the track can give way",
					ending.TextFits or not giving,
					{
						text = ending.Text,
						bounds = ending.TextBounds,
						size = ending.AbsoluteSize,
						track = track.AbsoluteSize,
					}
				)
				t.check(where .. " the track gives way", track.AbsoluteSize.X >= 4, track.AbsoluteSize)
				t.check(
					where .. " the track and the label share the bar's width",
					ending.AbsolutePosition.X + ending.AbsoluteSize.X <= track.AbsolutePosition.X + width + 0.5,
					{ track = track.AbsoluteSize, ending = ending.AbsoluteSize }
				)
				t.cleanup()
			end
		end
	end
end)

add("circular-progress-stroke-inside-box", {}, function(t)
	for _, theme in t.themes do
		local stage = t.mount(function(UI: FacetControls)
			return UI.ProgressView "Ring" { presentation = "circular" :: "circular", value = 1 }
		end, { theme = theme.package, size = Vector2.new(200, 200) })
		local indicator = t.maybe(t.find(stage, "Indicator"), "Frame")
		local fill = indicator and indicator:FindFirstChild("RingFill")
		if not (indicator and fill) then
			t.check(theme.name .. " ring mounted", false)
			t.cleanup()
			continue
		end
		local box = indicator.AbsoluteSize
		local half = t.as(fill, "Path2D").Thickness / 2
		local worst = math.huge
		for _, point in t.as(fill, "Path2D"):GetControlPoints() do
			local x = point.Position.X.Scale * box.X + point.Position.X.Offset
			local y = point.Position.Y.Scale * box.Y + point.Position.Y.Offset
			worst = math.min(worst, x - half, y - half, box.X - x - half, box.Y - y - half)
		end
		t.check(
			theme.name .. " stroke fits inside its own box",
			worst >= -0.5,
			{ margin = worst, thickness = t.as(fill, "Path2D").Thickness, box = box }
		)
		t.near(theme.name .. " ring box is square", box.X, box.Y, 0.5)
		t.cleanup()
	end
end)

local function paddingOf(node: Instance): (number, number, number, number)
	local padding = node:FindFirstChildWhichIsA("UIPadding")
	assert(node:IsA("GuiObject"))
	local size = node.AbsoluteSize
	local function px(name: string, extent: number): number
		local value = if padding then padding:GetStyled(name) else node:GetStyled(name, "::UIPadding")
		return value.Scale * extent + value.Offset
	end
	return px("PaddingLeft", size.X), px("PaddingRight", size.X), px("PaddingTop", size.Y), px("PaddingBottom", size.Y)
end

add("chrome-insets-reserve-native-padding", {}, function(t)
	for _, theme in t.themes do
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			return Host.Frame "Column" {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Host.UIListLayout { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder },
				UI.Button "Plain" { label = "Continue the long journey", LayoutOrder = 1 },
				UI.Toggle "Switch" { label = "Notifications", value = Compose.cell(true), LayoutOrder = 2 },
			}
		end, { theme = theme.package, size = Vector2.new(420, 300) })
		for _, name in { "Plain", "Switch" } do
			local node = t.maybe(t.find(stage, name), "GuiBase2d")
			if not node then
				t.check(`{theme.name} {name} mounted`, false)
				continue
			end
			local left, right, top, bottom = paddingOf(node)
			local r = t.rect(node)
			local content = { x = r.x + left, y = r.y + top, r = r.r - right, b = r.b - bottom, w = 0, h = 0 }
			local label = node:IsA("TextButton") and node or node:FindFirstChildWhichIsA("TextLabel", true)
			local lifted = t.maybe(t.find(node, "LabelBounds"), "GuiBase2d")
			if lifted then
				t.inside(`{theme.name} {name} lifted label inside the recipe padding`, lifted, content, 1)
				local lb = t.rect(lifted)
				t.near(`{theme.name} {name} lifted label starts at the left inset`, lb.x, content.x, 1)
				t.near(`{theme.name} {name} lifted label ends at the right inset`, lb.r, content.r, 1)
			elseif label and (label:IsA("TextLabel") or label:IsA("TextButton") or label:IsA("TextBox")) then
				local bounds = label.TextBounds
				t.check(
					`{theme.name} {name} text fits inside the padded box`,
					bounds.X <= (content.r - content.x) + 1 and bounds.Y <= (content.b - content.y) + 1,
					{ text = bounds, box = { content.r - content.x, content.b - content.y } }
				)
			end
			t.note(`{theme.name} {name} padding`, { left, right, top, bottom })
			t.check(
				`{theme.name} {name} padded box is not negative`,
				content.r >= content.x and content.b >= content.y,
				{
					left = left,
					right = right,
					width = r.w,
				}
			)
		end
		t.cleanup()
	end
end)

add("panel-insets-reserve-native-padding", {}, function(t)
	for _, theme in t.themes do
		local recipe = theme.package.chrome and theme.package.chrome.panel
		local inset: { left: number?, right: number?, top: number?, bottom: number? } = if recipe
			then recipe.contentInsets or {}
			else {}
		local spacing = theme.package.metrics.space.m
		local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
			return UI.Alert {
				isPresented = Compose.cell(true),
				title = "Replace the save?",
				message = "Your changes to this slot are not saved yet.",
				actions = {
					{ id = "stay", label = "Stay", role = "cancel" :: "cancel" } :: AlertAction,
					{ id = "go", label = "Replace" } :: AlertAction,
				},
			}
		end, { theme = theme.package, size = Vector2.new(800, 600) })
		local panel: GuiObject?
		for _, node: Instance in assert(stage.Parent):GetDescendants() do
			if node.Name == "AlertPanel" and node:IsA("GuiObject") and t.visible(node) then
				panel = node
			end
		end
		if not panel then
			t.check(`{theme.name} alert panel shown`, false)
			t.cleanup()
			continue
		end
		t.stable(panel)
		local left, right, top, bottom = paddingOf(panel)
		t.check(`{theme.name} the panel wears the facet-panel tag`, panel:HasTag("facet-panel"), panel:GetTags())
		t.near(`{theme.name} panel left padding is the panel inset`, left, math.max(spacing, inset.left or 0), 0.5)
		t.near(`{theme.name} panel right padding is the panel inset`, right, math.max(spacing, inset.right or 0), 0.5)
		t.near(`{theme.name} panel top padding is the panel inset`, top, math.max(spacing, inset.top or 0), 0.5)
		t.near(
			`{theme.name} panel bottom padding is the panel inset`,
			bottom,
			math.max(spacing, inset.bottom or 0),
			0.5
		)
		local layout = t.maybe(panel:FindFirstChild("AlertLayout", true), "Frame")
		if layout then
			local r = t.rect(panel)
			t.inside(
				`{theme.name} the alert content sits inside the panel padding`,
				layout,
				{ x = r.x + left, y = r.y + top, r = r.r - right, b = r.b - bottom, w = 0, h = 0 },
				1
			)
		else
			t.check(`{theme.name} alert layout found`, false)
		end
		t.cleanup()
	end
end)

add("chrome-zero-inset-full-bleed", {}, function(t)
	local tested = 0
	for _, theme in t.themes do
		local chrome = theme.package.chrome
		local control = chrome and chrome.control
		if not control or control.kind == "native" or control.kind == "none" then
			continue
		end
		local package = table.clone(theme.package)
		local bareChrome = table.clone(assert(chrome))
		package.chrome = bareChrome
		local bare = table.clone(control)
		bare.contentInsets = { left = 0, right = 0, top = 0, bottom = 0 }
		bareChrome.control = bare
		local stage = t.mount(function(UI: FacetControls)
			return UI.Button "Plain" { label = "Continue", Size = UDim2.fromOffset(240, 44) }
		end, { theme = package, size = Vector2.new(420, 300) })
		local node = t.maybe(t.find(stage, "Plain"), "TextButton")
		local lifted = node and t.find(node, "LabelBounds")
		if not lifted then
			t.check(`{theme.name} lifted label found`, false)
			t.cleanup()
			continue
		end
		tested += 1
		t.stable(t.as(lifted, "Frame"))
		local n, l = t.rect(assert(node)), t.rect(t.as(lifted, "Frame"))
		local left, right, top, bottom = paddingOf(assert(node))
		t.note(`{theme.name} zero inset: button padding`, { left, right, top, bottom })
		t.near(`{theme.name} zero inset: no top padding`, top, 0, 0.5)
		t.near(`{theme.name} zero inset: no bottom padding`, bottom, 0, 0.5)
		t.near(`{theme.name} zero inset: the lifted label spans the button height`, l.h, n.h, 1)
		t.near(`{theme.name} zero inset: the lifted label starts at the text padding floor`, l.x, n.x + left, 1)
		t.near(`{theme.name} zero inset: the lifted label ends at the text padding floor`, l.r, n.r - right, 1)
		t.cleanup()
	end
	t.check("at least one skinned control package was tested", tested > 0, tested)
end)

return { cases = cases }
