--!strict
local ControlTypes = require("./control_types")
local Types = require("./types")
local Nav = require("./navigation_types")
local Overlay = require("./overlay_types")
local ComposeTypes = require("../vendor/compose/src/core")
local Theme = require("./theme_types")
local parts = require("./overlay_parts")
local motion = require("./motion")
local presentationReady = require("./presentation_readiness")
local freeze = require("./freeze")
local OverlayProps = require("./overlay_props")
local preparation = require("./preparation")

local NOTICE_KEYS = {
	"message",
	"title",
	"severity",
	"appearance",
	"placement",
	"icon",
	"link",
	"actions",
	"onDismiss",
	"controlSize",
}
local SEVERITIES: { [string]: string } = freeze({
	info = "status.info",
	success = "status.success",
	warning = "status.warning",
	error = "status.error",
})

local ICON_TAGS: { [string]: string } = freeze({
	info = "facet-icon-info",
	success = "facet-icon-success",
	warning = "facet-icon-warning",
	error = "facet-icon-error",
})

local barModule: typeof(require("./nav_notice_bar"))? = nil
local affixModule: typeof(require("./nav_notice_affix"))? = nil

return function(ctx: Types.Context, UI: ControlTypes.Controls, surfaces: Nav.Surfaces): ()
	local Compose, Host, runtime, read = ctx.Compose, ctx.Host, ctx.runtime, ctx.read
	local E, D2, UD = ctx.types.Enum, ctx.types.UDim2, ctx.types.UDim

	UI.Notice = ctx.construct("Notice", function(spec: OverlayProps.NoticeSpec): Frame
		local where = "UI.Notice"
		if not parts.bound(ctx, spec.message, "string") then
			error(`Facet {where}: message is required; it is a string or a bound string`, 0)
		end
		if spec.title ~= nil and not parts.bound(ctx, spec.title, "string") then
			error(`Facet {where}: title must be a string or a bound string`, 0)
		end
		local severity = spec.severity or "info"
		if SEVERITIES[severity] == nil then
			error(`Facet {where}: severity must be info, success, warning or error`, 0)
		end
		local appearance = spec.appearance or "standard"
		if appearance ~= "standard" and appearance ~= "emphasis" then
			error(`Facet {where}: appearance must be standard or emphasis`, 0)
		end
		local placement = spec.placement or "inline"
		if placement ~= "inline" and placement ~= "affixed" then
			error(`Facet {where}: placement must be inline or affixed`, 0)
		end
		if spec.icon ~= nil and type(spec.icon) ~= "boolean" and (type(spec.icon) ~= "string" or spec.icon == "") then
			error(`Facet {where}: icon must be true, false, or an icon name or image source`, 0)
		end
		local link = spec.link
		if link ~= nil then
			if type(link) ~= "table" then
				error(`Facet {where}: link must be \{ label, onActivate }`, 0)
			end
			parts.known(where, (link :: unknown) :: { [string]: unknown }, { "label", "onActivate" }, "link")
			if not parts.bound(ctx, link.label, "string") or type(link.onActivate) ~= "function" then
				error(`Facet {where}: link needs a label and an onActivate function`, 0)
			end
		end
		if spec.onDismiss ~= nil and type(spec.onDismiss) ~= "function" then
			error(`Facet {where}: onDismiss must be a function`, 0)
		end
		local size = ctx.read(spec.controlSize)
		if size ~= nil and size ~= "xsmall" and size ~= "compact" and size ~= "regular" and size ~= "large" then
			error(`Facet {where}: controlSize must be xsmall, compact, regular or large`, 0)
		end
		local actions: { Overlay.Action } = spec.actions or {}
		parts.checkActions(ctx, where, spec.actions, 2, { "Link", "Close" })
		local frames = runtime.host.frames
		local runService = ctx.config.services.RunService
		local prepares = frames ~= nil and runService ~= nil and runService.PreRender ~= nil
		local preparing = Compose.cell(prepares)
		local level = motion.level(ctx)
		local reveal = ctx.motionTiming("reveal")
		local present = Compose.cell(false)
		local leaving = Compose.cell(false)
		local travel = runtime.tween(function(use: ComposeTypes.Use): number
			return if use(present) then 1 else 0
		end, {
			seconds = function(_: ComposeTypes.Use): number
				return if present:peek() then reveal.enter else reveal.exit
			end,
			ease = ctx.motionEase("present"),
		})
		local shade = runtime.tween(function(use: ComposeTypes.Use): number
			return if use(present) then 1 else 0
		end, { seconds = ctx.metric("motion.reducedFade"), ease = ctx.motionEase("fade") })
		local function progress(use: ComposeTypes.Use?): number
			if read(preparing, use) then
				return 0
			end
			local current = level(use)
			if current == "limited" then
				return 1
			elseif current == "none" then
				return if read(present, use) then 1 else 0
			end
			return ctx.readSource(travel, use)
		end
		local emphasis = appearance == "emphasis"
		local status = "facet-status-" .. severity
		local offered = Compose.cell(0)
		local copyNatural = Compose.cell(0)
		local accessoryWidth = Compose.cell(0)
		local function panelCarve(use: ComposeTypes.Use?): { [string]: number }
			local package = if emphasis then nil else read<<Theme.ReadOnlyThemePackage?>>(ctx.config.theme, use)
			local chrome: { [string]: Theme.SkinLayer } = if package then package.chrome or {} else {}
			local recipe = chrome.panel
			local inset: Theme.Insets = if recipe then recipe.contentInsets or {} else {}
			return {
				left = math.max(8, inset.left or 0),
				right = math.max(8, inset.right or 0),
				top = math.max(8, inset.top or 0),
				bottom = math.max(8, inset.bottom or 0),
			}
		end
		local beside = Compose.formula(function(use: ComposeTypes.Use): boolean
			if link == nil and #actions == 0 then
				return true
			end
			local carve = panelCarve(use)
			local chrome = ctx.metric("targetSizes.minimum", use) * 2 + 4 * 8 + carve.left + carve.right - 16
			return use(copyNatural) + use(accessoryWidth) + chrome <= use(offered)
		end)
		local function lettering<N>(node: N & Instance): N & Instance
			if emphasis then
				node:AddTag(status)
			end
			return node
		end
		local copy: { Types.Child } = {}
		if spec.title ~= nil then
			local title = spec.title
			local heading = lettering(ctx.text({
				Name = "Title",
				Text = parts.words(ctx, title),
				TextWrapped = true,
				Size = D2.new(1, 0, 0, 0),
				AutomaticSize = E.AutomaticSize.Y,
			}))
			ctx.textRole(heading, "label")
			heading:AddTag("facet-strong")
			table.insert(copy, heading)
		end
		local message = lettering(ctx.text({
			Name = "Message",
			Text = parts.words(ctx, spec.message),
			TextWrapped = true,
			Size = D2.new(1, 0, 0, 0),
			AutomaticSize = E.AutomaticSize.Y,
		}))
		table.insert(copy, message)
		local measure = ctx.text({
			Name = "MessageMeasure",
			Text = parts.words(ctx, spec.message),
			TextWrapped = false,
			TextTransparency = 1,
			Size = D2.fromOffset(0, 0),
			AutomaticSize = E.AutomaticSize.None,
			Visible = false,
		})
		local natural = ctx.observe.TextBounds(measure)
		Compose.watch(function(use: ComposeTypes.Use)
			copyNatural:set(math.ceil(use(natural).X))
		end)
		table.insert(copy, measure)
		local copyFrame = ctx.column(copy, {
			Name = "Copy",
			Size = D2.new(1, 0, 0, 0),
			AutomaticSize = E.AutomaticSize.Y,
			Host.UIFlexItem {
				FlexMode = function(use: ComposeTypes.Use)
					return if use(beside) then E.UIFlexMode.Fill else E.UIFlexMode.None
				end,
			},
		})
		local bodyChildren: { GuiObject } = { copyFrame }
		if link ~= nil or #actions > 0 then
			local accessories: { Types.Child } = {}
			if link then
				local activate = link.onActivate
				table.insert(
					accessories,
					UI.Button "Link" {
						label = link.label,
						appearance = if emphasis then nil else "link",
						controlSize = spec.controlSize,
						onActivate = function(_input: InputObject?, _clicks: number?)
							activate()
						end,
					}
				)
			end
			for _, action in actions do
				table.insert(
					accessories,
					UI.Button {
						Name = action.id,
						label = action.label,
						enabled = action.enabled,
						busy = action.busy,
						role = if action.role == "destructive" then "destructive" else nil,
						appearance = if action.role == "default" and not emphasis then "emphasis" else nil,
						controlSize = spec.controlSize,
						onActivate = function(_input: InputObject?, _clicks: number?)
							action.onActivate()
						end,
					}
				)
			end
			local row = ctx.row(accessories, { Name = "Accessories" })
			local list = row:FindFirstChildWhichIsA("UIListLayout")
			if list then
				list.Wraps = true
				list.VerticalAlignment = E.VerticalAlignment.Center
			end
			local rowSize = ctx.observe.AbsoluteSize(row)
			Compose.watch(function(use: ComposeTypes.Use)
				accessoryWidth:set(use(rowSize).X)
			end)
			table.insert(bodyChildren, row)
		end
		local bodyProps: Types.CanvasGroupProps = {
			Name = "Body",
			GroupTransparency = function(use: ComposeTypes.Use)
				return if level(use) == "limited" then 1 - use(shade) else 0
			end,
			BackgroundTransparency = 1,
			Size = D2.new(0, 0, 0, 0),
			AutomaticSize = E.AutomaticSize.Y,
		}
		bodyProps[#bodyProps + 1] = Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill }
		bodyProps[#bodyProps + 1] = Host.UIListLayout {
			FillDirection = function(use: ComposeTypes.Use)
				return if use(beside) then E.FillDirection.Horizontal else E.FillDirection.Vertical
			end,
			VerticalAlignment = E.VerticalAlignment.Center,
			SortOrder = E.SortOrder.LayoutOrder,
			Padding = UD.new(0, 8),
		}
		for index, child in bodyChildren do
			runtime.decorate(child, { LayoutOrder = index })
			bodyProps[#bodyProps + 1] = child
		end
		local rowChildren: { Types.Child } = {}
		if spec.icon ~= false then
			local mark = ctx.icon(if type(spec.icon) == "string" then spec.icon else SEVERITIES[severity], {
				Name = "Icon",
				LayoutOrder = 1,
			})
			if not emphasis then
				mark:AddTag(ICON_TAGS[severity])
			end
			table.insert(rowChildren, mark)
		end
		local body = ctx.fade(bodyProps)
		table.insert(rowChildren, body)
		local gui = surfaces.service("GuiService")
		local noticeOwner = assert(Compose.currentOwner())
		local root: Frame
		local stopWaiting: (() -> ())? = nil
		local function stopWatching()
			local stop = stopWaiting
			stopWaiting = nil
			if stop then
				stop()
			end
		end
		Compose.cleanup(stopWatching)
		local function collapse(report: () -> ())
			if leaving:peek() then
				return
			end
			local function finish()
				leaving:set(false)
				report()
				if not Compose.owner.isDisposed(noticeOwner) then
					present:set(true)
				end
			end
			if frames == nil or level() == "none" or progress() <= 0 then
				finish()
				return
			end
			leaving:set(true)
			if gui and surfaces.within(ctx.selection.get(), root) then
				ctx.selection.set(nil)
			end
			present:set(false)
			stopWaiting = frames.onFrame(function()
				local current = level()
				if (current == "normal" and progress() > 0) or (current == "limited" and shade:peek() > 0) then
					return
				end
				stopWatching()
				finish()
			end)
		end
		if spec.onDismiss then
			local dismiss = spec.onDismiss
			table.insert(
				rowChildren,
				UI.Button "Close" {
					name = "Close",
					icon = "close",
					controlSize = spec.controlSize,
					Size = parts.closeTarget(ctx),
					AutomaticSize = E.AutomaticSize.None,
					LayoutOrder = 3,
					onActivate = function()
						collapse(dismiss)
					end,
				}
			)
		end
		local defaults: Types.FrameNativeProps = {
			Name = "Notice",
			Size = D2.new(1, 0, 0, 0),
			AutomaticSize = E.AutomaticSize.Y,
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			ZIndex = if placement == "affixed" then 50 else nil,
		}
		local native: Types.FrameProps = ctx.props(spec, NOTICE_KEYS, defaults)
		local restVisible = native.Visible
		native.Visible = function(use: ComposeTypes.Use): boolean
			return read(restVisible, use) ~= false
		end
		local restSize, restAutomatic, restClip, restInteractable =
			native.Size or D2.new(1, 0, 0, 0),
			native.AutomaticSize or E.AutomaticSize.Y,
			native.ClipsDescendants,
			native.Interactable
		local function carved(side: string): (ComposeTypes.Use) -> UDim
			return function(use: ComposeTypes.Use): UDim
				return UD.new(0, panelCarve(use)[side])
			end
		end
		local inset = Host.UIPadding {
			PaddingLeft = carved("left"),
			PaddingRight = carved("right"),
			PaddingTop = carved("top"),
			PaddingBottom = carved("bottom"),
		}
		local bodyExtent = ctx.observe.AbsoluteSize(body)
		local function settled(use: ComposeTypes.Use): boolean
			return progress(use) >= 1
		end
		native.AutomaticSize = function(use: ComposeTypes.Use): Enum.AutomaticSize
			return if settled(use) then read<<Enum.AutomaticSize>>(restAutomatic, use) else E.AutomaticSize.None
		end
		native.Size = function(use: ComposeTypes.Use): UDim2
			local rest = read<<UDim2>>(restSize, use)
			if settled(use) then
				return rest
			end
			local width = if typeof(rest) == "UDim2" then rest.X else UD.new(1, 0)
			local tallest = use(bodyExtent).Y
			for _, child in rowChildren do
				if typeof(child) == "Instance" and child ~= body and child:IsA("GuiObject") then
					tallest = math.max(tallest, child.Size.Y.Offset)
				end
			end
			local height = tallest + inset.PaddingTop.Offset + inset.PaddingBottom.Offset
			return D2.new(width.Scale, width.Offset, 0, math.floor(height * progress(use) + 0.5))
		end
		native.ClipsDescendants = function(use: ComposeTypes.Use): boolean
			return if settled(use) then read(restClip, use) == true else true
		end
		native.Interactable = function(use: ComposeTypes.Use): boolean
			return not use(leaving) and not use(preparing) and read(restInteractable, use) ~= false
		end
		root = Host.Frame(native)
		if not prepares then
			present:set(true)
		end
		surfaces.attach(root, {
			inset,
			ctx.corner(),
			Host.UIListLayout {
				FillDirection = E.FillDirection.Horizontal,
				VerticalAlignment = E.VerticalAlignment.Top,
				SortOrder = E.SortOrder.LayoutOrder,
				Padding = UD.new(0, 8),
			},
		})
		surfaces.attach(root, rowChildren)
		ctx.styled(root, "notice")
		ctx.styled(root, if emphasis then "status-" .. severity else "panel")
		if not emphasis then
			ctx.skin(root, "panel")
		end
		root:SetAttribute("NoticeSeverity", severity)
		local extent = ctx.observe.AbsoluteSize(root)
		Compose.watch(function(use: ComposeTypes.Use)
			offered:set(use(extent).X)
		end)
		Compose.watch(function(use: ComposeTypes.Use)
			root:SetAttribute("NoticeAccessories", if use(beside) then "beside" else "below")
		end)
		if prepares then
			preparation.begin(ctx, root)
			local ready = presentationReady(ctx, { body })
			Compose.watch(function(use: ComposeTypes.Use)
				if use(ready) and preparing:peek() then
					preparing:set(false)
					present:set(true)
					preparation.finish(ctx, root)
				end
			end)
		end
		if placement == "affixed" then
			local affix = affixModule or require("./nav_notice_affix")
			affixModule = affix
			affix(ctx, root, extent)
		end
		return root
	end)

	local buildBar: ((OverlayProps.NavBarSpec) -> Frame)? = nil
	UI.NavBar = ctx.construct("NavBar", function(spec: OverlayProps.NavBarSpec): Frame
		local build = buildBar
		if build == nil then
			local factory = barModule or require("./nav_notice_bar")
			barModule = factory
			local made = factory(ctx, UI, surfaces)
			buildBar = made
			return made(spec)
		end
		return build(spec)
	end)
end
