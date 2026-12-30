--!strict
local Audit = require("@verify/src/roblox/ui-audit")
local Files = require("./files")
local Json = require("./json")
local Look = require("./look")
local Raster = require("./raster")
local Critique = {}
local Screens = require("./critique_screens")
type Loaded = Screens.Loaded
export type Screen = Screens.Screen
export type Target = Screens.Target
export type PacketOptions = Screens.PacketOptions
export type Fidelity = Screens.Fidelity
export type PacketScreen = Screens.PacketScreen
export type Packet = Screens.Packet
export type CaseScore = Screens.CaseScore
export type Score = Screens.Score

Critique.CASE_SCHEMA = Screens.CASE_SCHEMA
Critique.DIMENSIONS = Screens.DIMENSIONS
Critique.RUBRIC_PATHS = Screens.RUBRIC_PATHS
Critique.SCHEMA = Screens.SCHEMA
Critique.TAGS = Screens.TAGS
Critique.TARGET_KINDS = Screens.TARGET_KINDS
Critique.blocks = Screens.blocks
Critique.load = Screens.load
Critique.save = Screens.save
Critique.squint = Screens.squint
Critique.targetKind = Screens.targetKind

local scaled = Screens.scaled
local fidelity = Screens.fidelity
local fidelityMarkdown = Screens.fidelityMarkdown
local rubric = Screens.rubric
local screenMarkdown = Screens.screenMarkdown

function Critique.packet(options: PacketOptions): Packet
	local out = options.out
	Files.makeDirectory(out)
	local problems: { string } = {}
	local screens: { PacketScreen } = {}
	local loaded: { Loaded } = {}
	for _, screen in options.screens do
		local folder = Files.join(out, "screens", screen.id)
		Files.makeDirectory(folder)
		local entry: PacketScreen = { id = screen.id, device = screen.device, label = screen.label, findings = 0 }
		local dump: Audit.Dump? = nil
		if screen.dump ~= nil then
			local ok, loaded = pcall(Look.load, screen.dump :: string)
			if ok then
				dump = loaded
			else
				entry.problem = "the dump does not load: " .. tostring(loaded)
			end
		end
		if dump ~= nil and options.rules ~= false then
			local report = require("./design_review").analyze(dump)
			entry.findings = #report.findings
			local lines = { report.text, "", "Text outline, top to bottom:" }
			for _, line in Look.outline(dump, 60) do
				table.insert(lines, "  " .. line)
			end
			local design = Files.join(folder, "design.txt")
			Files.write(design, table.concat(lines, "\n") .. "\n")
			Files.write(Files.join(folder, "design.json"), Json.encode(report.findings, { indent = 2 }) .. "\n")
			entry.design = Files.relative(design, out)
		end
		if screen.capture ~= nil then
			local ok, image = pcall(Critique.load, screen.capture :: string)
			if not ok then
				entry.problem = "the capture does not load: " .. tostring(image)
			else
				table.insert(loaded, { id = screen.id, image = image, dump = dump })
				local capture = Files.join(folder, "capture.png")
				Critique.save(capture, scaled(image, 1600))
				entry.capture = Files.relative(capture, out)
				local squint = Files.join(folder, "squint.png")
				Critique.save(squint, Critique.squint(image))
				entry.squint = Files.relative(squint, out)
				if dump ~= nil then
					local blocks = Files.join(folder, "blocks.png")
					Critique.save(blocks, Critique.blocks(image, dump))
					entry.blocks = Files.relative(blocks, out)
				end
			end
		end
		if entry.capture == nil and entry.problem == nil then
			entry.problem = "no capture; the critic cannot judge this screen"
		end
		if entry.problem ~= nil then
			table.insert(problems, ("%s: %s"):format(screen.id, entry.problem :: string))
		end
		table.insert(screens, entry)
	end
	local rubricText, rubricPath = rubric(options.rubric)
	if rubricText == nil then
		table.insert(problems, "the rubric is missing; install the critique-ui skill")
	end
	local target = options.target
	local faithful: Fidelity? = nil
	if target ~= nil then
		local result, found = fidelity(out, target, loaded)
		faithful = result
		for _, problem in found do
			table.insert(problems, problem)
		end
	end
	local lines = {
		"# Critique packet",
		"",
		"You are a fresh reviewer. Judge only what this packet shows. Do not read the",
		"game's code. Write `verdict.json` in this folder in the form the rubric gives.",
		"",
		"## Brief",
		"",
		options.brief or "(no brief given: judge the screens as a game interface)",
		"",
		"## Screens",
		"",
	}
	for _, screen in screens do
		for _, line in screenMarkdown(screen) do
			table.insert(lines, line)
		end
	end
	if faithful ~= nil and target ~= nil then
		for _, line in fidelityMarkdown(faithful, target.card) do
			table.insert(lines, line)
		end
	end
	table.insert(lines, "## Rubric")
	table.insert(lines, "")
	table.insert(lines, rubricText or "(missing)")
	if rubricPath ~= nil then
		table.insert(lines, "")
		table.insert(lines, ("Source: `%s`"):format(rubricPath :: string))
	end
	Files.write(Files.join(out, "PACKET.md"), table.concat(lines, "\n") .. "\n")
	Files.write(
		Files.join(out, "packet.json"),
		Json.encode({ schema = Critique.SCHEMA, brief = options.brief, screens = screens }, { indent = 2 }) .. "\n"
	)
	if faithful ~= nil then
		local report = faithful.measures
		Files.write(Files.join(out, "fidelity.json"), Json.encode({
			schema = Critique.SCHEMA,
			kind = faithful.kind,
			target = faithful.target,
			screen = faithful.screen,
			pair = faithful.pair,
			squint = faithful.squint,
			targetAspect = faithful.targetAspect,
			runtimeAspect = faithful.runtimeAspect,
			measures = if report then report.measures else nil,
			missing = faithful.missing,
		}, { indent = 2 }) .. "\n")
	end
	return { out = out, screens = screens, problems = problems, fidelity = faithful }
end

local function rules(path: string): { [string]: number }
	local counts: { [string]: number } = {}
	if not Files.isFile(path) then
		return counts
	end
	local decoded: Json.Array = Json.asArray(Json.decode(Files.read(path))) or {}
	for _, finding in decoded do
		local rule = Json.stringField(finding, "rule")
		if rule ~= nil then
			counts[rule] = (counts[rule] or 0) + 1
		end
	end
	return counts
end

function Critique.compare(before: string, after: string, out: string): ({ string }, { string })
	Files.makeDirectory(out)
	local lines = { "# Before and after", "" }
	local problems: { string } = {}
	local beforeScreens = Files.join(before, "screens")
	local afterScreens = Files.join(after, "screens")
	if not Files.isDirectory(beforeScreens) or not Files.isDirectory(afterScreens) then
		return { "both folders must be critique packets" }, { "both folders must be critique packets" }
	end
	local shared = 0
	for _, entry in Files.list(beforeScreens) do
		local id = entry.name
		local left = Files.join(beforeScreens, id, "capture.png")
		local right = Files.join(afterScreens, id, "capture.png")
		if not Files.isFile(left) or not Files.isFile(right) then
			continue
		end
		shared += 1
		local a, b = Critique.load(left), Critique.load(right)
		local height = math.min(720, math.max(a.height, b.height))
		local function fit(image: Raster.Image): Raster.Image
			local width = math.max(1, math.floor(image.width * height / image.height + 0.5))
			return Raster.Resample.resize(image, width, height, "box")
		end
		local fa, fb = fit(a), fit(b)
		local gap = 24
		local canvas = Raster.Image.new(fa.width + fb.width + gap, height, 3, { 32, 32, 36 })
		Raster.Image.paste(canvas, fa, 0, 0)
		Raster.Image.paste(canvas, fb, fa.width + gap, 0)
		local path = Files.join(out, id .. ".png")
		Critique.save(path, canvas)
		local was = rules(Files.join(beforeScreens, id, "design.json"))
		local now = rules(Files.join(afterScreens, id, "design.json"))
		local names: { string } = {}
		for name in was do
			table.insert(names, name)
		end
		for name in now do
			if was[name] == nil then
				table.insert(names, name)
			end
		end
		table.sort(names)
		table.insert(lines, ("## %s"):format(id))
		table.insert(lines, "")
		table.insert(lines, ("`%s` (before left, after right)"):format(Files.relative(path, out)))
		table.insert(lines, "")
		if #names == 0 then
			table.insert(lines, "No rule findings before or after.")
		else
			table.insert(lines, "| Rule | Before | After |")
			table.insert(lines, "|---|---|---|")
			for _, name in names do
				table.insert(lines, ("| %s | %d | %d |"):format(name, was[name] or 0, now[name] or 0))
			end
		end
		table.insert(lines, "")
	end
	if shared == 0 then
		table.insert(problems, "the packets share no screen id with a capture")
	end
	Files.write(Files.join(out, "COMPARE.md"), table.concat(lines, "\n") .. "\n")
	return lines, problems
end

local function stringSet(value: unknown): { [string]: boolean }
	local set: { [string]: boolean } = {}
	local items: Json.Array = Json.asArray(value) or {}
	for _, item in items do
		local text = Json.asString(item)
		if text ~= nil then
			set[text] = true
		end
	end
	return set
end

local function criticTags(screen: unknown): { [string]: boolean }
	local tags: { [string]: boolean } = {}
	local fixes: Json.Array = Json.arrayField(screen, "fixes") or {}
	for _, fix in fixes do
		local tag = Json.stringField(fix, "tag")
		if tag ~= nil then
			tags[tag] = true
		end
	end
	return tags
end

local function firstScreen(verdict: unknown): unknown
	local screens = Json.arrayField(verdict, "screens")
	return if screens ~= nil then screens[1] else nil
end

local function overall(screen: unknown): number?
	local scores = Json.objectField(screen, "scores")
	if scores == nil then
		return nil
	end
	local sum = 0
	for _, dimension in Critique.DIMENSIONS do
		local value = Json.numberField(scores, dimension)
		if value == nil then
			return nil
		end
		sum += value
	end
	return sum / #Critique.DIMENSIONS
end

function Critique.safeId(id: string): boolean
	return string.match(id, "^[%w][%w%-_%.]*$") ~= nil and string.find(id, "..", 1, true) == nil
end

function Critique.score(cases: string, run: string): Score
	local result: Score = { cases = {}, judged = 0, pairs = 0, problems = {} }
	if not Files.isDirectory(cases) then
		table.insert(result.problems, cases .. " is not a directory")
		return result
	end
	local agreements, recallSum, recallCount, errorSum, errorCount = 0, 0, 0, 0, 0
	local overalls: { [string]: number } = {}
	local seenIds: { [string]: boolean } = {}
	local preferences: { { better: string, worse: string } } = {}
	for _, entry in Files.list(cases) do
		local folder = Files.join(cases, entry.name)
		local casePath = Files.join(folder, "case.json")
		if not Files.isFile(casePath) then
			continue
		end
		local decoded, case = pcall(Json.decode, Files.read(casePath))
		if not decoded then
			table.insert(result.problems, entry.name .. ": case.json does not parse")
			continue
		end
		local id = Json.stringField(case, "id") or entry.name
		if not Critique.safeId(id) or seenIds[id] then
			table.insert(result.problems, id .. ": the case id is unsafe or repeated")
			continue
		end
		seenIds[id] = true
		local label = Json.objectField(case, "label")
		local worse = Json.stringField(case, "betterThan")
		if worse ~= nil then
			table.insert(preferences, { better = id, worse = worse })
		end
		local scored: CaseScore = { id = id, judged = false, missed = {}, extra = {} }
		local verdictPath = Files.join(run, id, "verdict.json")
		if not Files.isFile(verdictPath) then
			table.insert(result.cases, scored)
			continue
		end
		local ok, verdict = pcall(Json.decode, Files.read(verdictPath))
		local screen = if ok then firstScreen(verdict) else nil
		if screen == nil then
			table.insert(result.problems, id .. ": verdict.json has no screen")
			table.insert(result.cases, scored)
			continue
		end
		scored.judged = true
		result.judged += 1
		local expected = Json.stringField(label, "verdict")
		local given = Json.stringField(screen, "verdict")
		if expected ~= nil and given ~= nil then
			scored.verdictAgrees = expected == given
			if expected == given then
				agreements += 1
			end
		end
		local must = stringSet(Json.field(label, "must"))
		local found = criticTags(screen)
		local hits, total = 0, 0
		for tag in must do
			total += 1
			if found[tag] then
				hits += 1
			else
				table.insert(scored.missed, tag)
			end
		end
		local should = stringSet(Json.field(label, "should"))
		for tag in found do
			if not must[tag] and not should[tag] then
				table.insert(scored.extra, tag)
			end
		end
		table.sort(scored.missed)
		table.sort(scored.extra)
		if total > 0 then
			scored.recall = hits / total
			recallSum += hits / total
			recallCount += 1
		end
		local labelScores = Json.objectField(label, "scores")
		local criticScores = Json.objectField(screen, "scores")
		if labelScores ~= nil and criticScores ~= nil then
			local sum, count = 0, 0
			for _, dimension in Critique.DIMENSIONS do
				local a, b = Json.numberField(labelScores, dimension), Json.numberField(criticScores, dimension)
				if a ~= nil and b ~= nil then
					sum += math.abs(a - b)
					count += 1
				end
			end
			if count > 0 then
				scored.scoreError = sum / count
				errorSum += sum / count
				errorCount += 1
			end
		end
		local value = overall(screen)
		if value ~= nil then
			overalls[id] = value
		end
		table.insert(result.cases, scored)
	end
	table.sort(result.cases, function(a: CaseScore, b: CaseScore): boolean
		return a.id < b.id
	end)
	local withVerdict = 0
	for _, case in result.cases do
		if case.verdictAgrees ~= nil then
			withVerdict += 1
		end
	end
	result.verdictAgreement = if withVerdict > 0 then agreements / withVerdict else nil
	result.recall = if recallCount > 0 then recallSum / recallCount else nil
	result.scoreError = if errorCount > 0 then errorSum / errorCount else nil
	local ordered = 0
	for _, pair in preferences do
		local better, worse = overalls[pair.better], overalls[pair.worse]
		if better ~= nil and worse ~= nil then
			result.pairs += 1
			if better > worse then
				ordered += 1
			elseif better == worse then
				ordered += 0.5
			end
		end
	end
	result.pairAgreement = if result.pairs > 0 then ordered / result.pairs else nil
	return result
end

function Critique.scoreText(score: Score): string
	local function percent(value: number?): string
		return if value == nil then "n/a" else ("%d%%"):format(math.floor(value * 100 + 0.5))
	end
	local lines = {
		("critic calibration: %d of %d case(s) judged"):format(score.judged, #score.cases),
		("  verdict agreement %s, must-fix recall %s, mean score error %s, preferred pairs %s of %d"):format(
			percent(score.verdictAgreement),
			percent(score.recall),
			if score.scoreError == nil then "n/a" else ("%.2f"):format(score.scoreError :: number),
			percent(score.pairAgreement),
			score.pairs
		),
	}
	for _, case in score.cases do
		if not case.judged then
			table.insert(lines, ("  %s: not judged"):format(case.id))
			continue
		end
		local parts = {
			("verdict %s"):format(
				if case.verdictAgrees == nil then "n/a" elseif case.verdictAgrees then "agrees" else "DISAGREES"
			),
			("recall %s"):format(percent(case.recall)),
		}
		if #case.missed > 0 then
			table.insert(parts, "missed " .. table.concat(case.missed, ", "))
		end
		if #case.extra > 0 then
			table.insert(parts, "also raised " .. table.concat(case.extra, ", "))
		end
		table.insert(lines, ("  %s: %s"):format(case.id, table.concat(parts, "; ")))
	end
	for _, problem in score.problems do
		table.insert(lines, "  problem: " .. problem)
	end
	return table.concat(lines, "\n")
end

return table.freeze(Critique)
