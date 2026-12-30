--!strict
local geometry = require("./nav_radial_geometry")
local Types = require("./types")
local Radial = require("./radial_types")
local Navigation = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local MenuTypes = require("./nav_radial_menu")
local ArrangementTypes = require("./nav_radial_layout")
local Paint = require("./nav_radial_sector_paint")

local paintSector, setTag, remember = Paint.paint, Paint.setTag, Paint.remember

return function<V>(
	ctx: Types.Context,
	UI: MenuTypes.Controls,
	surfaces: Navigation.Surfaces,
	menu: MenuTypes.Menu<V>,
	arrangement: ArrangementTypes.Arrangement<V>,
	layoutUnit: ComposeTypes.ReadOnlyValue<number>,
	shared: Paint.Shared<V>
): (ComposeTypes.ReadOnlyValue<string>) -> Instance
	local Host, Compose, runtime, read = ctx.Host, ctx.Compose, ctx.runtime, ctx.read
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	local spec, session = menu.spec, menu.session
	local reduced, appearance = menu.reduced, menu.appearance
	local placements: { [Radial.CaptionPlacement]: { anchor: Vector2, at: Vector2, gap: Vector2 } } = {
		below = { anchor = V2.new(0.5, 0), at = V2.new(0.5, 1), gap = V2.new(0, 1) },
		above = { anchor = V2.new(0.5, 1), at = V2.new(0.5, 0), gap = V2.new(0, -1) },
		leading = { anchor = V2.new(1, 0.5), at = V2.new(0, 0.5), gap = V2.new(-1, 0) },
		trailing = { anchor = V2.new(0, 0.5), at = V2.new(1, 0.5), gap = V2.new(1, 0) },
		topLeading = { anchor = V2.new(1, 1), at = V2.new(0, 0), gap = V2.new(1, 1) },
		topTrailing = { anchor = V2.new(0, 1), at = V2.new(1, 0), gap = V2.new(-1, 1) },
	}
	local function inside(start: number, length: number, room: number, margin: number): number
		local last = room - margin - length
		return if last < margin then margin - start else math.clamp(start, margin, last) - start
	end
	local chosen: Radial.CaptionPlacement = spec.captionPlacement or "below"
	local placement = placements[chosen]
	assert(
		placement,
		"Facet.RadialMenu: captionPlacement must be below, above, leading, trailing, topLeading or topTrailing"
	)
	local captionAnchor, captionAt, captionGap = placement.anchor, placement.at, placement.gap
	local preferred, candidate, naming = menu.preferred, menu.candidate, menu.naming
	local center = arrangement.center
	local captionPadding, wordWidths, sectors, fallback =
		arrangement.captionPadding, arrangement.wordWidths, arrangement.sectors, arrangement.fallback
	local captionWidths = arrangement.captionWidths
	local playback, spread, transparency = shared.playback, shared.spread, shared.transparency
	local buttons, iconic, iconSide, focus = shared.buttons, shared.iconic, shared.iconSide, shared.focus
	local ringFits: ComposeTypes.Value<Paint.RingFits> = Compose.cell({})
	return function(key: ComposeTypes.ReadOnlyValue<string>): Instance
		local current = Compose.cell<<Radial.Sector<V>?>>(nil)
		local fittedShape = Compose.cell<<Radial.SectorShape?>>(nil)
		local painted = Compose.cell(false)
		local present = Compose.formula(function(use: ComposeTypes.Use): Radial.Sector<V>?
			local entries = use(sectors)
			for sectorIndex = 1, #entries do
				local sector = entries[sectorIndex]
				if sector.key == use(key) then
					return sector
				end
			end
			return nil
		end)
		Compose.watch(function(use: ComposeTypes.Use)
			local sector = use(present)
			if sector then
				current:set(sector)
			end
		end)
		return Host.Frame("SectorSlot" .. key:peek())({
			BackgroundTransparency = 1,
			Visible = painted,
			Interactable = function(use: ComposeTypes.Use)
				return use(present) ~= nil
			end,
			LayoutOrder = function(use: ComposeTypes.Use)
				local sector = use(current)
				return if sector then sector.index else 0
			end,
			Size = function(use: ComposeTypes.Use)
				local sector = use(current)
				return if sector and sector.list then D2.new(1, 0, 0, 44) else D2.fromScale(1, 1)
			end,
			Compose.presence(function(use: ComposeTypes.Use)
				return use(present)
			end, function(branchPhase: Navigation.PresencePhase)
				local function currentSector(use: ComposeTypes.Use?): Radial.Sector<V>
					return assert(if use then use(current) else current:peek())
				end
				local function labelText(use: ComposeTypes.Use): string
					return read<<string?>>(currentSector(use).item.label, use) or ""
				end
				painted:set(true)
				Compose.cleanup(function()
					painted:set(false)
				end)
				local entered = Compose.cell(false)
				local opacity = runtime.tween(function(use: ComposeTypes.Use)
					return if use(entered) and not use(branchPhase.exiting) then 1 else 0
				end, { seconds = ctx.metric("motion.radial.exit") })
				local arrival = runtime.tween(function(use: ComposeTypes.Use)
					return if use(entered) then 1 else 0
				end, { seconds = ctx.metric("motion.radial.slot") })
				local sector = assert(currentSector())
				local from = session.branchOrigin
				local branch = if from and from.path == table.concat(sector.path, "/") then from.shape else nil
				local centred = branch == nil and playback.completed:peek()
				local function unfold(use: ComposeTypes.Use, shape: Radial.SectorShape): Radial.SectorShape
					local parent = assert(branch)
					local present = ctx.motionEase("present", use)
					local p = if use(branchPhase.exiting) then 1 - present(1 - use(opacity)) else present(use(arrival))
					local start = ctx.metric("motion.unfoldStart", use)
					local factor = start + (1 - start) * p
					local middle = (parent.inner + parent.outer) / 2
					local radius = middle + (math.sqrt(shape.x * shape.x + shape.y * shape.y) - middle) * p
					local angle = parent.angle + geometry.delta(shape.angle, parent.angle) * factor
					local result = table.clone(shape)
					result.angle, result.span = angle, shape.span * factor
					result.inner = parent.inner + (shape.inner - parent.inner) * p
					result.outer = parent.outer + (shape.outer - parent.outer) * p
					result.x = math.sin(math.rad(angle)) * radius
					result.y = -math.cos(math.rad(angle)) * radius
					return result
				end
				local function moving(use: ComposeTypes.Use, live: Radial.Sector<V>): boolean
					return (branch ~= nil or centred) and not live.list and not reduced(use)
				end
				local function travel(use: ComposeTypes.Use, live: Radial.Sector<V>): (number, number)
					if not moving(use, live) then
						return 0, 0
					end
					if branch then
						local shown = unfold(use, live)
						return shown.x - live.x, shown.y - live.y
					end
					local amount = ctx.metric("motion.materialize.branch", use) * (1 - use(arrival))
					return -live.x * amount, -live.y * amount
				end
				local function chosen(use: ComposeTypes.Use): boolean
					local live = currentSector(use)
					return use(candidate) == live.key
						or use(focus.current) == live.key
						or read(live.item.checked, use) == true
						or (live.item.selected ~= nil and read(live.item.selected, use) == live.item.value)
				end
				local function box(use: ComposeTypes.Use, live: Radial.Sector<V>): (number, number)
					if appearance == "buttons" then
						local diameter = math.max(
							44,
							live.size,
							if iconic(use, live) then 0 else (use(wordWidths)[live.key] or 0) + captionPadding(use)
						)
						return diameter, diameter
					end
					local iconOnly = iconic(use, live)
					local bounds = geometry.labelBounds(use(fittedShape) or live, if iconOnly then 160 else 40)
					return if iconOnly then bounds.h else bounds.w, bounds.h
				end
				local button = UI.Button {
					Name = sector.id,
					corners = if appearance == "buttons" then "pill" else nil,
					appearance = if appearance == "wedges" then "utility" else nil,
					ClipsDescendants = appearance == "wedges",
					label = function(use: ComposeTypes.Use)
						local live = currentSector(use)
						return if iconic(use, live) then "" else read<<string?>>(live.item.label, use) or ""
					end,
					name = labelText,
					icon = sector.item.icon or (sector.item.compactLabel and sector.item.compactLabel.icon),
					AnchorPoint = function(use: ComposeTypes.Use)
						return if currentSector(use).list then V2.zero else V2.new(0.5, 0.5)
					end,
					BackgroundTransparency = if appearance == "wedges" or spec.buttonSurface == "none"
						then function(use: ComposeTypes.Use): number
							return if use(fallback) then 0 else 1
						end
						else nil,
					LayoutOrder = function(use: ComposeTypes.Use)
						return currentSector(use).index
					end,
					InputBegan = function(input: InputObject)
						menu.beginPointer(input)
					end,
					MouseEnter = function()
						if
							not session.capture
							and not session.analog
							and (preferred == nil or preferred:peek() ~= E.PreferredInput.Touch)
						then
							candidate:set(currentSector().key)
							naming:set(menu.pointing())
						end
					end,
					MouseLeave = function()
						if not session.capture and not session.analog then
							candidate:set(nil)
							naming:set(false)
						end
					end,
					AutomaticSize = E.AutomaticSize.None,
					Position = function(use: ComposeTypes.Use)
						local at, live = use(center), currentSector(use)
						if live.list then
							return D2.fromOffset(0, 0)
						end
						local scale = spread(use)
						local dx, dy = travel(use, live)
						return D2.fromOffset(at.X + live.x * scale + dx, at.Y + live.y * scale + dy)
					end,
					Size = function(use: ComposeTypes.Use)
						local live = currentSector(use)
						if live.list then
							return D2.new(1, -8, 0, 44)
						end
						local width, height = box(use, live)
						return D2.fromOffset(width, height)
					end,
					TextWrapped = false,
					enabled = function(use: ComposeTypes.Use)
						return read(currentSector(use).item.enabled, use) ~= false
					end,
					selected = chosen,
					onActivate = function(input: InputObject?)
						menu.nativeActivate(currentSector(), input)
					end,
					SelectionGained = function()
						focus.focus(currentSector().key)
						candidate:set(currentSector().key)
					end,
					ZIndex = 105,
				}
				button:AddTag("facet-radial-label")
				Compose.watch(function(use: ComposeTypes.Use)
					setTag(button, "facet-radial-row", use(fallback))
				end)
				buttons[sector.key] = button
				if spec.captions and appearance == "buttons" then
					local words = ctx.text({
						Name = "Text",
						Text = labelText,
						Size = D2.fromOffset(0, 0),
						AutomaticSize = E.AutomaticSize.XY,
						TextWrapped = false,
						Interactable = false,
						ZIndex = 107,
					})
					ctx.textRole(words, "caption")
					local wordBounds = ctx.layoutBounds(words, layoutUnit)
					local plate = ctx.styled(
						Host.Frame {
							Name = "ItemCaption",
							AnchorPoint = captionAnchor,
							Position = function(use: ComposeTypes.Use): UDim2
								local gap = ctx.metric("space.xs", use)
								local x, y = captionGap.X * gap, captionGap.Y * gap
								local live, bounds, room =
									currentSector(use), use(wordBounds), use(arrangement.viewport)
								if not live.list and bounds.X > 0 and room.X > 0 and room.Y > 0 then
									local at, scale = use(center), spread(use)
									local dx, dy = travel(use, live)
									local width, height = box(use, live)
									local plateWidth, plateHeight = bounds.X + 16, bounds.Y + 8
									x += inside(
										at.X
											+ live.x * scale
											+ dx
											+ (captionAt.X - 0.5) * width
											+ x
											- captionAnchor.X * plateWidth,
										plateWidth,
										room.X,
										gap
									)
									y += inside(
										at.Y
											+ live.y * scale
											+ dy
											+ (captionAt.Y - 0.5) * height
											+ y
											- captionAnchor.Y * plateHeight,
										plateHeight,
										room.Y,
										gap
									)
								end
								return D2.new(captionAt.X, x, captionAt.Y, y)
							end,
							Size = D2.fromOffset(0, 0),
							AutomaticSize = E.AutomaticSize.XY,
							Interactable = false,
							Visible = function(use: ComposeTypes.Use): boolean
								local live = currentSector(use)
								return not live.list and iconic(use, live)
							end,
							ZIndex = 106,
							ctx.padding(8, 4),
						},
						"tooltip"
					)
					surfaces.attach(plate, { words })
					surfaces.attach(button, { plate })
				end
				local floor = button:FindFirstChildWhichIsA("UISizeConstraint")
				if floor then
					floor:Destroy()
				end
				local glyph = button:FindFirstChild("LeadingIcon", true)
				if glyph then
					runtime.decorate(glyph, {
						Visible = function(use: ComposeTypes.Use)
							local live = currentSector(use)
							return live.list or iconic(use, live)
						end,
						Size = function(use: ComposeTypes.Use): UDim2
							local live = currentSector(use)
							local theme = ctx.controlSize(nil, "iconSize", use)
							if live.list or not iconic(use, live) then
								return D2.fromOffset(theme, theme)
							end
							local width, height = box(use, live)
							local room = math.min(width, height)
							local side = math.min(iconSide(use), math.max(room - 4, theme))
							return D2.fromOffset(side, side)
						end,
					})
				end
				Compose.watch(function(use: ComposeTypes.Use)
					local live = currentSector(use)
					setTag(button, "facet-button-glyph", not live.list and iconic(use, live))
				end)
				if appearance == "wedges" then
					ctx.styled(button, "radial-item")
				end
				Compose.cleanup(function()
					buttons[sector.key] = nil
				end)
				menu.skin(button, spec.skin and spec.skin.item, function(use: ComposeTypes.Use)
					return use(candidate) == currentSector(use).key
				end)
				Compose.watch(function(use: ComposeTypes.Use)
					setTag(button, "facet-radial-candidate", use(candidate) == currentSector(use).key)
				end)
				local caption = button:FindFirstChild("Title", true)
				local textNode = if caption and caption:IsA("TextLabel") then caption else button
				local natural = ctx.styled(
					Host.TextLabel {
						Name = "CaptionMeasure",
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						TextXAlignment = E.TextXAlignment.Left,
						Text = labelText,
						FontFace = ctx.observeStyled.FontFace(textNode),
						TextSize = ctx.observeStyled.TextSize(textNode),
						TextWrapped = false,
						TextTruncate = E.TextTruncate.None,
						TextTransparency = 1,
						Interactable = false,
						Size = D2.fromOffset(0, 0),
						AutomaticSize = E.AutomaticSize.XY,
					},
					"Text"
				)
				surfaces.attach(button, { natural })
				local fullBounds, paintedBounds =
					ctx.layoutBounds(natural, layoutUnit), ctx.layoutBounds(textNode, layoutUnit)
				local measured = Compose.formula(function(use: ComposeTypes.Use): Vector2
					local full, painted = use(fullBounds), use(paintedBounds)
					return V2.new(math.max(full.X, painted.X), math.max(full.Y, painted.Y))
				end)
				Compose.watch(function(use: ComposeTypes.Use)
					local natural = use(fullBounds).X
					local width = use(measured).X
					if natural > 0 then
						remember(captionWidths, sector.key, natural)
					end
					if width > 0 then
						remember(wordWidths, sector.key, width)
					end
				end)
				local wrapper = ctx.fade({
					Name = "Sector-" .. sector.id,
					BackgroundTransparency = 1,
					GroupTransparency = function(use: ComposeTypes.Use)
						return if reduced(use) then transparency(use) else 1 - (1 - transparency(use)) * use(opacity)
					end,
					ClipsDescendants = false,
					LayoutOrder = function(use: ComposeTypes.Use)
						return currentSector(use).index
					end,
					Size = function(use: ComposeTypes.Use)
						return if currentSector(use).list then D2.new(1, 0, 0, 44) else D2.fromScale(1, 1)
					end,
					button,
				}, nil, false)
				paintSector(
					ctx,
					surfaces,
					menu,
					arrangement,
					shared,
					ringFits,
					wrapper,
					sector,
					branch ~= nil,
					currentSector,
					present,
					measured,
					fittedShape,
					chosen,
					moving,
					unfold,
					travel
				)
				entered:set(true)
				return wrapper
			end, {
				exit = function(): ComposeTypes.Exiting
					return if reduced()
						then { completed = Compose.cell(true) }
						else runtime.timeline({ duration = ctx.metric("motion.radial.exit") })
				end,
			}),
		})
	end
end
