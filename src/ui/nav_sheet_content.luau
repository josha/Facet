--!strict
local ControlTypes = require("./control_types")
local Types = require("./types")
local Nav = require("./navigation_types")
local Overlay = require("./overlay_types")
local ComposeTypes = require("../vendor/compose/src/core")
local parts = require("./overlay_parts")
local NavigationProps = require("./navigation_props")
local InputProps = require("./input_props")
local sheetGesture = require("./nav_sheet_gesture")

export type SheetContent = {
	plaqued: ComposeTypes.Value<boolean>,
	usable: (Overlay.Action?) -> boolean,
	press: (Overlay.Action) -> (),
	panelWidth: ComposeTypes.Value<number>,
	contentSize: ComposeTypes.ReadOnlyValue<Vector2>,
	room: parts.Room,
	entry: () -> GuiObject?,
	guide: Frame?,
	guideReserve: (ComposeTypes.Use) -> number,
}

return function(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	surfaces: Nav.Surfaces
): (NavigationProps.SheetSpec, sheetGesture.Gesture) -> SheetContent
	local Compose, Host, runtime, read = ctx.Compose, ctx.Host, ctx.runtime, ctx.read
	local readString = read<<string?>>
	local readBoolean = read<<boolean?>>
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	return function(spec: NavigationProps.SheetSpec, gesture: sheetGesture.Gesture): SheetContent
		local grabber, canDismiss, close, unit, extent =
			gesture.grabber, gesture.canDismiss, gesture.close, gesture.unit, gesture.extent
		local pad, standing, hugHeight, tallest = gesture.pad, gesture.standing, gesture.hugHeight, gesture.tallest
		local regions: { GuiObject } = {}
		local plaqued = Compose.cell(false)
		local actionRegion: Frame? = nil
		local hero = spec.hero
		local sticky = hero ~= nil and hero.sticky == true
		local overHero = spec.header == false and hero ~= nil
		local closeCommand: TextButton? = nil
		local function showHeader(use: ComposeTypes.Use?): boolean
			return readBoolean(spec.headerVisible, use) ~= false
		end
		local function showClose(use: ComposeTypes.Use?): boolean
			return (overHero or showHeader(use))
				and spec.closeButton ~= false
				and (spec.closeButton ~= nil or (not gesture.showGrabber(use) and canDismiss(use)))
		end
		local function linkClose(button: TextButton): TextButton
			closeCommand = button
			button.SelectionOrder = -1
			return button
		end
		local function closeControl(): TextButton?
			local explicit = spec.closeButton
			local function activate()
				close("close")
			end
			if explicit == false then
				return nil
			end
			if explicit ~= nil and explicit ~= true then
				return linkClose(UI.Button "Close" {
					Visible = showClose,
					label = explicit :: Types.Input<string>,
					icon = "close",
					appearance = if overHero then "inverse" else "utility",
					LayoutOrder = 3,
					onActivate = activate,
				})
			end
			return linkClose(UI.Button "Close" {
				name = "Close",
				Visible = showClose,
				icon = "close",
				appearance = if overHero then "inverse" else nil,
				LayoutOrder = 3,
				Size = parts.closeTarget(ctx),
				AutomaticSize = E.AutomaticSize.None,
				onActivate = activate,
			})
		end
		local function dismissHintControl(): GuiObject
			return UI.ShortcutHint "DismissHint" {
				gamepad = E.KeyCode.ButtonB,
				controlSize = "compact",
				LayoutOrder = 2,
				Visible = function(use: ComposeTypes.Use): boolean
					return showClose(use) and canDismiss(use)
				end,
			}
		end
		local function heroFrame(): Frame
			local current = assert(hero)
			local frame = parts.media(ctx, current, "Hero")
			if current.content then
				local children: { Types.Child } = {
					Host.UIListLayout { SortOrder = E.SortOrder.LayoutOrder },
					Host.UIPadding {
						PaddingLeft = ctx.types.UDim.new(0, 16),
						PaddingRight = ctx.types.UDim.new(0, 16),
						PaddingBottom = ctx.types.UDim.new(0, 12),
					},
				}
				if overHero then
					table.insert(
						children,
						Host.Frame "Strip" {
							BackgroundTransparency = 1,
							LayoutOrder = 0,
							Size = function(use: ComposeTypes.Use)
								return D2.new(1, 0, 0, math.max(44, ctx.metric("targetSizes.minimum", use)) + 8)
							end,
						}
					)
				end
				local content = current.content
				local node: Instance = if type(content) == "function" then content() else content
				if node:IsA("GuiObject") then
					runtime.decorate(node, { LayoutOrder = 1 })
				end
				table.insert(children, node)
				surfaces.attach(frame, {
					Host.Frame "Art" {
						BackgroundTransparency = 1,
						Size = D2.fromScale(1, 1),
						table.unpack(children),
					},
				})
			end
			if overHero then
				local close = closeControl()
				if close then
					surfaces.attach(frame, {
						Host.Frame "Utilities" {
							BackgroundTransparency = 1,
							AnchorPoint = V2.new(1, 0),
							Position = D2.new(1, -8, 0, 8),
							Size = D2.fromOffset(0, 0),
							AutomaticSize = E.AutomaticSize.XY,
							ZIndex = 3,
							close,
						},
					})
				end
			end
			return frame
		end
		if sticky then
			table.insert(regions, heroFrame())
		end
		if not overHero then
			local header: { Types.Child } = {}
			if spec.header == nil then
				table.insert(
					header,
					ctx.text({
						Name = "Title",
						LayoutOrder = 1,
						Visible = function(use: ComposeTypes.Use)
							return not use(plaqued)
						end,
						Text = function(use: ComposeTypes.Use)
							return readString(spec.title, use) or ""
						end,
						TextWrapped = true,
						Size = D2.new(1, 0, 0, 0),
						AutomaticSize = E.AutomaticSize.Y,
						Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill },
					}, nil, "heading")
				)
			elseif spec.header ~= false then
				local custom = spec.header
				local node: Instance = if type(custom) == "function" then custom() else custom
				if node:IsA("GuiObject") then
					surfaces.attach(node, { Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill } })
				end
				table.insert(header, node)
			end
			local close = closeControl()
			if close then
				table.insert(header, dismissHintControl())
				table.insert(header, close)
			end
			if #header > 0 then
				local row: Types.FrameProps = {
					Name = "Header",
					Visible = showHeader,
					BackgroundTransparency = 1,
					Size = D2.new(1, 0, 0, 0),
					AutomaticSize = E.AutomaticSize.Y,
				}
				row[#row + 1] = Host.UIListLayout {
					FillDirection = E.FillDirection.Horizontal,
					HorizontalAlignment = E.HorizontalAlignment.Right,
					VerticalAlignment = E.VerticalAlignment.Center,
					SortOrder = E.SortOrder.LayoutOrder,
					Padding = ctx.types.UDim.new(0, 8),
				}
				for _, child in header do
					row[#row + 1] = child
				end
				table.insert(regions, Host.Frame(row))
			end
		end
		local inset = if spec.contentInset == "none" then 0 else 8
		local hugged = Compose.cell(0)
		local panelWidth = Compose.formula(function(use: ComposeTypes.Use): number
			local band = gesture.outset("left", use) + gesture.outset("right", use)
			local target = parts.width(ctx, spec.width, use)
			if spec.width == "wide" and use(gesture.placed) == "center" then
				local viewWidth = use(gesture.extent).X
				if viewWidth >= 1200 then
					target = math.max(target, math.min(1080, math.floor(viewWidth * 0.56)))
				end
			end
			local limit = math.max(0, math.min(target, gesture.across(use)))
			local natural = use(hugged)
			if natural > 0 and use(gesture.placed) == "center" then
				local floor = math.min(limit, parts.width(ctx, "narrow", use))
				limit = math.clamp(natural - band, floor, limit)
			end
			return limit + band
		end)
		local function contentPadding(): UIPadding
			local function horizontal(use: ComposeTypes.Use): UDim
				local growth = math.max(0, ctx.metric("motion.materialize.lift", use) - 1)
				local width = math.max(0, use(panelWidth) - pad("left", use) - pad("right", use))
				return if width * growth > inset then ctx.types.UDim.new(growth, 0) else ctx.types.UDim.new(0, inset)
			end
			return Host.UIPadding {
				PaddingLeft = if inset == 0 then ctx.types.UDim.new(0, 0) else horizontal,
				PaddingRight = if inset == 0 then ctx.types.UDim.new(0, 0) else horizontal,
				PaddingTop = ctx.types.UDim.new(0, inset),
				PaddingBottom = ctx.types.UDim.new(0, inset),
			}
		end
		local bodyLayout = Host.UIListLayout { SortOrder = E.SortOrder.LayoutOrder }
		local bodyPadding = contentPadding()
		local bodyChildren: { Types.Child } = { bodyLayout }
		local rawContent: ComposeTypes.Child =
			parts.child(ctx, if type(spec.content) == "function" then spec.content() else spec.content)
		local content: Instance = if typeof(rawContent) == "Instance"
			then rawContent
			else Host.Frame "SheetContentHost" {
				BackgroundTransparency = 1,
				Size = D2.new(1, 0, 0, 0),
				AutomaticSize = E.AutomaticSize.Y,
				Host.UIListLayout { SortOrder = E.SortOrder.LayoutOrder },
				rawContent,
			}
		local scrollViewport: Frame? = nil
		local bodyContent = content
		if content:IsA("GuiObject") then
			scrollViewport = Host.Frame "SheetScrollViewport" {
				BackgroundTransparency = 1,
				Size = D2.new(1, 0, 0, 0),
				content,
			}
			bodyContent = assert(scrollViewport)
			if spec.width == nil or spec.width == "automatic" then
				local authored = ctx.observe.Size(content)
				local across = ctx.observe.AbsoluteSize(content)
				local room = ctx.observe.AbsoluteSize(bodyContent)
				Compose.watch(function(use: ComposeTypes.Use)
					local scale = math.max(use(unit), 0.001)
					local width, available = use(across).X / scale, use(room).X / scale
					if use(authored).X.Scale > 0 or width <= 0 or available <= 0 then
						hugged:set(0)
						return
					end
					local chrome = math.max(0, panelWidth:peek() - available)
					hugged:set(math.ceil(width + chrome))
				end)
			end
		end
		if hero and not sticky then
			table.insert(bodyChildren, heroFrame())
			local inner: Types.FrameProps = {
				Name = "Inset",
				BackgroundTransparency = 1,
				LayoutOrder = 2,
				Size = D2.new(1, 0, 0, 0),
				AutomaticSize = E.AutomaticSize.Y,
			}
			inner[#inner + 1] = Host.UIListLayout { SortOrder = E.SortOrder.LayoutOrder }
			inner[#inner + 1] = contentPadding()
			inner[#inner + 1] = bodyContent
			table.insert(bodyChildren, Host.Frame(inner))
		else
			table.insert(bodyChildren, bodyPadding)
			table.insert(bodyChildren, bodyContent)
		end
		local flex = Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill }
		local bodyProps: Types.ScrollingFrameProps = {
			Name = "SheetContent",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollingDirection = E.ScrollingDirection.Y,
			ScrollBarThickness = 6,
			ClipsDescendants = true,
			Selectable = false,
			SelectionGroup = false,
			flex,
		}
		local body = parts.scroller(ctx, bodyProps, bodyChildren, { name = "SheetFlow" })
		if scrollViewport and content:IsA("GuiObject") then
			local window = ctx.observe.AbsoluteWindowSize(body)
			local size = ctx.observe.Size(content)
			runtime.decorate(scrollViewport, {
				Size = function(use: ComposeTypes.Use): UDim2
					return D2.new(
						1,
						0,
						0,
						if use(size).Y.Scale > 0 then math.max(0, use(window).Y / use(unit) - inset * 2) else 0
					)
				end,
				AutomaticSize = function(use: ComposeTypes.Use): Enum.AutomaticSize
					return if use(size).Y.Scale > 0 then E.AutomaticSize.None else E.AutomaticSize.Y
				end,
			})
		end
		local function linkDismissal()
			local entry: GuiObject? = nil
			local command: GuiObject? = nil
			local previousUp: GuiObject? = nil
			local watching: { RBXScriptConnection } = {}
			local owner = assert(Compose.currentOwner())
			local following: { () -> () } = {}
			local relink: () -> () = function() end
			local function watch(target: GuiObject?)
				for _, connection in watching do
					connection:Disconnect()
				end
				table.clear(watching)
				for _, stop in following do
					stop()
				end
				table.clear(following)
				if target == nil then
					return
				end
				table.insert(
					watching,
					target.AncestryChanged:Connect(function()
						relink()
					end)
				)
				for _, property in { "Selectable", "Interactable" } do
					table.insert(watching, target:GetPropertyChangedSignal(property):Connect(relink))
				end
				local at: Instance? = target
				while at and at ~= body do
					if at:IsA("GuiObject") then
						table.insert(watching, at:GetPropertyChangedSignal("Visible"):Connect(relink))
						local named = surfaces.entries[at]
						if named then
							local last = named(nil)
							table.insert(
								following,
								Compose.owner.watch(owner, function(use: ComposeTypes.Use)
									local name = named(use)
									if name ~= last then
										last = name
										relink()
									end
								end)
							)
						else
							table.insert(watching, at:GetAttributeChangedSignal("FacetEntry"):Connect(relink))
						end
					end
					at = at.Parent
				end
			end
			local function linkContent(use: ComposeTypes.Use?)
				local nextCommand = if gesture.showGrabber(use)
					then grabber
					elseif showClose(use) then closeCommand
					else nil
				local nextEntry = surfaces.firstSelectable(body)
					or (if actionRegion then surfaces.firstSelectable(actionRegion) else nil)
				if nextEntry == nextCommand then
					nextEntry = surfaces.firstSelectable(content)
				end
				if nextEntry == entry and nextCommand == command then
					return
				end
				if command and entry and entry.NextSelectionUp == command then
					local links = (entry :: unknown) :: { NextSelectionUp: GuiObject? }
					links.NextSelectionUp = previousUp
				end
				if command then
					local links = (
						command :: unknown
					) :: { NextSelectionDown: GuiObject?, NextSelectionRight: GuiObject? }
					links.NextSelectionDown, links.NextSelectionRight = nil, nil
				end
				entry = nextEntry
				command = nextCommand
				watch(entry)
				if command then
					local outgoing = (
						command :: unknown
					) :: { NextSelectionDown: GuiObject?, NextSelectionRight: GuiObject? }
					outgoing.NextSelectionDown, outgoing.NextSelectionRight = nextEntry, nextEntry
				end
				if nextEntry and command then
					previousUp = nextEntry.NextSelectionUp
					nextEntry.NextSelectionUp = command
				end
			end
			relink = ctx.afterLayout(function()
				linkContent(nil)
			end)
			Compose.watch(linkContent)
			runtime.connect(body, "DescendantAdded", function()
				linkContent(nil)
			end)
			Compose.cleanup(function()
				watch(nil)
				if command and entry and entry.NextSelectionUp == command then
					local links = (entry :: unknown) :: { NextSelectionUp: GuiObject? }
					links.NextSelectionUp = previousUp
				end
			end)
		end
		table.insert(regions, body)
		local function usable(action: Overlay.Action?): boolean
			return parts.usable(ctx, action)
		end
		local function press(action: Overlay.Action)
			if usable(action) then
				action.onActivate()
			end
		end
		local actionsInput = spec.actions
		local hasActions = actionsInput ~= nil
			and (parts.readable(ctx, actionsInput) or #parts.readActions(ctx, "UI.Sheet", actionsInput, math.huge) > 0)
		if hasActions and actionsInput ~= nil then
			local region = parts.actions(ctx, UI, actionsInput, spec.actionLayout, function(use: ComposeTypes.Use)
				return math.max(0, use(panelWidth) - pad("left", use) - pad("right", use))
			end, press, nil, "UI.Sheet", math.huge).frame
			actionRegion = region
			table.insert(regions, region)
		end
		local guideRegion: Frame? = nil
		local guideSize: ComposeTypes.ReadOnlyValue<Vector2>? = nil
		local guidePresent: ComposeTypes.ReadOnlyValue<boolean>? = nil
		if spec.guide ~= nil then
			assert(type(spec.guide) == "table", "Facet.Sheet: guide takes ButtonGuide options")
			assert(
				spec.guideAlignment == nil or spec.guideAlignment == "start" or spec.guideAlignment == "end",
				"Facet.Sheet: guideAlignment must be start or end"
			)
			local options = table.clone(spec.guide) :: { [unknown]: unknown }
			for key in options do
				assert(
					type(key) ~= "string" or string.match(key, "^%u") == nil,
					"Facet.Sheet: guide takes ButtonGuide options; the Sheet places the guide"
				)
			end
			options.Name = "ButtonGuide"
			local guide = UI.ButtonGuide(options :: InputProps.ButtonGuideProps)
			local visible = ctx.observe.Visible(guide)
			local present = Compose.formula(function(use: ComposeTypes.Use): boolean
				return use(visible) == true
			end)
			local region = Host.Frame "Guide" {
				BackgroundTransparency = 1,
				Selectable = false,
				AnchorPoint = V2.new(0, 1),
				Position = function(use: ComposeTypes.Use): UDim2
					return D2.fromOffset(pad("left", use), standing(use) - pad("bottom", use))
				end,
				Size = function(use: ComposeTypes.Use): UDim2
					return D2.new(1, -pad("left", use) - pad("right", use), 0, 0)
				end,
				AutomaticSize = E.AutomaticSize.Y,
				Visible = present,
				Host.UIListLayout {
					FillDirection = E.FillDirection.Horizontal,
					HorizontalAlignment = if spec.guideAlignment == "start"
						then E.HorizontalAlignment.Left
						else E.HorizontalAlignment.Right,
					SortOrder = E.SortOrder.LayoutOrder,
				},
				guide,
			}
			guideRegion, guidePresent, guideSize = region, present, ctx.layoutSize(region, unit)
		end
		local function guideReserve(use: ComposeTypes.Use): number
			local present, size = guidePresent, guideSize
			if present == nil or size == nil or not use(present) then
				return 0
			end
			return use(size).Y + 8
		end
		linkDismissal()
		local contentSize = ctx.observe.AbsoluteContentSize(bodyLayout)
		local extra = if hero == nil or sticky then inset * 2 else 0
		local function natural(use: ComposeTypes.Use): number
			return use(contentSize).Y / use(unit) + extra
		end
		local chrome = function(use: ComposeTypes.Use): number
			return pad("top", use) + pad("bottom", use)
		end
		local room = parts.room(ctx, regions, body, natural, function(use: ComposeTypes.Use): number
			return math.max(0, standing(use) - chrome(use) - guideReserve(use))
		end, true, unit)
		runtime.decorate(flex, {
			FlexMode = function(use: ComposeTypes.Use)
				return if use(room.tight) then E.UIFlexMode.None else E.UIFlexMode.Fill
			end,
		})
		Compose.watch(function(use: ComposeTypes.Use)
			local want = natural(use) + use(room.pinned) + chrome(use) + guideReserve(use) + 8
			local previous = hugHeight:peek()
			if want > 0 and (previous == nil or math.abs(previous - want) > 0.5) then
				hugHeight:set(want)
			end
		end)
		if spec.scrollPolicy == "atLargestDetent" then
			runtime.decorate(body, {
				ScrollingEnabled = function(use: ComposeTypes.Use)
					return use(tallest) and not use(room.tight)
				end,
				Active = tallest,
			})
		end
		local function usableWithin(node: GuiObject, region: Instance): boolean
			local at: Instance? = node
			while at and at ~= region do
				if at:IsA("GuiObject") and (not at.Visible or not at.Interactable) then
					return false
				end
				at = at.Parent
			end
			return at == region
		end
		local function firstIn(region: Instance?): GuiObject?
			if region == nil then
				return nil
			end
			local found = surfaces.firstSelectable(region)
			if found and found == closeCommand then
				found = surfaces.firstSelectable(content)
			end
			return if found and found ~= closeCommand and usableWithin(found, region) then found else nil
		end
		local resolved: string | false | nil = nil
		local function wantedName(): string?
			if resolved == nil then
				local wanted = spec.initialFocus
				local name = if type(wanted) == "function" then wanted() else wanted
				assert(
					name == nil or type(name) == "string",
					"Facet.Sheet: initialFocus must return a control's name or nil"
				)
				resolved = if name then name else false
			end
			return if resolved then resolved else nil
		end
		local function named(region: Instance?, name: string): GuiObject?
			if region == nil then
				return nil
			end
			for _, node in region:GetDescendants() do
				if node.Name == name then
					local found = surfaces.firstSelectable(node)
					if found and found ~= closeCommand and usableWithin(found, region) then
						return found
					end
				end
			end
			return nil
		end
		local function entry(): GuiObject?
			local name = wantedName()
			if name then
				local found = named(body, name) or named(actionRegion, name)
				if found then
					return found
				end
			end
			local candidates: { parts.Candidate } = {}
			for _, action in parts.readActions(ctx, "UI.Sheet", actionsInput, math.huge) do
				local candidate: parts.Candidate = { id = action.id, role = action.role, usable = usable(action) }
				table.insert(candidates, candidate)
			end
			local preferred = parts.initialAction(candidates)
			return firstIn(body) or (if preferred then named(actionRegion, preferred) else nil) or firstIn(actionRegion)
		end
		return {
			entry = entry,
			plaqued = plaqued,
			usable = usable,
			press = press,
			panelWidth = panelWidth,
			contentSize = contentSize,
			room = room,
			guide = guideRegion,
			guideReserve = guideReserve,
		}
	end
end
