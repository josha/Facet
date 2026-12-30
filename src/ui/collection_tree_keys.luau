--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local Collections = require("./collection_types")
local policy = require("./collection_policy")
local sessionOf = require("./drag_session")

export type Node<V, K> = { item: V, key: K, parent: K?, depth: number, branch: boolean, visible: boolean }
export type Snapshot<V, K> = {
	nodes: { Node<V, K> },
	byKey: { [K]: Node<V, K> },
	changing: { Node<V, K> },
	groups: { { Node<V, K> } },
	start: number,
	weights: { [K]: number },
}

return function<V, K>(
	ctx: Types.Context,
	root: ScrollingFrame,
	controls: ComposeTypes.FocusScope<K>,
	disabled: Collections.RowPredicate<V>?,
	expanded: ComposeTypes.Value<Collections.Selection<K>>,
	data: ComposeTypes.Value<Snapshot<V, K>>,
	nodeOf: (K, ComposeTypes.Use?) -> Node<V, K>?,
	change: (K, boolean) -> ()
): ()
	local C, E = ctx.Compose, ctx.types.Enum
	local gui = ctx.config.guiService
	local selected = if gui then ctx.selection.observe() else C.cell<<GuiObject?>>(nil)
	local drag = sessionOf(ctx)
	local function enabled(use: ComposeTypes.Use): boolean
		local selected = use(selected)
		local session = use(drag.state)
		return (session == nil or (session.mode == "armed" and not session.pending))
			and selected ~= nil
			and selected:IsDescendantOf(root)
			and (selected.Name == "RowHit" or selected.Name == "Disclosure")
	end
	local function current(use: ComposeTypes.Use?): Node<V, K>?
		local key = ctx.readSource(controls.current, use)
		return if key ~= nil then nodeOf(key, use) else nil
	end
	local function expands(use: ComposeTypes.Use): boolean
		local node = current(use)
		return enabled(use) and node ~= nil and node.branch == true
	end
	local function collapses(use: ComposeTypes.Use): boolean
		local node = current(use)
		return enabled(use)
			and node ~= nil
			and ((node.branch == true and use(expanded)[node.key] == true) or node.parent ~= nil)
	end
	ctx.action(root, "OutlineExpand", { E.KeyCode.Right, E.KeyCode.DPadRight }, expands, function()
		local node = current()
		if node and node.branch then
			if not expanded:peek()[node.key] then
				change(node.key, true)
			else
				for _, child in data:peek().nodes do
					if child.parent == node.key and not policy.disabled(disabled, child.item) then
						controls.focus(child.key)
						break
					end
				end
			end
		end
	end, { priority = 300, capture = true })
	ctx.action(root, "OutlineCollapse", { E.KeyCode.Left, E.KeyCode.DPadLeft }, collapses, function()
		local node = current()
		if node then
			if node.branch and expanded:peek()[node.key] then
				change(node.key, false)
			elseif node.parent ~= nil then
				controls.focus(node.parent)
			end
		end
	end, { priority = 300, capture = true })
end
