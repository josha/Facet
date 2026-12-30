--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local selectedName = Kit.selectedName
local Lifts = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_content_lifts)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type LiveRect = typeof(require("@repo/tools/typecheck/live").Rect)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type CardsBuilt = typeof(require("@repo/tools/typecheck/live").ScenarioBuilds.cards)

local within = Lifts.within
local crossings = Lifts.crossings
local screenPoint = Lifts.screenPoint
local windowRect = Lifts.windowRect
local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.planned(cases)

type VoteParts = {
	votes: GuiObject,
	track: Instance?,
	trackUp: GuiObject?,
	trackDown: GuiObject?,
	pastUp: GuiObject?,
	pastDown: GuiObject?,
	chip: GuiObject?,
}

local function voteParts(t: LiveTest, stage: Frame): VoteParts?
	local votes = t.maybe(t.find(stage, "Votes"), "Frame")
	if not votes then
		return nil
	end
	local track, past = votes:FindFirstChild("TrackVote"), votes:FindFirstChild("PastVote")
	return {
		votes = votes,
		track = track,
		trackUp = t.maybe(track and t.find(track, "Opt1"), "TextButton"),
		trackDown = t.maybe(track and t.find(track, "Opt2"), "TextButton"),
		pastUp = t.maybe(past and t.find(past, "Opt1"), "Frame"),
		pastDown = t.maybe(past and t.find(past, "Opt2"), "Frame"),
		chip = t.maybe(votes:FindFirstChild("VoteTag"), "TextButton"),
	}
end

interactive(
	"vote-pad-reaches-and-proposes",
	{},
	"afterRight: with the TrackVote Upvote side selected, press Right once; afterReturn: press Return once",
	function(t)
		local value = {}
		local stage, built = t.openScenario("selection_controls", { size = Vector2.new(1280, 720) })
		value.built = built
		value.parts = voteParts(t, stage)
		local parts = value.parts
		t.check("the TrackVote sides are found", parts ~= nil and parts.trackUp ~= nil and parts.trackDown ~= nil)
		if parts and parts.trackUp then
			GuiService.SelectedObject = parts.trackUp
		end
		t.check(
			"the Upvote side holds the selection",
			parts ~= nil and GuiService.SelectedObject == parts.trackUp,
			selectedName()
		)
		t.check("the vote starts at none", built.report().vote == "none", built.report().vote)
		t.note("input", "The interactive runner checks real Gamepad1 delivery for DPadRight and ButtonA")
		return value
	end,
	{
		afterRight = function(t, value)
			t.check(
				"Right reaches the Downvote side",
				GuiService.SelectedObject == value.parts.trackDown,
				selectedName()
			)
		end,
		afterReturn = function(t, value)
			t.check(
				"one activation on Downvote proposes down once",
				value.built.report().vote == "down",
				value.built.report().vote
			)
			GuiService.SelectedObject = nil
		end,
	}
)

add("vote-targets-separate", {}, function(t)
	for _, size in { Vector2.new(1280, 720), Vector2.new(390, 844) } do
		local where = `{size.X}x{size.Y}`
		local stage = t.openScenario("selection_controls", { size = size })
		local parts = voteParts(t, stage)
		t.check(
			`{where} the vote row parts are found`,
			parts ~= nil
				and parts.trackUp ~= nil
				and parts.trackDown ~= nil
				and parts.pastUp ~= nil
				and parts.pastDown ~= nil
				and parts.chip ~= nil
		)
		if parts and parts.trackUp and parts.trackDown and parts.pastUp and parts.pastDown and parts.chip then
			local named = {
				{ name = "TrackVote up", rect = t.rect(parts.trackUp) },
				{ name = "TrackVote down", rect = t.rect(parts.trackDown) },
				{ name = "PastVote up", rect = t.rect(parts.pastUp) },
				{ name = "PastVote down", rect = t.rect(parts.pastDown) },
				{ name = "Rally chip", rect = t.rect(parts.chip) },
			}
			local crossed = crossings(named)
			t.check(`{where} no two vote targets overlap`, #crossed == 0, crossed)
			for index = 1, 2 do
				local r = named[index].rect
				t.check(`{where} {named[index].name} is at least 44 px`, r.w >= 43.5 and r.h >= 43.5, { r.w, r.h })
			end
			local summary = t.maybe(parts.track and parts.track:FindFirstChild("Summary"), "TextLabel")
			t.check(
				`{where} the TrackVote summary shows`,
				summary ~= nil and summary.Visible and summary.ContentText ~= ""
			)
			if summary then
				t.note(`{where} summary fits`, { summary.TextFits, summary.ContentText })
			end
			local found = t.offenders(parts.votes, stage)
			t.note(`{where} vote row lateral offenders`, found.lateral)
		end
		t.cleanup()
	end
end)

local function cardsMount(t: LiveTest, reducedMotion: boolean?)
	local stage, built = t.openScenario(
		"cards",
		{ size = Vector2.new(1280, 720), motionLevel = if reducedMotion == false then "normal" else nil, frames = 30 }
	)
	local games = t.maybe(t.find(stage, "Games"), "ScrollingFrame")
	if games then
		t.stable(games)
		t.settle(10)
	end
	return stage, built, games
end

type CardParts = {
	cell: GuiObject,
	card: GuiObject?,
	hit: GuiObject?,
	body: GuiObject?,
	reveal: GuiObject?,
	primary: GuiObject?,
	more: GuiObject?,
}

local function cardIn(t: LiveTest, games: Instance?, key: string): CardParts?
	local items = games and games:FindFirstChild("Items")
	local cell = t.maybe(items and t.find(items, key), "Frame")
	if not cell then
		return nil
	end
	local card = t.maybe(t.find(cell, "Card"), "Frame")
	return {
		cell = cell,
		card = card,
		hit = t.maybe(t.find(cell, "RowHit"), "TextButton"),
		body = t.maybe(card and card:FindFirstChild("Body"), "Frame"),
		reveal = t.maybe(card and card:FindFirstChild("Reveal", true), "Frame"),
		primary = t.maybe(card and t.find(card, "Primary"), "TextButton"),
		more = t.maybe(card and t.find(card, "More"), "TextButton"),
	}
end

local function sameRect(a: LiveRect, b: LiveRect): boolean
	return math.abs(a.x - b.x) <= 0.5
		and math.abs(a.y - b.y) <= 0.5
		and math.abs(a.w - b.w) <= 0.5
		and math.abs(a.h - b.h) <= 0.5
end
type CardsValue = {
	built: CardsBuilt,
	parts: { [string]: CardParts? },
	rects: { [string]: LiveRect },
}

interactive(
	"card-hover-reveals-inside-the-envelope",
	{},
	"afterHover: move the mouse without clicking to the point noted as 'hover point'",
	function(t: LiveTest): CardsValue
		local _, built, games = cardsMount(t)
		local value: CardsValue = { built = built, parts = {}, rects = {} }
		t.check("the Games grid mounts", games ~= nil)
		if not games then
			return value
		end
		for _, key in { "g1", "g2", "g3", "g6" } do
			local parts = cardIn(t, games, key)
			value.parts[key] = parts
			t.check(`{key} card found`, parts ~= nil and parts.card ~= nil)
			if parts and parts.card then
				value.rects[key] = t.rect(parts.card)
			end
		end
		local target = value.parts.g2
		if target and target.card then
			t.check(
				"g2 is not revealed at rest",
				target.card:GetAttribute("FacetRevealed") == false,
				target.card:GetAttribute("FacetRevealed")
			)
			local controls = built.controls.g2
			local extent = controls and controls.revealExtent and controls.revealExtent:peek()
			t.check("g2 has a revealExtent", extent ~= nil)
			if extent then
				t.near("revealExtent.body equals the card height at rest", extent.body, target.card.AbsoluteSize.Y, 0.5)
			end
			local body = t.rect(assert(target.body))
			local point = screenPoint(body.x + body.w / 2, body.y + body.h / 3)
			t.note("hover point", point)
		end
		t.note(
			"motion",
			"reduced motion is on in this fixture, so the lift scale stays 1 and rectangles compare exactly"
		)
		t.note("not checked", "the envelope at the largest text size: scripts cannot set the preferred text size")
		return value
	end,
	{
		afterHover = function(t: LiveTest, value: CardsValue)
			local target = value.parts and value.parts.g2
			if not (target and target.card) then
				t.check("g2 card found", false)
				return
			end
			t.settle(10)
			t.check("the hovered card reports hover", target.card:GetAttribute("FacetHovered") == true)
			t.check("the hovered card reveals", target.card:GetAttribute("FacetRevealed") == true)
			local plate = target.reveal and target.reveal:FindFirstChild("Plate", true)
			local fade = target.reveal and target.reveal:FindFirstChild("Fade")
			local paint = target.reveal and target.reveal:FindFirstChild("FadePaint")
			local transparency = if fade and fade:IsA("CanvasGroup")
				then fade.GroupTransparency
				elseif paint and paint:IsA("UIGradient") then paint.Transparency.Keypoints[1].Value
				else 0
			t.check(
				"the plate paints",
				plate ~= nil
					and t.visible(plate)
					and plate:GetStyled("BackgroundTransparency") < 1
					and transparency < 0.01,
				transparency
			)
			local card, body = t.rect(target.card), t.rect(assert(target.body))
			t.near("the card height matches its body", card.h, body.h, 0.5)
			if target.reveal then
				t.near("the reveal is anchored to the card bottom", t.rect(target.reveal).b, card.b, 0.5)
			end
			for _, pair in { { name = "Play", node = target.primary }, { name = "More", node = target.more } } do
				local node = pair.node
				t.check(`{pair.name} found`, node ~= nil)
				if node then
					local r = t.rect(node)
					t.inside(`{pair.name} sits inside the card`, r, card, 0.5)
					t.check(`{pair.name} overlays the body`, r.y < body.b, { action = r.y, body = body.b })
				end
			end
			for key, before in value.rects do
				local parts = value.parts[key]
				t.check(`{key} did not move or resize`, sameRect(t.rect(assert(parts and parts.card)), before), {
					before = { before.x, before.y, before.w, before.h },
					after = t.rect(assert(parts and parts.card)),
				})
			end
			local extent = assert(value.built.controls.g2.revealExtent):peek()
			t.near("revealExtent.body still equals the card height", extent.body, target.card.AbsoluteSize.Y, 0.5)
		end,
	}
)

type CardWalk = { built: CardsBuilt, parts: CardParts? }

interactive(
	"card-keys-enter-and-stay-inside",
	{},
	"afterReturn: with the g1 cell selected, press Return or ButtonA once; afterRight: press Right once; afterRightAgain: press Right once; afterDown: press Down once; afterBack: press ButtonB; then press ButtonA and Right to reach More; afterMenuY: press ButtonY; afterMenuBack: press ButtonB",
	function(t)
		local _, built, games = cardsMount(t)
		local parts = cardIn(t, games, "g1")
		t.check(
			"the g1 cell, Play and More are found",
			parts ~= nil and parts.hit ~= nil and parts.primary ~= nil and parts.more ~= nil
		)
		if parts and parts.hit then
			GuiService.SelectedObject = parts.hit
		end
		t.check("the g1 cell holds the selection", selectedName() == "RowHit", selectedName())
		t.note("input", "The driver must deliver native Gamepad1 buttons and D-pad events.")
		return { built = built, parts = parts }
	end,
	{
		afterReturn = function(t: LiveTest, value: CardWalk)
			local parts = assert(value.parts)
			t.check("Return on the cell enters Play", GuiService.SelectedObject == parts.primary, selectedName())
			t.check("the card reports entered", assert(parts.card):GetAttribute("FacetEntered") == true)
		end,
		afterRight = function(t: LiveTest, value: CardWalk)
			t.check("Right moves to More", GuiService.SelectedObject == assert(value.parts).more, selectedName())
		end,
		afterRightAgain = function(t: LiveTest, value: CardWalk)
			t.check("Right again stays on More", GuiService.SelectedObject == assert(value.parts).more, selectedName())
		end,
		afterDown = function(t: LiveTest, value: CardWalk)
			local parts = assert(value.parts)
			t.check("Down stays inside the card", within(GuiService.SelectedObject, parts.card), selectedName())
		end,
		afterBack = function(t: LiveTest, value: CardWalk)
			local parts = assert(value.parts)
			t.check("ButtonB leaves the actions for the cell", GuiService.SelectedObject == parts.hit, selectedName())
			t.check("the cell stays revealed after Back", assert(parts.card):GetAttribute("FacetRevealed") == true)
			t.check("the card reports it left the actions", assert(parts.card):GetAttribute("FacetEntered") ~= true)
		end,
		afterMenuY = function(t: LiveTest, value: CardWalk)
			local parts = assert(value.parts)
			t.check("ButtonY on More opens the card menu", assert(parts.card):GetAttribute("FacetMenuOpen") == true)
			t.check(
				"the selection leaves the card for the menu",
				not within(GuiService.SelectedObject, parts.card),
				selectedName()
			)
			t.check(
				"the card stays revealed while its menu is open",
				assert(parts.card):GetAttribute("FacetRevealed") == true
			)
		end,
		afterMenuBack = function(t: LiveTest, value: CardWalk)
			local parts = assert(value.parts)
			t.check("ButtonB closes the card menu", assert(parts.card):GetAttribute("FacetMenuOpen") ~= true)
			t.check("ButtonB returns the selection to More", GuiService.SelectedObject == parts.more, selectedName())
			t.check(
				"the card stays revealed after the menu closes",
				assert(parts.card):GetAttribute("FacetRevealed") == true
			)
			GuiService.SelectedObject = nil
		end,
	}
)

add("card-grid-lines-and-corners", {}, function(t)
	local _, _, games = cardsMount(t, false)
	t.check("the Games grid mounts", games ~= nil)
	if not games then
		return
	end
	local items = games:FindFirstChild("Items")
	local lines = 0
	if items then
		for _, cell in items:GetDescendants() do
			if cell:IsA("GuiObject") and string.match(cell.Name, "^g%d+$") and cell:FindFirstChild("Content") then
				local card = t.maybe(t.find(cell, "Card"), "GuiBase2d")
				local plate = card and card:FindFirstChild("Reveal", true)
				if card and plate then
					lines += 1
					t.inside(`{cell.Name} card inside its cell`, card, cell, 0.5)
					t.inside(`{cell.Name} plate inside its cell`, t.as(plate, "GuiBase2d"), cell, 0.5)
				end
			end
		end
	end
	t.check("mounted cells were checked", lines >= 4, lines)
	if GuiService.ReducedMotionEnabled then
		t.note("motion", "GuiService.ReducedMotionEnabled is on, so the lift stays at scale 1")
	end
	local function corner(key: string)
		local parts = cardIn(t, games, key)
		t.check(`{key} cell found`, parts ~= nil and parts.hit ~= nil and parts.card ~= nil)
		if not (parts and parts.hit and parts.card) then
			return
		end
		GuiService.SelectedObject = parts.hit
		t.settle(40)
		local clip = windowRect(games)
		local hit, card = t.rect(parts.hit), t.rect(parts.card)
		t.note(`{key} lift scale`, parts.card.AbsoluteSize.X / math.max(1, parts.cell.AbsoluteSize.X))
		t.check(`{key} selected card is engaged`, parts.card:GetAttribute("FacetEngaged") == true)
		t.inside(`{key} lifted card inside the grid clip`, card, clip, 0.5)
		t.inside(`{key} selected cell ring box inside the grid clip`, hit, clip, 0.5)
		t.note(`{key} margins to the clip`, {
			left = math.min(hit.x, card.x) - clip.x,
			top = math.min(hit.y, card.y) - clip.y,
			right = clip.r - math.max(hit.r, card.r),
			bottom = clip.b - math.max(hit.b, card.b),
		})
		GuiService.SelectedObject = nil
		t.settle(20)
	end
	corner("g1")
	corner("g4")
	local passes = 0
	for pass = 1, 30 do
		passes = pass
		local target = math.max(0, games.AbsoluteCanvasSize.Y - games.AbsoluteWindowSize.Y)
		games.CanvasPosition = Vector2.new(0, target)
		t.settle(8)
		local last = cardIn(t, games, "g60")
		if
			last
			and last.card
			and math.abs(games.CanvasPosition.Y - (games.AbsoluteCanvasSize.Y - games.AbsoluteWindowSize.Y)) <= 1
		then
			break
		end
	end
	t.settle(20)
	t.note("canvas at the end", {
		position = games.CanvasPosition,
		canvas = games.AbsoluteCanvasSize,
		passes = passes,
	})
	corner("g57")
	corner("g60")
	t.note(
		"ring",
		"the engine draws the selection ring around RowHit; its outset is not readable, so the margins are noted"
	)
end)

return { cases = cases, sameRect = sameRect }
