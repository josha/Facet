--!strict
local ControlTypes = require("./control_types")
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local parts = require("./overlay_parts")
local NavigationProps = require("./navigation_props")
local sheetGesture = require("./nav_sheet_gesture")

return function(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	surfaces: Nav.Surfaces,
	spec: NavigationProps.SheetSpec,
	gesture: sheetGesture.Gesture,
	plaqued: ComposeTypes.Value<boolean>,
	regions: { GuiObject }
): ((ComposeTypes.Use?) -> boolean, () -> (Frame, TextButton?), TextButton?)
	local Host, runtime = ctx.Host, ctx.runtime
	local readBoolean = ctx.read<<boolean?>>
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	local canDismiss, close = gesture.canDismiss, gesture.close
	local closeCommand: TextButton? = nil
	local hero = spec.hero
	local overHero = spec.header == false and hero ~= nil
	local function showHeader(use: ComposeTypes.Use?): boolean
		return readBoolean(spec.headerVisible, use) ~= false
	end
	local function showClose(use: ComposeTypes.Use?): boolean
		return (overHero or showHeader(use))
			and spec.closeButton ~= false
			and (spec.closeButton ~= nil or (not gesture.showGrabber(use) and canDismiss(use)))
	end
	local function linkClose(button: TextButton): TextButton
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
		if explicit ~= nil and type(explicit) ~= "boolean" then
			return linkClose(UI.Button "Close" {
				Visible = showClose,
				label = explicit,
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
	local function heroFrame(): (Frame, TextButton?)
		local current = assert(hero)
		local command: TextButton? = nil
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
			command = closeControl()
			if command then
				surfaces.attach(frame, {
					Host.Frame "Utilities" {
						BackgroundTransparency = 1,
						AnchorPoint = V2.new(1, 0),
						Position = D2.new(1, -8, 0, 8),
						Size = D2.fromOffset(0, 0),
						AutomaticSize = E.AutomaticSize.XY,
						ZIndex = 3,
						command,
					},
				})
			end
		end
		return frame, command
	end
	if hero ~= nil and hero.sticky == true then
		local frame, command = heroFrame()
		closeCommand = command
		table.insert(regions, frame)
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
					Text = parts.words(ctx, spec.title),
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
		closeCommand = closeControl()
		if closeCommand then
			table.insert(header, dismissHintControl())
			table.insert(header, closeCommand)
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
	return showClose, heroFrame, closeCommand
end
