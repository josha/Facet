--!strict
local Shared = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local InputProps = require("./input_props")
local InputTypes = require("./input_types")
local ThemeTypes = require("./theme_types")
local inputKit = require("./input_kit")
local themeSupport = require("./theme_support")

local ROLES: { [string]: boolean } = { default = true, cancel = true, destructive = true, onIndicator = true }
local roleTags: { [string]: string } = {}
for name in ROLES do
	roleTags[name] = "facet-role-" .. name
end
local rungTags: { [string]: string } = {}
for _, name in { "large", "regular", "compact", "xsmall" } do
	rungTags[name] = "facet-size-" .. name
end
local appearanceTags: { [string]: string } = {
	emphasis = "facet-accent",
	soft = "facet-appearance-soft",
	utility = "facet-appearance-utility",
	link = "facet-appearance-link",
	bare = "facet-appearance-bare",
	inverse = "facet-appearance-inverse",
}

local MANAGED: { [string]: boolean } = {
	["facet-selected"] = true,
	["facet-busy"] = true,
	["facet-disabled"] = true,
	["facet-shape-circle"] = true,
	["facet-quiet-destructive"] = true,
}
for _, tags in { roleTags, appearanceTags, rungTags } do
	for _, name in tags do
		MANAGED[name] = true
	end
end

type Test = (ComposeTypes.Use?) -> boolean
type Live = {
	node: TextButton,
	spec: InputProps.ButtonProps,
	isEnabled: Test,
	recharging: Test,
	iconState: ComposeTypes.Value<ThemeTypes.SkinState>?,
	guiState: ComposeTypes.ReadOnlyValue<Enum.GuiState>?,
	selected: boolean?,
	busy: boolean?,
	available: boolean?,
	role: string?,
	appearance: string?,
	rung: string?,
	label: string?,
}

return function(ctx: Shared.Context, kit: inputKit.Kit)
	local runtime, Compose, read, E = ctx.runtime, ctx.Compose, ctx.read, ctx.types.Enum
	local dynamic = kit.dynamic
	local setTag = themeSupport.setTag
	local function clearInherited(node: TextButton, spec: InputProps.ButtonProps)
		for _, name in node:GetTags() do
			if MANAGED[name] and not (name == "facet-shape-circle" and spec.shape == "circle") then
				node:RemoveTag(name)
			end
		end
		if spec.shape == "circle" then
			setTag(runtime, node, "facet-shape-circle", true)
		end
	end
	local function swapTag(node: TextButton, tags: { [string]: string }, previous: string?, now: string?)
		local old, new = if previous then tags[previous] else nil, if now then tags[now] else nil
		if old then
			setTag(runtime, node, old, false)
		end
		if new then
			setTag(runtime, node, new, true)
		end
	end
	local function skinState(
		self: Live,
		available: boolean,
		selected: boolean,
		use: ComposeTypes.Use
	): ThemeTypes.SkinState
		local state = read(self.guiState, use)
		return if not available
			then "disabled"
			elseif state == E.GuiState.Press then "pressed"
			elseif state == E.GuiState.Hover then "hover"
			elseif selected then "selected"
			else "default"
	end
	local function update(self: Live, use: ComposeTypes.Use)
		local node, spec = self.node, self.spec
		local initial = self.role == nil
		local selected, busy = read(spec.selected, use) == true, read(spec.busy, use) == true
		local available = self.isEnabled(use) and not self.recharging(use)
		local role = read<<InputTypes.ButtonRole?>>(spec.role, use) or "default"
		local appearance = read<<string?>>(spec.appearance, use) or "standard"
		assert(ROLES[role], "Facet.Button: invalid semantic role")
		if initial then
			clearInherited(node, spec)
		end
		if self.iconState then
			self.iconState:set(skinState(self, available, selected, use))
		end
		local wasRole, wasAppearance = self.role, self.appearance
		local quietBefore = wasRole == "destructive" and (wasAppearance == "utility" or wasAppearance == "link")
		local quiet = role == "destructive" and (appearance == "utility" or appearance == "link")
		if role ~= wasRole then
			swapTag(node, roleTags, wasRole, role)
		end
		if selected ~= (self.selected == true) then
			setTag(runtime, node, "facet-selected", selected)
		end
		if busy ~= (self.busy == true) then
			setTag(runtime, node, "facet-busy", busy)
		end
		if available ~= (self.available ~= false) then
			setTag(runtime, node, "facet-disabled", not available)
		end
		if appearance ~= wasAppearance then
			swapTag(node, appearanceTags, wasAppearance, appearance)
		end
		if quiet ~= quietBefore then
			setTag(runtime, node, "facet-quiet-destructive", quiet)
		end
		local rung = read<<Shared.ControlSize?>>(spec.controlSize, use)
		if rung ~= self.rung then
			swapTag(node, rungTags, self.rung, rung)
		end
		if selected ~= self.selected then
			node:SetAttribute("selected", selected)
		end
		if busy ~= self.busy then
			node:SetAttribute("busy", busy)
		end
		if appearance ~= wasAppearance then
			node:SetAttribute("appearance", appearance)
		end
		if initial or rung ~= self.rung then
			node:SetAttribute("controlSize", rung or "regular")
			self.rung = rung
		end
		if role ~= wasRole then
			node:SetAttribute("role", role)
		end
		self.selected, self.busy, self.available, self.role, self.appearance =
			selected, busy, available, role, appearance
		local label = read<<string?>>(spec.name or spec.label or "", use) or ""
		if label ~= self.label then
			self.label = label
			node:SetAttribute("label", label)
		end
	end
	return function(
		node: TextButton,
		spec: InputProps.ButtonProps,
		iconState: ComposeTypes.Value<ThemeTypes.SkinState>?,
		isEnabled: (ComposeTypes.Use?) -> boolean,
		recharging: (ComposeTypes.Use?) -> boolean
	)
		local stateIsDynamic = iconState ~= nil
			or dynamic(spec.selected)
			or dynamic(spec.busy)
			or dynamic(spec.enabled)
			or dynamic(spec.disabled)
			or dynamic(spec.role)
			or dynamic(spec.appearance)
			or dynamic(spec.controlSize)
			or dynamic(spec.name)
			or dynamic(spec.label)
			or (spec.cooldown ~= nil and (dynamic(spec.cooldown.remaining) or dynamic(spec.charges)))
		if not stateIsDynamic then
			local selected = read(spec.selected) == true
			local busy = read(spec.busy) == true
			local available = isEnabled() and not recharging()
			local role = read<<InputTypes.ButtonRole?>>(spec.role) or "default"
			local appearance = read<<string?>>(spec.appearance) or "standard"
			assert(ROLES[role], "Facet.Button: invalid semantic role")
			local rung = read<<Shared.ControlSize?>>(spec.controlSize)
			node:AddTag(roleTags[role])
			if selected then
				node:AddTag("facet-selected")
			end
			if busy then
				node:AddTag("facet-busy")
			end
			if spec.shape == "circle" then
				node:AddTag("facet-shape-circle")
			end
			if not available then
				node:AddTag("facet-disabled")
			end
			local appearanceTag = appearanceTags[appearance]
			if appearanceTag then
				node:AddTag(appearanceTag)
			end
			if role == "destructive" and (appearance == "utility" or appearance == "link") then
				node:AddTag("facet-quiet-destructive")
			end
			local rungTag = if rung then rungTags[rung] else nil
			if rungTag then
				node:AddTag(rungTag)
			end
			local setAttribute = node.SetAttribute
			setAttribute(node, "selected", selected)
			setAttribute(node, "busy", busy)
			setAttribute(node, "appearance", appearance)
			setAttribute(node, "controlSize", rung or "regular")
			setAttribute(node, "role", role)
			setAttribute(node, "label", read<<string?>>(spec.name or spec.label or "") or "")
		else
			local self: Live = {
				node = node,
				spec = spec,
				isEnabled = isEnabled,
				recharging = recharging,
			}
			if iconState then
				self.iconState, self.guiState = iconState, ctx.observe.GuiState(node)
			end
			Compose.watch(function(use: ComposeTypes.Use)
				update(self, use)
			end)
		end
	end
end
