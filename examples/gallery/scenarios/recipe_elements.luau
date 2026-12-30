--!strict
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)
type ExampleContext = typeof(require("@repo/examples/types").Context)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
local RAIL_TAGS = {
	"Sprint",
	"Endurance",
	"Elimination",
	"Time Trial",
	"Drift Event",
	"Reverse Grid",
	"Night Race",
	"Wet Weather",
	"Ghost Lap",
	"Custom Rules",
}

return function(ctx: ExampleContext, wrapLabels: { string })
	local Facet, UI, Compose: ComposeModule = ctx.Facet, ctx.UI, ctx.Compose
	local Host = ctx.Host
	local nativeTypes = ctx.types
	local UDim, UDim2, Vector2, Color3, Enum =
		nativeTypes.UDim, nativeTypes.UDim2, nativeTypes.Vector2, nativeTypes.Color3, nativeTypes.Enum
	local actionsCap = Compose.cell(700)
	local actionsWidth = Compose.cell(0)
	local actionWidths = { Compose.cell(0), Compose.cell(0), Compose.cell(0) }
	local actionsHorizontal = Compose.formula(function(use: Use)
		local required = 16
		for _, width in actionWidths do
			local measured = use(width)
			if measured <= 0 then
				return false
			end
			required += measured + 24
		end
		return required <= math.min(use(actionsCap), use(actionsWidth))
	end)
	local initialChecks: { [string]: boolean } = { tires = true }
	local checks = Compose.cell(initialChecks)
	local acceptChecks, enabled = Compose.cell(true), Compose.cell(true)
	local requests, activations = Compose.cell(0), Compose.cell(0)
	local wrapTags, railTags = Compose.cell(wrapLabels), Compose.cell(RAIL_TAGS)
	local wrapSelected, railSelected = {}, {}
	for _, tag in wrapLabels do
		wrapSelected[tag] = Compose.cell(false)
	end
	for _, tag in RAIL_TAGS do
		railSelected[tag] = Compose.cell(false)
	end
	local retryCount, createCount, clearCount = Compose.cell(0), Compose.cell(0), Compose.cell(0)
	local expanded: { [string]: typeof(Compose.cell(false)) } =
		{ Rules = Compose.cell(false), Setup = Compose.cell(false), Rewards = Compose.cell(false) }
	local function selected(cells: { [string]: typeof(Compose.cell(false)) })
		local result = {}
		for id, cell in cells do
			result[id] = cell:peek()
		end
		return result
	end
	local function report()
		local openSection
		for id, cell in expanded do
			if cell:peek() then
				openSection = id
			end
		end
		return {
			actionsCap = actionsCap:peek(),
			actionsForm = if actionsHorizontal:peek() then "row" else "column",
			checks = checks:peek(),
			requests = requests:peek(),
			activations = activations:peek(),
			wrapSelected = selected(wrapSelected),
			railSelected = selected(railSelected),
			openSection = openSection,
			retryCount = retryCount:peek(),
			createCount = createCount:peek(),
			clearCount = clearCount:peek(),
		}
	end

	local function heading(id: string, text: string): GuiObject
		return UI.Text {
			Name = id,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			text = text,
			textRole = "title",
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			textAlign = "start",
		}
	end
	local function note(id: string, text: string): GuiObject
		return UI.Text {
			Name = id,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			text = text,
			textRole = "caption",
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			textAlign = "start",
		}
	end
	local function emptyState(
		id: string,
		opts: {
			icon: string?,
			iconLabel: string?,
			title: string,
			message: string,
			actionLabel: string,
			onAction: () -> (),
		}
	): Frame
		local children: { GuiObject } = {}
		if opts.icon ~= nil then
			table.insert(
				children,
				UI.Label "Icon" {
					title = opts.iconLabel or opts.title,
					icon = opts.icon,
					presentation = "iconOnly",
					iconSize = 32,
				}
			)
		end
		table.insert(
			children,
			UI.Text "Title" {
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				text = opts.title,
				textRole = "heading",
				textAlign = "center",
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
			}
		)
		table.insert(
			children,
			UI.Text "Message" {
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				text = opts.message,
				textAlign = "center",
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
			}
		)
		table.insert(
			children,
			UI.Button "Action" {
				label = opts.actionLabel,
				appearance = "soft",
				onActivate = function()
					opts.onAction()
				end,
			}
		)
		return Host.Frame(id)({
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Host.UIListLayout {
				FillDirection = Enum.FillDirection.Vertical,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 8),
			},
			Host.UIPadding {
				PaddingTop = UDim.new(0, 16),
				PaddingBottom = UDim.new(0, 16),
				PaddingLeft = UDim.new(0, 16),
				PaddingRight = UDim.new(0, 16),
			},
			table.unpack(children),
		})
	end
	local function metrics(use: Use)
		local package: ThemePackage = if ctx.theme then use(ctx.theme) else Facet.themes.neutralPackage()
		return package.metrics
	end
	local function dividerExample(
		id: string,
		name: string,
		sides: { left: boolean?, right: boolean? }?,
		thickness: number?
	): Frame
		local row = UI.Label "Row" { LayoutOrder = 1, icon = "checkmark", title = name }
		local title = row:FindFirstChild("Title")
		local titleNode = if title and title:IsA("GuiObject") then title else row
		local rowAt = ctx.runtime.observe(row, "AbsolutePosition", { frame = true })
		local titleAt = if titleNode == row
			then rowAt
			else ctx.runtime.observe(titleNode, "AbsolutePosition", { frame = true })
		local function inset(side: "left" | "right")
			return function(use: Use)
				local shown = if sides == nil then nil elseif side == "left" then sides.left else sides.right
				if not shown then
					return UDim.new(0, 0)
				end
				use(titleAt)
				use(rowAt)
				return UDim.new(0, math.max(0, titleNode.AbsolutePosition.X - row.AbsolutePosition.X))
			end
		end
		local line = Host.Frame {
			LayoutOrder = 1,
			Name = "Line",
			Size = function(use: Use)
				return UDim2.new(1, 0, 0, (thickness or 1) * metrics(use).strokes.hairline)
			end,
		}
		line:AddTag("facet-divider")
		return Host.Frame(id)({
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Host.UIListLayout {
				FillDirection = Enum.FillDirection.Vertical,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 4),
			},
			row,
			Host.Frame "Pad" {
				LayoutOrder = 2,
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				Host.UIListLayout {
					FillDirection = Enum.FillDirection.Vertical,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 0),
				},
				Host.UIPadding {
					PaddingLeft = inset("left"),
					PaddingRight = inset("right"),
				},
				line,
			},
		})
	end
	local function dividers()
		local card = Host.Frame "Dividers" {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BorderSizePixel = 0,
			Host.UISizeConstraint { MaxSize = Vector2.new(360, math.huge) },
			Host.UIListLayout {
				FillDirection = Enum.FillDirection.Vertical,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 12),
			},
			Host.UIPadding {
				PaddingTop = UDim.new(0, 16),
				PaddingBottom = UDim.new(0, 16),
				PaddingLeft = UDim.new(0, 16),
				PaddingRight = UDim.new(0, 16),
			},
			dividerExample("DividerFull", "Full"),
			dividerExample("DividerLeading", "Leading inset", { left = true }),
			dividerExample("DividerTrailing", "Trailing inset", { right = true }),
			dividerExample("DividerBoth", "Leading and trailing", { left = true, right = true }),
			dividerExample("DividerHeavy", "Heavy", nil, 3),
		}
		card:AddTag("facet-panel")
		return card
	end

	return {
		UI = UI,
		Compose = Compose,
		Host = Host,
		Compose = Compose,
		UDim = UDim,
		UDim2 = UDim2,
		Vector2 = Vector2,
		Enum = Enum,
		actionsCap = actionsCap,
		actionsWidth = actionsWidth,
		actionWidths = actionWidths,
		actionsHorizontal = actionsHorizontal,
		checks = checks,
		acceptChecks = acceptChecks,
		enabled = enabled,
		requests = requests,
		activations = activations,
		wrapTags = wrapTags,
		railTags = railTags,
		wrapSelected = wrapSelected,
		railSelected = railSelected,
		retryCount = retryCount,
		createCount = createCount,
		clearCount = clearCount,
		expanded = expanded,
		selected = selected,
		report = report,
		heading = heading,
		note = note,
		emptyState = emptyState,
		dividers = dividers,
	}
end
