--!strict
local Verify = require("@verify/src/core")
local Cli = require("../lib/cli")
local Critique = require("../lib/critique")
local Files = require("../lib/files")
local Json = require("../lib/json")
local Look = require("../lib/look")
local Raster = require("../lib/raster")
local Run = require("./critique_run")

local USAGE = Run.USAGE
local run = Run.run

local function fixture(directory: string): (string, string)
	local image = Raster.Image.new(192, 108, 3, { 20, 22, 30 })
	Raster.Draw.rectangle(image, { 66, 24, 126, 84 }, { 60, 70, 100 })
	local capture = Files.join(directory, "shot.png")
	Critique.save(capture, image)
	local dump = Files.join(directory, "shot.json")
	Files.write(dump, Look.sample(false))
	return capture, dump
end

local function register(harness: Verify.Harness, prefix: string): ()
	harness:case(prefix .. "a packet holds the capture, both renders, the rules and the rubric", {
		id = prefix .. "a packet holds the capture, both renders, the rules and the rubric",
		run = function(test: Verify.Context)
			local directory = Files.temporaryDirectory("facet-critique-")
			local capture, dump = fixture(directory)
			local out = Files.join(directory, "packet")
			local packet = Critique.packet({
				out = out,
				brief = "A sword shop.",
				screens = {
					{ id = "desktop-shop", device = "desktop", label = "shop", capture = capture, dump = dump },
				},
			})
			for _, name in { "capture.png", "squint.png", "blocks.png", "design.txt", "design.json" } do
				Verify.expect(Files.isFile(Files.join(out, "screens", "desktop-shop", name)))
					:toBeTrueWith(name .. " is missing")
			end
			local text = Files.read(Files.join(out, "PACKET.md"))
			Verify.expect(string.find(text, "A sword shop.", 1, true) ~= nil):toBeTrueWith("the brief is missing")
			Verify.expect(string.find(text, "verdict.json", 1, true) ~= nil):toBeTrueWith("the output is not named")
			Verify.expect(#packet.problems):toBe(0)
			Files.remove(directory)
		end,
	})
	harness:case(prefix .. "a target adds the pair, the measures and the missing evidence, apart from the rubric", {
		id = prefix .. "a target adds the pair, the measures and the missing evidence, apart from the rubric",
		run = function(test: Verify.Context)
			local directory = Files.temporaryDirectory("facet-critique-")
			local capture, dump = fixture(directory)
			local concept = Raster.Image.new(384, 216, 3, { 12, 14, 40 })
			Raster.Draw.rectangle(concept, { 40, 40, 200, 180 }, { 240, 200, 40 })
			local target = Files.join(directory, "concept.png")
			Critique.save(target, concept)
			local out = Files.join(directory, "packet")
			local packet = Critique.packet({
				out = out,
				screens = {
					{ id = "desktop-shop", device = "desktop", label = "shop", capture = capture, dump = dump },
				},
				target = { path = target, kind = "concept", card = "Largest numeral: an eighth of the height." },
			})
			Verify.expect(#packet.problems):toBe(0)
			local fidelity = assert(packet.fidelity)
			Verify.expect(fidelity.screen):toBe("desktop-shop")
			Verify.expect(fidelity.measures ~= nil):toBeTrueWith("the runtime was not measured")
			for _, name in { "target.png", "pair.png", "pair-squint.png" } do
				Verify.expect(Files.isFile(Files.join(out, "fidelity", name))):toBeTrueWith(name .. " is missing")
			end
			local pair = Critique.load(Files.join(out, "fidelity", "pair.png"))
			Verify.expect(pair.height):toBe(720)
			Verify.expect(pair.width > 2 * 1280):toBeTrueWith("the two are not side by side at one height")
			Verify.expect(table.concat(fidelity.missing, "\n"))
				:toBe("a capture on a phone in portrait\na capture on a phone in landscape")
			local text = Files.read(Files.join(out, "PACKET.md"))
			local part = string.find(text, "## Fidelity to the target", 1, true)
			local rubricAt = string.find(text, "## Rubric", 1, true)
			Verify.expect(part ~= nil and rubricAt ~= nil and part < rubricAt)
				:toBeTrueWith("the fidelity part is not before the rubric")
			for _, needle in
				{
					"Kind: **concept**",
					"Judge fidelity apart from the scores",
					"Leading numeral and type scale",
					"Panel and control shapes",
					"Primary action: placement and emphasis",
					"Largest numeral: an eighth of the height.",
					"a capture on a phone in portrait",
				}
			do
				Verify.expect(string.find(text, needle, 1, true) ~= nil):toBeTrueWith(needle .. " is missing")
			end
			Verify.expect(Files.isFile(Files.join(out, "fidelity.json"))):toBeTrueWith("fidelity.json is missing")
			local tall = Raster.Image.new(108, 192, 3, { 20, 22, 30 })
			local phone = Files.join(directory, "phone.png")
			Critique.save(phone, tall)
			local loose = Critique.packet({
				out = Files.join(directory, "loose"),
				screens = { { id = "phone-shop", device = "phone", label = "shop", capture = phone } },
				target = { path = target, kind = "inspiration" },
			})
			local missing = table.concat(assert(loose.fidelity).missing, "\n")
			Verify.expect(string.find(missing, "at the aspect ratio of the target (1.78)", 1, true) ~= nil)
				:toBeTrueWith("the aspect gap is not named")
			Verify.expect(string.find(missing, "an interface dump of phone-shop", 1, true) ~= nil)
				:toBeTrueWith("the missing dump is not named")
			Verify.expect(string.find(missing, "the measured card", 1, true) ~= nil)
				:toBeTrueWith("the missing card is not named")
			Verify.expect(string.find(missing, "a capture on a phone", 1, true) == nil)
				:toBeTrueWith("an inspiration asked for phone captures")
			local wrong = Critique.packet({
				out = Files.join(directory, "wrong"),
				screens = { { id = "phone-shop", device = "phone", label = "shop", capture = phone } },
				target = { path = target, kind = "moodboard" },
			})
			Verify.expect(#wrong.problems):toBe(1)
			Files.remove(directory)
		end,
	})
	harness:case(prefix .. "a screen without a capture is a packet problem", {
		id = prefix .. "a screen without a capture is a packet problem",
		run = function(test: Verify.Context)
			local directory = Files.temporaryDirectory("facet-critique-")
			local packet = Critique.packet({
				out = Files.join(directory, "packet"),
				screens = { { id = "desktop-none", device = "desktop", label = "none" } },
			})
			Verify.expect(#packet.problems > 0):toBeTrueWith("a missing capture passed")
			Files.remove(directory)
		end,
	})
	harness:case(prefix .. "compare writes a side-by-side image and the rule change for shared screens", {
		id = prefix .. "compare writes a side-by-side image and the rule change for shared screens",
		run = function(test: Verify.Context)
			local directory = Files.temporaryDirectory("facet-critique-")
			local capture, dump = fixture(directory)
			for _, name in { "before", "after" } do
				Critique.packet({
					out = Files.join(directory, name),
					screens = {
						{ id = "desktop-shop", device = "desktop", label = "shop", capture = capture, dump = dump },
					},
				})
			end
			local out = Files.join(directory, "compare")
			local _, problems = Critique.compare(Files.join(directory, "before"), Files.join(directory, "after"), out)
			Verify.expect(#problems):toBe(0)
			Verify.expect(Files.isFile(Files.join(out, "desktop-shop.png"))):toBeTrueWith("the image is missing")
			local side = Critique.load(Files.join(out, "desktop-shop.png"))
			Verify.expect(side.width > 192):toBeTrueWith("the images are not side by side")
			Files.remove(directory)
		end,
	})
	harness:case(prefix .. "score reads tags, verdicts, score errors and preferred pairs", {
		id = prefix .. "score reads tags, verdicts, score errors and preferred pairs",
		run = function(test: Verify.Context)
			local directory = Files.temporaryDirectory("facet-critique-")
			local function case(id: string, verdict: string, must: { string }, betterThan: string?)
				local folder = Files.join(directory, "cases", id)
				Files.makeDirectory(folder)
				local label = { verdict = verdict, must = must, scores = { lead = 2, numbers = 2 } }
				Files.write(
					Files.join(folder, "case.json"),
					Json.encode({ schema = Critique.CASE_SCHEMA, id = id, label = label, betterThan = betterThan })
				)
			end
			local function judged(id: string, verdict: string, tags: { string }, score: number)
				local fixes = {}
				for rank, tag in tags do
					table.insert(fixes, { rank = rank, tag = tag, problem = "p", move = "m" })
				end
				local folder = Files.join(directory, "run", id)
				Files.makeDirectory(folder)
				Files.write(
					Files.join(folder, "verdict.json"),
					Json.encode({
						schema = Critique.SCHEMA,
						screens = {
							{
								id = id,
								verdict = verdict,
								scores = {
									lead = score,
									numbers = score,
									visuals = score,
									identity = score,
									economy = score,
								},
								fixes = fixes,
							},
						},
					})
				)
			end
			case("bland", "revise", { "joined-facts", "item-without-visual" })
			case("fixed", "pass", {}, "bland")
			case("unjudged", "revise", { "crowded" })
			judged("bland", "revise", { "joined-facts", "crowded" }, 2)
			judged("fixed", "revise", {}, 4)
			local score = Critique.score(Files.join(directory, "cases"), Files.join(directory, "run"))
			Verify.expect(score.judged):toBe(2)
			Verify.expect(score.verdictAgreement):toBe(0.5)
			Verify.expect(score.recall):toBe(0.5)
			Verify.expect(score.pairs):toBe(1)
			Verify.expect(score.pairAgreement):toBe(1)
			Verify.expect(score.scoreError):toBe(1)
			local text = Critique.scoreText(score)
			Verify.expect(string.find(text, "missed item-without-visual", 1, true) ~= nil)
				:toBeTrueWith("the missed tag is not named")
			Verify.expect(string.find(text, "unjudged: not judged", 1, true) ~= nil)
				:toBeTrueWith("an unjudged case is hidden")
			Files.remove(directory)
		end,
	})
end

local command: Cli.Command = {
	name = "critique",
	summary = "Write a critique packet (capture, squint and block renders, design rules) for a fresh reviewer.",
	usage = USAGE,
	values = {
		"device",
		"tap",
		"wait",
		"project",
		"out",
		"capture",
		"dump",
		"label",
		"brief",
		"cases",
		"run",
		"target",
		"target-kind",
		"card",
	},
	register = register,
	run = run,
}

return command
