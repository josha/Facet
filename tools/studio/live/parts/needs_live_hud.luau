--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
type MountSize = typeof(require("@repo/tools/typecheck/live").MountSize)
type LiveRect = typeof(require("@repo/tools/typecheck/live").Rect)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local add = Kit.add(cases)

local ZONES = { "Tasks", "Clock", "Rail", "Health", "Actions", "Feed", "Readout", "Weapon", "Rounds", "HudBody" }
local SIZES = {
	Vector2.new(1079, 809),
	Vector2.new(360, 691),
	Vector2.new(691, 360),
	Vector2.new(320, 240),
}

local function label(size: Vector2): string
	return `{size.X}x{size.Y}`
end

local function hud(t: LiveTest, size: MountSize)
	return t.openScenario("hud", { size = size, frames = 12 })
end

type ZoneRect = { x: number, y: number, w: number, h: number, visible: boolean }

local function snapshot(t: LiveTest, stage: Frame): { [string]: ZoneRect }
	local origin = stage.AbsolutePosition
	local result: { [string]: ZoneRect } = {}
	for _, name in ZONES do
		local node = t.find(stage, name)
		if node and node:IsA("GuiObject") then
			result[name] = {
				x = node.AbsolutePosition.X - origin.X,
				y = node.AbsolutePosition.Y - origin.Y,
				w = node.AbsoluteSize.X,
				h = node.AbsoluteSize.Y,
				visible = t.visible(node),
			}
		end
	end
	return result
end

local function same(t: LiveTest, where: string, actual: { [string]: ZoneRect }, expected: { [string]: ZoneRect })
	local worst, missing, moved = 0, {}, {}
	for name, want in expected do
		local got = actual[name]
		if not got then
			table.insert(missing, name)
			continue
		end
		if got.visible ~= want.visible then
			table.insert(missing, name .. " visibility")
		end
		local delta = math.max(math.abs(got.w - want.w), math.abs(got.h - want.h))
		if got.visible or want.visible then
			delta = math.max(delta, math.abs(got.x - want.x), math.abs(got.y - want.y))
		end
		if delta > 0.5 then
			moved[name] = { got = { got.x, got.y, got.w, got.h }, want = { want.x, want.y, want.w, want.h } }
		end
		worst = math.max(worst, delta)
	end
	t.check(where, worst <= 0.5 and #missing == 0, { worstDelta = worst, missing = missing, moved = moved })
end

local function rects(t: LiveTest, stage: Frame, names: { string })
	local out = {}
	for _, name in names do
		local node = t.find(stage, name)
		if
			node
			and node:IsA("GuiObject")
			and t.visible(node)
			and node.AbsoluteSize.X > 0
			and node.AbsoluteSize.Y > 0
		then
			out[name] = t.rect(node)
		end
	end
	return out
end

local function overlap(a: LiveRect, b: LiveRect): number
	local w = math.min(a.r, b.r) - math.max(a.x, b.x)
	local h = math.min(a.b, b.b) - math.max(a.y, b.y)
	return if w > 0.5 and h > 0.5 then w * h else 0
end

local LEAF_ZONES = { "Tasks", "Clock", "Rail", "Health", "Actions", "Feed", "Readout", "Weapon" }

add("hud-viewport-round-trip", {}, function(t)
	for _, a in SIZES do
		local fresh = select(1, hud(t, a))
		local expected = snapshot(t, fresh)
		t.cleanup()
		for _, b in SIZES do
			if b == a then
				continue
			end
			local size = t.Facet.Compose.cell(a)
			local stage, built = hud(t, size)
			size:set(b)
			t.settle(4)
			built.steps.openUrlBar()
			t.settle(4)
			built.steps.closeUrlBar()
			t.settle(4)
			built.steps.openOverflow()
			t.settle(10)
			built.steps.closeOverflow()
			t.settle(10)
			size:set(a)
			t.settle(10)
			same(t, `{label(a)} -> {label(b)} -> {label(a)} zones match a fresh mount`, snapshot(t, stage), expected)
			t.cleanup()
		end
	end
end)

add("hud-url-bar-reserves-its-height", {}, function(t)
	for _, size in { Vector2.new(1079, 809), Vector2.new(691, 360) } do
		local stage, built = hud(t, size)
		local body = t.get(stage, "HudBody", "Frame")
		local before = body.AbsoluteSize.Y
		built.steps.openUrlBar()
		t.settle(8)
		local chrome = t.maybe(t.find(stage, "BrowserChrome"), "Frame")
		local after = body.AbsoluteSize.Y
		local where = label(size)
		local list = assert(t.as(assert(chrome).Parent, "Frame"):FindFirstChildWhichIsA("UIListLayout"))
		t.near(
			`{where} body shrinks by the chrome and the list padding`,
			before - after,
			assert(chrome).AbsoluteSize.Y + list.Padding.Offset,
			0.5
		)
		t.check(`{where} list padding separates the chrome from the body`, list.Padding.Offset > 0, list.Padding)
		t.note(`{where} chrome height`, assert(chrome).AbsoluteSize.Y)
		local zones = rects(t, stage, LEAF_ZONES)
		local c = t.rect(assert(chrome))
		for name, zone in zones do
			t.check(`{where} {name} clear of the browser chrome`, overlap(zone, c) == 0, { zone = zone, chrome = c })
		end
		for first, a in zones do
			for second, b in zones do
				if first < second then
					t.check(`{where} {first} clear of {second}`, overlap(a, b) == 0, { a = a, b = b })
				end
			end
		end
		t.cleanup()
	end
end)

add("hud-orientation-cycles", {}, function(t)
	local landscape, portrait = Vector2.new(691, 360), Vector2.new(360, 691)
	local fresh = hud(t, landscape)
	local expected = snapshot(t, fresh)
	t.cleanup()
	local size = t.Facet.Compose.cell(landscape)
	local stage, built = hud(t, size)
	built.steps.openUrlBar()
	t.settle(4)
	size:set(portrait)
	t.settle(6)
	built.steps.closeUrlBar()
	t.settle(4)
	size:set(landscape)
	t.settle(10)
	same(t, "landscape, URL bar, portrait, no URL bar, landscape matches a fresh mount", snapshot(t, stage), expected)
	for cycle = 1, 4 do
		size:set(portrait)
		t.settle(6)
		size:set(landscape)
		t.settle(10)
		same(t, `orientation cycle {cycle} matches a fresh mount`, snapshot(t, stage), expected)
	end
end)

add("hud-heights-keep-zones-apart", {}, function(t)
	local size = t.Facet.Compose.cell(Vector2.new(1079, 809))
	local stage = hud(t, size)
	local lanes: { [string]: { string } } = {
		Left = { "Tasks", "Health", "Feed" },
		Center = { "Clock" },
		Right = { "Rail", "Readout", "Weapon", "Actions" },
	}
	for height = 809, 240, -19 do
		size:set(Vector2.new(1079, height))
		t.settle(4)
		local zones = rects(t, stage, LEAF_ZONES)
		local crossings = {}
		for first, a in zones do
			for second, b in zones do
				if first < second and overlap(a, b) > 0 then
					table.insert(crossings, first .. "/" .. second)
				end
			end
		end
		local outside = {}
		for laneName, members in lanes do
			local lane = t.maybe(t.find(stage, laneName), "Frame")
			if lane then
				local l = t.rect(lane)
				for _, name in members do
					local zone = zones[name]
					if zone and (zone.x < l.x - 0.5 or zone.r > l.r + 0.5) then
						table.insert(outside, name)
					end
				end
			end
		end
		t.check(`1079x{height} zones do not intersect`, #crossings == 0, crossings)
		t.check(`1079x{height} zones stay inside their lanes`, #outside == 0, outside)
	end
end)

add("hud-notice-clear-of-zones", {}, function(t)
	for _, size in { Vector2.new(1280, 800), Vector2.new(390, 844) } do
		local stage, built = hud(t, size)
		built.steps.notify()
		t.settle(8)
		local notice = t.maybe(t.find(stage, "Notice"), "Frame")
		if not (notice and t.visible(notice)) then
			t.check(label(size) .. " notice shown", false)
			t.cleanup()
			continue
		end
		local n = t.rect(notice)
		for name, zone in rects(t, stage, LEAF_ZONES) do
			t.check(`{label(size)} notice clear of {name}`, overlap(n, zone) == 0, { notice = n, zone = zone })
		end
		t.cleanup()
	end
end)

return { cases = cases }
