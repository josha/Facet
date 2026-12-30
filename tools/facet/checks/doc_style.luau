--!strict
local Verify = require("@verify/src/core")
local stringext = require("@std/stringext")
local Cli = require("../lib/cli")
local Files = require("../lib/files")
local Rule = require("../lib/rule")
local Selftest = require("../lib/selftest")
local Language = require("./doc_style_language")
export type Report = Language.Report

local SCANNED_DIRECTORIES = Language.SCANNED_DIRECTORIES
local SCANNED_FILES = Language.SCANNED_FILES
local GUIDE = Language.GUIDE
local ARCHAEOLOGY_EXEMPT = Language.ARCHAEOLOGY_EXEMPT
local ARCHAEOLOGY = Language.ARCHAEOLOGY
local MAX_INSTRUCTION_WORDS = Language.MAX_INSTRUCTION_WORDS
local MAX_SENTENCE_WORDS = Language.MAX_SENTENCE_WORDS
local COMMON = Language.COMMON
local NEEDS_EXPANSION = Language.NEEDS_EXPANSION
local SHORTHAND_ALLOW = Language.SHORTHAND_ALLOW
local PASSIVE_SKIP = Language.PASSIVE_SKIP
local EM_DASH = Language.EM_DASH
local readableLines = Language.readableLines
local countWords = Language.countWords
local expansionLines = Language.expansionLines
local acronyms = Language.acronyms
local shorthands = Language.shorthands
local sentences = Language.sentences
local passives = Language.passives

local function archaeology(prose: string): { { text: string, reason: string } }
	local found: { { text: string, reason: string } } = {}
	local lowered = string.lower(prose)
	for _, entry in ARCHAEOLOGY do
		local subject = if entry.folded then lowered else prose
		local start, finish = string.find(subject, entry.pattern)
		if start ~= nil and finish ~= nil then
			table.insert(found, { text = string.sub(prose, start, finish), reason = entry.reason })
		end
	end
	return found
end

local function checkDocument(path: string, text: string, report: Report)
	local readable = readableLines(text)
	local expandedAt = expansionLines(readable)
	local reported: { [string]: boolean } = {}
	local guide = string.sub(path, 1, #GUIDE) == GUIDE and not ARCHAEOLOGY_EXEMPT[path]
	for line, prose in readable do
		if stringext.trim(prose) == "" then
			continue
		end
		for _, token in acronyms(prose) do
			local expansion = NEEDS_EXPANSION[token]
			local expanded = expandedAt[token]
			if expansion ~= nil and not reported[token] and (expanded == nil or expanded > line) then
				table.insert(
					report.failures,
					("%s:%d: acronym '%s' is used before it is expanded (write \"%s (%s)\" at first use)"):format(
						path,
						line,
						token,
						expansion,
						token
					)
				)
				reported[token] = true
			end
		end
		for _, match in shorthands(prose) do
			if SHORTHAND_ALLOW[match.token] or SHORTHAND_ALLOW[match.stem] or COMMON[string.upper(match.token)] then
				continue
			end
			table.insert(
				report.failures,
				("%s:%d: '%s' is internal shorthand (an artifact row, phase or finding code). Say what it means, or put an exact identifier in inline code"):format(
					path,
					line,
					match.token
				)
			)
		end
		local step = string.match(prose, "^%s*%d+%.%s+(%S.*)$")
		if step ~= nil then
			local count = countWords(step)
			if count > MAX_INSTRUCTION_WORDS then
				table.insert(
					report.failures,
					("%s:%d: numbered step is %d words (limit %d). Split it so each step carries one instruction"):format(
						path,
						line,
						count,
						MAX_INSTRUCTION_WORDS
					)
				)
			end
		end
		if guide then
			for _, found in archaeology(prose) do
				table.insert(
					report.failures,
					("%s:%d: '%s' %s %s"):format(path, line, found.text, EM_DASH, found.reason)
				)
			end
		end
		for _, sentence in sentences(prose) do
			local count = countWords(sentence)
			if count > MAX_SENTENCE_WORDS then
				table.insert(
					report.warnings,
					("%s:%d: sentence is %d words (target %d)"):format(path, line, count, MAX_SENTENCE_WORDS)
				)
			end
		end
		for _, match in passives(prose) do
			if not PASSIVE_SKIP[string.lower(match.verb)] then
				table.insert(report.warnings, ("%s:%d: likely passive voice: '%s'"):format(path, line, match.phrase))
			end
		end
	end
end

local function documents(context: Rule.Context): { string }
	local found: { string } = {}
	for _, directory in SCANNED_DIRECTORIES do
		for _, entry in Files.list(context.path(directory)) do
			if string.sub(entry.name, -3) == ".md" and Files.isFile(context.path(directory .. "/" .. entry.name)) then
				table.insert(found, directory .. "/" .. entry.name)
			end
		end
	end
	for _, file in SCANNED_FILES do
		if Files.isFile(context.path(file)) then
			table.insert(found, file)
		end
	end
	return found
end

local function inspect(context: Rule.Context): Report
	local report: Report = { failures = {}, warnings = {} }
	for _, document in documents(context) do
		checkDocument(document, Files.text(context.path(document)), report)
	end
	return report
end

local function check(context: Rule.Context): { string }
	return inspect(context).failures
end

local function probe(test: Verify.Context, body: string, path: string?): Report
	local relative = path or "docs/guide/style_probe_tmp.md"
	local report: Report = { failures = {}, warnings = {} }
	Rule.within(test, { [relative] = "# Probe\n\n" .. body }, function(context)
		report = inspect(context)
		return
	end)
	return report
end

local function reports(test: Verify.Context, body: string, fragment: string, path: string?)
	Verify.expect(table.concat(probe(test, body, path).failures, "\n")):toContain(fragment)
end

local function passes(test: Verify.Context, body: string, path: string?)
	Verify.expect(probe(test, body, path).failures):toEqual({})
end

local function register(harness: Verify.Harness, prefix: string): ()
	local case = Selftest.cases(harness, prefix)
	case("an over-long numbered step is reported", function(test: Verify.Context)
		reports(
			test,
			"1. Open the place file, then find the client script, then read the mount call, then change the theme name, then save it and publish.\n",
			"numbered step is"
		)
	end)
	case("an unexpanded acronym is reported", function(test: Verify.Context)
		reports(test, "Turn on IAS before you mount anything.\n", "acronym 'IAS'")
	end)
	case("an acronym expanded at its first use passes", function(test: Verify.Context)
		passes(test, "Turn on the Input Action System (IAS) first. Then IAS reads each binding.\n")
	end)
	case("an acronym expanded only after its first use is reported", function(test: Verify.Context)
		reports(
			test,
			"Turn on IAS first.\n\nThe Input Action System (IAS) reads each binding.\n",
			"probe_tmp.md:3: acronym 'IAS'"
		)
	end)
	case("a bare artifact row ID is reported", function(test: Verify.Context)
		reports(test, "This behaviour is pinned by row TP-A12 in the ledger.\n", "'TP-A12' is internal shorthand")
	end)
	case("a bare contract ID is reported", function(test: Verify.Context)
		reports(test, "The contract themes-P5-41 still fails.\n", "'P5' is internal shorthand")
	end)
	case("a date literal in a guide chapter is reported", function(test: Verify.Context)
		reports(
			test,
			"The default flipped on 2026-08-21 and has stayed that way.\n",
			"'2026-08-21' " .. EM_DASH .. " a date literal dates the page"
		)
	end)
	case("an internal reviewer named in a guide chapter is reported", function(test: Verify.Context)
		reports(
			test,
			"The Director asked for the taller row, so the theme grew one.\n",
			"'Director' " .. EM_DASH .. " names an internal reviewer"
		)
	end)
	case("archaeology outside the guide and in an exempt chapter passes", function(test: Verify.Context)
		passes(test, "The default flipped on 2026-08-21.\n", "docs/extending/probe.md")
		passes(test, "The default flipped on 2026-08-21.\n", "docs/guide/device-verification.md")
	end)
	case("an identifier in inline code passes", function(test: Verify.Context)
		passes(test, "The contract `themes-P5-41` and the blocker `B1` still fail.\n")
	end)
	case("a standard text encoding and an allowed key name pass", function(test: Verify.Context)
		passes(test, "The tool reads each file as UTF-8 text. Press L1 or F10.\n")
	end)
	case("text in a code fence, a link target and a comment passes", function(test: Verify.Context)
		passes(
			test,
			"```\nTurn on IAS at 2026-01-01 with TP-A12.\n```\n\nRead [the page](docs/TP-A12.md). <!-- IAS -->\n"
		)
	end)
	case("an over-long sentence and passive voice are warnings, not findings", function(test: Verify.Context)
		local long = string.rep("word ", 30) .. "end."
		local report = probe(test, long .. " The value is quickly computed. It was used.\n")
		Verify.expect(#report.failures == 0)
			:toBeTrueWith("expected no findings, got " .. Rule.describe(report.failures))
		Verify.expect(Rule.contains(report.warnings, "probe_tmp.md:3: sentence is 31 words"))
			:toBeTrueWith("the long sentence was not a warning: " .. Rule.describe(report.warnings))
		Verify.expect(Rule.contains(report.warnings, "likely passive voice: 'is quickly computed'"))
			:toBeTrueWith("the passive phrase was not a warning: " .. Rule.describe(report.warnings))
		Verify.expect(not Rule.contains(report.warnings, "'was used'"))
			:toBeTrueWith("a skipped participle was a warning: " .. Rule.describe(report.warnings))
	end)
	case("CRLF line endings report the same lines as LF", function(test: Verify.Context)
		local body = "Line one.\r\n\r\nTurn on IAS before you mount anything.\r\n"
		reports(test, body, "probe_tmp.md:5: acronym 'IAS'")
	end)
end

local actions: { [string]: Rule.Action } = {}

local rule: Rule.Rule = {
	name = "doc-style",
	summary = "The guide, playbooks, README and maintainer map follow the documentation style rules.",
	check = check,
	register = register,
	actions = actions,
}

actions.warnings = {
	summary = "Also print the style warnings: over-long sentences and likely passive voice.",
	run = function(context: Rule.Context, _invocation: Cli.Invocation): number
		local report = inspect(context)
		print(("doc-style: %d warnings (they never fail)"):format(#report.warnings))
		for _, warning in report.warnings do
			print("  warn: " .. warning)
		end
		return Rule.report(rule, report.failures)
	end,
}

return rule
