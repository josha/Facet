--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local model = require("./pagination_model")

local ARROWS = { "first", "previous", "next", "last" }

return function(
	ctx: Types.Context,
	root: Frame,
	state: ComposeTypes.ReadOnlyValue<model.State>,
	entries: ComposeTypes.ReadOnlyValue<{ model.Entry }>,
	target: (string, number?, ComposeTypes.Use?) -> number?,
	pageButtons: { [number]: TextButton },
	arrowButtons: { [string]: TextButton },
	lost: ComposeTypes.ReadOnlyValue<number>,
	loseFocus: () -> ()
): ()
	local Compose, gui = ctx.Compose, ctx.config.services.GuiService
	local pending = Compose.cell<<GuiObject?>>(nil)
	local function neighbour(): GuiObject?
		local layer = root:FindFirstAncestorWhichIsA("LayerCollector")
		if layer == nil then
			return nil
		end
		local centre = root.AbsolutePosition + root.AbsoluteSize / 2
		local best: GuiObject?, distance = nil, math.huge
		for _, node in layer:GetDescendants() do
			if
				node:IsA("GuiObject")
				and node.Selectable
				and node.Visible
				and not node:IsDescendantOf(root)
				and node.AbsoluteSize.X > 0
				and node.AbsoluteSize.Y > 0
			then
				local gap = (node.AbsolutePosition + node.AbsoluteSize / 2 - centre).Magnitude
				if gap < distance then
					best, distance = node, gap
				end
			end
		end
		return best
	end
	local handled = 0
	Compose.watch(function(use: ComposeTypes.Use)
		use(entries)
		local losses = use(lost)
		local st = use(state)
		if not gui then
			return
		end
		local selected = ctx.selection.get()
		local dead = false
		for kind, button in arrowButtons do
			if selected == button and target(kind) == nil then
				dead = true
			end
		end
		if losses == handled and not dead then
			return
		end
		handled = losses
		local landing: GuiObject? = if st.current then pageButtons[st.current] else nil
		if landing and landing.Parent == nil then
			landing = nil
		end
		if landing == nil then
			for _, kind in ARROWS do
				local button = arrowButtons[kind]
				if button and target(kind) ~= nil then
					landing = button
					break
				end
			end
		end
		if landing == nil then
			landing = neighbour()
		end
		if landing then
			pcall(function()
				ctx.selection.set(landing)
			end)
			pending:set(if landing.AbsoluteSize.X <= 0 then landing else nil)
		end
	end)
	if gui and gui.GetPropertyChangedSignal then
		local selection = ctx.selection.observe()
		local held: Instance? = nil
		Compose.watch(function(use: ComposeTypes.Use)
			local selected = use(selection)
			local previous = held
			held = if selected ~= nil and selected:IsDescendantOf(root) then selected else nil
			if previous ~= nil and previous ~= selected and not previous:IsDescendantOf(root) then
				loseFocus()
			end
		end)
		Compose.watch(function(use: ComposeTypes.Use)
			local landing = use(pending)
			if landing == nil then
				return
			end
			local extent = use(ctx.observe.AbsoluteSize(landing))
			local selected = use(selection)
			if landing.Parent == nil then
				pending:set(nil)
			elseif extent.X > 0 then
				pending:set(nil)
				if selected ~= landing then
					pcall(function()
						ctx.selection.set(landing)
					end)
				end
			end
		end)
	end
end
