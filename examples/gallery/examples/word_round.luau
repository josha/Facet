--!strict
type ExampleContext = typeof(require("@repo/examples/types").Context)

type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)

return function(ctx: ExampleContext)
	local rules = require("./word_rules")
	local ROWS, COLS = rules.ROWS, rules.COLS
	local STATUS: { [string]: string } = { absent = "neutral", present = "warning", correct = "success" }

	local TILE_MARK: { [string]: string } = {
		empty = "",
		caret = "•",
		filled = "",
		absent = "x",
		present = "~",
		correct = "v",
	}

	local KEY_MARK: { [string]: string } = { absent = "x", present = "~", correct = "v" }

	local KEYBOARD = {
		{ "Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P" },
		{ "A", "S", "D", "F", "G", "H", "J", "K", "L" },
		{ "Enter", "Z", "X", "C", "V", "B", "N", "M", "Back" },
	}

	type Row = { letters: string, submitted: boolean, states: { string }? }

	local function emptyRows(): { Row }
		local out: { Row } = {}
		for _ = 1, ROWS do
			table.insert(out, { letters = "", submitted = false, states = nil })
		end
		return out
	end

	local function cloneRows(rows: { Row }): { Row }
		local out: { Row } = {}
		for _, row in rows do
			table.insert(out, {
				letters = row.letters,
				submitted = row.submitted,
				states = if row.states ~= nil then table.clone(row.states) else nil,
			})
		end
		return out
	end

	local function tileState(rows: { Row }, active: number, r: number, c: number): string
		local row = rows[r]
		if row == nil then
			return "empty"
		end
		local states = row.states
		if row.submitted and states ~= nil then
			return states[c]
		end
		if c <= #row.letters then
			return "filled"
		end
		if r == active and c == #row.letters + 1 then
			return "caret"
		end
		return "empty"
	end

	local UI, Compose, Host = ctx.UI, ctx.Compose, ctx.Host
	local UDim2, Vector2, Enum = ctx.types.UDim2, ctx.types.Vector2, ctx.types.Enum

	local themeSource = ctx.theme
	local theme = Compose.formula(function(use: Use): ThemePackage
		local source: ThemePackage = if themeSource then use(themeSource) else ctx.Facet.themes.neutralPackage()
		local package = table.clone(source)
		package.style = table.clone(package.style)
		package.style.themes = {}
		for _, palette in source.style.themes do
			local nextPalette = table.clone(palette)
			nextPalette.colors = table.clone(palette.colors)
			nextPalette.colors.success = { r = 35 / 255, g = 87 / 255, b = 166 / 255 }
			nextPalette.colors.warning = { r = 109 / 255, g = 59 / 255, b = 160 / 255 }
			nextPalette.colors.onSuccess = { r = 1, g = 1, b = 1 }
			nextPalette.colors.onWarning = { r = 1, g = 1, b = 1 }
			table.insert(package.style.themes, nextPalette)
		end
		return package
	end)
	UI = ctx.Facet.controls(ctx.runtime, {
		types = ctx.types,
		theme = theme,
		viewport = ctx.viewport,
		motionLevel = ctx.motionPreference,
		environment = ctx.environment,
	})

	local rowsSig = Compose.cell(emptyRows())
	local activeSig = Compose.cell(1)
	local noKeys: { [string]: string } = {}
	local keysSig = Compose.cell(noKeys)
	local phaseSig = Compose.cell("playing")
	local noticeSig = Compose.cell("")
	local seedSig = Compose.cell(1)
	local solutionSig = Compose.formula(function(use: Use)
		return rules.solutionForSeed(use(seedSig))
	end)
	local playingSig = Compose.formula(function(use: Use)
		return use(phaseSig) == "playing"
	end)
	local resultOpen = Compose.cell(false)
	local resultMessage = Compose.cell("")
	local resultTitle = Compose.cell("")
	local function isPlaying(): boolean
		return phaseSig:peek() == "playing"
	end
	local function typeLetter(letter: string)
		if not isPlaying() then
			return
		end
		local rows = cloneRows(rowsSig:peek())
		local row = rows[activeSig:peek()]
		if row == nil or #row.letters >= COLS then
			return
		end
		row.letters ..= letter
		ctx.runtime:batch(function()
			rowsSig:set(rows)
			noticeSig:set("")
		end)
	end
	local function backspace()
		if not isPlaying() then
			return
		end
		local rows = cloneRows(rowsSig:peek())
		local row = rows[activeSig:peek()]
		if row == nil or #row.letters == 0 then
			return
		end
		row.letters = row.letters:sub(1, #row.letters - 1)
		ctx.runtime:batch(function()
			rowsSig:set(rows)
			noticeSig:set("")
		end)
	end
	local function closeResults()
		resultOpen:set(false)
	end
	local function restart(seed: number?)
		closeResults()
		local nextSeed = if seed ~= nil then math.max(1, math.floor(seed)) else seedSig:peek() + 1
		ctx.runtime:batch(function()
			seedSig:set(nextSeed)
			rowsSig:set(emptyRows())
			activeSig:set(1)
			keysSig:set({})
			phaseSig:set("playing")
			noticeSig:set("")
		end)
	end
	local function openResults(solved: boolean, solution: string, guesses: number)
		resultTitle:set(if solved then "Solved!" else "Out of guesses")
		resultMessage:set(if solved then `{solution} in {guesses} guesses.` else `The word was {solution}.`)
		resultOpen:set(true)
	end
	local function submit()
		if not isPlaying() then
			return
		end
		local active = activeSig:peek()
		local rows = cloneRows(rowsSig:peek())
		local row = rows[active]
		if row == nil then
			return
		end
		local guess = row.letters
		local verdict = rules.validate(guess)
		if verdict == "short" then
			noticeSig:set(`Not enough letters — {#guess} of {COLS}. This row is still yours.`)
			return
		elseif verdict == "unknown" then
			noticeSig:set(`{guess} — this game doesn't know that word. Try another.`)
			return
		end
		local solution = solutionSig:peek()
		local states = rules.evaluate(guess, solution)
		row.submitted = true
		row.states = states
		local keys = rules.mergeKeys(keysSig:peek(), guess, states)
		ctx.runtime:batch(function()
			rowsSig:set(rows)
			keysSig:set(keys)
			activeSig:set(active + 1)
			if guess == solution then
				phaseSig:set("won")
				noticeSig:set(`Solved in {active} {if active == 1 then "guess" else "guesses"}!`)
			elseif active >= ROWS then
				phaseSig:set("lost")
				noticeSig:set(`Out of guesses — the word was {solution}.`)
			else
				noticeSig:set("")
			end
		end)
		if phaseSig:peek() ~= "playing" then
			openResults(phaseSig:peek() == "won", solution, active)
		end
	end

	return {
		ROWS = ROWS,
		COLS = COLS,
		STATUS = STATUS,
		TILE_MARK = TILE_MARK,
		KEY_MARK = KEY_MARK,
		KEYBOARD = KEYBOARD,
		tileState = tileState,
		UI = UI,
		Compose = Compose,
		Host = Host,
		UDim2 = UDim2,
		Vector2 = Vector2,
		Enum = Enum,
		theme = theme,
		rowsSig = rowsSig,
		activeSig = activeSig,
		keysSig = keysSig,
		phaseSig = phaseSig,
		noticeSig = noticeSig,
		seedSig = seedSig,
		solutionSig = solutionSig,
		playingSig = playingSig,
		resultOpen = resultOpen,
		resultMessage = resultMessage,
		resultTitle = resultTitle,
		typeLetter = typeLetter,
		backspace = backspace,
		closeResults = closeResults,
		restart = restart,
		submit = submit,
	}
end
