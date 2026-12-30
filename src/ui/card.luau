--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local values = require("./content_values")
local ContentProps = require("./content_props")
local ControlTypes = require("./control_types")
local InputProps = require("./input_props")
local cardArtwork = require("./card_artwork")
local cardFacts = require("./card_facts")
local cardLift = require("./card_lift")
local reducedMotion = require("./motion").reduced
local feedbackPaint = require("./feedback_paint")

local CARD_KEYS = table.freeze({
	"image",
	"artwork",
	"glyph",
	"layout",
	"title",
	"caption",
	"imageAspectRatio",
	"imageFraming",
	"onActivate",
	"primaryAction",
	"menu",
	"reveal",
	"browseTarget",
	"enabled",
	"controls",
	"ringTarget",
	"badges",
	"plate",
})
local CARD_TEXT_LINES = 2
local TITLE_ROOM = 120

local validate, nonempty, text = cardFacts.validate, cardFacts.nonempty, cardFacts.text

return function(ctx: Types.Context, UI: ControlTypes.Controls): ()
	local Host, Compose, read, runtime = ctx.Host, ctx.Compose, ctx.read, ctx.runtime
	local E, D2, D = ctx.types.Enum, ctx.types.UDim2, ctx.types.UDim
	local inactive = Compose.cell(false)
	local active = Compose.cell(true)
	local zero = Compose.cell(0)
	local unselected = Compose.cell<<GuiObject?>>(nil)
	local noActions: ComposeTypes.Value<{ ComposeTypes.ReadOnlyValue<boolean> }> = Compose.cell({})
	local function sharedFormula<T>(compute: (ComposeTypes.Use) -> T): () -> ComposeTypes.ReadOnlyValue<T>
		local held: ComposeTypes.ReadOnlyValue<T>? = nil
		return function(): ComposeTypes.ReadOnlyValue<T>
			if held == nil then
				held = Compose.withOwner(ctx.lifetime, function()
					return Compose.formula(compute)
				end)
			end
			return assert(held)
		end
	end
	local function spaceS(use: ComposeTypes.Use): UDim
		return D.new(0, ctx.metric("space.s", use))
	end
	local getSpaceS = sharedFormula(spaceS)
	local getSpaceXS = sharedFormula(function(use: ComposeTypes.Use): UDim
		return D.new(0, ctx.metric("space.xs", use))
	end)
	local getNegTuck = sharedFormula(function(use: ComposeTypes.Use): UDim
		return D.new(0, -2 * ctx.metric("radii.panel", use))
	end)
	local lifts = cardLift(ctx)
	local buildArtwork = cardArtwork(ctx, UI)
	local inLayout = lifts.inLayout
	local function refuse(): boolean
		return false
	end
	local function ignore() end
	local function within(node: Instance?, ancestor: Instance): boolean
		return node ~= nil and (node == ancestor or node:IsDescendantOf(ancestor))
	end

	UI.Card = ctx.construct("Card", function(spec: ContentProps.CardSpec): Frame
		local facts = validate(ctx, spec)
		local media, row, plate, slot, ratio = facts.media, facts.row, facts.plate, facts.slot, facts.ratio
		local above = media and not row
		local function plated(node: GuiObject, shadow: boolean)
			if plate then
				node:AddTag("facet-plate-" .. plate)
				if shadow and slot then
					ctx.skin(node, slot)
				end
			end
		end
		local function thumb(use: ComposeTypes.Use): number
			return ctx.controlSize(ctx.config.controlSize, "height", use)
		end
		local reveal = spec.reveal or "automatic"
		local menu, badges = spec.menu, spec.badges
		local revealing = spec.primaryAction ~= nil or menu ~= nil
		local needChecks = spec.controls ~= nil
			or type(spec.title) ~= "string"
			or (spec.image ~= nil and type(spec.image) ~= "string")
			or (spec.caption ~= nil and type(spec.caption) ~= "string")
		local checks = if needChecks then values(ctx, "Card") else nil
		local title = if type(spec.title) == "string"
			then spec.title
			else assert(checks).legal<<string>>("title", spec.title, nonempty, "must be a nonempty string")
		local image = if spec.image == nil
			then ""
			elseif type(spec.image) == "string" then spec.image
			else assert(checks).legal<<string>>("image", spec.image, nonempty, "must be a nonempty image string")
		local caption = if spec.caption == nil
			then ""
			elseif type(spec.caption) == "string" then spec.caption
			else assert(checks).legal<<string>>("caption", spec.caption, text, "must be a string")
		local enabled = function(use: ComposeTypes.Use?): boolean
			return read(spec.enabled, use) ~= false
		end
		local gui = ctx.config.services.GuiService
		local input = ctx.config.services.UserInputService
		local hasStop = spec.onActivate ~= nil or spec.browseTarget ~= nil
		local selected: ComposeTypes.ReadOnlyValue<GuiObject?> = if gui then ctx.selection.observe() else unselected
		local needsTouch = revealing or (reveal ~= "always" and hasStop)
		local touchEnabled = if input and needsTouch then ctx.observe.TouchEnabled(input) else inactive
		local preferred = if input then ctx.observe.PreferredInput(input) else nil
		local function prefersTouch(use: ComposeTypes.Use): boolean
			return preferred ~= nil and use(preferred) == E.PreferredInput.Touch
		end
		local hovered = Compose.cell(false)
		local entered, menuOpen =
			if revealing then Compose.cell(false) else inactive, if menu then Compose.cell(false) else inactive
		local pressingBody = if spec.onActivate then Compose.cell(false) else inactive
		local reduced = reducedMotion(ctx)
		local root: Frame? = nil
		local actionStates = if revealing then Compose.cell({}) else noActions
		local focusWithin = if not gui
			then inactive
			else Compose.formula(function(use: ComposeTypes.Use): boolean
				local node, card = use(selected), root
				return node ~= nil and card ~= nil and within(node, card)
			end)
		local browsing = if not spec.browseTarget
			then inactive
			else Compose.formula(function(use: ComposeTypes.Use): boolean
				local node = use(selected)
				local target: Instance? = if spec.browseTarget then spec.browseTarget() else nil
				return node ~= nil and target ~= nil and node == target
			end)
		local pressing = if not revealing
			then pressingBody
			else Compose.formula(function(use: ComposeTypes.Use): boolean
				if use(pressingBody) then
					return true
				end
				for _, state in use(actionStates) do
					if use(state) then
						return true
					end
				end
				return false
			end)
		local engaged = Compose.formula(function(use: ComposeTypes.Use): boolean
			return use(hovered) or use(focusWithin) or use(pressing) or use(menuOpen) or use(entered) or use(browsing)
		end)
		local touch = function(use: ComposeTypes.Use): boolean
			return use(touchEnabled) == true or prefersTouch(use)
		end
		local inFlow = function(use: ComposeTypes.Use): boolean
			return reveal == "always" or not hasStop or touch(use)
		end
		local trailing, span, natural =
			if row then Compose.cell(0) else zero,
			if row then Compose.cell(0) else zero,
			if row then Compose.cell(0) else zero
		local inline = function(use: ComposeTypes.Use): boolean
			if not (row and reveal == "always") then
				return false
			end
			local taken = use(natural) + thumb(use) + 4 * ctx.metric("space.s", use)
			return use(span) <= 0 or use(span) - taken >= TITLE_ROOM
		end
		local revealed = if reveal == "always" or not hasStop
			then active
			else Compose.formula(function(use: ComposeTypes.Use): boolean
				return touch(use) or use(engaged)
			end)
		local lifting = Compose.formula(function(use: ComposeTypes.Use): boolean
			if prefersTouch(use) then
				return false
			end
			return use(engaged)
		end)
		local scale = lifts.scale(lifting, reduced, spec.controls ~= nil)
		local actions = if revealing
			then require("./card_actions")(ctx, UI, {
				spec = spec,
				fades = reveal ~= "always" and hasStop,
				media = media,
				enabled = enabled,
				revealed = revealed,
				reduced = reduced,
				trailing = trailing,
				natural = natural,
				entered = entered,
				menuOpen = menuOpen,
				states = actionStates,
				plated = plated,
				within = within,
			})
			else nil
		if spec.controls then
			spec.controls.enterActions = if actions then actions.enter else refuse
			spec.controls.leaveActions = if actions then actions.leave else ignore
			spec.controls.engaged = engaged
			spec.controls.revealed = revealed
			spec.controls.scale = scale
			spec.controls.lifting = lifting
			spec.controls.diagnostics = assert(checks).list
		end
		local badgeLayer: Frame? = nil
		local moved = function(_: ComposeTypes.Use): { string }
			return {}
		end
		if badges then
			badgeLayer, moved = require("./card_badges")(ctx, UI, badges)
		end
		local artwork = buildArtwork(spec, image, media, row, ratio)
		if badgeLayer then
			badgeLayer.Parent = artwork
		end
		local subtitle: Types.Input<string> = if not badges
			then caption
			else function(use: ComposeTypes.Use): string
				local rest = read<<string>>(caption, use)
				local parts: { string } = {}
				for _, label in moved(use) do
					if not string.find(string.lower(rest), string.lower(label), 1, true) then
						table.insert(parts, label)
					end
				end
				if rest ~= "" then
					table.insert(parts, rest)
				end
				return table.concat(parts, " · ")
			end
		local liveTheme = Compose.isValue(ctx.config.theme) or type(ctx.config.theme) == "function"
		local staticSide = if not liveTheme then D.new(0, ctx.metric("space.s")) else nil
		local staticZero = D.new(0, 0)
		local sharedSide: Types.Input<UDim> = if staticSide ~= nil then staticSide else getSpaceS()
		local function closing(use: ComposeTypes.Use): UDim
			return D.new(
				0,
				if above
						and read<<string>>(subtitle, use) == ""
						and (not revealing or not inFlow(use))
					then ctx.metric("space.s", use)
					else 0
			)
		end
		local staticClosing: Types.Input<UDim> = if not above
				or (type(subtitle) == "string" and subtitle ~= "")
			then staticZero
			else closing
		local function inset(bottom: boolean): UIPadding
			return Host.UIPadding {
				PaddingLeft = if row
					then function(use: ComposeTypes.Use): UDim
						return D.new(0, 2 * ctx.metric("space.s", use) + thumb(use))
					end
					else sharedSide,
				PaddingRight = if row
					then function(use: ComposeTypes.Use): UDim
						return D.new(0, ctx.metric("space.s", use) + use(trailing))
					end
					else sharedSide,
				PaddingTop = if above or bottom then nil else sharedSide,
				PaddingBottom = if bottom then sharedSide else staticClosing,
			}
		end
		local titleLabel = ctx.text({
			Name = "Title",
			LayoutOrder = 2,
			Text = title,
			Size = D2.fromScale(1, 0),
			AutomaticSize = E.AutomaticSize.Y,
			TextWrapped = true,
			TextTruncate = E.TextTruncate.AtEnd,
			inset(false),
		}, nil, "label", if row then 1 else CARD_TEXT_LINES)
		local captionLabel: TextLabel?
		if spec.caption ~= nil or badges ~= nil then
			local label = ctx.text({
				Name = "Caption",
				LayoutOrder = 3,
				Text = subtitle,
				Visible = if type(subtitle) == "string"
					then subtitle ~= ""
					else function(use: ComposeTypes.Use): boolean
						return read<<string>>(subtitle, use) ~= ""
					end,
				Size = D2.fromScale(1, 0),
				AutomaticSize = E.AutomaticSize.Y,
				TextWrapped = true,
				TextTruncate = E.TextTruncate.AtEnd,
				inset(true),
			}, nil, "caption", if row then 1 else CARD_TEXT_LINES)
			label:AddTag("facet-secondary")
			captionLabel = label
		end
		local bodyChildren: { Types.Child } = {
			Host.UIPadding {
				PaddingLeft = D.new(0, 0),
				PaddingRight = D.new(0, 0),
				PaddingTop = D.new(0, 0),
				PaddingBottom = D.new(0, 0),
			},
			Host.UIListLayout {
				FillDirection = E.FillDirection.Vertical,
				SortOrder = E.SortOrder.LayoutOrder,
				Padding = if not liveTheme then D.new(0, ctx.metric("space.xs")) else getSpaceXS(),
			},
			if row then Host.Folder "Leading" { artwork } else artwork,
			titleLabel,
		}
		if row then
			table.insert(
				bodyChildren,
				Host.UISizeConstraint "RowFloor" {
					MinSize = function(use: ComposeTypes.Use): Vector2
						local clear = if use(trailing) > 0 then 2 else 1
						return ctx.types.Vector2.new(0, thumb(use) + clear * ctx.metric("space.s", use))
					end,
				}
			)
		end
		if captionLabel then
			table.insert(bodyChildren, captionLabel)
		end
		local body: GuiObject
		if spec.onActivate then
			local onActivate = spec.onActivate
			local props: InputProps.ButtonProps = {
				Name = "Body",
				LayoutOrder = 1,
				label = "",
				name = title,
				Size = D2.fromScale(1, 0),
				AutomaticSize = E.AutomaticSize.Y,
				enabled = enabled,
				onActivate = function(input: InputObject?)
					onActivate(input)
				end,
				onPointerDown = function()
					pressingBody:set(true)
				end,
				onPointerUp = function()
					pressingBody:set(false)
				end,
				onPointerCancel = function()
					pressingBody:set(false)
				end,
			}
			for _, child in bodyChildren do
				props[#props + 1] = child
			end
			if slot and media then
				ctx.skinSlots[props] = slot
			end
			local button = UI.Button(props)
			button:AddTag("facet-panel")
			body = button
			runtime.mount(function()
				return Host.UIShadow {
					Name = "LiftShadow",
					Enabled = lifting,
				}
			end, button)
		else
			local props: Types.FrameProps = {
				Name = "Body",
				LayoutOrder = 1,
				Size = D2.fromScale(1, 0),
				AutomaticSize = E.AutomaticSize.Y,
				Attributes = {
					label = title,
				},
			}
			for _, child in bodyChildren do
				props[#props + 1] = child
			end
			body = ctx.styled(Host.Frame(props), "panel")
		end
		ctx.styled<<GuiObject>>(body, "card-body")
		body:AddTag("facet-card-part")
		if media then
			plated(body, spec.onActivate == nil)
		end
		local liftScale = Host.UIScale {
			Name = "Lift",
			Scale = function(use: ComposeTypes.Use): number
				local factor = use(scale)
				return if inLayout(root) then 1 else factor
			end,
		}
		local layout = Host.UIListLayout {
			FillDirection = E.FillDirection.Vertical,
			SortOrder = E.SortOrder.LayoutOrder,
			Padding = if not liveTheme
				then D.new(0, if reveal == "always" then ctx.metric("space.s") else -2 * ctx.metric("radii.panel"))
				elseif reveal == "always" then getSpaceS()
				else getNegTuck(),
		}
		local card = Host.Frame(ctx.props(spec, CARD_KEYS, {
			Name = "Card",
			BackgroundTransparency = if media then 1 else nil,
			Size = D2.fromScale(1, 0),
			AutomaticSize = E.AutomaticSize.Y,
			MouseEnter = function()
				hovered:set(true)
			end,
			MouseLeave = function()
				hovered:set(false)
			end,
			Attributes = {
				FacetReveal = reveal,
				FacetRevealed = if reveal == "always" or not hasStop then true else revealed,
				FacetEngaged = engaged,
				FacetLifting = lifting,
				FacetHovered = hovered,
				FacetFocusWithin = if gui then focusWithin else false,
				FacetPressing = if spec.onActivate or revealing then pressing else false,
				FacetBrowsing = if spec.browseTarget then browsing else false,
				FacetEntered = if revealing then entered else false,
				FacetMenuOpen = if menu then menuOpen else false,
				FacetBody = if spec.onActivate then "button" else "informational",
			},
			layout,
			body,
			liftScale,
			Compose.show(function(use: ComposeTypes.Use): boolean
				local active = use(lifting) or use(scale) ~= 1
				return active and not reduced(use) and inLayout(root)
			end, function()
				feedbackPaint(
					ctx,
					assert(root),
					Host.UIScale { Name = "PaintLift", Scale = scale },
					{ Size = spec.Size, AutomaticSize = spec.AutomaticSize or E.AutomaticSize.Y, reflow = true }
				)
				return Compose.fragment(function(): { ComposeTypes.Node }
					return {}
				end)
			end),
			if actions then actions.content(inline, inFlow) else nil,
		}))
		if not media then
			ctx.styled(card, "panel")
			card:AddTag("facet-card-text")
			Host.UIPadding { Parent = Compose.static(card) }
			plated(card, true)
		end
		root = card
		if row and reveal == "always" and revealing then
			local size = ctx.layoutSize(card)
			Compose.watch(function(use: ComposeTypes.Use)
				span:set(use(size).X)
			end)
		end
		local extent: ComposeTypes.ReadOnlyValue<Vector2>? = if spec.onActivate or spec.controls
			then ctx.observe.AbsoluteSize(card)
			else nil
		if spec.onActivate then
			local bodyExtent = ctx.observe.AbsoluteSize(body)
			local ringed = if spec.ringTarget == "media" then ctx.observe.AbsoluteSize(artwork) else assert(extent)
			local ratio = Compose.formula(function(use: ComposeTypes.Use): number
				local bodyHeight = use(bodyExtent).Y
				return if bodyHeight > 0 then use(ringed).Y / bodyHeight else 1
			end)
			Compose.watch(function(use: ComposeTypes.Use)
				body:SetAttribute("FacetFocusHeight", use(ratio))
			end)
		end
		if spec.Position == nil then
			lifts.anchor(card, spec, scale)
		end
		if spec.controls then
			local measured = assert(extent)
			spec.controls.revealExtent = Compose.formula(function(use: ComposeTypes.Use): { body: number }
				return { body = use(measured).Y }
			end)
		end
		if spec.browseTarget then
			lifts.follow(spec.browseTarget, selected, scale)
		end
		if actions then
			actions.wire(card)
		end
		return card
	end)
end
