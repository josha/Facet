--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local InputTypes = require("./input_types")
local Shared = require("./types")
local arithmetic = require("./arithmetic")
local textPress = require("./text_press")
local checks = require("./text_field_checks")

type Spec = InputTypes.TextInputImplementationProps
type OnCommit = ((number, InputTypes.CommitReason) -> ())?
type Scrub = {
	start: number,
	text: string,
	written: number,
}
export type Model = {
	snapshot: string,
	scrubbing: Scrub?,
	disposed: boolean,
	settle: (number, InputTypes.CommitReason, boolean) -> boolean,
	commit: (InputTypes.CommitReason) -> (),
	stepBy: (number) -> (),
	endScrub: () -> (),
}

local SCRUB_PIXELS = 8
local finite = checks.finite

local function places(value: number?): number
	if value == nil or value % 1 == 0 then
		return 0
	end
	local text = string.format("%.10f", math.abs(value)):gsub("0+$", "")
	local dot = string.find(text, ".", 1, true)
	return if dot then #text - dot else 0
end

local function round(value: number, digits: number): number
	local scale = 10 ^ digits
	local shifted = value * scale
	if not finite(shifted) then
		return value
	end
	local rounded = math.floor(math.abs(shifted) + 0.5) / scale
	return if value < 0 then -rounded else rounded
end

local function digits(spec: Spec): number
	if spec.precision ~= nil then
		return spec.precision
	end
	return math.max(places(spec.step), places(spec.min))
end
local function clamp(spec: Spec, number: number): (number, boolean)
	local clamped = number
	if spec.min and clamped < spec.min then
		clamped = spec.min
	end
	if spec.max and clamped > spec.max then
		clamped = spec.max
	end
	return clamped, clamped ~= number
end
local function stepped(spec: Spec, base: number, count: number): number
	local increment = spec.step or 1
	local target = base + count * increment
	if spec.min ~= nil and spec.max ~= nil then
		local from = spec.min
		target = from + (math.floor((base - from) / increment + 0.5) + count) * increment
	end
	local number = clamp(spec, target)
	return round(number, digits(spec))
end

local function create(
	ctx: Shared.Context,
	spec: Spec,
	editing: ComposeTypes.Value<boolean>,
	enabled: (ComposeTypes.Use?) -> boolean,
	editable: (ComposeTypes.Use?) -> boolean,
	updateValue: (string) -> (),
	setText: (string) -> (),
	markInvalid: (boolean, string?) -> (),
	releaseFocus: () -> (),
	onCommit: OnCommit
): Model
	local runtime, read = ctx.runtime, ctx.read
	local model: Model
	local function formatNumber(number: number): string?
		local ok, formatted = pcall(function(value: number): string
			if spec.format then
				return spec.format(value)
			end
			if spec.precision ~= nil then
				return string.format(`%.{spec.precision}f`, value)
			end
			return tostring(value)
		end, number)
		if not ok or type(formatted) ~= "string" or utf8.len(formatted) == nil then
			return nil
		end
		if spec.validate then
			local valid, normalized = pcall(spec.validate, formatted)
			if not valid or type(normalized) ~= "string" or utf8.len(normalized) == nil then
				return nil
			end
			formatted = normalized
		end
		local length = utf8.len(formatted)
		if spec.maxLength and length and length > spec.maxLength then
			return nil
		end
		return formatted
	end
	local function settleNumber(number: number, reason: InputTypes.CommitReason, report: boolean): boolean
		local numericValue = assert(spec.numericValue)
		local text = formatNumber(number)
		if model.disposed or not enabled() then
			return false
		end
		if text == nil then
			markInvalid(true)
			return false
		end
		local formatted: string = text
		local accepted = false
		runtime:batch(function()
			updateValue(formatted)
			accepted = read<<string>>(spec.value) == formatted
			if accepted then
				numericValue:set(number)
			end
		end)
		if not accepted then
			setText(read<<string>>(spec.value))
			markInvalid(true)
			return false
		end
		setText(formatted)
		markInvalid(false)
		if report and onCommit then
			onCommit(number, reason)
		end
		return true
	end
	local function commitNumber(reason: InputTypes.CommitReason): ()
		local numericValue = assert(spec.numericValue)
		local text = read<<string>>(spec.value)
		if arithmetic.incomplete(text) then
			if spec.requiredMark == "required" then
				markInvalid(true, "Enter a number.")
				return
			end
			local previous = formatNumber(numericValue:peek())
			if previous then
				updateValue(previous)
				setText(read<<string>>(spec.value))
			end
			markInvalid(false)
			return
		end
		local ok, parsed = pcall(function(value: string): number?
			return if spec.parse then spec.parse(value) else arithmetic.number(value)
		end, text)
		if model.disposed or not enabled() then
			return
		end
		if not ok or type(parsed) ~= "number" or not finite(parsed) then
			markInvalid(true, "Enter a valid number.")
			return
		end
		local number, clamped = clamp(spec, parsed)
		if spec.precision ~= nil then
			number = round(number, spec.precision)
		end
		settleNumber(number, if clamped then "clamped" else reason, true)
	end
	local function stepBy(direction: number)
		if model.disposed or not editable() then
			return
		end
		if editing:peek() then
			editing:set(false)
			releaseFocus()
		end
		local numericValue = assert(spec.numericValue)
		local number = stepped(spec, numericValue:peek(), direction)
		if number ~= numericValue:peek() or read<<string>>(spec.value) ~= formatNumber(number) then
			settleNumber(number, "submit", true)
		end
	end
	local function endScrub()
		local active = model.scrubbing
		if active == nil then
			return
		end
		model.scrubbing = nil
		assert(spec.numericValue):set(active.start)
		updateValue(active.text)
		setText(read<<string>>(spec.value))
	end
	local idle: Scrub? = nil
	model = {
		snapshot = "",
		scrubbing = idle,
		disposed = false,
		settle = settleNumber,
		commit = commitNumber,
		stepBy = stepBy,
		endScrub = endScrub,
	}
	return model
end

local function scrub(
	ctx: Shared.Context,
	spec: Spec,
	model: Model,
	editing: ComposeTypes.Value<boolean>,
	editable: (ComposeTypes.Use?) -> boolean,
	updateValue: (string) -> (),
	setText: (string) -> (),
	markInvalid: (boolean, string?) -> (),
	onCommit: OnCommit
): textPress.Scrub
	local Compose, read = ctx.Compose, ctx.read
	local function scrubAllowed(use: ComposeTypes.Use?): boolean
		return read(spec.scrub, use) == true and editable(use)
	end
	local function onScrub(phase: textPress.Phase, argument: (string | number)?): boolean
		if model.disposed then
			return false
		end
		local numericValue = assert(spec.numericValue)
		if phase == "press" then
			return scrubAllowed()
		elseif phase == "begin" then
			if not scrubAllowed() then
				return false
			end
			local start = numericValue:peek()
			local text = if editing:peek() then model.snapshot else read<<string>>(spec.value)
			model.scrubbing = { start = start, text = text, written = start }
			updateValue(text)
			setText(read<<string>>(spec.value))
			markInvalid(false)
			return true
		elseif phase == "move" then
			local active = model.scrubbing
			if active == nil or type(argument) ~= "number" then
				return false
			end
			local count = math.floor(math.abs(argument) / SCRUB_PIXELS) * (if argument < 0 then -1 else 1)
			local number = stepped(spec, active.start, count)
			if number ~= numericValue:peek() then
				active.written = number
				model.settle(number, "submit", false)
				active.written = numericValue:peek()
			end
			return true
		elseif phase == "end" then
			local active = model.scrubbing
			if active == nil then
				return false
			end
			model.scrubbing = nil
			if onCommit then
				onCommit(numericValue:peek(), "submit")
			end
			return true
		end
		model.endScrub()
		return true
	end
	Compose.watch(function(use: ComposeTypes.Use)
		local number = use(assert(spec.numericValue))
		local active = model.scrubbing
		if active ~= nil and number ~= active.written then
			model.scrubbing = nil
		end
	end)
	Compose.watch(function(use: ComposeTypes.Use)
		if not scrubAllowed(use) then
			model.endScrub()
		end
	end)
	local input = ctx.config.services.UserInputService
	if input then
		local preferred = ctx.observe.PreferredInput(input)
		local first = true
		Compose.watch(function(use: ComposeTypes.Use)
			use(preferred)
			if not first then
				model.endScrub()
			end
			first = false
		end)
	end
	return onScrub
end

return { create = create, scrub = scrub }
