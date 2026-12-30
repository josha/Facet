--!strict
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local entryUpgrade = require("./entry_upgrade")

export type Transfer = { handoff: boolean, changedFrom: { selected: GuiObject? }? }

return function<P>(
	ctx: Types.Context,
	surfaces: Nav.Surfaces,
	guiService: GuiService,
	rootOf: () -> Frame,
	transfer: Transfer,
	panel: GuiObject,
	destinationFrame: Frame,
	destination: Nav.NavigationDestination<P>,
	state: ComposeTypes.ReadOnlyValue<ComposeTypes.LayerStackState>,
	role: ComposeTypes.ReadOnlyValue<string>,
	moving: ComposeTypes.ReadOnlyValue<boolean>,
	selectedObject: ComposeTypes.ReadOnlyValue<GuiObject?>
): ()
	local Compose = ctx.Compose
	local visible, parent = ctx.observe.Visible(panel), ctx.observe.Parent(panel)
	local interactable = ctx.observe.Interactable(panel)
	local remembered: GuiObject?
	local rememberedPath: { string } = {}
	local previousTop: boolean?
	local focusing = surfaces.selecting()
	Compose.watch(function(use: ComposeTypes.Use)
		local selected = use(selectedObject)
		if selected and selected:IsA("GuiObject") and surfaces.within(selected, panel) then
			remembered = selected
			table.clear(rememberedPath)
			local at: Instance? = selected
			while at and at ~= panel do
				table.insert(rememberedPath, 1, at.Name)
				at = at.Parent
			end
		end
	end)
	local function recall(): GuiObject?
		if remembered and remembered.Parent then
			return remembered
		end
		local at: Instance? = panel
		for _, name in rememberedPath do
			at = if at then at:FindFirstChild(name) else nil
		end
		return if at and at ~= panel and at:IsA("GuiObject") then at else nil
	end
	local function contentEntry(): GuiObject?
		return surfaces.firstSelectable(destinationFrame, nil, function(node: Instance): boolean
			return node:GetAttribute("FacetNavBar") == true
		end)
	end
	local resolved: string | false | nil = nil
	local function landing(): GuiObject?
		if resolved == nil then
			local wanted = destination.initialFocus
			local name = if type(wanted) == "function" then wanted() else wanted
			assert(
				name == nil or type(name) == "string",
				"Facet.NavigationStack: initialFocus must return a control's name or nil"
			)
			resolved = if name then name else false
		end
		if resolved then
			for _, node in panel:GetDescendants() do
				if node.Name == resolved then
					local found = surfaces.firstSelectable(node)
					if found then
						return found
					end
				end
			end
		end
		return contentEntry() or surfaces.firstSelectable(destinationFrame) or surfaces.firstSelectable(panel)
	end
	local function claims(selected: GuiObject?, pushed: boolean): boolean
		return selected ~= nil and (pushed or surfaces.within(selected, rootOf()))
	end
	local function claimedElsewhere(selected: GuiObject?): boolean
		local origin = transfer.changedFrom
		return origin ~= nil
			and selected ~= nil
			and selected ~= origin.selected
			and not surfaces.within(selected, rootOf())
	end
	local provisional = Compose.cell<<GuiObject?>>(nil)
	Compose.watch(function(use: ComposeTypes.Use)
		local top = use(role) == "top"
		if top and (use(moving) or not use(visible) or not use(interactable)) then
			return
		end
		if not use(parent) then
			return
		end
		if
			top
			and previousTop ~= true
			and (previousTop == false or use(state).index > 1)
			and (transfer.handoff or focusing(use) or claims(ctx.selection.get(), previousTop == nil))
		then
			transfer.handoff = false
			if claimedElsewhere(ctx.selection.get()) then
				rootOf():SetAttribute("FacetSelectionOwner", false)
				previousTop = top
				return
			end
			local back = recall()
			local usable = back and back.Visible and back.Selectable and back.Interactable
			local target = if usable then back else landing()
			if target ~= nil or surfaces.within(ctx.selection.get(), rootOf()) then
				ctx.selection.set(target)
			end
			provisional:set(if not usable and not resolved and target ~= contentEntry() then target else nil)
			rootOf():SetAttribute("FacetSelectionOwner", false)
		end
		previousTop = top
	end)
	entryUpgrade(ctx, {
		gui = guiService,
		panel = destinationFrame,
		held = provisional,
		entry = contentEntry,
		displayed = surfaces.displayed,
		ready = function(use: ComposeTypes.Use): boolean
			return use(role) == "top" and not use(moving) and use(visible) and use(interactable)
		end,
	})
end
