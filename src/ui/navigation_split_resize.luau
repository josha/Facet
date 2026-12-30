--!strict
local Shared = require("./types")
local scrollLock = require("./scroll_lock")
local NavigationProps = require("./navigation_props")

return function(
	ctx: Shared.Context,
	spec: NavigationProps.NavigationSplitViewProps,
	root: Frame,
	vertical: boolean,
	along: (Vector2) -> number,
	dimensions: (number, number, number, number) -> UDim2,
	split: (Shared.Use) -> boolean,
	canResize: (Shared.Use) -> boolean,
	gutter: (Shared.Use?) -> number,
	bounded: (number, Shared.Use?) -> number,
	extent: Shared.Value<number>,
	actualExtent: Shared.ReadOnlyValue<number>,
	unit: Shared.ReadOnlyValue<number>,
	input: (Shared.Use?) -> string,
	cursor: Shared.ReadOnlyValue<boolean>
): (TextButton, () -> ())
	local Host, Compose, runtime, read = ctx.Host, ctx.Compose, ctx.runtime, ctx.read
	local D2, V2, E = ctx.types.UDim2, ctx.types.Vector2, ctx.types.Enum
	local nativeInput = ctx.config.services.UserInputService
	local preferred = if nativeInput then ctx.observe.PreferredInput(nativeInput) else nil
	local hovered, dragging = Compose.cell(false), Compose.cell(false)
	local cursorIcon = if vertical then "rbxasset://SystemCursors/SizeNS" else "rbxasset://SystemCursors/SizeEW"
	local startPosition, startExtent = 0, 0
	local releaseScroll: (() -> ())? = nil
	local function finish()
		dragging:set(false)
		if releaseScroll then
			releaseScroll()
			releaseScroll = nil
		end
	end
	local function dragTo(position: Vector2)
		if releaseScroll then
			extent:set(bounded(startExtent + (along(position) - startPosition) / unit:peek()))
		end
	end
	Compose.cleanup(finish)
	if ctx.config.services.UserInputService then
		runtime.connect(ctx.config.services.UserInputService, "WindowFocusReleased", finish)
	end
	local resizeProps: Shared.TextButtonProps = {
		Name = "Resize",
		Active = canResize,
		MouseEnter = function()
			hovered:set(true)
		end,
		MouseLeave = function()
			hovered:set(false)
		end,
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Visible = split,
		Selectable = false,
		Position = function(use: Shared.Use)
			return dimensions(0, use(actualExtent), 0, 0)
		end,
		Size = function(use: Shared.Use)
			return dimensions(0, gutter(use), 1, 0)
		end,
		Attributes = {
			AccessibleLabel = "Resize split.",
			FacetFocusPart = "Grip",
		},
		ctx.styled(
			Host.Frame {
				Name = "Line",
				AnchorPoint = if vertical then V2.new(0, 0.5) else V2.new(0.5, 0),
				Position = dimensions(0.5, 0, 0, 0),
				Size = dimensions(0, 1, 1, 0),
				BorderSizePixel = 0,
			},
			"divider"
		),
		Host.Frame {
			Name = "Grip",
			Visible = canResize,
			BackgroundTransparency = 1,
			Active = false,
			Selectable = false,
			AnchorPoint = V2.new(0.5, 0.5),
			Position = D2.fromScale(0.5, 0.5),
			Size = dimensions(0, 8, 0, 36),
			Host.UICorner { CornerRadius = ctx.round },
			ctx.styled(
				Host.Frame {
					Name = "Pill",
					Active = false,
					AnchorPoint = V2.new(0.5, 0.5),
					Position = D2.fromScale(0.5, 0.5),
					Size = dimensions(0, 3, 0, 24),
					BorderSizePixel = 0,
					Visible = function(use: Shared.Use): boolean
						return read(spec.alwaysShowResizeHandle, use) == true
							or use(hovered)
							or use(dragging)
							or input(use) ~= "KeyboardAndMouse"
					end,
					Host.UICorner { CornerRadius = ctx.round },
				},
				"grabber"
			),
		},
		Host.UIDragDetector {
			Enabled = function(use: Shared.Use): boolean
				return canResize(use)
					and (preferred == nil or use(preferred) ~= E.PreferredInput.Gamepad or use(cursor) == true)
			end,
			CursorIcon = cursorIcon,
			ActivatedCursorIcon = cursorIcon,
			DragStyle = E.UIDragDetectorDragStyle.TranslateLine,
			DragAxis = if vertical then V2.new(0, 1) else V2.new(1, 0),
			ResponseStyle = E.UIDragDetectorResponseStyle.CustomOffset,
			DragStart = function(position: Vector2)
				finish()
				dragging:set(true)
				startPosition, startExtent = along(position), actualExtent:peek()
				releaseScroll = scrollLock.holdOwnedAncestors(root)
			end,
			DragContinue = dragTo,
			DragEnd = function(position: Vector2)
				dragTo(position)
				finish()
			end,
		},
	}
	return Host.TextButton(resizeProps), finish
end
