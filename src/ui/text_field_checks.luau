--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local InputTypes = require("./input_types")
local Shared = require("./types")

type Spec = InputTypes.TextInputImplementationProps

local TEXT_KEYS = table.freeze({
	"value",
	"numericValue",
	"presentation",
	"min",
	"max",
	"parse",
	"format",
	"validate",
	"maxLength",
	"enabled",
	"disabled",
	"readOnly",
	"placeholder",
	"multiline",
	"visibleLines",
	"minHeight",
	"onChange",
	"onCommit",
	"onCancel",
	"invalid",
	"clearButton",
	"clearButtonMode",
	"selectOnFocus",
	"leading",
	"trailing",
	"label",
	"requiredMark",
	"hint",
	"errorText",
	"controlSize",
	"appearance",
	"corners",
	"step",
	"precision",
	"stepButtons",
	"prefix",
	"suffix",
	"scrub",
})
local NUMBER_KEYS = { "step", "precision", "stepButtons", "prefix", "suffix", "scrub" }

local function finite(value: unknown): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function check(
	ctx: Shared.Context,
	control: string,
	spec: Spec,
	fields: { [unknown]: unknown },
	writable: (unknown) -> boolean
): ()
	local Compose, read = ctx.Compose, ctx.read
	assert(type(read<<string>>(spec.value)) == "string", `Facet.{control}: value must resolve to a string`)
	assert(
		writable(spec.value) or type(spec.onChange) == "function",
		`Facet.{control}: a read-only value requires onChange`
	)
	local callbacks: { [string]: unknown } = {
		parse = spec.parse,
		format = spec.format,
		validate = spec.validate,
		onChange = spec.onChange,
		onCommit = spec.onCommit,
		onCancel = spec.onCancel,
	}
	for key, callback in callbacks do
		assert(callback == nil or type(callback) == "function", `Facet.{control}: {key} must be a function`)
	end
	local numeric = spec.presentation == "number"
	assert(not numeric or writable(spec.numericValue), `Facet.{control}: numeric presentation requires numericValue`)
	assert(not numeric or spec.multiline ~= true, `Facet.{control}: numeric input must be single-line`)
	assert(spec.enabled == nil or spec.disabled == nil, `Facet.{control}: use enabled or disabled, not both`)
	assert(
		spec.presentation == nil or table.find({ "plain", "search", "number" }, spec.presentation),
		`Facet.{control}: invalid presentation`
	)
	for _, bound in { spec.min, spec.max } do
		assert(bound == nil or finite(bound), `Facet.{control}: numeric bounds must be finite`)
	end
	assert(spec.min == nil or spec.max == nil or spec.min <= spec.max, `Facet.{control}: min must not exceed max`)
	assert(
		spec.maxLength == nil or (spec.maxLength >= 0 and spec.maxLength % 1 == 0),
		`Facet.{control}: maxLength must be a nonnegative integer`
	)
	assert(
		spec.invalid == nil or (Compose.isValue(spec.invalid) and type(read(spec.invalid)) == "boolean"),
		`Facet.{control}: invalid must be a boolean readable`
	)
	assert(type(read(spec.readOnly) or false) == "boolean", `Facet.{control}: readOnly must be a boolean`)
	for _, key in NUMBER_KEYS do
		assert(numeric or fields[key] == nil, `Facet.{control}: {key} belongs to the number presentation`)
	end
	assert(
		spec.step == nil or (finite(spec.step) and spec.step > 0),
		`Facet.{control}: step must be finite and above zero`
	)
	assert(
		spec.precision == nil
			or (finite(spec.precision) and spec.precision % 1 == 0 and spec.precision >= 0 and spec.precision <= 10),
		`Facet.{control}: precision must be a whole number from 0 to 10`
	)
	local units: { [string]: unknown } = { prefix = read(spec.prefix), suffix = read(spec.suffix) }
	for key, unit in units do
		assert(type(unit) == "string", `Facet.{control}: {key} must be a string`)
	end
	assert(
		spec.scrub == nil or type(read(spec.scrub)) == "boolean",
		`Facet.{control}: scrub must be a boolean or a readable boolean`
	)
	assert(spec.visibleLines == nil or spec.multiline == true, `Facet.{control}: visibleLines requires multiline`)
	assert(
		spec.visibleLines == nil
			or (finite(spec.visibleLines) and spec.visibleLines % 1 == 0 and spec.visibleLines >= 1),
		`Facet.{control}: visibleLines must be a whole number of at least 1`
	)
	assert(
		spec.leading == nil or spec.presentation ~= "search",
		`Facet.{control}: a search field already leads with its search mark`
	)
end

local function floorHeight(
	ctx: Shared.Context,
	control: string,
	spec: Spec,
	use: ComposeTypes.Use,
	fallback: number
): number
	local chosen = ctx.read<<number?>>(spec.minHeight, use)
	if chosen == nil then
		return fallback
	end
	assert(
		type(chosen) == "number" and chosen >= 0 and chosen < math.huge,
		`Facet.{control}: minHeight must be a finite number of pixels, 0 or more`
	)
	return chosen
end

local function policyOf(control: string, word: unknown): InputTypes.SelectOnFocus
	if word == nil then
		return "none"
	end
	if word ~= "none" and word ~= "all" and word ~= "end" then
		error(`Facet UI.{control}: selectOnFocus: one of none | all | end (got {tostring(word)})`, 0)
	end
	return word
end

return {
	KEYS = TEXT_KEYS,
	finite = finite,
	check = check,
	floorHeight = floorHeight,
	policyOf = policyOf,
}
