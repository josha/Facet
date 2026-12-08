--!strict
local actions = {}

function actions.find(root: Instance, contextName: string, actionName: string): InputAction?
	for _, node in root:GetDescendants() do
		if node:IsA("InputContext") and node.Name == contextName and node.Enabled then
			local action = node:FindFirstChild(actionName)
			if action and action:IsA("InputAction") then
				return action
			end
		end
	end
	return nil
end

return table.freeze(actions)
