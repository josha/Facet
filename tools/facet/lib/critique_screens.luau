--!strict
local Audit = require("@verify/src/roblox/ui-audit")
local Files = require("./files")
local Raster = require("./raster")
local DesignReview = require("./design_review")
local Jpeg = require("./raster/jpeg")
local Critique = {}

export type Screen = { id: string, device: string, label: string, capture: string?, dump: string? }
export type Target = { path: string, kind: string, card: string? }
export type PacketOptions = {
	out: string,
	brief: string?,
	screens: { Screen },
	rubric: string?,
	rules: boolean?,
	target: Target?,
}
export type Fidelity = {
	kind: string,
	target: string?,
	screen: string?,
	pair: string?,
	squint: string?,
	targetAspect: number?,
	runtimeAspect: number?,
	measures: DesignReview.Report?,
	missing: { string },
}
export type PacketScreen = {
	id: string,
	device: string,
	label: string,
	capture: string?,
	squint: string?,
	blocks: string?,
	design: string?,
	findings: number,
	problem: string?,
}
export type Packet = { out: string, screens: { PacketScreen }, problems: { string }, fidelity: Fidelity? }
export type CaseScore = {
	id: string,
	judged: boolean,
	verdictAgrees: boolean?,
	recall: number?,
	missed: { string },
	extra: { string },
	scoreError: number?,
}
export type Score = {
	cases: { CaseScore },
	judged: number,
	verdictAgreement: number?,
	recall: number?,
	scoreError: number?,
	pairs: number,
	pairAgreement: number?,
	problems: { string },
}

Critique.SCHEMA = "facet-critique/1"
Critique.CASE_SCHEMA = "facet-critic-case/1"
Critique.DIMENSIONS = table.freeze({ "lead", "numbers", "visuals", "identity", "economy" })
Critique.TAGS = table.freeze({
	"lead-unclear",
	"competing-leads",
	"numbers-buried",
	"joined-facts",
	"item-without-visual",
	"stat-without-visual",
	"progress-as-text",
	"generic-identity",
	"boxed-everything",
	"stranded-space",
	"zero-wall",
	"commit-unclear",
	"low-contrast",
	"crowded",
	"repeated-facts",
})
Critique.RUBRIC_PATHS = table.freeze({
	"skills/critique-ui/references/rubric.md",
	".agents/skills/critique-ui/references/rubric.md",
})

local TARGET_KINDS: { [string]: string } = {
	specification = "A precise specification: a screenshot, a mock or a concept that the user chose. The runtime matches it. A departure needs the user's word, so name each one.",
	concept = "A concept that the agent chose. It is the committed target: the runtime keeps its composition, its relative scale, its type hierarchy, its materials and the shapes of its controls. A limited, stated improvement is allowed.",
	inspiration = "Directional inspiration: a mood, a genre, a named game or a rough sketch. It calibrates the direction and the craft, and it asks for no imitation. Report what the runtime kept of what makes the reference recognizable; a difference alone is not a fault.",
}
Critique.TARGET_KINDS = table.freeze(TARGET_KINDS)

function Critique.targetKind(kind: string): boolean
	return TARGET_KINDS[kind] ~= nil
end

local SQUINT_WIDTH = 480
local BLOCKS_WIDTH = 960
local PAIR_HEIGHT = 720
local ASPECT_TOLERANCE = 0.05

function Critique.load(path: string): Raster.Image
	local data = buffer.fromstring(Files.read(path))
	local extension = string.lower(Files.extension(path))
	local image = if extension == ".jpg" or extension == ".jpeg" then Jpeg.decode(data) else Raster.Png.decode(data)
	return if image.channels == 3 then image else Raster.Image.convert(image, 3)
end

function Critique.save(path: string, image: Raster.Image)
	Files.makeDirectory(Files.parent(path))
	Files.write(path, buffer.tostring(Raster.Png.encode(image)))
end

local function scaled(image: Raster.Image, width: number): Raster.Image
	if image.width <= width then
		return image
	end
	local height = math.max(1, math.floor(image.height * width / image.width + 0.5))
	return Raster.Resample.resize(image, width, height, "box")
end

function Critique.squint(image: Raster.Image): Raster.Image
	local small = Raster.Image.convert(scaled(image, SQUINT_WIDTH), 1)
	return Raster.Blur.gaussian(small, math.max(2, small.width / 160))
end

function Critique.blocks(image: Raster.Image, dump: Audit.Dump): Raster.Image
	local canvas = Raster.Image.copy(scaled(image, BLOCKS_WIDTH))
	local factor = canvas.width / math.max(1, dump.screen.width)
	for _, element in dump.elements do
		local text = element.text
		if not element.visible or text == nil or text.transparency >= 0.95 then
			continue
		end
		if string.gsub(text.content, "%s+", "") == "" then
			continue
		end
		local rect = element.rect
		local width = math.min(text.bounds.width, rect.width)
		local height = math.min(text.bounds.height, rect.height)
		if width <= 0 or height <= 0 then
			continue
		end
		local x = rect.x
		if text.xAlignment == "Center" then
			x += (rect.width - width) / 2
		elseif text.xAlignment == "Right" then
			x += rect.width - width
		end
		local y = rect.y
		if text.yAlignment == "Center" or text.yAlignment == nil then
			y += (rect.height - height) / 2
		elseif text.yAlignment == "Bottom" then
			y += rect.height - height
		end
		local ink = {
			math.floor(text.color.r * 255 + 0.5),
			math.floor(text.color.g * 255 + 0.5),
			math.floor(text.color.b * 255 + 0.5),
		}
		Raster.Draw.rectangle(canvas, {
			math.floor(x * factor),
			math.floor((y + height * 0.06) * factor),
			math.floor((x + width) * factor),
			math.floor((y + height * 0.96) * factor),
		}, ink)
	end
	return canvas
end

local function beside(left: Raster.Image, right: Raster.Image, height: number): Raster.Image
	local function fit(image: Raster.Image): Raster.Image
		local width = math.max(1, math.floor(image.width * height / image.height + 0.5))
		return Raster.Resample.resize(image, width, height, "box")
	end
	local a, b = fit(left), fit(right)
	local gap = math.max(4, math.floor(height / 30))
	local canvas = Raster.Image.new(
		a.width + b.width + gap,
		height,
		left.channels,
		if left.channels == 1 then { 32 } else { 32, 32, 36 }
	)
	Raster.Image.paste(canvas, a, 0, 0)
	Raster.Image.paste(canvas, b, a.width + gap, 0)
	return canvas
end

export type Loaded = { id: string, image: Raster.Image, dump: Audit.Dump? }

local function fidelity(out: string, target: Target, loaded: { Loaded }): (Fidelity, { string })
	local problems: { string } = {}
	local result: Fidelity = { kind = target.kind, missing = {} }
	if TARGET_KINDS[target.kind] == nil then
		table.insert(problems, ("the target kind %s is not specification, concept or inspiration"):format(target.kind))
		return result, problems
	end
	local ok, image = pcall(Critique.load, target.path)
	if not ok then
		table.insert(problems, "the target does not load: " .. tostring(image))
		table.insert(result.missing, "the target image")
		return result, problems
	end
	local folder = Files.join(out, "fidelity")
	Files.makeDirectory(folder)
	local saved = Files.join(folder, "target.png")
	Critique.save(saved, scaled(image, 1600))
	result.target = Files.relative(saved, out)
	local wanted = image.width / image.height
	result.targetAspect = wanted
	local best: Loaded? = nil
	local portrait, short = false, false
	for _, screen in loaded do
		local aspect = screen.image.width / screen.image.height
		portrait = portrait or aspect < 1
		short = short or aspect >= 1.9
		if best == nil or math.abs(aspect - wanted) < math.abs(best.image.width / best.image.height - wanted) then
			best = screen
		end
	end
	if best == nil then
		table.insert(result.missing, "a runtime capture")
		return result, problems
	end
	result.screen = best.id
	local got = best.image.width / best.image.height
	result.runtimeAspect = got
	local pair = Files.join(folder, "pair.png")
	Critique.save(pair, beside(image, best.image, PAIR_HEIGHT))
	result.pair = Files.relative(pair, out)
	local squint = Files.join(folder, "pair-squint.png")
	Critique.save(squint, beside(Critique.squint(image), Critique.squint(best.image), PAIR_HEIGHT / 3))
	result.squint = Files.relative(squint, out)
	if math.abs(got - wanted) > ASPECT_TOLERANCE * wanted then
		table.insert(
			result.missing,
			("a runtime capture at the aspect ratio of the target (%.2f); the nearest is %s at %.2f, so the pair compares parts, not the composition"):format(
				wanted,
				best.id,
				got
			)
		)
	end
	if best.dump ~= nil then
		result.measures = DesignReview.analyze(best.dump)
	else
		table.insert(result.missing, ("an interface dump of %s, so its measures are not computed"):format(best.id))
	end
	if target.card == nil then
		table.insert(result.missing, "the measured card: the author's reading of the target in quantities")
	end
	if target.kind ~= "inspiration" then
		if not portrait then
			table.insert(result.missing, "a capture on a phone in portrait")
		end
		if not short then
			table.insert(result.missing, "a capture on a phone in landscape")
		end
	end
	return result, problems
end

local function fidelityMarkdown(result: Fidelity, card: string?): { string }
	local lines = {
		"## Fidelity to the target",
		"",
		("Kind: **%s**. %s"):format(result.kind, TARGET_KINDS[result.kind] or "Unknown kind."),
		"",
		"Judge fidelity apart from the scores. A coherent screen can have left its target, and a",
		"faithful screen can still fail the rubric. Write the `fidelity` part of verdict.json.",
		"",
	}
	if result.target ~= nil then
		table.insert(lines, ("- Target: `%s`, aspect ratio %.2f"):format(result.target, result.targetAspect or 0))
	end
	if result.pair ~= nil then
		table.insert(
			lines,
			("- Pair at one height, target on the left and `%s` on the right: `%s`"):format(
				result.screen or "?",
				result.pair :: string
			)
		)
		table.insert(lines, ("- The same pair, small and blurred, for what leads: `%s`"):format(result.squint or "?"))
		table.insert(lines, ("- Runtime aspect ratio: %.2f"):format(result.runtimeAspect or 0))
	end
	table.insert(lines, "")
	local report = result.measures
	local measures = if report then report.measures else nil
	local numeral = if measures then measures.numeral else nil
	local control = if measures then measures.control else nil
	local action = if measures then measures.action else nil
	local body = if measures then measures.body else nil
	local scale = if numeral
		then ("Largest numeral %q at %g px, %.1f%% of the screen height%s."):format(
			numeral.content,
			numeral.size,
			numeral.share * 100,
			if body then ("; most text is %g px, a ratio of %.1f"):format(body, numeral.size / body) else ""
		)
		elseif body then ("No numeral. Most text is %g px."):format(body)
		else "Not measured."
	local shapes = if measures
		then ("%d plates%s. The dump has no corner or edge: compare them in the pair."):format(
			measures.plates,
			if control
				then ("; a typical control is %g px high and %.1f times as wide"):format(
					math.floor(control.height + 0.5),
					control.aspect
				)
				else ""
		)
		else "Not measured."
	local lead = if action
		then ("The strongest control is %q at %d%% across and %d%% down, %d%% by %d%% of the screen, %.1f times a typical control, contrast %.1f to the others."):format(
			action.label,
			math.floor(action.x * 100 + 0.5),
			math.floor(action.y * 100 + 0.5),
			math.floor(action.width * 100 + 0.5),
			math.floor(action.height * 100 + 0.5),
			action.scale,
			action.contrast
		)
		else "Not measured."
	for _, line in
		{
			"| Compare | Runtime, measured | Target, read from the pair and the card |",
			"|---|---|---|",
			("| Leading numeral and type scale | %s | The height of its largest numeral as a share of the image height, and that numeral against the reading text. |"):format(
				scale
			),
			("| Panel and control shapes | %s | The number of plates, their corners and edges, and the proportions of a control. |"):format(
				shapes
			),
			("| Primary action: placement and emphasis | %s | Where the main action sits, its share of the screen and what makes it lead. Is the runtime's strongest control that action? |"):format(
				lead
			),
			"",
			"Measured card (the author's reading of the target):",
			"",
		}
	do
		table.insert(lines, line)
	end
	table.insert(lines, card or "(none supplied)")
	table.insert(lines, "")
	table.insert(lines, "Missing evidence:")
	table.insert(lines, "")
	if #result.missing == 0 then
		table.insert(lines, "- none found by the packet; name any state or size that you could not see")
	end
	for _, item in result.missing do
		table.insert(lines, "- " .. item)
	end
	table.insert(lines, "")
	return lines
end

local function rubric(given: string?): (string?, string?)
	local candidates: { string } = if given ~= nil then { given } else table.clone(Critique.RUBRIC_PATHS)
	for _, candidate in candidates do
		if Files.isFile(candidate) then
			return Files.text(candidate), candidate
		end
	end
	return nil, nil
end

local function screenMarkdown(screen: PacketScreen): { string }
	local lines = { ("### %s"):format(screen.id), "" }
	if screen.problem ~= nil then
		table.insert(lines, "Problem: " .. (screen.problem :: string))
		table.insert(lines, "")
	end
	local entries: { { label: string, path: string? } } = {
		{ label = "Capture", path = screen.capture },
		{ label = "Squint render (hierarchy without words)", path = screen.squint },
		{ label = "Text blocks (layout without words)", path = screen.blocks },
		{ label = "Design rules and text outline", path = screen.design },
	}
	for _, entry in entries do
		local path = entry.path
		if path ~= nil then
			table.insert(lines, ("- %s: `%s`"):format(entry.label, path))
		end
	end
	if screen.design ~= nil then
		table.insert(lines, ("- Rule findings: %d"):format(screen.findings))
	else
		table.insert(lines, "- Rule findings: none run (no interface dump); judge from the capture")
	end
	table.insert(lines, "")
	return lines
end

return {
	CASE_SCHEMA = Critique.CASE_SCHEMA,
	DIMENSIONS = Critique.DIMENSIONS,
	RUBRIC_PATHS = Critique.RUBRIC_PATHS,
	SCHEMA = Critique.SCHEMA,
	TAGS = Critique.TAGS,
	TARGET_KINDS = Critique.TARGET_KINDS,
	blocks = Critique.blocks,
	fidelity = fidelity,
	fidelityMarkdown = fidelityMarkdown,
	load = Critique.load,
	rubric = rubric,
	save = Critique.save,
	scaled = scaled,
	screenMarkdown = screenMarkdown,
	squint = Critique.squint,
	targetKind = Critique.targetKind,
}
