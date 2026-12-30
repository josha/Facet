--!strict
local T = require("./catalog_types")

export type Context = T.Context
export type Properties = T.Properties
export type PageDefinition = T.PageDefinition

type FacetControls = T.FacetControls
type Use = T.Use
type ReadOnlyValue<T> = T.ReadOnlyValue<T>
type StackProps = T.StackProps
type Row = { id: string, name: string, laps: number }

local Kit = require("./catalog_helpers")
type Helpers = Kit.Helpers
return function(helpers: Helpers)
	local UDim2 = helpers.native.UDim2
	local Enum = helpers.native.Enum
	local Color3 = helpers.native.Color3
	local Vector3 = helpers.native.Vector3
	local Instance = helpers.native.Instance
	local workspace = helpers.native.workspace
	local task = helpers.native.task
	local NONE = helpers.NONE
	local LONG = helpers.LONG
	local ROWS = helpers.ROWS
	local EMPTY = helpers.EMPTY
	local axis = helpers.axis
	local state = helpers.state
	local fixed = helpers.fixed
	local merged = helpers.merged
	local pages: { [string]: PageDefinition } = {
		adjustable = {
			host = "HStack",
			family = "inputs",
			alias = "Adjustable game control",
			purpose = "A game control takes the Slider's key and pad adjustment: shoulders, Comma/Period and arrows.",
			snippet = 'UI.adjustable(row, { onAdjust = turn, axis = "none", repeats = true })',
			demonstrates = { "onAdjust", "canAdjust", "enabled", "disabled", "busy" },
			base = EMPTY,
			axes = { axis("axis", { "horizontal", "vertical", "none" }) },
			states = { state("repeats when held", { repeats = true }) },
			make = function(UI: FacetControls, p: T.AdjustableOptions, c: Context): Instance
				local angle, readout = 0, UI.Text { text = "0°" } :: TextLabel
				local row = UI.HStack { gap = "xs", UI.Button { label = "Dial" }, readout }
				UI.adjustable(row, {
					axis = p.axis,
					repeats = p.repeats,
					onAdjust = function(direction)
						angle += direction * 15
						readout.Text = `{angle}°`
						c.log("onAdjust")(direction)
					end,
				})
				return row
			end,
		},
		feedback = {
			host = "VStack",
			family = "inputs",
			alias = "Haptic feedback",
			purpose = "Plays a named feedback kind on the engine HapticEffect: selection, impact, success, warning or error.",
			snippet = 'UI.feedback("success")',
			base = EMPTY,
			axes = { axis("kind", { "selection", "impact", "success", "warning", "error" }) },
			make = function(UI: FacetControls, p: { kind: T.HapticKind? }, c: Context): Instance
				local kind = p.kind or "success"
				return UI.VStack {
					gap = "xs",
					UI.Button {
						label = `Play {kind}`,
						onActivate = function()
							UI.feedback(kind)
							c.log("feedback")(kind)
						end,
					},
					UI.Button { label = `Press plays {kind}`, haptic = kind },
				}
			end,
		},
		responder = {
			host = "VStack",
			family = "navigation",
			alias = "First responder",
			purpose = "A passive surface leaves Tab and Space to the game until the player selects or taps into it.",
			snippet = "UI.responder(hud, { gameplayGuard = true })",
			demonstrates = { "passive", "gameplayGuard", "traversalWrap" },
			base = EMPTY,
			make = function(UI: FacetControls, _: Properties, c: Context): Instance
				local hud = UI.VStack { gap = "xs", UI.Button { label = "Map" }, UI.Button { label = "Bag" } }
				local responder = UI.responder(hud, { passive = true, gameplayGuard = true, traversalWrap = false })
				return UI.VStack {
					gap = "xs",
					UI.Button {
						label = "Engage",
						onActivate = function()
							responder.engage()
							c.log("engaged")(true)
						end,
					},
					hud,
				}
			end,
		},
		scrollTo = {
			host = "ScrollView",
			family = "layout",
			alias = "Scroll to top / bottom",
			purpose = "Moves a ScrollingFrame to a position (animated unless reduced motion).",
			alternatives = "scrollToVisible to reveal a node.",
			snippet = 'UI.scrollTo(frame, "bottom")',
			base = EMPTY,
			axes = { axis("position", { "top", "bottom" }) },
			states = { state("instant", { animated = false }) },
			make = function(UI: FacetControls, p: { position: ("top" | "bottom")?, animated: boolean? }): Instance
				local list: T.ScrollViewProps = { Name = "List", width = 220, height = 140, gap = "xs" }
				for i = 1, 20 do
					table.insert(list, UI.Text { text = `Line {i}` })
				end
				local view = UI.ScrollView(list)
				return UI.VStack {
					gap = "xs",
					UI.Button {
						label = `Scroll to {p.position or "top"}`,
						onActivate = function()
							UI.scrollTo(view, p.position or "top", { animated = p.animated })
						end,
					},
					view,
				}
			end,
		},
		scrollToVisible = {
			host = "ScrollView",
			family = "layout",
			alias = "Scroll into view",
			purpose = "Brings a node (or a rect of it) into view through every scrolling ancestor.",
			alternatives = "scrollTo for a fixed position.",
			snippet = "UI.scrollToVisible(node)",
			base = EMPTY,
			axes = { axis("target", { 5, 15, 20 }) },
			states = { state("instant", { animated = false }) },
			make = function(UI: FacetControls, p: { target: number?, animated: boolean? }): Instance
				local target
				local list: T.ScrollViewProps = { width = 220, height = 140, gap = "xs" }
				for i = 1, 20 do
					local line = UI.Text { text = `Line {i}` }
					if i == (p.target or 5) then
						target = line
					end
					table.insert(list, line)
				end
				return UI.VStack {
					gap = "xs",
					UI.Button {
						label = `Reveal line {p.target or 5}`,
						onActivate = function()
							UI.scrollToVisible(assert(target), nil, { animated = p.animated })
						end,
					},
					UI.ScrollView(list),
				}
			end,
		},
		Text = {
			family = "layout",
			alias = "Text",
			purpose = "Text with type roles, secondary role, wrap, truncation (end or middle), fit, rich text, direction and tint.",
			alternatives = "Label for icon + title.",
			scenarios = { "text_degrade", "text_controls" },
			snippet = 'UI.Text { text = "Hello", textRole = "body" }',
			base = function()
				return { text = "The quick brown fox" }
			end,
			axes = {
				axis("textRole", { "caption", "label", "body", "control", "strong", "numeral", "heading", "title" }),
				axis("role", { "content", "secondary" }),
			},
			states = {
				state("reveal auto (marquee)", { text = LONG, reveal = "auto", Size = UDim2.fromOffset(200, 24) }),
				state(
					"discloses a truncated value",
					{ text = LONG, disclose = true, Size = UDim2.fromOffset(200, 24) }
				),
				state("accent tint", { tint = Color3.fromRGB(60, 94, 246) }),
				state(
					"grows between 120 and 240 px",
					{ text = LONG, wrap = true, grow = 1, minWidth = 120, maxWidth = 240 }
				),
				state("centred", merged(fixed(220), { textAlign = "center" })),
				state("wraps", merged(fixed(220), { text = LONG, wrap = true })),
				state("truncate end", merged(fixed(220, 24), { text = LONG, truncate = "end" })),
				state("rich", { rich = true, text = "Plain, <b>bold</b> and <i>italic</i>" }),
				state("at most 2 lines", { text = LONG .. ". " .. LONG, lines = 2, Size = UDim2.fromOffset(220, 0) }),
				state("truncate middle", {
					text = "Coastal circuit — practice lap 14",
					truncate = "middle",
					Size = UDim2.fromOffset(160, 0),
				}),
				state("size 22 px", { textSize = 22, textRole = NONE }),
				state(
					"fit to box",
					{ textSize = { fit = { cap = "title", floor = "caption" } }, Size = UDim2.fromOffset(160, 40) },
					false
				),
				state("right to left", { text = "مرحبا بالعالم", direction = "rtl" }),
			},
			valid = function(p: Properties)
				return not (p.textSize ~= nil and type(p.textSize) == "string" and p.textRole ~= nil)
			end,
		},
		environment = require("./environment_page"),
		themeFinish = require("./finish_page"),
		worldAnchor = {
			host = "RadialMenu",
			family = "facet",
			alias = "World anchor (RadialMenu / markers)",
			purpose = "Projects a world object to a screen anchor each frame after the camera moves, for a RadialMenu anchor or a marker.",
			alternatives = "A GuiObject anchor for on-screen UI.",
			scenarios = { "world_markers", "radial_menu" },
			snippet = "local binding = UI.worldAnchor({ target = crate }); binding.anchor",
			base = EMPTY,
			axes = { axis("offscreen", { "hide", "retain" }) },
			states = { state("occlusion ray", { occlusion = true }), state("padding 0.5", { padding = 0.5 }) },
			make = function(UI: FacetControls, p: T.WorldAnchorOptions, c: Context): Instance
				local part = workspace:FindFirstChild("LabAnchorPart")
				assert(not part or part:IsA("BasePart"))
				if part == nil then
					local created = Instance.new("Part")
					created.Name, created.Anchored = "LabAnchorPart", true
					created.Size, created.Position, created.Parent =
						Vector3.new(4, 4, 4), Vector3.new(0, 4, -20), workspace
					part = created
				end
				local binding = UI.worldAnchor({
					target = assert(part),
					offscreen = p.offscreen,
					occlusion = p.occlusion,
					padding = p.padding,
					camera = workspace.CurrentCamera,
				})
				c.Compose.cleanup(binding.dispose)
				return UI.Text {
					text = function(use: Use)
						local a = use(binding.anchor)
						return `x {math.floor(a.x or 0)} y {math.floor(a.y or 0)} clearance {math.floor(
							a.clearance or 0
						)} visible {tostring(a.visible)} onscreen {tostring(a.onscreen)}`
					end,
				}
			end,
			demonstrates = { "target", "offscreen", "occlusion", "padding", "camera" },
			surface = "UI.worldAnchor",
		},
		gameplayInput = {
			host = "VStack",
			family = "navigation",
			alias = "Gameplay input gate",
			purpose = "Turns gameplay input off while a modal surface or a focused text field owns input, and restores it afterwards.",
			alternatives = "environment.gameplaySuspended to pause the game itself.",
			snippet = "UI.gameplayInput(driving, { enabled = inVehicle })",
			demonstrates = { "enabled" },
			base = EMPTY,
			make = function(UI: FacetControls, _: Properties, c: Context): Instance
				local wanted, live, open = c.Compose.cell(true), c.Compose.cell(true), c.Compose.cell(false)
				UI.gameplayInput(function(enabled: boolean)
					live:set(enabled)
				end, { enabled = wanted })
				local body: StackProps = {
					gap = "xs",
					UI.Text {
						text = function(use: Use)
							return `Gameplay input is {if use(live) then "on" else "off"}`
						end,
					},
					UI.Toggle { label = "The game wants input", value = wanted },
					UI.TextInput { value = c.Compose.cell(""), placeholder = "Focus here to own input" },
					UI.Button {
						label = "Open a dialog",
						onActivate = function()
							open:set(true)
						end,
					},
					UI.Dialog {
						isPresented = open,
						title = "UI owns input",
						content = function(): Instance
							return UI.Text { text = "Close this with Back or Escape." }
						end,
					},
				}
				return UI.VStack(body)
			end,
		},
		Compose = {
			facet = true,
			family = "facet",
			alias = "Structure (show · switch · keyed · presence)",
			purpose = "Compose mounts and unmounts tree parts: a condition, keyed branch, keyed list and exit phase.",
			alternatives = "Visible = false when the node must keep its place.",
			snippet = "Compose.show(loaded, content, placeholder) · Compose.switch(mode, { a = …, b = … }) · Compose.keyed { from, key, render } · Compose.presence(open, build, { exit })",
			surface = "Facet.Compose",
			base = EMPTY,
			axes = { axis("structure", { "show", "switch", "keyed", "presence" }) },
			states = {},
			make = function(UI: FacetControls, p: Properties, c: Context): Instance
				local Compose, kind = c.Compose, p.structure or "show"
				if kind == "show" then
					local loaded = Compose.cell(false)
					local toggle: T.ToggleCellProps = { label = "Loaded", value = loaded }
					local body: StackProps = {
						gap = "s",
						UI.Toggle(toggle),
						Compose.show(loaded, function()
							return UI.Text { text = "Coastal Circuit · 3 laps" }
						end, function()
							return UI.Skeleton {
								form = "line",
								Size = UDim2.fromOffset(180, 0),
								AutomaticSize = Enum.AutomaticSize.Y,
							}
						end),
					}
					return UI.VStack(body)
				elseif kind == "switch" then
					local mode = Compose.cell("road")
					local picker: T.StringSinglePickerSpec = {
						selected = mode,
						style = "segmented",
						options = { { value = "road", label = "Road" }, { value = "rally", label = "Rally" } },
					}
					local body: StackProps = {
						gap = "s",
						UI.Picker(picker),
						Compose.switch(mode, {
							road = function()
								return UI.Text { text = "Smooth tarmac" }
							end,
							rally = function()
								return UI.Badge { label = "Gravel", appearance = "status", status = "warning" }
							end,
						}),
					}
					return UI.VStack(body)
				elseif kind == "keyed" then
					local listCell = Compose.cell({ ROWS[1], ROWS[2], ROWS[3] })
					local body: StackProps = {
						gap = "xs",
						UI.Button {
							label = "Rotate",
							controlSize = "compact",
							onActivate = function()
								local list = table.clone(listCell:peek())
								table.insert(list, assert(table.remove(list, 1)))
								listCell:set(list)
							end,
						},
						Compose.keyed({
							from = listCell,
							key = function(item: Row): string
								return item.id
							end,
							render = function(value: ReadOnlyValue<Row>, index: ReadOnlyValue<number>): GuiObject
								return UI.Text {
									LayoutOrder = index,
									text = function(use: Use)
										return `{use(value).name} · {use(value).laps} laps`
									end,
								}
							end,
						}),
					}
					return UI.VStack(body)
				end
				local open = Compose.cell(true)
				local toggle: T.ToggleCellProps = { label = "Shown", value = open }
				local body: StackProps = {
					gap = "s",
					UI.Toggle(toggle),
					Compose.presence(open, function(phase)
						local fade = c.app.runtime.tween(function(use: Use)
							return if use(phase.exiting) then 1 else 0
						end, { seconds = 0.3 })
						return UI.Text { text = "I fade out before I leave", TextTransparency = fade }
					end, {
						exit = function()
							local done = Compose.cell(false)
							task.delay(0.3, function()
								done:set(true)
							end)
							local completed: ReadOnlyValue<boolean> = done
							return { completed = completed }
						end,
					}),
				}
				return UI.VStack(body)
			end,
		},
	}
	return pages
end
