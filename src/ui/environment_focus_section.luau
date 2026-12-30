--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local Env = require("./environment_types")
local focusNavigation = require("./focus_navigation")

local SECTION_KEYS: { [string]: boolean } = {
	navigation = true,
	entry = true,
	preferred = true,
	focusOnAppear = true,
	returnFocus = true,
}

return function(ctx: Shared.Context, rejectUnknown: (string, unknown, { [string]: boolean }) -> ())
	local Compose, config, runtime = ctx.Compose, ctx.config, ctx.runtime
	return function(group: GuiObject, options: Env.FocusSectionOptions?): ()
		assert(Compose.currentOwner() ~= nil, "Facet UI.focusSection must run inside a component or Compose owner")
		assert(
			group ~= nil and group.IsA ~= nil and group:IsA("GuiObject"),
			"Facet UI.focusSection expects a GuiObject"
		)
		local settings: Env.FocusSectionOptions = options or {}
		rejectUnknown("focusSection", settings, SECTION_KEYS)
		local entry = settings.entry or "restore"
		assert(
			entry == "restore" or entry == "first" or entry == "nearest",
			"Facet UI.focusSection: entry must be restore, first or nearest"
		)
		local appear = settings.focusOnAppear
		assert(
			appear == nil or type(appear) == "boolean" or (type(appear) == "string" and appear ~= ""),
			"Facet UI.focusSection: focusOnAppear is a boolean or a descendant name"
		)
		local gui = config.guiService
		if gui == nil then
			return
		end
		if settings.navigation then
			focusNavigation(ctx, group, settings.navigation)
		end
		local function usable(node: GuiObject?): boolean
			return node ~= nil
				and node:IsDescendantOf(group)
				and node.Selectable
				and node.Visible
				and node:FindFirstAncestorWhichIsA("LayerCollector") ~= nil
		end
		local function ordered(node: Instance, into: { GuiObject })
			local children = node:GetChildren()
			local index: { [Instance]: number } = {}
			for position, child in children do
				index[child] = position
			end
			table.sort(children, function(a: Instance, b: Instance): boolean
				local left = if a:IsA("GuiObject") then a.LayoutOrder else 0
				local right = if b:IsA("GuiObject") then b.LayoutOrder else 0
				return if left ~= right then left < right else index[a] < index[b]
			end)
			for _, child in children do
				if child:IsA("GuiObject") then
					if not child.Visible then
						continue
					end
					if child.Selectable then
						table.insert(into, child)
					end
				end
				ordered(child, into)
			end
		end
		local function named(name: string): GuiObject?
			local at: Instance? = group
			for part in string.gmatch(name, "[^/]+") do
				at = if at then at:FindFirstChild(part, true) else nil
			end
			return if at and at:IsA("GuiObject") and usable(at) then at else nil
		end
		local function first(): GuiObject?
			local list: { GuiObject } = {}
			ordered(group, list)
			return list[1]
		end
		local selected = ctx.selection.observe()
		local last: GuiObject? = nil
		local inside = false
		Compose.watch(function(use: ComposeTypes.Use)
			local current: GuiObject? = use(selected)
			local entered = current ~= nil and current:IsDescendantOf(group)
			if entered and not inside and entry ~= "nearest" then
				local target: GuiObject? = nil
				if entry == "first" then
					target = first()
				elseif usable(last) then
					target = last
				elseif settings.preferred then
					target = named(settings.preferred)
				end
				inside = true
				if target and target ~= current then
					ctx.selection.set(target)
					return
				end
			end
			inside = entered
			if entered then
				last = current
			end
		end)
		if appear or settings.returnFocus then
			local input = config.userInputService
			local before: GuiObject? = nil
			local layer: LayerCollector? = nil
			local function claim()
				local at = group:FindFirstAncestorWhichIsA("LayerCollector")
				if layer or at == nil then
					return
				end
				layer, before = at, ctx.selection.get()
				local navigating = before ~= nil
					or (input ~= nil and input.PreferredInput == ctx.types.Enum.PreferredInput.Gamepad)
				if not navigating or not appear then
					return
				end
				local target = if type(appear) == "string" then named(appear) else first()
				local placed = pcall(function()
					if target then
						ctx.selection.set(target)
					elseif appear == true then
						gui:Select(group)
					end
				end)
				if not placed then
					layer = nil
				end
			end
			runtime.connect(group, "AncestryChanged", claim)
			claim()
			if settings.returnFocus then
				local held, returned = false, false
				local function restore()
					returned = true
					local target = before
					if target and target.Selectable and not ctx.selection.hidden(target) then
						ctx.selection.set(target)
					elseif target and layer then
						gui:Select(layer)
					end
				end
				Compose.watch(function(use: ComposeTypes.Use)
					local current: GuiObject? = use(selected)
					local within = current ~= nil and current:IsDescendantOf(group)
					if
						held
						and not within
						and not returned
						and group:FindFirstAncestorWhichIsA("LayerCollector") == nil
					then
						restore()
						return
					end
					held = within
				end)
				Compose.cleanup(function()
					local current = ctx.selection.get()
					if returned or before == nil or (current ~= nil and not current:IsDescendantOf(group)) then
						return
					end
					restore()
				end)
			end
		end
	end
end
