--!strict
local Shared = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")

return function(ctx: Shared.Context)
	local runtime, Compose, read, E = ctx.runtime, ctx.Compose, ctx.read, ctx.types.Enum
	local guiService = ctx.config.services.GuiService
	local input = ctx.config.services.UserInputService
	local function activeFor(node: TextButton, isEnabled: (ComposeTypes.Use?) -> boolean): (ComposeTypes.Use) -> boolean
		return function(use: ComposeTypes.Use): boolean
			return isEnabled(use)
				and node.Visible
				and node.Parent ~= nil
				and (not input or not input:GetFocusedTextBox())
		end
	end
	local function attach(
		node: TextButton,
		owner: ComposeTypes.Owner,
		enabledLive: boolean,
		isEnabled: (ComposeTypes.Use?) -> boolean,
		activateShortcut: () -> (),
		engaged: ComposeTypes.Value<boolean>?
	)
		local lazyKeyboard = engaged == nil
		local selectedForKeyboard: Shared.Input<boolean> = false
		local fallbackSelection: ComposeTypes.Value<boolean>?
		local keyboardAttached = false
		local selectionWired = false
		local function selectedLazily(...: boolean)
			local selected = ... ~= false
			if not guiService then
				if fallbackSelection then
					fallbackSelection:set(selected)
				else
					local source = Compose.cell(selected)
					fallbackSelection = source
					selectedForKeyboard = source
				end
			end
			if selectionWired or Compose.owner.isDisposed(owner) then
				return
			end
			selectionWired = true
			Compose.withOwner(owner, function()
				if guiService then
					local selected = ctx.selection.observe()
					selectedForKeyboard = function(use: ComposeTypes.Use): boolean
						return use(selected) == node
					end
				else
					runtime.connect(node, "SelectionLost", function()
						assert(fallbackSelection):set(false)
					end)
				end
				local active = activeFor(node, isEnabled)
				local function attachKeyboard()
					ctx.action(
						node,
						"Activate",
						{ E.KeyCode.Return },
						function(use: ComposeTypes.Use)
							return read(selectedForKeyboard, use) == true and active(use)
						end,
						activateShortcut,
						{
							priority = 5000,
							conditional = { binding = E.KeyCode.Space, when = ctx.spaceActivates(node) },
						}
					)
				end
				if enabledLive or not lazyKeyboard then
					Compose.watch(function(use: ComposeTypes.Use)
						if not keyboardAttached and read(selectedForKeyboard, use) == true and isEnabled(use) then
							keyboardAttached = true
							Compose.withOwner(owner, attachKeyboard)
						end
					end)
				elseif isEnabled() then
					keyboardAttached = true
					attachKeyboard()
				end
			end)
		end
		if guiService then
			if lazyKeyboard then
				ctx.whenSelected(guiService, node, selectedLazily)
			else
				selectedLazily()
			end
		else
			if not lazyKeyboard then
				selectedLazily(false)
			end
			runtime.connect(node, "SelectionGained", selectedLazily)
		end
		if engaged then
			local state = ctx.observe.GuiState(node)
			Compose.watch(function(use: ComposeTypes.Use)
				local now = use(state)
				engaged:set(
					now == E.GuiState.Hover or now == E.GuiState.Press or read(selectedForKeyboard, use) == true
				)
			end)
		end
	end
	return { attach = attach, active = activeFor }
end
