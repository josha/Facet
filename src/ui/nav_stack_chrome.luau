--!strict
local Types = require("./types")
local Nav = require("./navigation_types")
local dragSession = require("./drag_session")
local ComposeTypes = require("../vendor/compose/src/core")
local parts = require("./overlay_parts")
local adaptive = require("./adaptive")
local pageBack = require("./nav_page_back")
local ControlTypes = require("./control_types")
local NavigationProps = require("./navigation_props")
local pageLayers = require("./nav_page_layers")
local fontReadiness = require("./font_readiness")
local textMeasure = require("./text_measure")

local function bar(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	pushed: boolean,
	titleText: Types.ValueString?,
	backLabel: Types.ValueString?,
	chrome: (ComposeTypes.Use?) -> number,
	chromeVisible: (ComposeTypes.Use?) -> boolean,
	pop: () -> ()
): Frame
	local Host, Compose, runtime = ctx.Host, ctx.Compose, ctx.runtime
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	local prepareTitle = runtime.host.frames ~= nil and ctx.config.services.RunService ~= nil
	local titleReady = Compose.cell(not prepareTitle)
	local title = ctx.text({
		Visible = titleReady,
		Name = "Title",
		Text = titleText or "",
		Size = D2.fromScale(1, 1),
		TextTruncate = E.TextTruncate.AtEnd,
		TextXAlignment = if pushed then E.TextXAlignment.Center else E.TextXAlignment.Left,
	})
	runtime.mount(function()
		local function inset(use: ComposeTypes.Use): UDim
			return ctx.types.UDim.new(0, ctx.controlSize(nil, "paddingX", use))
		end
		return Host.UIPadding { PaddingLeft = inset, PaddingRight = inset }
	end, title)
	local navigationBar = Host.Frame "NavigationBar" {
		BackgroundTransparency = 1,
		Size = function(use: ComposeTypes.Use)
			return D2.new(1, 0, 0, chrome(use))
		end,
		Visible = chromeVisible,
		title,
		Compose.show(function(use: ComposeTypes.Use)
			return chromeVisible(use) and pushed
		end, function()
			return parts.back(ctx, UI, backLabel, pop, {
				AnchorPoint = V2.new(0, 0.5),
				Position = D2.fromScale(0, 0.5),
			})
		end),
	}
	if not pushed then
		local barSize = ctx.observe.AbsoluteSize(navigationBar)
		Compose.watch(function(use: ComposeTypes.Use)
			local large = adaptive.sizeClass(use(barSize).X) ~= "compact"
			ctx.textRole(title, if large then "title" else "heading")
		end)
	else
		ctx.textRole(title, "heading")
	end
	if prepareTitle then
		local fontsReady = fontReadiness(ctx, { title })
		local settled = runtime.settled {
			ready = function(): boolean
				return navigationBar.AbsoluteSize.X > 0
					and fontsReady()
					and not textMeasure.pending(title)
					and (title.Text == "" or title.TextBounds.X > 0 and title.TextBounds.Y > 0)
			end,
			sample = function(): string
				return `{navigationBar.AbsoluteSize}:{title.AbsoluteSize}:{title.TextBounds}:{title:GetStyled(
					"TextSize"
				)}:{title:GetStyled("FontFace")}`
			end,
		}
		Compose.watch(function(use: ComposeTypes.Use)
			titleReady:set(use(settled))
		end)
	end
	return navigationBar
end

local function back<P>(
	ctx: Types.Context,
	surfaces: Nav.Surfaces,
	layers: pageLayers.PageLayers,
	spec: NavigationProps.NavigationStackSpec<P>,
	root: Frame,
	depth: number,
	selectedObject: ComposeTypes.ReadOnlyValue<GuiObject?>,
	moving: ComposeTypes.ReadOnlyValue<boolean>,
	pop: () -> ()
): ()
	local Compose, runtime, read = ctx.Compose, ctx.runtime, ctx.read
	local E = ctx.types.Enum
	local swipeOrigin: number? = nil
	local swipeBlocked = false
	local drag = dragSession(ctx)
	local stackUnit = ctx.layoutUnit(root)
	runtime.decorate(root, {
		Active = function(use: ComposeTypes.Use): boolean
			local path = use(spec.path)
			local entry = path[#path]
			local destination = if entry then spec.destinations[entry.id] else spec.root
			return read(spec.Active, use) == true
				or (
					entry ~= nil
					and destination ~= nil
					and (read(destination.chrome, use) or read(spec.chrome, use)) == "hidden"
				)
		end,
	})
	runtime.connect(root, "InputBegan", function(input: InputObject)
		swipeOrigin = if input.UserInputType == E.UserInputType.Touch then input.Position.X else nil
		swipeBlocked = drag.state:peek() ~= nil
	end)
	Compose.watch(function(use: ComposeTypes.Use)
		if use(drag.state) ~= nil and swipeOrigin ~= nil then
			swipeBlocked = true
		end
	end)
	runtime.connect(root, "TouchSwipe", function(direction: Enum.SwipeDirection, touches: number)
		local path = spec.path:peek()
		local entry = path[#path]
		local destination = if entry then spec.destinations[entry.id] else spec.root
		local origin = swipeOrigin
		swipeOrigin = nil
		if
			direction == E.SwipeDirection.Right
			and touches == 1
			and entry
			and destination ~= nil
			and origin ~= nil
			and origin >= root.AbsolutePosition.X
			and origin <= root.AbsolutePosition.X + ctx.metric("controls.navigationBack.swipeEdge") * stackUnit:peek()
			and not moving:peek()
			and not swipeBlocked
			and (read(destination.chrome) or read(spec.chrome)) == "hidden"
			and dragSession(ctx).state:peek() == nil
		then
			pop()
		end
	end)
	if ctx.action then
		local drag = dragSession(ctx)
		root:SetAttribute("FacetNavigationStack", true)
		local nesting = Compose.cell(depth)
		local function enabled(use: ComposeTypes.Use): boolean
			return use(drag.state) == nil
				and #use(spec.path) > 0
				and (use(nesting) == 0 or surfaces.within(use(selectedObject), root))
		end
		pageBack.offer(ctx, root, enabled, pop)
		local _, context = ctx.action(
			root,
			"NavigationBack",
			{ "Escape", "ButtonB" },
			enabled,
			pop,
			{ priority = 1000 + depth }
		)
		layers.nest(root, context, function(count: number)
			nesting:set(count)
		end)
	end
end

return { bar = bar, back = back }
