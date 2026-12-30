--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local UserInputService = game:GetService("UserInputService")
local visibleNamed = Kit.visibleNamed
local layerOf = Kit.layerOf
local overlap = Kit.overlap
local contrast = Kit.contrast
local Callouts = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_overlays_callouts)
type NoticeSpec = typeof(require("@repo/tools/typecheck/aliases").NoticeSpec)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type SheetDetent = typeof(require("@repo/tools/typecheck/aliases").SheetDetent)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local shrink = Callouts.shrink
local styled = Callouts.styled
local numberOf = Callouts.numberOf
local device = Callouts.device
local longContent = Callouts.longContent
local copyFits = Callouts.copyFits
local cases: { Case } = {}

local add = Kit.add(cases)

local function colorOf(node: Instance, property: string): Color3
	local value = styled(node, property)
	assert(typeof(value) == "Color3", `{node.Name} {property} is not a colour`)
	return value
end

add("notice-affixed-banner-moves-content", {}, function(t)
	local stage, built = t.openScenario("status_family", { size = Vector2.new(1280, 720) })
	local family = t.maybe(t.find(stage, "StatusFamily"), "Frame")
	local content = family and family:FindFirstChild("Content")
	t.check("the Status page is found", content ~= nil)
	if not (family and content) then
		return
	end
	t.stable(t.as(content, "ScrollingFrame"))
	local before = t.as(content, "ScrollingFrame").AbsolutePosition.Y
	built.notices.banner:set(true)
	t.settle(10)
	local waited = t.stable(t.as(content, "ScrollingFrame"), 6, 120)
	t.check("the page settles with the banner pinned", waited < 120, waited)
	local banner = visibleNamed(t, stage, "Offline")
	t.check("the offline banner shows", banner ~= nil)
	if not banner then
		return
	end
	local layer = family:FindFirstAncestorWhichIsA("LayerCollector")
	local padding = family:FindFirstChildWhichIsA("UIPadding")
	t.note("reservation", {
		layer = layer and { layer:GetFullName(), layer.AbsolutePosition.Y, layer:GetAttribute("FacetInsetTop") },
		family = family.AbsolutePosition.Y,
		banner = { banner.AbsolutePosition.Y, banner.AbsoluteSize.Y, banner:GetFullName() },
		padding = padding and padding.PaddingTop.Offset,
	})
	local top = t.rect(family).y
	local b = t.rect(banner)
	t.check("the banner sits at the top of the Status page", b.y >= top - 0.5 and b.y <= top + 17, { b, top })
	t.near(
		"the content moves down by the banner height",
		t.as(content, "ScrollingFrame").AbsolutePosition.Y - before,
		b.h,
		2
	)
	t.check(
		"the content starts below the banner",
		t.as(content, "ScrollingFrame").AbsolutePosition.Y >= b.b - 0.5,
		{ t.as(content, "ScrollingFrame").AbsolutePosition, b }
	)
	built.notices.banner:set(false)
	t.settle(10)
	t.stable(t.as(content, "ScrollingFrame"), 6, 120)
	t.near(
		"the content moves back when the banner closes",
		t.as(content, "ScrollingFrame").AbsolutePosition.Y,
		before,
		1
	)
end)

add("notice-layout-and-emphasis-paint", {}, function(t)
	local colors: { [string]: Color3 } = {}
	local layouts: { { where: string, size: Vector2, expected: string } } = {
		{ where = "desktop", size = Vector2.new(1280, 720), expected = "beside" },
		{ where = "phone", size = Vector2.new(390, 844), expected = "below" },
	}
	for _, entry in layouts do
		local where, size, expected = entry.where, entry.size, entry.expected
		local stage = t.openScenario("notice", { size = size })
		local update = visibleNamed(t, stage, "Update")
		t.check(where .. " the Update notice shows", update ~= nil)
		if update then
			t.stable(update)
			t.check(
				`{where} places the link and actions {expected} the copy`,
				update:GetAttribute("NoticeAccessories") == expected,
				update:GetAttribute("NoticeAccessories")
			)
			local copy, accessories =
				t.maybe(t.find(update, "Copy"), "Frame"), t.maybe(t.find(update, "Accessories"), "Frame")
			if copy and accessories then
				local c, a = t.rect(copy), t.rect(accessories)
				if expected == "beside" then
					t.check(where .. " accessories sit to the right of the copy", a.x >= c.r - 0.5, { c, a })
				else
					t.check(where .. " accessories sit below the copy", a.y >= c.b - 0.5, { c, a })
				end
			end
			local found = t.offenders(update, stage)
			t.check(where .. " the Update notice inside the screen", #found.lateral == 0, found.lateral)
			t.check(where .. " no Update text is clipped", #found.clipped == 0, found.clipped)
			local fill = colorOf(update, "BackgroundColor3")
			for _, name in { "Link", "Install" } do
				local button = t.maybe(t.find(update, name), "TextButton")
				if button then
					local own = numberOf(button, "BackgroundTransparency")
					local behind = if own < 0.5 then colorOf(button, "BackgroundColor3") else fill
					local ratio = contrast(colorOf(button, "TextColor3"), behind)
					t.note(`{where} {name} plate`, { transparency = own, tags = button:GetTags() })
					t.check(`{where} the {name} label is readable on the emphasis fill`, ratio >= 4.5, ratio)
				else
					t.check(`{where} {name} found`, false)
				end
			end
		end
		for _, severity in { "info", "success", "warning", "error" } do
			local notice = visibleNamed(t, stage, "Severity-" .. severity)
			local message = notice and t.find(notice, "Message")
			if notice and message then
				local fill = colorOf(notice, "BackgroundColor3")
				colors[severity] = fill
				local ratio = contrast(colorOf(t.as(message, "TextLabel"), "TextColor3"), fill)
				t.check(`{where} {severity} emphasis text is readable`, ratio >= 4.5, ratio)
				t.check(
					`{where} {severity} emphasis fill is opaque`,
					numberOf(notice, "BackgroundTransparency") < 0.5,
					styled(notice, "BackgroundTransparency")
				)
			else
				t.check(`{where} {severity} notice found`, false)
			end
		end
		t.cleanup()
	end
	local distinct = {}
	for _, color in colors do
		distinct[color:ToHex()] = true
	end
	local count = 0
	for _ in distinct do
		count += 1
	end
	t.check("each severity paints its own color", count == 4, colors)
	local stage = t.mount(function(UI: FacetControls)
		local spec: NoticeSpec = {
			severity = "info" :: "info",
			message = "A new track pack is ready to install.",
			link = { label = "Release notes", onActivate = function(): () end },
		}
		return UI.Notice "Plain"(spec)
	end, { size = Vector2.new(1280, 720), frames = 12 })
	local link = t.maybe(t.find(stage, "Link"), "TextButton")
	t.check(
		"the standard link wears no plate",
		link ~= nil and numberOf(link, "BackgroundTransparency") >= 0.99,
		link and styled(link, "BackgroundTransparency")
	)
end)

add("popover-caps-and-side-hang", {}, function(t)
	local viewport = device(t, { device = "xbox", width = 1280, height = 720 })
	t.note("viewport", viewport)
	local cells: { [string]: BooleanCell } = {}
	local triggers: { [string]: TextButton } = {}
	local function pop(
		UI: FacetControls,
		Host: RobloxHost,
		Compose: ComposeModule,
		name: string,
		anchor: Vector2,
		position: UDim2,
		size: UDim2?,
		long: boolean
	): Frame
		local opened = Compose.cell(false)
		cells[name] = opened
		local trigger = UI.Button(name .. "Button")({
			label = name,
			Size = if size then UDim2.fromScale(1, 1) else nil,
			AutomaticSize = if size then Enum.AutomaticSize.None else nil,
		})
		triggers[name] = trigger
		return Host.Frame {
			Name = name .. "Spot",
			BackgroundTransparency = 1,
			AnchorPoint = anchor,
			Position = position,
			Size = size or UDim2.fromOffset(0, 0),
			AutomaticSize = if size then Enum.AutomaticSize.None else Enum.AutomaticSize.XY,
			UI.Popover(name)({
				isPresented = opened,
				onPresentedChange = function(nextValue: boolean)
					assert(opened):set(nextValue)
				end,
				trigger = trigger,
				maxWidth = if long then 320 else nil,
				maxHeight = if long then 180 else nil,
				content = function(): Instance
					if long then
						return longContent(UI, Host, 296)
					end
					return UI.Text {
						Name = "Words",
						text = "Short note",
						AutomaticSize = Enum.AutomaticSize.XY,
						Size = UDim2.fromOffset(0, 0),
					}
				end,
			}),
		}
	end
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return Host.Frame "Board" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			pop(UI, Host, Compose, "TopLeft", Vector2.zero, UDim2.fromOffset(8, 8), nil, true),
			pop(UI, Host, Compose, "TopRight", Vector2.new(1, 0), UDim2.new(1, -8, 0, 8), nil, true),
			pop(UI, Host, Compose, "BottomLeft", Vector2.new(0, 1), UDim2.new(0, 8, 1, -8), nil, true),
			pop(UI, Host, Compose, "BottomRight", Vector2.one, UDim2.new(1, -8, 1, -8), nil, true),
			pop(
				UI,
				Host,
				Compose,
				"Tall",
				Vector2.new(0.5, 0.5),
				UDim2.fromScale(0.5, 0.5),
				UDim2.new(0, 160, 1, -200),
				true
			),
			pop(UI, Host, Compose, "Plain", Vector2.new(0, 0.5), UDim2.new(0, 300, 0.5, 0), nil, false),
		}
	end, { frames = 20 })
	local gui = layerOf(stage)
	local safe = shrink(t.rect(assert(gui)), 8, 8, 8, 8)
	for _, name in { "TopLeft", "TopRight", "BottomLeft", "BottomRight", "Tall", "Plain" } do
		cells[name]:set(true)
		t.settle(20)
		local modal = assert(gui):FindFirstChild(name .. "Modal", true)
		local panel = modal and modal:FindFirstChild("Panel", true)
		t.check(name .. " popover shows", panel ~= nil)
		if panel then
			t.stable(t.as(panel, "Frame"))
			local body = t.maybe(panel:FindFirstChild("Body", true), "ScrollingFrame")
			local p = t.rect(t.as(panel, "Frame"))
			t.inside(name .. " panel inside the safe box", p, safe, 1)
			if name == "Plain" then
				local words = body and body:FindFirstChild("Words", true)
				if body and words then
					local label = t.as(words, "TextLabel")
					local extra = p.w - (label.AbsoluteSize.X + 16)
					t.check(
						"absent caps keep the plain hug: the words fit the body, and the scroll bar sits in the margin",
						label.AbsoluteSize.X <= body.AbsoluteWindowSize.X + 1
							and math.abs(p.w - body.AbsoluteSize.X - 12) <= 1.5
							and extra <= 1.5,
						{ panel = p.w, body = body.AbsoluteSize.X, words = label.AbsoluteSize.X }
					)
					t.near("absent caps keep the plain hug: height", p.h, label.AbsoluteSize.Y + 16, 1.5)
				end
				t.check(
					"the plain body does not scroll",
					body and body.AbsoluteCanvasSize.Y <= body.AbsoluteWindowSize.Y + 1,
					body and { body.AbsoluteCanvasSize, body.AbsoluteWindowSize }
				)
			else
				t.check(name .. " panel width within maxWidth 320 with its chrome", p.w <= 320.5, p.w)
				t.check(name .. " panel height within maxHeight 180 with its chrome", p.h <= 180.5, p.h)
				t.check(
					name .. " body scrolls",
					body and body.ScrollingEnabled and body.AbsoluteCanvasSize.Y > body.AbsoluteWindowSize.Y + 1,
					body and { body.AbsoluteCanvasSize, body.AbsoluteWindowSize }
				)
				copyFits(t, name, body)
				t.check(
					name .. " panel does not cover its trigger",
					not overlap(p, t.rect(triggers[name])),
					{ p, t.rect(triggers[name]) }
				)
			end
			if name == "Tall" then
				local a = t.rect(triggers.Tall)
				t.check(
					"a panel that fits neither above nor below hangs beside the trigger",
					p.x >= a.r - 0.5 or p.r <= a.x + 0.5,
					{ p, a }
				)
			end
		end
		cells[name]:set(false)
		t.settle(12)
	end
end)

add("popover-compact-sheet-then-anchored", {}, function(t)
	t.note(
		"not checked",
		"the refused drag on the compact sheet (no drag input); the input switch is driven by moving from a touch phone to a desktop gamepad device, which changes the layer width as well as the input class"
	)
	local phone = device(t, { device = "iphone_14", orientation = Enum.ScreenOrientation.Portrait })
	t.note("phone viewport", phone)
	t.note("phone preferred input", tostring(UserInputService.PreferredInput))
	local stage, built = t.openScenario("overlays")
	local gui = layerOf(stage)
	built.steps.openAbout()
	t.settle(30)
	local function route(): (unknown, Instance?)
		for _, node in assert(gui):GetDescendants() do
			local value = node:GetAttribute("FacetRoute")
			if value then
				return value, node
			end
		end
		return nil, nil
	end
	local kind = route()
	t.check("a touch phone presents the popover as a sheet", kind == "sheet", kind)
	local status = built.report().status
	local desk = device(t, { device = "xbox", width = 1280, height = 720 })
	t.note("desktop viewport", desk)
	t.note("desktop preferred input", tostring(UserInputService.PreferredInput))
	t.settle(20)
	local now, modal = route()
	t.check("the desktop switches it to the anchored panel", now == "popover", now)
	t.check("the popover stays presented across the switch", built.report().about == true, built.report())
	t.check("the switch is silent", built.report().status == status, built.report().status)
	if modal then
		local panel = modal:FindFirstChild("Panel", true)
		t.check("the anchored panel shows", panel ~= nil and t.visible(panel))
		t.check("the anchored panel has no close", visibleNamed(t, modal, "Close") == nil)
		local words = visibleNamed(t, modal, "Body")
		t.check("the content moved to the anchored panel", words ~= nil)
	end
end)

add("sheet-scroll-policy-and-detectors", {}, function(t)
	t.note(
		"not checked",
		"flick projection, settle speed, drag slop, input-class cancel and the downward pull at the tallest detent all need a drag or touch, which the runner cannot send"
	)
	local detent: StringCell?
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		detent = Compose.cell("medium")
		return Host.Frame "Board" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			UI.Sheet "Rules" {
				title = "Race rules",
				isPresented = Compose.cell(true),
				detent = detent,
				detents = { "medium", "large" } :: { SheetDetent },
				scrollPolicy = "atLargestDetent" :: "atLargestDetent",
				content = function()
					return longContent(UI, Host)
				end,
			},
		}
	end, { size = Vector2.new(1280, 720), frames = 30 })
	local panel = visibleNamed(t, stage, "SheetPanel")
	t.check("the sheet shows", panel ~= nil)
	if not panel then
		return
	end
	t.stable(panel)
	local detectors = {}
	for _, node in panel:GetDescendants() do
		if node:IsA("UIDragDetector") then
			table.insert(detectors, node.Name)
		end
	end
	t.note("drag detectors", detectors)
	t.check("the panel carries native drag detectors", #detectors >= 1, detectors)
	local body = t.maybe(t.find(panel, "SheetContent"), "ScrollingFrame")
	t.check(
		"below the tallest detent the body does not scroll",
		body and body.ScrollingEnabled == false,
		body and body.ScrollingEnabled
	)
	assert(detent):set("large")
	t.settle(20)
	t.stable(panel)
	t.check(
		"at the tallest detent the body scrolls",
		body and body.ScrollingEnabled == true,
		body and body.ScrollingEnabled
	)
	t.check(
		"the body overflows at the tallest detent",
		body and body.AbsoluteCanvasSize.Y > body.AbsoluteWindowSize.Y + 1,
		body and { body.AbsoluteCanvasSize, body.AbsoluteWindowSize }
	)
	copyFits(t, "at the tallest detent", body)
end)

return { cases = cases }
