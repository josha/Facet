--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local CollectionTypes = require("./collection_types")
local CollectionProps = require("./collection_props")
local collectionRow = require("./collection_row_actions_swipe").collectionRow
type RowEdge = CollectionTypes.RowEdge
type RowAction = CollectionTypes.RowAction
type Commit = { action: RowAction, edge: RowEdge, from: number }

return function(
	ctx: Types.Context,
	spec: CollectionProps.RowActionsSpec,
	root: Frame,
	open: ComposeTypes.Value<RowEdge?>,
	menuOpen: ComposeTypes.Value<boolean>,
	committing: ComposeTypes.ReadOnlyValue<Commit?>,
	trayFilled: ComposeTypes.ReadOnlyValue<number>,
	actions: (string, ComposeTypes.Use?) -> { RowAction },
	setOpen: (RowEdge?) -> (),
	execute: (RowAction, string?) -> (),
	reveal: () -> ()
): ((ComposeTypes.Use?) -> (RowAction?, RowEdge?), (...unknown) -> ())
	local Compose, runtime = ctx.Compose, ctx.runtime
	local read, readSource = ctx.read, ctx.readSource
	local E = ctx.types.Enum
	local gui = ctx.config.guiService
	local selected: ComposeTypes.ReadOnlyValue<GuiObject?> = if gui
		then ctx.selection.observe()
		else Compose.cell<<GuiObject?>>(nil)
	local function scope(): Instance
		return collectionRow(root) or root
	end
	local function eligible(use: ComposeTypes.Use): boolean
		local node = readSource(selected, use)
		return node ~= nil
			and node:IsDescendantOf(scope())
			and read(spec.enabled, use) ~= false
			and readSource(committing, use) == nil
			and not (node:IsA("TextBox") and node:IsFocused())
	end
	local function destructive(use: ComposeTypes.Use?): (RowAction?, RowEdge?)
		local edges: { RowEdge } = { "trailing", "leading" }
		for _, edge in edges do
			for _, action in actions(edge, use) do
				if action.role == "destructive" and read(action.enabled, use) ~= false then
					return action, edge
				end
			end
		end
		return nil, nil
	end
	local function delete()
		local action, edge = destructive()
		if action then
			execute(action, edge)
		end
	end
	local function installKeys(): ()
		ctx.action(
			root,
			"RowActionsReveal",
			{ E.KeyCode.ButtonX, E.KeyCode.Menu },
			eligible,
			reveal,
			{ priority = 450 }
		)
		ctx.action(root, "RowActionsClose", { E.KeyCode.Escape, E.KeyCode.ButtonB }, function(use: ComposeTypes.Use)
			return eligible(use) and (readSource(open, use) ~= nil or use(menuOpen))
		end, function()
			menuOpen:set(false)
			setOpen(nil)
		end, { priority = 300 })
		ctx.action(root, "RowActionsDelete", { E.KeyCode.Delete, E.KeyCode.Backspace }, function(use: ComposeTypes.Use)
			return eligible(use) and readSource(open, use) == nil and not use(menuOpen) and destructive(use) ~= nil
		end, delete, { priority = 300 })
		local toggleKeys: { Types.InputBindingNativeProps } = {
			{ KeyCode = E.KeyCode.Return, PrimaryModifier = E.KeyCode.LeftShift },
			{ KeyCode = E.KeyCode.Return, PrimaryModifier = E.KeyCode.RightShift },
		}
		ctx.action(root, "RowActionsToggle", toggleKeys, eligible, function()
			if menuOpen:peek() then
				menuOpen:set(false)
			else
				reveal()
			end
		end, { priority = 300 })
	end
	local keyScope: ComposeTypes.RootScope? = nil
	local function releaseKeys()
		local released = keyScope
		keyScope = nil
		if released then
			released.dispose()
		end
	end
	Compose.watch(function(use: ComposeTypes.Use)
		local node = readSource(selected, use)
		local inside = node ~= nil and node:IsDescendantOf(scope())
		if inside and keyScope == nil then
			keyScope = Compose.createRootOwner(installKeys, runtime.reactor)
		elseif not inside then
			releaseKeys()
		end
	end)
	Compose.cleanup(releaseKeys)
	ctx.shiftRoute(root, function()
		if read(spec.enabled) == false then
			return
		end
		if menuOpen:peek() then
			menuOpen:set(false)
		else
			reveal()
		end
	end)
	local previousSelection: GuiObject?
	Compose.watch(function(use: ComposeTypes.Use)
		local edge = use(open)
		use(trayFilled)
		if gui == nil then
			return
		end
		if edge ~= nil then
			local current = ctx.selection.get()
			local trayNode = root:FindFirstChild(edge)
			if current and current:IsDescendantOf(scope()) and not (trayNode and current:IsDescendantOf(trayNode)) then
				previousSelection = current
				if trayNode then
					for _, child in trayNode:GetChildren() do
						if child:IsA("GuiButton") and child.Selectable and child.Interactable then
							ctx.selection.set(child)
							break
						end
					end
				end
			end
		elseif previousSelection and previousSelection.Parent then
			ctx.selection.set(previousSelection)
			previousSelection = nil
		end
	end)
	return destructive, delete
end
