--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local ThemeTypes = require("./theme_types")
local InputTypes = require("./input_types")
local Shared = require("./types")
local ControlTypes = require("./control_types")
local fieldChrome = require("./field_chrome")
local measuredScroll = require("./measured_scroll")

type Spec = InputTypes.TextInputImplementationProps

return function(ctx: Shared.Context, UI: ControlTypes.Controls, chrome: fieldChrome.Chrome)
	local runtime, Host, Compose, read = ctx.runtime, ctx.Host, ctx.Compose, ctx.read
	local D, D2, V2, E = ctx.types.UDim, ctx.types.UDim2, ctx.types.Vector2, ctx.types.Enum
	local function carved(
		spec: Spec,
		face: number,
		side: "left" | "right" | "top" | "bottom"
	): (ComposeTypes.Use?) -> UDim
		return function(use: ComposeTypes.Use?): UDim
			local package = read<<ThemeTypes.ReadOnlyThemePackage?>>(ctx.config.theme, use)
			local recipe = package and package.chrome and package.chrome.field
			local insets: ThemeTypes.Insets = if recipe then recipe.contentInsets or {} else {}
			return D.new(
				0,
				face
					+ (
						if read(spec.appearance, use) == "utility"
							then 0
							else (if side == "left"
								then insets.left
								elseif side == "right" then insets.right
								elseif side == "top" then insets.top
								else insets.bottom) or 0
					)
			)
		end
	end
	return function(
		control: string,
		spec: Spec,
		node: TextBox,
		clear: GuiObject?,
		validationMessage: ComposeTypes.ReadOnlyValue<string>,
		enabled: (ComposeTypes.Use?) -> boolean,
		editable: (ComposeTypes.Use?) -> boolean,
		stepBy: ((number) -> ())?,
		rootProps: Shared.FrameProps
	): Frame
		local numeric = spec.presentation == "number"
		local parts: { ComposeTypes.Child } = {}
		local function slot(name: string, order: number, content: Shared.Child)
			table.insert(
				parts,
				Host.Frame(name)({
					LayoutOrder = order,
					BackgroundTransparency = 1,
					Size = D2.fromOffset(0, 0),
					AutomaticSize = E.AutomaticSize.XY,
					content,
				})
			)
		end
		if spec.presentation == "search" then
			table.insert(
				parts,
				ctx.icon("facet:search", {
					Name = "SearchIcon",
					LayoutOrder = 5,
				})
			)
		end
		if spec.leading then
			slot("Leading", 10, spec.leading)
		end
		local function unit(name: string, order: number, words: Shared.Input<string>?)
			if words ~= nil then
				table.insert(
					parts,
					ctx.styled(
						ctx.text({
							Name = name,
							LayoutOrder = order,
							Text = words,
							AutomaticSize = E.AutomaticSize.XY,
						}),
						"secondary"
					)
				)
			end
		end
		unit("Prefix", 20, spec.prefix)
		local editor: GuiObject = node
		if spec.visibleLines then
			local lines = spec.visibleLines
			local viewport = measuredScroll(ctx, {
				Name = "Viewport",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Selectable = true,
				ScrollingDirection = E.ScrollingDirection.Y,
				Size = function(use: ComposeTypes.Use)
					local size = ctx.metric("typography.body.size", use)
					return D2.new(0, 0, 0, math.ceil(lines * size * 1.2) + 12)
				end,
			}, { node })
			editor = viewport
			local caret = ctx.observe.CursorPosition(node)
			local drawn = ctx.observe.TextBounds(node)
			local window = ctx.observe.AbsoluteWindowSize(viewport)
			local canvas = ctx.observe.AbsoluteCanvasSize(viewport)
			Compose.watch(function(use: ComposeTypes.Use)
				local at, extent, view, full = tonumber(use(caret)) or -1, use(drawn), use(window), use(canvas)
				if at < 1 or extent.Y <= 0 or view.Y <= 0 then
					return
				end
				local text = node.Text
				local limit = math.max(0, full.Y - view.Y)
				local top, bottom
				if at > #text then
					top, bottom = limit, full.Y
				else
					local _, lines = string.gsub(text, "\n", "")
					local _, before = string.gsub(string.sub(text, 1, at - 1), "\n", "")
					local line = extent.Y / (lines + 1)
					top, bottom = before * line, (before + 1) * line
				end
				local position = viewport.CanvasPosition
				if bottom > position.Y + view.Y then
					viewport.CanvasPosition = V2.new(position.X, math.min(limit, bottom - view.Y))
				elseif top < position.Y then
					viewport.CanvasPosition = V2.new(position.X, math.max(0, top))
				end
			end)
		end
		runtime.mountFragment(function()
			return { Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill } }
		end, editor)
		table.insert(parts, editor)
		unit("Suffix", 32, spec.suffix)
		if clear then
			table.insert(parts, clear)
		end
		if spec.stepButtons then
			local step = assert(stepBy)
			local function stepButton(name: string, glyph: string, direction: number, order: number)
				local button = UI.Button(name)({
					icon = glyph,
					name = name,
					repeatDelay = 0.4,
					repeatInterval = 0.1,
					LayoutOrder = order,
					Size = D2.fromOffset(44, 44),
					AutomaticSize = E.AutomaticSize.None,
					enabled = function(use: ComposeTypes.Use): boolean
						if not editable(use) then
							return false
						end
						local number = use(assert(spec.numericValue))
						if direction < 0 then
							return spec.min == nil or number > spec.min
						end
						return spec.max == nil or number < spec.max
					end,
					onActivate = function()
						step(direction)
					end,
				})
				button:AddTag("facet-stepper-button")
				table.insert(parts, button)
			end
			stepButton("Decrement", "decrement", -1, 50)
			stepButton("Increment", "increment", 1, 51)
		end
		local trailing = if type(spec.trailing) == "function" then spec.trailing() else spec.trailing
		if spec.trailing ~= nil and (typeof(trailing) ~= "Instance" or not trailing:IsA("GuiObject")) then
			error("Facet UI.TextInput: trailing is one GuiObject or a factory that returns one", 0)
		end
		if trailing then
			slot("Trailing", 60, trailing)
		end
		local plate = ctx.row(parts, {
			Name = "Input",
			Size = D2.new(1, 0, 0, 0),
			AutomaticSize = E.AutomaticSize.Y,
			BackgroundTransparency = 0,
			Host.UIPadding {
				PaddingLeft = carved(spec, 10, "left"),
				PaddingRight = carved(spec, 10, "right"),
				PaddingTop = carved(spec, 4, "top"),
				PaddingBottom = carved(spec, 4, "bottom"),
			},
		})
		local layout = assert(plate:FindFirstChildWhichIsA("UIListLayout"))
		layout.VerticalAlignment = E.VerticalAlignment.Center
		layout.Padding = D.new(0, 4)
		ctx.styled(plate, "text-input")
		local failure = chrome.errorOf(spec, if numeric or spec.invalid then validationMessage else nil)
		chrome.paint(control, plate, spec, function(use: ComposeTypes.Use?)
			return failure(use) ~= "" or read(spec.invalid, use) == true
		end)
		ctx.skin(plate, "field", {
			disabled = function(use: ComposeTypes.Use)
				return not enabled(use)
			end,
			visible = function(use: ComposeTypes.Use): boolean
				return read(spec.appearance, use) ~= "utility"
			end,
		})
		if not spec.stepButtons then
			local up: { string } = {}
			local at: Instance? = node.Parent
			while at and at ~= plate do
				table.insert(up, "..")
				at = at.Parent
			end
			table.insert(up, "..")
			node:SetAttribute("FacetFocusPart", table.concat(up, "/"))
		end
		return chrome.wrap({
			control = control,
			spec = spec,
			plate = plate,
			focus = function()
				if not node:IsFocused() then
					node:CaptureFocus()
				end
			end,
			enabled = enabled,
			message = if numeric or spec.invalid then validationMessage else nil,
			native = rootProps,
		})
	end
end
