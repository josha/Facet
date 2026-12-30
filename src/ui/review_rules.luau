--!strict
--!native
local Types = require("./review_types")
export type ReviewRect = Types.ReviewRect
export type ReviewOutset = Types.ReviewOutset
export type ReviewColor = Types.ReviewColor
export type ReviewText = Types.ReviewText
export type ReviewElement = Types.ReviewElement
export type ReviewSnapshot = Types.ReviewSnapshot
export type ReviewSeverity = Types.ReviewSeverity
export type ReviewFinding = Types.ReviewFinding
export type ReviewProminence = Types.ReviewProminence
export type ReviewMeasures = Types.ReviewMeasures
export type ReviewReport = Types.ReviewReport
local Controls = require("./review_rules_controls")
local Hierarchy = require("./review_rules_hierarchy")
local Scene = require("./review_rules_scene")
local Surfaces = require("./review_rules_surfaces")
local Text = require("./review_rules_text")

local clean, quote, contrast, area, median = Scene.clean, Scene.quote, Scene.contrast, Scene.area, Scene.median
local solid, textOf, contentOf = Scene.solid, Scene.textOf, Scene.contentOf

local SEVERITY_RANK: { [ReviewSeverity]: number } = { high = 1, medium = 2, low = 3 }
local RECIPES = "See the information-display reference in the use-facet skill."
local MEDIUM_NOTE =
	"  %d medium rule(s): each one names a generic or unfinished part. On a new interface, repair it or note why the design keeps it before you build the next screen."

local fixes: { [string]: string } = {
	["joined-facts"] = "One text joins several facts with separators, so no fact leads and values cannot be compared. Give each fact its own element: the value in the numeral or strong role and its label in caption beside or under it. In a HUD region the player reads a value at a glance during play, so a joined line that leads its region is high. "
		.. RECIPES,
	["numbers-unemphasized"] = "The numbers on this screen are no larger or heavier than the text around them. Put the value that drives the decision in the numeral role, larger than body text, with its unit or label smaller. "
		.. RECIPES,
	["flat-hierarchy"] = "The largest text is close to the common text size, so nothing leads. Choose the one thing to see first and make it clearly larger (1.6 times body or more); quiet the rest.",
	["competing-peaks"] = "Two different texts share the largest size in one group, so they compete. Keep one peak per group: make one the lead and set the other as a label in caption or label.",
	["record-without-visual"] = "Repeated items have no visual, so the player reads every name to tell them apart. Give each item its image or model, or else a glyph from the theme icon set, beside its name. Rows that only compare facts belong in a Table. "
		.. RECIPES,
	["nested-surface"] = "A plate sits inside a plate of nearly the same color. Keep one plate per layer; separate groups with space or one hairline.",
	["zero-wall"] = "Most numbers on this screen are zero. Replace an all-zero record with its goal: what the player does next and how far it is.",
	["single-weight"] = "Every text uses one font and one weight. Give the lead and the values a heavier weight than labels and body text.",
	["stacked-choices"] = "Short choices are stacked in a narrow column inside a wide space, so the player scrolls past one option per row. Put color swatches, chips and filters in an HStack with wrap = true or a Grid that fills the width, and show a few peer actions in one row. AdaptiveStack turns into this column when its row does not fit.",
	["hollow-plate"] = "A plate is much larger than what it holds: the content uses a small corner and the rest is empty. Size the plate to its content, put repeated items in a Grid whose column count follows the width, or give the empty room to the subject.",
	["lopsided-page"] = 'The page content sits on one side of a wide surface and leaves the other side empty. Center a bounded column (width = "fill" with maxWidth, align = "center" on the Screen), or use the room for a second pane such as the selected item\'s detail.',
	["floating-text"] = "Several texts sit straight on the 3D world with no plate, so the scene shows through and they collide with signs and bright objects. Group HUD readouts on a panel surface, or give each a stroke.",
	["floating-button"] = 'A HUD button draws no plate of its own and nothing plated sits behind it, so its icon or label sits straight on the 3D world. Buttons with appearance "utility", "bare" or "link" have no plate. Use appearance "standard" or "emphasis", or put the buttons in a plated group such as UI.HStack { surface = "panel", padding = "xs", gap = "xs" }.',
	["touch-control-overlap"] = "A control covers the place where Roblox draws the Jump button on touch screens. On touch, raise the bottom of the Composition above the thumb controls with bottom padding, or move the control.",
	["composition-unfit"] = "A HUD Composition does not fit this screen or a phone screen: the named regions overlap there even at their last form, or their fullest form is wider than that screen, so the Popover that shows it runs past the edge. Give each of them a compact second form, such as one Menu circle for the destinations, a fullest form that hugs its content in place of a pixel width, or mayDrop = true for an optional region.",
	["worded-command"] = 'A HUD button shows a standard command or a destination that players know, such as Settings or Shop, as a word. The word takes room that the HUD needs, most of all on a phone in portrait. Make it an icon-only Button with a name, such as UI.Button { icon = "settings", name = "Settings" }, and put the commands in zone = "topbar".',
	["duplicate-close"] = 'A Sheet, Dialog or Popover shows its own Close in its header, and a button in its content closes it again, so the player sees two controls for one task. Remove the button. When closing does work, such as saving or buying, name the button for that work and put it in actions. For a labeled close in place of the mark, set closeButton = "Done" on a Sheet, or closeButton = false and one action with role = "cancel".',
	["top-row-stacked"] = 'The top-center regions of a HUD Composition sit below a corner region, because the top row has no room beside it, and every region under them moves down. Put compact status and commands in zone = "topbar", make the corner region icon-only or give it a shorter form.',
	["region-hidden"] = "A HUD region with mayDrop = true and reveal = false has no room at the named size, so it is not on the screen and nothing tells the player. When the player can miss it, note the reason. If not, give it a smaller form, make its neighbor smaller, or let reveal show a mark.",
	["cut-text"] = 'A text does not fit its box, so it ends in an ellipsis or loses a line. Give the text more room, a shorter wording or a smaller type role, let it wrap, or set reveal = "auto" or disclose so that the player can read all of it.',
	["unnamed-reveal"] = 'A HUD region that the screen has no room for shows as a "..." mark, and the mark does not say what is behind it. Give the Region a label, an icon or both: the mark shows them, and the popover of several regions names each one. For a readout whose shorter form loses nothing, set reveal = false.',
	["overlapping-text"] = "Two texts are drawn over each other. Siblings placed by Position or AnchorPoint collide when the room shrinks. Put them in one VStack or HStack so that each keeps its own space, and use a Spacer or UI.fill() to push a group to the far edge.",
	["covered-text"] = "A plate or an image from another part covers a text at this size. The layers of a ZStack do not make room for each other, and a child that is wider than its slot in a stack runs over its neighbor. Put the parts that must not cover each other in one VStack, HStack or AdaptiveStack, let each part fit its slot, and keep the ZStack for the parts that are meant to overlap.",
	["collapsed-text"] = 'A text has no width, so none of it is drawn. Its holder is as wide as its content, and the content waits for a width from the holder. Give the holder a width: a width in pixels or fill, a Size with a width, or align = "stretch" on the list that holds it.',
	["crushed-text"] = 'A wrapped multi-word text is squeezed into a narrow vertical sliver beside a wide sibling or inside a narrow modal. Give wide catalog or two-pane Sheets width = "wide", give a Stage parent an explicit pixel width or height (not width = "fill" next to UI.fill() in a row), or let the parent stack vertically.',
	["cut-at-edge"] = "A text, a control or a plate crosses the edge of the screen, so part of it is not drawn. A part with a width in pixels, or a row that hugs its content, is wider than the room at this size. A bounded HStack that does not fit wraps its last parts onto a new line, and that line can fall below the room. Give the part a width that follows the room (fill, a share or a maxWidth), let the row reflow with an AdaptiveStack, set wrap = false on a row whose parts must stay side by side and make them fit, or use a shorter form of the part at this size.",
	["covered-control"] = "A plate from another part covers a part of a control at this size. The control reads as joined to the plate, and the covered part does not take a press. A Callout, a Popover, a help plate and the layers of a ZStack float over the screen and do not make room for what is under them. Give the floating part an edge and an align where it has room, give it a shorter form at this size, or put the control and the part in one stack. A control that is wholly under another part, or under a presented modal, is taken as layered on purpose.",
	["touching-controls"] = "The edge or the shadow of a control is drawn outside its box and reaches the control beside it, so the two read as one. Set finish.edge.controls in the theme so that the edge is drawn inside the box, and give the stack that holds the two a gap that is larger than the shadow.",
	["offscreen-text"] = "A text is outside the screen while the row or the stack that holds it is on the screen. The parts are wider than the room, so a neighbor pushed the text past the edge. Let the long text wrap or truncate, give the fixed parts smaller sizes, or let the row reflow with an AdaptiveStack or wrap = true on the HStack.",
	["escaped-text"] = "A text runs past the edge of the plate, the outlined box or the image that it sits on, or a clip cuts it. Let the text wrap or give it a maxWidth, let the backing grow with its content, or use a smaller type role at this size. For a label on art, keep it inside the painted area of the art.",
	["native-text"] = "Some texts are native labels, so they miss the theme's type roles, the player's text size and the ten-foot scale. Build each label with UI.Text and a textRole, and arrange it with a stack, a ZStack or a Grid.",
	["stranded-content"] = "The content fills a small part of a large surface and sits to one side. Bound the surface to its content or use the space for the subject.",
	["oversized-target"] = "A control is larger than the scroll area that holds it, so the player never sees it whole at this size. Measure the room of the list with UI.environment(body) and give the record a shorter form there, such as a thumbnail beside its facts, or move the header and the filters out of the room of the list. See the compact-compositions reference in the use-facet skill.",
}
local FIXES = table.freeze(fixes)

local function analyze(snapshot: ReviewSnapshot): ReviewReport
	assert(type(snapshot) == "table" and type(snapshot.elements) == "table", "Facet review needs a snapshot")
	local scene = Scene.build(snapshot)
	local prepared, findings = scene.prepared, scene.findings
	local texts, buttons, onScreen = prepared.texts, scene.buttons, scene.onScreen
	local distinct = Hierarchy.review(scene)
	Surfaces.plates(scene)
	Text.inside(scene)
	Text.edges(scene)
	Controls.contacts(scene)
	Surfaces.floating(scene)
	Controls.commands(scene)
	Surfaces.stranded(scene)

	table.sort(findings, function(left: ReviewFinding, right: ReviewFinding): boolean
		if left.severity ~= right.severity then
			return SEVERITY_RANK[left.severity] < SEVERITY_RANK[right.severity]
		end
		if left.rule ~= right.rule then
			return left.rule < right.rule
		end
		if left.rect.y ~= right.rect.y then
			return left.rect.y < right.rect.y
		end
		return left.rect.x < right.rect.x
	end)

	local prominence: { ReviewProminence } = {}
	for _, element in texts do
		local text = textOf(element)
		local plate = prepared.plateOf(element)
		local ratio = if plate then contrast(text.color, plate.fill) else 7
		local factor = math.clamp((ratio - 1) / 4, 0.35, 1)
		table.insert(prominence, {
			path = element.path,
			content = clean(text.content),
			size = text.size,
			role = text.role,
			bold = text.bold,
			score = math.floor(text.size * (if text.bold then 1.2 else 1) * factor * 10 + 0.5) / 10,
		})
	end
	table.sort(prominence, function(left: ReviewProminence, right: ReviewProminence): boolean
		if left.score ~= right.score then
			return left.score > right.score
		end
		return left.path < right.path
	end)
	while #prominence > 6 do
		table.remove(prominence)
	end

	local measures: ReviewMeasures = { width = snapshot.width, height = snapshot.height, plates = 0 }
	local weight: { [number]: number } = {}
	for _, element in texts do
		local text = textOf(element)
		if text.size < 8 or not onScreen(element) then
			continue
		end
		local content = clean(text.content)
		weight[text.size] = (weight[text.size] or 0) + #content
		local lead = measures.numeral
		if string.find(content, "%d") and (lead == nil or text.size > lead.size) then
			measures.numeral = { content = content, size = text.size, share = text.size / math.max(1, snapshot.height) }
		end
	end
	for size, count in weight do
		local body = measures.body
		if body == nil or count > weight[body] or (count == weight[body] and size < body) then
			measures.body = size
		end
	end
	for _, plate in prepared.plates do
		if not plate.interactive and area(plate.rect) < 0.35 * (snapshot.width * snapshot.height) then
			measures.plates += 1
		end
	end
	local faces: { ReviewElement } = {}
	for _, control in buttons do
		if solid(control) and control.rect.width >= 16 and control.rect.height >= 16 then
			table.insert(faces, control)
		end
	end
	if #faces > 0 then
		local heights: { number } = {}
		local aspects: { number } = {}
		local areas: { number } = {}
		for _, control in faces do
			table.insert(heights, control.rect.height)
			table.insert(aspects, control.rect.width / control.rect.height)
			table.insert(areas, area(control.rect))
		end
		measures.control = { height = median(heights), aspect = median(aspects) }
		local typical = math.max(1, median(areas))
		local best: ReviewElement? = nil
		local bestScore, bestContrast = 0, 1
		for _, control in faces do
			local total, others = 0, 0
			for _, other in faces do
				if other ~= control then
					total += contrast(control.fill, other.fill)
					others += 1
				end
			end
			local apart = if others > 0 then total / others else 1
			local score = apart * apart * math.sqrt(area(control.rect) / typical)
			if score > bestScore then
				best, bestScore, bestContrast = control, score, apart
			end
		end
		if best then
			local label = ""
			for _, text in prepared.descendantTexts(best) do
				label = contentOf(text)
				if label ~= "" then
					break
				end
			end
			measures.action = {
				label = if label ~= "" then label else string.match(best.path, "[^%.]+$") or best.class,
				x = (best.rect.x + best.rect.width / 2) / math.max(1, snapshot.width),
				y = (best.rect.y + best.rect.height / 2) / math.max(1, snapshot.height),
				width = best.rect.width / math.max(1, snapshot.width),
				height = best.rect.height / math.max(1, snapshot.height),
				scale = area(best.rect) / typical,
				contrast = bestContrast,
			}
		end
	end

	local used: { [string]: string } = {}
	for _, finding in findings do
		used[finding.rule] = FIXES[finding.rule]
	end

	local lines = { ("design review: %d finding(s), %d text size(s) in use"):format(#findings, #distinct) }
	local function say(line: string, ...: string | number)
		table.insert(lines, line:format(...))
	end
	local order: { string } = {}
	local grouped: { [string]: { ReviewFinding } } = {}
	for _, finding in findings do
		local list = grouped[finding.rule]
		if list == nil then
			list = {}
			grouped[finding.rule] = list
			table.insert(order, finding.rule)
		end
		table.insert(list, finding)
	end
	for _, rule in order do
		local list = grouped[rule]
		say("  %s %s (%d): %s", list[1].severity, rule, #list, FIXES[rule] or "")
		for index, finding in list do
			if index > 3 then
				say("      ... %d more", #list - 3)
				break
			end
			table.insert(lines, "      " .. finding.detail)
		end
	end
	local medium = 0
	for _, rule in order do
		if grouped[rule][1].severity == "medium" then
			medium += 1
		end
	end
	if medium > 0 then
		table.insert(lines, MEDIUM_NOTE:format(medium))
	end
	table.insert(lines, "  most prominent text:")
	for index, item in prominence do
		say(
			"    %d. %s %g px%s%s",
			index,
			quote(item.content),
			item.size,
			if item.bold then " bold" else "",
			if item.role then " " .. item.role else ""
		)
	end
	say("  measures, as shares of a screen of %d by %d:", snapshot.width, snapshot.height)
	local numeral, body = measures.numeral, measures.body
	if numeral then
		say(
			"    largest numeral: %s %g px, %.1f%% of the height%s",
			quote(numeral.content),
			numeral.size,
			numeral.share * 100,
			if body then ("; most text is %g px, a ratio of %.1f"):format(body, numeral.size / body) else ""
		)
	elseif body then
		say("    no numeral; most text is %g px", body)
	end
	local control, action = measures.control, measures.action
	say(
		"    plates: %d%s",
		measures.plates,
		if control
			then ("; a typical control is %g px high and %.1f times as wide"):format(
				math.floor(control.height + 0.5),
				control.aspect
			)
			else ""
	)
	if action then
		say(
			"    strongest control: %s at %d%% across and %d%% down, %d%% by %d%%; %.1f times a typical control, contrast %.1f to the others",
			quote(action.label),
			math.floor(action.x * 100 + 0.5),
			math.floor(action.y * 100 + 0.5),
			math.floor(action.width * 100 + 0.5),
			math.floor(action.height * 100 + 0.5),
			action.scale,
			action.contrast
		)
	end
	return {
		findings = findings,
		prominence = prominence,
		measures = measures,
		sizes = distinct,
		fixes = used,
		text = table.concat(lines, "\n"),
	}
end

return table.freeze({
	analyze = analyze,
	segments = Hierarchy.segments,
	fixes = FIXES,
})
