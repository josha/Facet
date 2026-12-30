--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local layoutKit = require("./layout_kit")

local OUTSIDE = "facet-button-outside"
local OVER_WORLD = "facet-over-world"
local BACKED_TAGS = {
	"facet-badge",
	"facet-button",
	"facet-card",
	"facet-chip",
	"facet-field",
	"facet-menu",
	"facet-notice",
	"facet-pane",
	"facet-panel",
	"facet-sheet",
	"facet-surface",
	"facet-tab",
}

return function(ctx: Types.Context, kit: layoutKit.Kit)
	local Compose, runtime = ctx.Compose, ctx.runtime
	local E = ctx.types.Enum
	local function overhang(
		content: GuiObject,
		unit: ComposeTypes.ReadOnlyValue<number>
	): ComposeTypes.ReadOnlyValue<number>
		local reach = Compose.cell(0)
		local owner = assert(Compose.currentOwner())
		local outside: { [GuiObject]: boolean } = {}
		local rescope = layoutKit.scope(Compose, owner)
		local pending: (() -> ())? = nil
		local function measure()
			pending = nil
			if Compose.owner.isDisposed(owner) then
				return
			end
			local edge = content.AbsolutePosition.Y + content.AbsoluteSize.Y
			local most = 0
			for node in outside do
				local shown = node.AbsoluteSize.Y > 0
				local at: Instance? = node
				while shown and at and at ~= content do
					if at:IsA("GuiObject") and not at.Visible then
						shown = false
					end
					at = at.Parent
				end
				if shown then
					most = math.max(most, node.AbsolutePosition.Y + node.AbsoluteSize.Y - edge)
				end
			end
			reach:set(most / unit:peek())
		end
		local function settle()
			if kit.frameless() then
				measure()
			elseif pending == nil then
				pending = kit.nextFrame(measure)
			end
		end
		local function track()
			if Compose.owner.isDisposed(owner) then
				return
			end
			rescope()
			if next(outside) == nil then
				reach:set(0)
				return
			end
			rescope(function()
				local places: { ComposeTypes.ReadOnlyValue<Vector2> } = {}
				local shown: { ComposeTypes.ReadOnlyValue<boolean> } = {}
				local function observe(node: GuiObject)
					table.insert(places, ctx.observe.AbsolutePosition(node))
					table.insert(places, ctx.observe.AbsoluteSize(node))
				end
				observe(content)
				for node in outside do
					observe(node)
					local at: Instance? = node
					while at and at ~= content do
						if at:IsA("GuiObject") then
							table.insert(shown, ctx.observe.Visible(at))
						end
						at = at.Parent
					end
					runtime.connect(node, "AncestryChanged", function(changed: Instance)
						if changed:IsDescendantOf(content) then
							track()
						end
					end)
				end
				Compose.watch(function(use: ComposeTypes.Use)
					use(unit)
					for _, place in places do
						use(place)
					end
					for _, visible in shown do
						use(visible)
					end
					settle()
				end)
			end)
		end
		for _, node in content:GetDescendants() do
			if node:IsA("GuiObject") and node:HasTag(OUTSIDE) then
				outside[node] = true
			end
		end
		runtime.connect(content, "DescendantAdded", function(added: Instance)
			if added:IsA("GuiObject") and not outside[added] and added:HasTag(OUTSIDE) then
				outside[added] = true
				track()
			end
		end)
		runtime.connect(content, "DescendantRemoving", function(removed: Instance)
			if removed:IsA("GuiObject") and outside[removed] then
				outside[removed] = nil
				track()
			end
		end)
		Compose.cleanup(function()
			if pending then
				pending()
				pending = nil
			end
		end)
		track()
		return reach
	end
	local function backed(node: Instance, form: Instance): boolean
		local at: Instance? = node
		while at do
			if at:IsA("GuiButton") or at:FindFirstChild("Backdrop") or at:FindFirstChild("Ground") then
				return true
			end
			if (at:IsA("ImageLabel") or at:IsA("ImageButton")) and at.Image ~= "" then
				return true
			end
			for _, tag in BACKED_TAGS do
				if at:HasTag(tag) then
					return true
				end
			end
			if at == form then
				return false
			end
			at = at.Parent
		end
		return false
	end
	local function holdFill(item: UIFlexItem, form: Instance)
		local child = item.Parent
		local holder = if child then child.Parent else nil
		local list = if holder then holder:FindFirstChildWhichIsA("UIListLayout") else nil
		if list == nil then
			return
		end
		local along = if list.FillDirection == E.FillDirection.Horizontal then E.AutomaticSize.X else E.AutomaticSize.Y
		local at: Instance? = holder
		while at and at ~= form do
			local hugs = at:IsA("GuiObject")
				and not at:IsA("ScrollingFrame")
				and (at.AutomaticSize == E.AutomaticSize.XY or at.AutomaticSize == along)
			local limit = at:FindFirstChildWhichIsA("UISizeConstraint")
			local most = if limit == nil
				then math.huge
				elseif along == E.AutomaticSize.X then limit.MaxSize.X
				else limit.MaxSize.Y
			if not hugs or most < math.huge then
				return
			end
			at = at.Parent
		end
		if at == nil then
			return
		end
		if item.FlexMode == E.UIFlexMode.Fill then
			item.FlexMode = E.UIFlexMode.Grow
		elseif item.FlexMode == E.UIFlexMode.Shrink then
			item.FlexMode = E.UIFlexMode.None
		elseif item.FlexMode == E.UIFlexMode.Custom then
			item.ShrinkRatio = 0
		end
	end
	local function bareText(form: GuiObject): boolean
		local found = form:IsA("TextLabel") and not backed(form, form)
		for _, node in form:GetDescendants() do
			if node:IsA("GuiButton") then
				return false
			elseif node:IsA("TextLabel") and not backed(node, form) then
				found = true
			end
		end
		return found
	end
	local function outlineOverWorld(form: GuiObject)
		local function outline(node: Instance)
			if node:IsA("TextLabel") and not node:HasTag(OVER_WORLD) and not backed(node, form) then
				node:AddTag(OVER_WORLD)
			end
		end
		for _, node in form:GetDescendants() do
			outline(node)
		end
		outline(form)
		runtime.connect(form, "DescendantAdded", outline)
	end
	return { overhang = overhang, holdFill = holdFill, bareText = bareText, outlineOverWorld = outlineOverWorld }
end
