--!strict
local Shared = require("./types")
local Env = require("./environment_types")

return function(ctx: Shared.Context, group: GuiObject, source: Shared.Input<Env.FocusNavigation>)
	local Compose, runtime = ctx.Compose, ctx.runtime
	Compose.watch(function(use: Shared.Use)
		local plan = ctx.read<<Env.FocusNavigation>>(source, use)
		local seen: { [GuiObject]: boolean } = {}
		local ordered: { GuiObject } = {}
		local visible: { [Instance]: boolean } = {}
		local function available(node: Instance): boolean
			if visible[node] ~= nil then
				return visible[node]
			end
			local ok = false
			if node:IsA("LayerCollector") then
				ok = use(ctx.observe.Enabled(node))
			elseif
				not node:IsA("GuiObject") or (use(ctx.observe.Visible(node)) and use(ctx.observe.Interactable(node)))
			then
				use(runtime.observe(node, "Parent"))
				local parent = node.Parent
				ok = parent ~= nil and available(parent)
			end
			visible[node] = ok
			return ok
		end
		local function append(nodes: { GuiObject })
			for _, node in nodes do
				assert(not seen[node], "Facet UI.focusSection: duplicate navigation target")
				seen[node] = true
				if use(runtime.observe(node, "Selectable")) and available(node) then
					table.insert(ordered, node)
				end
			end
		end
		if not available(group) then
			return
		end
		append(plan.rows)
		local count = #ordered
		local preferred = if plan.preferred and table.find(ordered, plan.preferred) then plan.preferred else ordered[1]
		append(plan.actions)
		if #ordered < 2 then
			return
		end
		for i, node in ordered do
			local before, after = ordered[i - 1] or ordered[#ordered], ordered[i + 1] or ordered[1]
			local left = if i == count + 1 and preferred then preferred else before
			local right = if i <= count then ordered[count + 1] or after else after
			local oldUp, oldDown = node.NextSelectionUp, node.NextSelectionDown
			local oldLeft, oldRight = node.NextSelectionLeft, node.NextSelectionRight
			node.NextSelectionUp, node.NextSelectionDown = before, after
			node.NextSelectionLeft, node.NextSelectionRight = left, right
			Compose.cleanup(function()
				if node.NextSelectionUp == before then
					node.NextSelectionUp = oldUp
				end
				if node.NextSelectionDown == after then
					node.NextSelectionDown = oldDown
				end
				if node.NextSelectionLeft == left then
					node.NextSelectionLeft = oldLeft
				end
				if node.NextSelectionRight == right then
					node.NextSelectionRight = oldRight
				end
			end)
		end
	end)
end
