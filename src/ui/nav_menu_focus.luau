--!strict
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local MenuItems = require("./nav_menu_items")
local MenuRows = require("./nav_menu_rows")

return function(ctx: Types.Context, surfaces: Nav.Surfaces)
	local Compose, runtime = ctx.Compose, ctx.runtime
	local readSource = ctx.readSource
	local readFlag = ctx.read<<boolean?>>
	local E, V2 = ctx.types.Enum, ctx.types.Vector2
	local actionItem = MenuItems(ctx).actionItem
	local gui = surfaces.service("GuiService")
	local function isMarked<V>(item: Nav.MenuAction<V>, use: ComposeTypes.Use?): boolean
		return if item.selected ~= nil
			then readSource(item.selected) == item.value
			else readFlag(item.marked, use) == true
	end
	local function landing<V>(items: { Nav.MenuItem<V> }): string?
		for _, item in items do
			if item.divider ~= true then
				local action = actionItem<<V>>(item)
				if isMarked(action) and readFlag(action.enabled) ~= false then
					return tostring(item.id)
				end
			end
		end
		return nil
	end
	local function bind<V>(
		modal: Frame,
		panel: Frame,
		rows: Frame,
		scroller: ScrollingFrame,
		rowSize: ComposeTypes.ReadOnlyValue<Vector2>,
		surface: ComposeTypes.ReadOnlyValue<Instance?>,
		current: ComposeTypes.ReadOnlyValue<{ Nav.MenuItem<V> }>,
		rowState: MenuRows.RowState,
		back: () -> (),
		nonmodal: boolean?,
		pending: () -> string?
	)
		local path, enter = rowState.path, rowState.enter
		local selected: ComposeTypes.ReadOnlyValue<GuiObject?> = if gui
			then ctx.selection.observe()
			else Compose.cell(nil)
		local function selectedBranch(use: ComposeTypes.Use?): Nav.MenuAction<V>?
			local node = ctx.readSource(selected, use)
			for _, item in ctx.readSource(current, use) do
				if
					item.divider ~= true
					and node
					and item.id == node.Name
					and item.children
					and readFlag(item.enabled, use) ~= false
				then
					return item
				end
			end
			return nil
		end
		surfaces.attach(modal, {
			Compose.show(function(use: ComposeTypes.Use)
				return selectedBranch(use) ~= nil or #use(path) > 0
			end, function()
				ctx.action(modal, "MenuRight", { E.KeyCode.Right, E.KeyCode.DPadRight }, function(use: ComposeTypes.Use)
					return selectedBranch(use) ~= nil
				end, function()
					local item = selectedBranch()
					if item then
						enter(assert(item.id))
					end
				end, { priority = 2100, capture = true })
				ctx.action(modal, "MenuLeft", { E.KeyCode.Left, E.KeyCode.DPadLeft }, function(use: ComposeTypes.Use)
					return #use(path) > 0
				end, back, { priority = 2100, capture = true })
				return Compose.fragment(function(): { ComposeTypes.Node }
					return {}
				end)
			end),
		})
		local function firstReachable(
			items: { Nav.MenuItem<V> },
			use: ComposeTypes.Use,
			onlyMarked: boolean
		): GuiObject?
			for _, item in items do
				if
					item.divider ~= true
					and readFlag(item.enabled, use) ~= false
					and (not onlyMarked or isMarked(actionItem<<V>>(item), use))
				then
					local target = surfaces.firstSelectable(panel, tostring(item.id))
					if target then
						return target
					end
				end
			end
			return nil
		end
		local focusIn = surfaces.selecting()
		local windowSize = ctx.observe.AbsoluteSize(scroller)
		local rowLayout = rows:FindFirstChildWhichIsA("UIListLayout")
		local laidOut = if rowLayout then ctx.observe.AbsoluteContentSize(rowLayout) else Compose.cell(V2.zero)
		Compose.watch(function(use: ComposeTypes.Use)
			local items = use(current)
			use(surface)
			if gui and not nonmodal and focusIn(use) then
				local pendingFocus = pending()
				local target = if pendingFocus then surfaces.firstSelectable(panel, pendingFocus) else nil
				if not target then
					local chosen = landing(items)
					target = if chosen then surfaces.firstSelectable(panel, chosen) else nil
					if chosen and not target and rows:FindFirstChild(chosen) == nil then
						use(laidOut)
						return
					end
				end
				target = target or firstReachable(items, use, true) or firstReachable(items, use, false)
				if target and modal.Parent then
					ctx.selection.set(target)
				end
			end
		end)
		local centered: string? = nil
		local settling: RBXScriptConnection? = nil
		local function stopSettling()
			if settling then
				settling:Disconnect()
				settling = nil
			end
		end
		Compose.cleanup(stopSettling)
		Compose.watch(function(use: ComposeTypes.Use)
			local content = use(laidOut)
			local level = table.concat(use(path), "/") .. "@" .. tostring(if content then content.Y else 0)
			if centered == level then
				return
			end
			local chosen = landing(use(current))
			if chosen == nil then
				centered = level
				return
			end
			use(windowSize)
			use(rowSize)
			local row = rows:FindFirstChild(chosen)
			if row == nil or not row:IsA("GuiObject") then
				return
			end
			local function target(): number?
				local window, canvas = scroller.AbsoluteSize.Y, rows.AbsoluteSize.Y
				if window <= 0 or canvas <= 0 or row.Parent ~= rows then
					return nil
				end
				local gap = if rowLayout then rowLayout.Padding.Offset else 0
				local top = rows.AbsolutePosition.Y - scroller.AbsolutePosition.Y + scroller.CanvasPosition.Y
				canvas = math.max(canvas + top, scroller.AbsoluteCanvasSize.Y)
				local inset = rows:FindFirstChildWhichIsA("UIPadding")
				if inset then
					local ok, styled = pcall(function(): UDim
						return inset:GetStyled("PaddingTop")
					end)
					top += if ok then styled.Offset else inset.PaddingTop.Offset
				end
				local offset = top
				for _, sibling in rows:GetChildren() do
					if
						sibling ~= row
						and sibling:IsA("GuiObject")
						and sibling.Visible
						and sibling.LayoutOrder < row.LayoutOrder
					then
						offset += sibling.AbsoluteSize.Y + gap
					end
				end
				return math.clamp(offset + row.AbsoluteSize.Y / 2 - window / 2, 0, math.max(0, canvas - window))
			end
			local first = target()
			if first == nil then
				return
			end
			scroller.CanvasPosition = V2.new(scroller.CanvasPosition.X, first)
			centered = level
			local services = ctx.config.services
			local frames = services and services.RunService
			if frames then
				local remaining = 2
				stopSettling()
				settling = frames.Heartbeat:Connect(function()
					remaining -= 1
					local fresh = target()
					if fresh and scroller.CanvasPosition.Y ~= fresh then
						scroller.CanvasPosition = V2.new(scroller.CanvasPosition.X, fresh)
					end
					if remaining <= 0 then
						stopSettling()
					end
				end)
			end
		end)
	end
	return { landing = landing, bind = bind }
end
