--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local selectionKeys = require("./selection_keys")

type Route = { by: ("action" | "input")? }

return function(ctx: Shared.Context, bindingKey: (Shared.ActionBinding) -> Enum.KeyCode?)
	local Compose, runtime, Enum = ctx.Compose, ctx.runtime, ctx.types.Enum
	return function(
		keyCodes: Shared.ActionBindings,
		boundCodes: { Enum.KeyCode },
		routedCodes: { Enum.KeyCode },
		gate: InputContext | InputAction,
		route: Route?,
		engaged: () -> boolean,
		onPressed: () -> (),
		onReleased: (() -> ())?
	): Route?
		local selection = ctx.selection.observe()
		local enabled = ctx.observe.Enabled(gate)
		local steering: { [string]: string } = {}
		local steeringCodes: { [string]: boolean } = {}
		local letters: { [string]: string } = {}
		local dedicated: { [string]: boolean } = {}
		for _, binding in keyCodes do
			local code = bindingKey(binding)
			for _, direction in { "Up", "Down", "Left", "Right" } do
				local letter = ({ Up = "W", Down = "S", Left = "A", Right = "D" })[direction]
				if
					code
					and (
						code == Enum.KeyCode:FromName(direction)
						or code == Enum.KeyCode:FromName("DPad" .. direction)
						or code == Enum.KeyCode:FromName(letter)
					)
				then
					steering[code.Name] = direction
					if not steeringCodes[code.Name] then
						table.insert(routedCodes, code)
					end
					steeringCodes[code.Name] = true
					if code == Enum.KeyCode:FromName(letter) then
						letters[letter] = direction
					else
						dedicated[direction] = true
					end
				end
			end
		end
		local directions: { string } = {}
		if next(steering) == nil then
			return route
		end
		local owner: Route = route or { by = nil }
		local heldDirections: ComposeTypes.Value<{ [string]: boolean }> = Compose.cell({})
		for _, direction in steering do
			if not table.find(directions, direction) then
				table.insert(directions, direction)
			end
		end
		local steerable = Compose.formula(function(use: ComposeTypes.Use): boolean
			return use(enabled) and use(selection) ~= nil
		end)
		local function nextSelection(target: GuiObject, direction: string): GuiObject?
			if direction == "Up" then
				return target.NextSelectionUp
			elseif direction == "Down" then
				return target.NextSelectionDown
			elseif direction == "Left" then
				return target.NextSelectionLeft
			end
			return target.NextSelectionRight
		end
		local function setNextSelection(target: GuiObject, direction: string, value: GuiObject?): ()
			runtime.host.render.setProperty(target, "NextSelection" .. direction, value)
		end
		local pinned: GuiObject? = nil
		local pinnedLetters: { [string]: boolean }? = nil
		local pinnedDirections: { string } = {}
		local previous: { [string]: GuiObject? } = {}
		local function release(): ()
			local target = pinned
			if target then
				for _, direction in pinnedDirections do
					if nextSelection(target, direction) == target then
						setNextSelection(target, direction, previous[direction])
					end
				end
			end
			pinned = nil
			table.clear(pinnedDirections)
			table.clear(previous)
		end
		Compose.watch(function(use: ComposeTypes.Use)
			local target: GuiObject? = if use(steerable) then use(selection) else nil
			local heldLetters = use(heldDirections)
			if target == pinned and heldLetters == pinnedLetters then
				return
			end
			if target and pinned and target ~= pinned and owner.by == nil then
				for letter in letters do
					if selectionKeys.held(ctx, assert(Enum.KeyCode:FromName(letter))) then
						ctx.selection.set(pinned)
						return
					end
				end
			end
			if target ~= pinned and not selectionKeys.anyHeld(ctx, boundCodes) then
				owner.by = nil
			end
			release()
			pinnedLetters = heldLetters
			if target then
				pinned = target
				for _, direction in directions do
					if dedicated[direction] or heldLetters[direction] then
						table.insert(pinnedDirections, direction)
						previous[direction] = nextSelection(target, direction)
						setNextSelection(target, direction, target)
					end
				end
			end
		end)
		Compose.cleanup(release)
		local function holdLetter(code: Enum.KeyCode, down: boolean?)
			local direction = letters[code.Name]
			if direction then
				local heldLetters = table.clone(heldDirections:peek())
				heldLetters[direction] = down
				heldDirections:set(heldLetters)
			end
		end
		local released = onReleased
		Compose.cleanup(selectionKeys.subscribe(ctx, {
			codes = steeringCodes,
			began = function(code: Enum.KeyCode, _event: InputObject)
				if not steerable:peek() then
					return
				end
				holdLetter(code, true)
				if owner.by == "action" then
					return
				end
				owner.by = "input"
				if engaged() then
					onPressed()
				end
			end,
			ended = function(code: Enum.KeyCode, _event: InputObject)
				holdLetter(code, nil)
				owner.by = nil
				if released then
					released()
				end
			end,
		}))
		return owner
	end
end
