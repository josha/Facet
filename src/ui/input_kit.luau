--!strict
local layoutKit = require("./layout_kit")
local valueModel = require("./input_value")
local inputAdjustment = require("./input_adjustment")
local Shared = require("./types")
local themeSupport = require("./theme_support")
local ComposeTypes = require("../vendor/compose/src/core")

export type NumberSpec = {
	read value: Shared.Input<number>,
	read onChange: ((number) -> ())?,
	read readOnly: boolean?,
}
type Unskinned = { [unknown]: boolean }
export type ActionFacts = {
	enabled: ComposeTypes.ReadOnlyValue<boolean?>,
	binding: ComposeTypes.ReadOnlyValue<InputBinding?>,
}
export type Kit = {
	lists: layoutKit.Kit,
	noKey: Enum.KeyCode,
	unskinned: Unskinned,
	typeRoles: { [string]: boolean },
	repeatDelay: number,
	repeatInterval: number,
	repeatHeld: inputAdjustment.RepeatHeld,
	dynamic: (unknown) -> boolean,
	hasText: (Shared.Input<string>?, ComposeTypes.Use?) -> boolean,
	enabled: (inputAdjustment.EnabledSource, ComposeTypes.Use?) -> boolean,
	stopEnabled: (inputAdjustment.EnabledSource, ComposeTypes.Use?) -> boolean,
	writable: (unknown) -> boolean,
	requireValue: (NumberSpec, "boolean" | "number" | "string", string) -> (),
	changed: (NumberSpec, number) -> boolean,
	tagWhile: (Instance, string, boolean) -> (),
	attributes: (Instance, Shared.Attributes) -> Instance,
	valueAttributes: (GuiObject, Shared.Input<number>, valueModel.Model, TextLabel) -> (),
	adjustment: inputAdjustment.Adjustment,
	paintedPart: (Shared.FrameProps, Shared.Input<string>?, string, string) -> Frame,
	actionFacts: (Shared.Input<InputAction?>, string) -> ActionFacts,
}

local REPEAT_DELAY, REPEAT_INTERVAL = 0.4, 0.1

local function repeatHeld(
	frames: { onFrame: ((number) -> ()) -> () -> () },
	delay: number,
	interval: number,
	keep: () -> boolean,
	fire: () -> ()
): () -> ()
	local elapsed, deadline = 0, delay
	return frames.onFrame(function(delta: number)
		if not keep() then
			return
		end
		elapsed += delta
		local steps = 0
		while elapsed >= deadline and steps < 5 do
			fire()
			deadline += interval
			steps += 1
		end
		if steps == 5 then
			deadline = elapsed + interval
		end
	end)
end

return function(ctx: Shared.Context): Kit
	local lists = layoutKit.of(ctx)
	local runtime, Host, Compose = ctx.runtime, ctx.Host, ctx.Compose
	local read = ctx.read
	local D2, E = ctx.types.UDim2, ctx.types.Enum
	local noKey: Enum.KeyCode = assert(E.KeyCode:FromValue(0))
	local unskinned: Unskinned = setmetatable({}, { __mode = "ks" })
	local typeRoles: { [string]: boolean } = {
		caption = true,
		label = true,
		body = true,
		heading = true,
		title = true,
		control = true,
		strong = true,
		numeral = true,
	}
	local function dynamic(source: unknown): boolean
		return Compose.isValue(source) or type(source) == "function"
	end
	local function hasText(source: Shared.Input<string>?, use: ComposeTypes.Use?): boolean
		local value = read(source, use)
		return value ~= nil and value ~= ""
	end
	local function enabled(spec: inputAdjustment.EnabledSource, use: ComposeTypes.Use?): boolean
		return read(spec.enabled, use) ~= false and read(spec.disabled, use) ~= true and read(spec.busy, use) ~= true
	end
	local function stopEnabled(spec: inputAdjustment.EnabledSource, use: ComposeTypes.Use?): boolean
		return read(spec.enabled, use) ~= false and read(spec.disabled, use) ~= true
	end
	local function writable(source: unknown): boolean
		return type(source) == "table"
			and Compose.isValue(source)
			and type((source :: { [string]: unknown }).set) == "function"
	end
	local function requireValue(spec: NumberSpec, kind: "boolean" | "number" | "string", name: string): ()
		assert(type(read(spec.value)) == kind, `Facet.{name}: value must resolve to a {kind}`)
		assert(
			writable(spec.value) or type(spec.onChange) == "function" or spec.readOnly == true,
			`Facet.{name}: editing a read-only value requires onChange`
		)
	end

	local function changed(spec: NumberSpec, nextValue: number): boolean
		if read(spec.value) == nextValue then
			return false
		end
		if spec.onChange then
			spec.onChange(nextValue)
		else
			(spec.value :: ComposeTypes.Value<number>):set(nextValue)
		end
		return read(spec.value) == nextValue
	end
	local function tagWhile(node: Instance, tag: string, on: boolean): ()
		if on then
			node:AddTag(tag)
			if game == nil then
				themeSupport.noteTag(runtime, tag)
			end
		elseif node:HasTag(tag) then
			node:RemoveTag(tag)
		end
	end
	local function attributes(node: Instance, values: Shared.Attributes): Instance
		runtime.decorate(node, { Attributes = values })
		return node
	end
	local function valueAttributes(
		node: GuiObject,
		source: Shared.Input<number>,
		model: valueModel.Model,
		label: TextLabel
	): ()
		node:SetAttribute("minimum", model.min)
		node:SetAttribute("maximum", model.max)
		local previousValue: number?, previousText: string? = nil, nil
		local function update(use: ComposeTypes.Use?)
			local value = read<<number>>(source, use)
			local quantized = model.quantize(value)
			local formatted = model.format(value)
			local text = `{formatted} of {model.min} to {model.max}`
			if quantized ~= previousValue then
				node:SetAttribute("value", quantized)
				previousValue = quantized
			end
			if text ~= previousText then
				label.Text = formatted
				node:SetAttribute("semanticValue", text)
				previousText = text
			end
		end
		if dynamic(source) then
			Compose.watch(update)
		else
			update()
		end
	end
	local adjustment = inputAdjustment(ctx, {
		attributes = attributes,
		enabled = enabled,
		stopEnabled = stopEnabled,
		repeatHeld = repeatHeld,
		repeatDelay = REPEAT_DELAY,
		repeatInterval = REPEAT_INTERVAL,
	})
	local function paintedPart(
		native: Shared.FrameProps,
		image: Shared.Input<string>?,
		role: string,
		slot: string
	): Frame
		if image then
			native[#native + 1] = Host.ImageLabel "Artwork" {
				Image = image,
				BackgroundTransparency = 1,
				Size = D2.fromScale(1, 1),
				ScaleType = E.ScaleType.Stretch,
			}
		end
		local node = ctx.styled(Host.Frame(native), role)
		if not image then
			ctx.skin(node, slot)
		end
		return node
	end
	local function isAction(value: unknown): boolean
		return typeof(value) == "Instance" and value:IsA("InputAction")
	end
	local function actionFacts(source: Shared.Input<InputAction?>, message: string): ActionFacts
		assert(dynamic(source) or isAction(source), message)
		local enabledNow = Compose.cell<<boolean?>>(nil)
		local bindingNow = Compose.cell<<InputBinding?>>(nil)
		local owner = assert(Compose.currentOwner())
		local scope: ComposeTypes.Owner? = nil
		local current: InputAction? = nil
		local function release()
			if scope then
				Compose.owner.dispose(scope)
				scope = nil
			end
		end
		Compose.watch(function(use: ComposeTypes.Use)
			local action = read<<InputAction?>>(source, use)
			assert(action == nil or isAction(action), message)
			if action == current and (action == nil or scope ~= nil) then
				return
			end
			release()
			current = action
			if action == nil then
				enabledNow:set(nil)
				bindingNow:set(nil)
				return
			end
			local child = Compose.owner.createChild(owner)
			scope = child
			Compose.withOwner(child, function()
				local enabled, binding = ctx.observe.Enabled(action), ctx.observe.PreferredBinding(action)
				Compose.watch(function(inner: ComposeTypes.Use)
					enabledNow:set(inner(enabled))
					bindingNow:set(inner(binding))
				end)
			end)
		end)
		Compose.cleanup(release)
		return { enabled = enabledNow, binding = bindingNow }
	end
	return {
		lists = lists,
		noKey = noKey,
		unskinned = unskinned,
		typeRoles = typeRoles,
		repeatDelay = REPEAT_DELAY,
		repeatInterval = REPEAT_INTERVAL,
		repeatHeld = repeatHeld,
		dynamic = dynamic,
		hasText = hasText,
		enabled = enabled,
		stopEnabled = stopEnabled,
		writable = writable,
		requireValue = requireValue,
		changed = changed,
		tagWhile = tagWhile,
		attributes = attributes,
		valueAttributes = valueAttributes,
		adjustment = adjustment,
		paintedPart = paintedPart,
		actionFacts = actionFacts,
	}
end
