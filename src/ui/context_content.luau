--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local Theme = require("./theme_types")
local attachIcons = require("./context_icons")
local attachLayout = require("./text_layout_attach")
local layoutKit = require("./layout_kit")
local support = require("./theme_support")

return function(
	ctx: Shared.Context,
	config: Shared.Config,
	services: Shared.Services,
	themes: Theme.Themes,
	live: (unknown) -> boolean
)
	local Compose, runtime, types, Host = ctx.Compose, ctx.runtime, ctx.types, ctx.Host
	local Enum = types.Enum
	local FILL_WIDTH, HUG = types.UDim2.fromScale(1, 0), types.UDim2.fromOffset(0, 0)
	local AUTO_Y, LEFT = Enum.AutomaticSize.Y, Enum.TextXAlignment.Left
	local function fillText(given: Shared.TextLabelProps)
		if given.BackgroundTransparency == nil then
			given.BackgroundTransparency = 1
		end
		if given.BorderSizePixel == nil then
			given.BorderSizePixel = 0
		end
		if given.Text == nil then
			given.Text = ""
		end
		local automatic = given.AutomaticSize
		if given.Size == nil then
			given.Size = if automatic == nil or automatic == AUTO_Y then FILL_WIDTH else HUG
		end
		if automatic == nil then
			given.AutomaticSize = AUTO_Y
		end
		if given.TextXAlignment == nil then
			given.TextXAlignment = LEFT
		end
	end
	local ROLE_PREFIX = "facet-type-"
	local roleTags: { [string]: string } = {}
	for _, roleName in themes.TYPE_ROLES do
		roleTags[roleName] = ROLE_PREFIX .. roleName
	end
	local function applyRole(node: Instance, value: Shared.TextRole?)
		local name = value or "body"
		local wanted = roleTags[name]
		assert(wanted ~= nil, `Facet text: unknown type role {name}`)
		for _, tag in node:GetTags() do
			if tag ~= wanted and string.sub(tag, 1, #ROLE_PREFIX) == ROLE_PREFIX then
				node:RemoveTag(tag)
			end
		end
		if not node:HasTag(wanted) then
			node:AddTag(wanted)
		end
		if game == nil then
			support.noteTag(runtime, wanted)
		end
	end
	function ctx.textRole(node: Instance, role: Shared.Input<Shared.TextRole>?)
		if Compose.isValue(role) or type(role) == "function" then
			Compose.watch(function(use: ComposeTypes.Use)
				applyRole(node, ctx.read<<Shared.TextRole?>>(role, use))
			end)
		else
			applyRole(node, role :: Shared.TextRole?)
		end
	end
	local layout = layoutKit.attach(ctx)
	function ctx.textLayout(label: TextLabel | TextButton, stable: boolean?, watchPadding: boolean?, lazy: boolean?)
		attachLayout(ctx, label, stable, watchPadding, lazy)
	end
	function ctx.padding(horizontal: number, vertical: number): UIPadding
		local sides: Shared.Sides = { top = vertical, right = horizontal, bottom = vertical, left = horizontal }
		return assert(layout.insets(sides, nil, true))
	end
	function ctx.round(use: ComposeTypes.Use?, ...: UDim?): UDim
		local radius = ...
		return if ctx.metric("radii.pill", use) > 0 then radius or types.UDim.new(1, 0) else types.UDim.new(0, 0)
	end
	function ctx.corner(radius: number?): UICorner
		if radius == nil then
			return Host.UICorner {}
		end
		return Host.UICorner {
			CornerRadius = function(use: ComposeTypes.Use): UDim
				return ctx.round(use, types.UDim.new(0, radius))
			end,
		}
	end
	type SharedUnit = { value: ComposeTypes.ReadOnlyValue<number>, users: number, dispose: () -> () }
	local units: { [GuiBase2d]: { [string]: SharedUnit } } = {}
	function ctx.layoutUnit(parent: GuiBase2d, name: string?): ComposeTypes.ReadOnlyValue<number>
		local key = name or "LayoutUnit"
		local named = units[parent]
		if named == nil then
			named = {}
			units[parent] = named
		end
		local shared = named[key]
		if shared == nil then
			local value: ComposeTypes.ReadOnlyValue<number>
			local scope = Compose.createRootOwner(function()
				local probe = Host.Frame(key)({ Size = types.UDim2.fromOffset(100, 1), Visible = false })
				if parent:IsA("ScrollingFrame") or parent:FindFirstChildWhichIsA("UIGridLayout") then
					local container = Host.Folder(key .. "Container")({ probe })
					container.Parent = parent
				else
					probe.Parent = parent
				end
				local size = ctx.observe.AbsoluteSize(probe)
				value = Compose.formula(function(use: ComposeTypes.Use): number
					local unit = use(size).X / 100
					return if unit > 0 then unit else 1
				end)
			end, runtime.reactor)
			shared = { value = value, users = 0, dispose = scope.dispose }
			named[key] = shared
		end
		local held = assert(shared)
		held.users += 1
		Compose.cleanup(function()
			held.users -= 1
			if held.users > 0 then
				return
			end
			if named[key] == held then
				named[key] = nil
				if next(named) == nil and units[parent] == named then
					units[parent] = nil
				end
			end
			held.dispose()
		end)
		return held.value
	end
	function ctx.layoutSize(
		node: GuiBase2d,
		unit: ComposeTypes.ReadOnlyValue<number>?
	): ComposeTypes.ReadOnlyValue<Vector2>
		local size, unit = ctx.observe.AbsoluteSize(node), unit or ctx.layoutUnit(node)
		return Compose.formula(function(use: ComposeTypes.Use): Vector2
			return use(size) / use(unit)
		end)
	end
	function ctx.layoutBounds(
		label: TextLabel | TextButton | TextBox,
		unit: ComposeTypes.ReadOnlyValue<number>?
	): ComposeTypes.ReadOnlyValue<Vector2>
		local bounds, unit = ctx.observe.TextBounds(label), unit or ctx.layoutUnit(label)
		return Compose.formula(function(use: ComposeTypes.Use): Vector2
			return use(bounds) / use(unit)
		end)
	end
	local function clampLines(label: TextLabel, lines: number, authored: boolean?)
		local constraint = Host.UISizeConstraint { Name = "LineClamp" }
		local inset = label:FindFirstChildWhichIsA("UIPadding")
		local size, line, vertical, appliedHeight = 0, 0, 0, -1
		local function apply()
			local height = math.ceil(lines * size * line) + vertical
			if height ~= appliedHeight then
				appliedHeight = height
				constraint.MaxSize = types.Vector2.new(math.huge, height)
			end
		end
		local function update()
			local styledSize = label:GetStyled("TextSize")
			local styledLine = label:GetStyled("LineHeight")
			if type(styledSize) ~= "number" or type(styledLine) ~= "number" then
				return
			end
			inset = inset or label:FindFirstChildWhichIsA("UIPadding")
			size, line = styledSize, styledLine
			vertical = if inset then inset.PaddingTop.Offset + inset.PaddingBottom.Offset else 0
			apply()
		end
		update()
		constraint.Parent = label
		local connections = { label.StyledPropertiesChanged:Connect(update) }
		if authored then
			table.insert(
				connections,
				label:GetPropertyChangedSignal("TextSize"):Connect(function()
					size = label:GetStyled("TextSize")
					apply()
				end)
			)
			table.insert(connections, label:GetPropertyChangedSignal("LineHeight"):Connect(update))
			if inset then
				table.insert(connections, inset:GetPropertyChangedSignal("PaddingTop"):Connect(update))
				table.insert(connections, inset:GetPropertyChangedSignal("PaddingBottom"):Connect(update))
			end
		end
		Compose.cleanup(function()
			for _, connection in connections do
				connection:Disconnect()
			end
			constraint:Destroy()
		end)
	end
	function ctx.text(
		properties: Shared.TextLabelProps?,
		stable: boolean?,
		role: Shared.Input<Shared.TextRole>?,
		lines: number?,
		authored: boolean?
	): TextLabel
		local given: Shared.TextLabelProps = properties or {}
		assert(
			role == nil or given.TextSize == nil,
			"Facet text: pick the size with a type role or with a pixel TextSize, not both"
		)
		fillText(given)
		local bound = Compose.isValue(given.Text) or type(given.Text) == "function"
		local label = ctx.styled(Host.TextLabel(given), "Text")
		if given.TextSize == nil then
			if Compose.isValue(role) or type(role) == "function" then
				ctx.textRole(label, role)
			else
				local name = if type(role) == "string" then role else "body"
				local wanted = roleTags[name]
				assert(wanted ~= nil, `Facet text: unknown type role {name}`)
				label:AddTag(wanted)
				if game == nil then
					support.noteTag(runtime, wanted)
				end
			end
		end

		if lines ~= nil then
			clampLines(label, lines, authored)
		end
		attachLayout(ctx, label, stable, nil, true, bound)
		return label
	end
	function ctx.row(children: Shared.ChildList, properties: Shared.FrameNativeProps?): Frame
		return layout.stack(children, properties, { gap = 8 }, false)
	end
	function ctx.column(children: Shared.ChildList, properties: Shared.FrameNativeProps?): Frame
		return layout.stack(children, properties, { gap = 8 }, true)
	end
	function ctx.listRow(parts: Shared.ListRow): (Frame, Shared.Input<UDim2>, (GuiObject) -> ())
		for _, caption in parts.captions do
			if caption.Name == "Description" then
				caption:AddTag("facet-secondary")
			end
			if caption:IsA("TextLabel") then
				caption.Size = types.UDim2.fromScale(1, 0)
				caption.AutomaticSize = Enum.AutomaticSize.Y
				caption.TextWrapped = true
			end
		end
		local columns: { ComposeTypes.Child } = table.clone(parts.leading or {})
		table.insert(
			columns,
			ctx.column(parts.captions, {
				Name = "Captions",
				Size = types.UDim2.new(0, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				Host.UIFlexItem { FlexMode = Enum.UIFlexMode.Fill },
			})
		)
		table.move(parts.trailing or {}, 1, #(parts.trailing or {}), #columns + 1, columns)
		local content = ctx.row(columns, {
			Name = "Content",
			ZIndex = 1,
			Size = types.UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			AnchorPoint = if parts.described then types.Vector2.zero else types.Vector2.new(0, 0.5),
			Position = types.UDim2.fromScale(0, if parts.described then 0 else 0.5),
		})
		assert(content:FindFirstChildWhichIsA("UIListLayout")).VerticalAlignment = Enum.VerticalAlignment.Center
		for _, child in parts.trailing or {} do
			if typeof(child) == "Instance" and child:IsA("TextLabel") then
				child.TextWrapped = true
				child.TextTruncate = Enum.TextTruncate.None
				local room = ctx.layoutSize(content)
				runtime.mount(function()
					return Host.UISizeConstraint "TrailingBounds" {
						MaxSize = function(use: ComposeTypes.Use): Vector2
							local width = use(room).X
							return types.Vector2.new(if width > 0 then width / 2 else math.huge, math.huge)
						end,
					}
				end, child)
			end
		end
		local rung: Shared.Input<Shared.ControlSize?>? = parts.controlSize
		local function height(use: ComposeTypes.Use?): UDim2
			return types.UDim2.new(1, 0, 0, ctx.controlSize(rung, "height", use))
		end
		local size = if live(config.theme) or live(rung) then height else height()
		return content,
			size,
			function(node: GuiObject)
				node:AddTag("facet-list-row")
				local captions = content:FindFirstChild("Captions")
				assert(captions and captions:IsA("GuiObject"))
				local wraps = node.AutomaticSize
				local function hug()
					local parent = node.Parent
					local automatic = if parent and parent:IsA("GuiObject") then parent.AutomaticSize else nil
					local hugging = automatic == Enum.AutomaticSize.X or automatic == Enum.AutomaticSize.XY
					local across = if hugging then Enum.AutomaticSize.XY else Enum.AutomaticSize.Y
					node.AutomaticSize = if hugging then Enum.AutomaticSize.XY else wraps
					content.AutomaticSize, captions.AutomaticSize = across, across
					for _, caption in parts.captions do
						if caption:IsA("TextLabel") then
							caption.Size = types.UDim2.fromScale(if hugging then 0 else 1, 0)
							caption.AutomaticSize = across
						end
					end
				end
				runtime.connect(node, "AncestryChanged", hug)
				hug()
				local function tagRung(use: ComposeTypes.Use?)
					local current = ctx.read(rung, use)
					for _, name in { "xsmall", "compact", "regular", "large" } do
						if current == name then
							node:AddTag("facet-size-" .. name)
						elseif node:HasTag("facet-size-" .. name) then
							node:RemoveTag("facet-size-" .. name)
						end
					end
				end
				if live(rung) then
					Compose.watch(tagRung)
				else
					tagRung()
				end
			end
	end
	attachIcons(ctx, config, themes, live)
end
