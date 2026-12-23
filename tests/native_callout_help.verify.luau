--!strict
type ThemeDefinition = typeof(require("@repo/tools/typecheck/aliases").ThemeDefinition)
local InputTypes = require("../src/ui/input_types")
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local Nodes = require("./lib/nodes")
local NativeEngine = require("./lib/native_engine")
local Shared = require("../src/ui/types")
local OverlayTypes = require("../src/ui/overlay_types")
local NavigationProps = require("../src/ui/navigation_props")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type OverlayAction = typeof(require("@repo/tools/typecheck/aliases").OverlayAction)

	local materialize = require("./lib/materialize")
	local fadeKit = require("./lib/fade")
	local Compose = require("../src/vendor/compose/src/core")
	local themes = require("../src/ui/themes")(Compose)
	local overlay = require("./lib/overlay_world")
	local pointerInput = require("./lib/pointer_input")
	local placement = require("../src/ui/overlay_placement")
	local Vector2 = require("./lib/native_engine").types.Vector2

	local TIP = "Post Avatars to Marketplace"
	local LIFT = 16 * math.sqrt(2) / 2

	local function corner(panel: Frame): (number, number)
		return panel.Position.X.Offset - panel.AnchorPoint.X * panel.AbsoluteSize.X,
			panel.Position.Y.Offset - panel.AnchorPoint.Y * panel.AbsoluteSize.Y
	end

	local function near(actual: number, expected: number): boolean
		return math.abs(actual - expected) <= 1
	end

	local function edgeCell(value: OverlayTypes.Edge): Compose.Value<OverlayTypes.Edge>
		return Compose.cell(value)
	end

	local function tip(Host: RobloxHost): () -> TextLabel
		return function()
			return Host.TextLabel "Body" { Text = TIP }
		end
	end

	local function mount(
		specOf: (FacetControls, RobloxHost, GuiObject) -> NavigationProps.CalloutSpec,
		options: Shared.Config?
	)
		return overlay.new(function(UI: FacetControls, Host: RobloxHost)
			local anchor = UI.Button "Plus" { label = "+" }
			local spec = specOf(UI, Host, anchor)
			return Host.Frame {
				Name = "Editor",
				Host.Frame { Name = "Bar", anchor },
				UI.Callout "Callout"(spec),
			}
		end, options)
	end

	local function buttons(root: Frame): { string }
		local out = {}
		for _, node in root:GetDescendants() do
			if node:IsA("TextButton") and node.Name ~= "DismissTarget" then
				table.insert(out, `{assert(node.Parent).Name}/{node.Name}`)
			end
		end
		table.sort(out)
		return out
	end

	describe("native Callout: callbacks during a show never strand or double-close a plate", function()
		type Shown = { used: Compose.Value<boolean>, gate: Compose.Value<boolean> }
		local function pair(onShow: (Shown) -> ()): (overlay.World, { string }, Compose.Value<boolean>)
			local reports: { string } = {}
			local used = Compose.cell(false)
			local gate = Compose.cell(true)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				local first = UI.Button "Plus" { label = "+" }
				local second = UI.Button "Share" { label = "Share" }
				return Host.Frame {
					Name = "Editor",
					Host.Frame { Name = "Bar", first, second },
					Compose.show(gate, function()
						return UI.Callout "First" {
							anchor = first :: GuiObject,
							priority = 2,
							content = tip(Host),
							featureUsed = used,
							onShow = function(): ()
								onShow({ used = used, gate = gate })
							end,
							onRetire = function(reason: "action" | "dismissed" | "featureUsed" | "seen" | "tapAway")
								table.insert(reports, reason)
							end,
						}
					end),
					UI.Callout "Second" {
						anchor = second :: GuiObject,
						priority = 1,
						content = function(): Instance
							return Host.TextLabel "SecondBody" { Text = "Share it" }
						end,
						onRetire = function() end,
					},
				}
			end, { motionLevel = "none" })
			return w, reports, gate
		end

		it("dismissing from inside the plate hands the selection to the anchor at once", {
			id = "native_callout_help::native Callout: callbacks during a show never strand or double-close a plate::dismissing from inside the plate hands the selection to the anchor at once",
			run = function()
				local w = mount(function(_, Host: RobloxHost, anchor: GuiObject)
					return { anchor = anchor, onRetire = function() end, content = tip(Host) }
				end)
				w.advance(0.5)
				local dismiss = w.get("Dismiss", "TextButton")
				expect(dismiss ~= nil):toBe(true)
				w.gui.SelectedObject = dismiss
				Nodes.fire(dismiss.Activated)
				expect(w.gui.SelectedObject):toBe(w.get("Plus", "TextButton"))
				w.stop()
			end,
		})

		it("disposal inside onShow releases the queue slot", {
			id = "native_callout_help::native Callout: callbacks during a show never strand or double-close a plate::disposal inside onShow releases the queue slot",
			run = function()
				local w = pair(function(state)
					state.gate:set(false)
				end)
				expect((w.find("Body"))):toBeNil()
				expect(w.get("SecondBody", "TextLabel") ~= nil):toBe(true)
				expect(#w.all("CalloutPanel", "GuiObject")):toBe(1)
				w.stop()
			end,
		})

		it("an ordinary throw in onShow still shows the plate and keeps the slot accounting", {
			id = "native_callout_help::native Callout: callbacks during a show never strand or double-close a plate::an ordinary throw in onShow still shows the plate and keeps the slot accounting",
			run = function()
				local failures: { string } = {}
				local reports: { string } = {}
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					local first = UI.Button "Plus" { label = "+" }
					local second = UI.Button "Share" { label = "Share" }
					return Host.Frame {
						Name = "Editor",
						Host.Frame { Name = "Bar", first, second },
						UI.Callout "First" {
							anchor = first :: GuiObject,
							priority = 2,
							content = tip(Host),
							onShow = function(): ()
								error("caller bug")
							end,
							onRetire = function(reason: "action" | "dismissed" | "featureUsed" | "seen" | "tapAway")
								table.insert(reports, reason)
							end,
						},
						UI.Callout "Second" {
							anchor = second :: GuiObject,
							priority = 1,
							content = function(): Instance
								return Host.TextLabel "SecondBody" { Text = "Share it" }
							end,
							onRetire = function() end,
						},
					}
				end, {
					onError = function(failure: unknown)
						table.insert(failures, tostring(failure))
					end,
				})
				expect(w.get("Body", "TextLabel") ~= nil):toBe(true)
				expect((w.find("SecondBody"))):toBeNil()
				expect(#failures):toBe(1)
				expect(string.find(failures[1], "caller bug", 1, true) ~= nil):toBe(true)
				Nodes.fire(w.get("Dismiss", "TextButton").Activated)
				expect((table.concat(reports, ","))):toBe("dismissed")
				expect((w.find("Body"))):toBeNil()
				expect(w.find("SecondBody") ~= nil):toBe(true)
				w.stop()
			end,
		})
	end)

	describe("native Callout: two worlds and a recycled source keep their own resources", function()
		it("disposing one world's callout never touches another world's", {
			id = "native_callout_help::native Callout: two worlds and a recycled source keep their own resources::disposing one world's callout never touches another world's",
			run = function()
				local gate = Compose.cell(true)
				local a = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					local anchor = UI.Button "Plus" { label = "+" }
					return Host.Frame {
						Host.Frame { anchor },
						Compose.show(gate, function()
							return UI.Callout "Callout" {
								anchor = anchor :: GuiObject,
								content = tip(Host),
								onRetire = function() end,
							}
						end),
					}
				end)
				local b = mount(function(_, Host: RobloxHost, anchor: GuiObject)
					return { anchor = anchor, onRetire = function() end, content = tip(Host) }
				end)
				expect(a.get("CalloutPanel", "Frame") ~= nil and b.get("CalloutPanel", "Frame") ~= nil):toBe(true)
				gate:set(false)
				expect((a.find("CalloutPanel"))):toBeNil()
				expect(b.get("CalloutPanel", "Frame") ~= nil):toBe(true)
				a.stop()
				b.stop()
			end,
		})
	end)

	describe("native Callout: rich parts", function()
		it("side callouts use the available height and react to edge changes", function(own)
			local edge = edgeCell("trailing")
			local w = mount(function(_, _, anchor: GuiObject)
				local fields: NavigationProps.CalloutSpec =
					{ anchor = anchor, onRetire = function() end, title = "Guide", edge = edge }
				return fields
			end, { motionLevel = "none" })
			own(w.stop)
			w.at(w.get("Plus", "TextButton"), 300, 250)
			w.size(w.get("Plus", "TextButton"), 80, 44)
			w.size(w.get("CalloutContent", "Frame"), 248, 400)
			w.advance(1 / 60, 3)
			local body = w.get("CalloutBody", "ScrollingFrame")
			expect(body.Size.Y.Offset):toBe(400)
			edge:set("leading")
			expect(body.Size.Y.Offset):toBe(400)
			edge:set("top")
			expect(body.Size.Y.Offset < 400):toBe(true)
		end)
		it("fixed width teaching content uses the plate's bounded native cross axis", function(own)
			local w = assert(mount(function(_, Host: RobloxHost, anchor: GuiObject)
				return {
					anchor = anchor,
					onRetire = function() end,
					title = "Open garage",
					content = function()
						return Host.Frame "HelpText" {
							Size = NativeEngine.types.UDim2.fromOffset(260, 0),
							AutomaticSize = NativeEngine.types.Enum.AutomaticSize.Y,
							Host.TextLabel "Instruction" {
								Text = "Open the garage to choose a vehicle and review its upgrades.",
								TextWrapped = true,
								Size = NativeEngine.types.UDim2.fromScale(1, 0),
								AutomaticSize = NativeEngine.types.Enum.AutomaticSize.Y,
							},
						}
					end,
				}
			end))
			local content = w.get("CalloutContent", "Frame")
			local layout = assert(content:FindFirstChildWhichIsA("UIListLayout"))
			expect(layout.FillDirection):toBe(w.Enum.FillDirection.Vertical)
			expect(layout.HorizontalFlex):toBe(w.Enum.UIFlexAlignment.Fill)
			expect(content.Size.X.Scale):toBe(1)
			expect(content.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
			expect(assert(w.find("HelpText")).Parent):toBe(content)
			expect(Nodes.as(w.find("Instruction"), "TextLabel").TextWrapped):toBe(true)
			w.stop()
		end)
		it("the full composition paints every part, and one or two actions replace the bottom dismiss", {
			id = "native_callout_help::native Callout: rich parts::the full composition paints every part, and one or two actions replace the bottom dismiss",
			run = function()
				local pressed, reports = {}, {}
				local w = mount(function(_, Host: RobloxHost, anchor: GuiObject)
					return {
						anchor = anchor,
						content = tip(Host),
						title = "Try the editor",
						media = { image = "rbxassetid://1", aspectRatio = 2 },
						steps = { index = 2, count = 3 },
						closeButton = true,
						actions = {
							{
								id = "Later",
								label = "Later",
								onActivate = function(): ()
									table.insert(pressed, "Later")
								end,
							},
							{
								id = "Go",
								label = "Show me",
								role = "default" :: "default",
								onActivate = function(): ()
									table.insert(pressed, "Go")
								end,
							},
						},
						onRetire = function(reason: string)
							table.insert(reports, reason)
						end,
					}
				end)
				local panel = w.get("CalloutPanel", "Frame")
				expect(Nodes.as(Nodes.find(panel, "Title"), "TextLabel").Text):toBe("Try the editor")
				local media = Nodes.as(Nodes.find(panel, "Media"), "Frame")
				expect(media.Size.X.Scale):toBe(1)
				expect(assert(media:FindFirstChildWhichIsA("UIAspectRatioConstraint")).AspectRatio):toBe(2)
				expect(Nodes.as(Nodes.find(panel, "Steps"), "TextLabel").Text):toBe("2 of 3")
				expect(Nodes.as(Nodes.find(panel, "Body"), "TextLabel").Text):toBe(TIP)
				expect((table.concat(buttons(panel), ","))):toBe("Actions/Go,Actions/Later,Header/Close")
				expect((Nodes.find(panel, "Dismiss"))):toBeNil()
				expect((Nodes.as(Nodes.find(panel, "Go"), "TextButton"):GetAttribute("appearance"))):toBe("emphasis")
				expect((Nodes.as(Nodes.find(panel, "Later"), "TextButton"):GetAttribute("appearance"))):toBe("standard")
				Nodes.fire(Nodes.as(Nodes.find(panel, "Go"), "TextButton").Activated)
				expect((table.concat(pressed, ","))):toBe("Go")
				expect((table.concat(reports, ","))):toBe("action")
				expect((w.find("CalloutPanel"))):toBeNil()
				w.stop()
			end,
		})

		it("an action retires its own generation once, and never a newer one it presented", {
			id = "native_callout_help::native Callout: rich parts::an action retires its own generation once, and never a newer one it presented",
			run = function()
				local generation, reports = Compose.cell(1), {}
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					local anchor = UI.Button "Plus" { label = "+" }
					return Host.Frame {
						Host.Frame { anchor },
						Compose.keyed({
							from = function(use: Compose.Use): { number }
								return { use(generation) }
							end,
							render = function(): GuiObject
								local actions: { OverlayAction } = {
									{
										id = "Again",
										label = "Again",
										onActivate = function(): ()
											generation:set(generation:peek() + 1)
											error("caller bug after rearm")
										end,
									},
								}
								return UI.Callout "Callout" {
									anchor = anchor :: GuiObject,
									content = tip(Host),
									actions = actions,
									onRetire = function(
										reason: "action" | "dismissed" | "featureUsed" | "seen" | "tapAway"
									)
										table.insert(reports, reason)
									end,
								}
							end,
						}),
					}
				end)
				local first = w.get("CalloutPanel", "Frame")
				local ok = pcall(function()
					Nodes.fire(Nodes.as(Nodes.find(first, "Again"), "TextButton").Activated)
				end)
				expect(ok):toBe(false)
				expect((generation:peek())):toBe(2)
				local panels = w.all("CalloutPanel", "GuiObject")
				expect(#panels):toBe(1)
				expect(panels[1] ~= first):toBe(true)
				expect(Nodes.find(panels[1], "Body") ~= nil):toBe(true)
				expect(#reports):toBe(0)
				w.stop()
			end,
		})

		it("a throwing action still retires the presentation it belonged to, exactly once", {
			id = "native_callout_help::native Callout: rich parts::a throwing action still retires the presentation it belonged to, exactly once",
			run = function()
				local reports = {}
				local w = mount(function(_, Host: RobloxHost, anchor: GuiObject)
					return {
						anchor = anchor,
						content = tip(Host),
						actions = {
							{
								id = "Boom",
								label = "Boom",
								onActivate = function(): ()
									error("caller bug")
								end,
							},
						},
						onRetire = function(reason: string)
							table.insert(reports, reason)
						end,
					}
				end)
				local boom = Nodes.as(Nodes.find(w.get("CalloutPanel", "Frame"), "Boom"), "TextButton")
				w.gui.SelectedObject = boom
				expect((pcall(function()
					Nodes.fire(w.action("Activate").Pressed)
				end))):toBe(false)
				expect((table.concat(reports, ","))):toBe("action")
				expect((w.find("CalloutPanel"))):toBeNil()
				w.stop()
			end,
		})

		it("a disabled action cannot fire", {
			id = "native_callout_help::native Callout: rich parts::a disabled action cannot fire",
			run = function()
				local fired = false
				local w = mount(function(_, Host: RobloxHost, anchor: GuiObject)
					return {
						anchor = anchor,
						onRetire = function() end,
						content = tip(Host),
						actions = {
							{
								id = "Nope",
								label = "Nope",
								enabled = false,
								onActivate = function(): ()
									fired = true
								end,
							},
						},
					}
				end)
				local nope = Nodes.as(Nodes.find(w.get("CalloutPanel", "Frame"), "Nope"), "TextButton")
				expect(nope.Interactable):toBe(false)
				Nodes.fire(nope.Activated)
				expect(fired):toBe(false)
				expect(w.find("CalloutPanel") ~= nil):toBe(true)
				w.stop()
			end,
		})

		it("closeButton adds a top close and keeps the legacy bottom dismiss when there are no actions", {
			id = "native_callout_help::native Callout: rich parts::closeButton adds a top close and keeps the legacy bottom dismiss when there are no actions",
			run = function()
				local reports = {}
				local w = mount(function(_, Host: RobloxHost, anchor: GuiObject)
					return {
						anchor = anchor,
						content = tip(Host),
						closeButton = true,
						onRetire = function(reason: string)
							table.insert(reports, reason)
						end,
					}
				end)
				local panel = w.get("CalloutPanel", "Frame")
				expect((table.concat(buttons(panel), ","))):toBe("CalloutContent/Dismiss,Header/Close")
				local close = Nodes.as(Nodes.find(panel, "Close"), "TextButton")
				expect(close.Size.X.Offset >= 44 and close.Size.Y.Offset >= 44):toBe(true)
				Nodes.fire(close.Activated)
				expect((table.concat(reports, ","))):toBe("dismissed")
				expect((w.find("CalloutPanel"))):toBeNil()
				w.stop()
			end,
		})

		it("an empty composition and malformed parts are refused by name", {
			id = "native_callout_help::native Callout: rich parts::an empty composition and malformed parts are refused by name",
			run = function()
				local print = function() end
				local malformed: { Nodes.Fields } = {
					{},
					{ closeButton = true },
					{ media = { image = "x", aspectRatio = 1, height = 20 } },
					{ media = { image = "x" } },
					{ media = { image = "x", aspectRatio = -1 } },
					{ media = { image = "x", height = 10, scaleMode = "tile" :: "tile" } },
					{ media = { image = "x", height = 10, extra = 1 } },
					{ steps = { index = 0, count = 2 } },
					{ steps = { index = 3, count = 2 } },
					{ steps = { index = 1.5, count = 2 } },
					{
						actions = {
							{ id = "A", label = "A", onActivate = print },
							{ id = "B", label = "B", onActivate = print },
							{ id = "C", label = "C", onActivate = print },
						},
					},
					{
						actions = {
							{ id = "A", label = "A", onActivate = print },
							{ id = "A", label = "B", onActivate = print },
						},
					},
					{ actions = { { id = "A", label = "A" } } },
					{ actions = { { id = "A", label = "A", onActivate = print, role = "primary" :: "primary" } } },
					{ closeButton = "yes", title = "T" },
					{ title = 4 },
				}
				for index, bad in malformed do
					local ok = pcall(function()
						mount(function(_, _, anchor: GuiObject)
							local fields: { [string]: unknown } = {}
							Nodes.merge(fields, bad)
							Nodes.merge(fields, { anchor = anchor, onRetire = function() end })
							return fields :: never
						end).stop()
					end)
					expect(`case {index}: {ok}`):toBe(`case {index}: false`)
				end
			end,
		})
	end)

	describe("native help: the structured form and the live plate", function()
		local function helped(value: InputTypes.HelpSpec | string)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame { Name = "Screen", UI.Button "Post" { label = "Post", help = value } }
			end, { motionLevel = "none" })
			local post = w.get("Post", "TextButton")
			w.engine.environment.poke(post, "AbsolutePosition", Vector2.new(300, 200))
			w.engine.environment.poke(post, "AbsoluteSize", Vector2.new(80, 44))
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
			w.gui.SelectedObject = post
			w.advance(0.5)
			return w
		end

		it("a title, a body and a display-only shortcut paint in one plate", {
			id = "native_callout_help::native help: the structured form and the live plate::a title, a body and a display-only shortcut paint in one plate",
			run = function()
				local before = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame {
						Name = "Screen",
						UI.Button "Post" { label = "Post", help = "Posts it" },
					}
				end)
				local post = before.get("Post", "TextButton")
				before.engine.environment.poke(before.input, "PreferredInput", before.Enum.PreferredInput.Gamepad)
				before.gui.SelectedObject = post
				before.advance(0.5)
				local contexts = 0
				for _, node in before.screen:GetDescendants() do
					if node:IsA("InputContext") then
						contexts += 1
					end
				end
				before.stop()
				local w =
					helped({ title = "Post", body = "Posts this avatar", shortcut = { { "Ctrl", "P" }, { "F2" } } })
				expect(w.get("HelpTitle", "TextLabel").Text):toBe("Post")
				expect(w.get("HelpText", "TextLabel").Text):toBe("Posts this avatar")
				expect(w.get("HelpShortcut", "TextLabel").Text):toBe("Ctrl+P or F2")
				local after = 0
				for _, node in w.screen:GetDescendants() do
					if node:IsA("InputContext") then
						after += 1
					end
				end
				expect(after):toBe(contexts)
				w.stop()
			end,
		})

		it("edge and align place the plate", {
			id = "native_callout_help::native help: the structured form and the live plate::edge and align place the plate",
			run = function()
				local w = helped({ body = "Posts it", edge = "trailing" :: "trailing", align = "end" :: "end" })
				local panel = w.get("Help", "Frame")
				w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(120, 30))
				local expected = placement.solve({
					source = { x = 300, y = 200, w = 80, h = 44 },
					size = { w = 120, h = 30 },
					safe = { x = 8, y = 8, w = 800 - 16, h = 600 - 16 },
					edge = "trailing" :: "trailing",
					align = "end" :: "end",
					gap = 6 + LIFT,
				})
				local x, y = corner(panel)
				expect((near(x, expected.x))):toBe(true)
				expect((near(x, 300 + 80 + 6 + LIFT))):toBe(true)
				expect((near(y, 200 + 44 - 30))):toBe(true)
				w.stop()
			end,
		})

		it("the string form paints exactly as before: no title node", {
			id = "native_callout_help::native help: the structured form and the live plate::the string form paints exactly as before: no title node",
			run = function()
				local w = helped("Posts this avatar")
				expect((w.find("HelpTitle"))):toBeNil()
				expect((w.find("HelpShortcut"))):toBeNil()
				expect(w.get("HelpText", "TextLabel").Text):toBe("Posts this avatar")
				local panel = w.get("Help", "Frame")
				w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(100, 30))
				local x, y = corner(panel)
				expect((near(y, 200 - 30 - 6 - LIFT))):toBe(true)
				expect((near(x, 300 + 40 - 50))):toBe(true)
				expect(
					w.get("HelpTail", "Frame") ~= nil
						and w.find("HelpTailSeam") == nil
						and w.get("Outline", "Path2D") ~= nil
				):toBe(true)
				expect(w.get("HelpTail", "Frame").Size.X.Offset):toBe(16)
				expect((near(w.get("HelpTail", "Frame").Position.Y.Offset, 200 - 6 - LIFT))):toBe(true)
				expect((w.get("HelpTail", "Frame"):HasTag("facet-tail"))):toBe(true)
				w.stop()
			end,
		})

		it("malformed tables are refused by name at construction", {
			id = "native_callout_help::native help: the structured form and the live plate::malformed tables are refused by name at construction",
			run = function()
				for index, bad in
					{
						{ title = "T" },
						{ body = "" },
						{ body = "Posts", extra = true },
						{ body = "Posts", shortcut = { "Ctrl" } },
						{ body = "Posts", shortcut = { {} } },
						{ body = "Posts", edge = "overlap" :: "overlap" },
						{ body = "Posts", align = "middle" :: "middle" },
						{ body = 4 },
					}
				do
					local ok, failure = pcall(function()
						helped(bad :: never).stop()
					end)
					expect(`case {index}: {ok}`):toBe(`case {index}: false`)
					expect(string.find(tostring(failure), "help", 1, true) ~= nil):toBe(true)
				end
				helped({ title = "Post", body = "" }).stop()
			end,
		})

		it("safe insets that grow under a live plate keep it inside the new safe box", {
			id = "native_callout_help::native help: the structured form and the live plate::safe insets that grow under a live plate keep it inside the new safe box",
			run = function()
				local w = helped({ body = "Posts it", edge = "trailing" :: "trailing" })
				local panel = w.get("Help", "Frame")
				w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(200, 30))
				expect((near((corner(panel)), 386 + LIFT))):toBe(true)
				w.engine.environment.poke(w.screen, "AbsoluteSize", Vector2.new(500, 600))
				expect((corner(panel)) + 200 <= 500 - 8 + 0.5):toBe(true)
				w.stop()
			end,
		})
	end)

	describe("native help: the plate arrives as one unit", function()
		local function hovered(options: ControlOptions?)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame {
					Name = "Screen",
					UI.Button "Post" {
						label = "Post",
						help = {
							title = "Save",
							body = "Saves your setup",
							shortcut = { { "Ctrl", "S" } },
							edge = "top" :: "top",
						},
					},
				}
			end, options)
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
			w.gui.SelectedObject = w.get("Post", "TextButton")
			w.advance(0.45)
			return w
		end

		it("the whole plate fades once at rest over the theme's normal motion duration", {
			id = "native_callout_help::native help: the plate arrives as one unit::the whole plate fades once at rest over the theme's normal motion duration",
			run = function()
				local themes = require("../src/ui/themes")(Compose)
				for _, duration in { 0.2, 0.4 } do
					local package = themes.neutralPackage()
					package.metrics.motion.normal = duration
					local fadeShare = if duration == 0.2 then 0.6 else 1
					package.metrics.motion.presentFadeIn = fadeShare
					assert(package.metrics.motion.easing).present = if duration == 0.2 then "outCubic" else "outQuad"
					local defined = themes.define(package)
					local w = hovered({ theme = assert(defined) })
					local panel = w.get("Help", "Frame")
					w.engine.environment.poke(panel, "AbsoluteSize", w.Vector2.new(120, 60))
					local labels: { TextLabel } = {
						w.get("HelpTitle", "TextLabel"),
						w.get("HelpText", "TextLabel"),
						w.get("HelpShortcut", "TextLabel"),
					}
					for index, label in labels do
						w.engine.environment.poke(label, "AbsolutePosition", w.Vector2.new(8, 6 + (index - 1) * 16))
						w.engine.environment.poke(label, "AbsoluteSize", w.Vector2.new(104, 16))
						w.engine.environment.poke(label, "TextBounds", w.Vector2.new(80, 16))
					end
					w.advance(0, 2)
					expect(fadeKit.of(panel)):toBe(1)
					local position, anchor = panel.Position, panel.AnchorPoint
					local previous = 1
					local easing = if duration == 0.2 then Compose.easing.outCubic else Compose.easing.outQuad
					for frame = 1, 24 do
						w.advance(duration / 24)
						local alpha = fadeKit.of(panel)
						expect(math.abs(alpha - (1 - math.clamp(easing(frame / 24) / easing(fadeShare), 0, 1))) < 1e-6):toBe(
							true
						)
						expect(alpha <= previous):toBe(true)
						expect(materialize.of(panel).Scale):toBe(1)
						expect(panel.Position):toBe(position)
						expect(panel.AnchorPoint):toBe(anchor)
						expect(panel:FindFirstChild("PresentationContent", true)):toBe(nil)
						local group = Nodes.as(panel:FindFirstChild("Fade"), "CanvasGroup")
						expect(math.abs(group.GroupTransparency - alpha) < 1e-6):toBe(true)
						for index, label in labels do
							expect(label:IsDescendantOf(group)):toBe(true)
							expect(label.TextTransparency):toBe(0)
							expect(label.AbsolutePosition - panel.AbsolutePosition):toBe(
								w.Vector2.new(8, 6 + (index - 1) * 16)
							)
						end
						previous = alpha
					end
					expect(fadeKit.of(panel)):toBe(0)
					w.advance(duration, 24)
					expect(fadeKit.of(panel)):toBe(0)
					expect(panel.Position):toBe(position)
					w.stop()
				end
			end,
		})

		it("reduced motion shows the plate whole once its size has held", {
			id = "native_callout_help::native help: the plate arrives as one unit::reduced motion shows the plate whole once its size has held",
			run = function()
				local w = hovered({ motionLevel = "none" })
				local panel = w.get("Help", "Frame")
				w.engine.environment.poke(panel, "AbsoluteSize", w.Vector2.new(120, 40))
				w.advance(1 / 60, 2)
				expect((fadeKit.of(panel))):toBe(0)
				expect(materialize.of(panel).Scale):toBe(1)
				w.stop()
			end,
		})
	end)

	describe("native Callout: the plate and its tail arrive together", function()
		it("uses theme arrow artwork on every edge and restores native paint on theme switches", {
			id = "native_callout_help::skinned-tail-outline-theme-switch",
			run = function()
				local neutral = themes.neutralPackage()
				local ornate = assert((require("../examples/themes/fantasy_ornate").build(themes)))
				local ornateDefinition: unknown = require("../examples/themes/fantasy_ornate").definition(themes)
				local withoutArrow = ornateDefinition :: ThemeDefinition
				local chrome: { [string]: typeof(assert(withoutArrow.chrome).panelTail) } = {}
				for slot, layer in assert(withoutArrow.chrome) do
					if slot ~= "panelTail" then
						chrome[slot] = layer
					end
				end
				withoutArrow.chrome = chrome
				local defined = themes.define(withoutArrow)
				local framed = assert(defined)
				local selected = Compose.cell(neutral)
				local edge = edgeCell("bottom")
				local w = mount(function(_, _, anchor: GuiObject)
					local fields: NavigationProps.CalloutSpec =
						{ anchor = anchor, onRetire = function() end, title = "Start here", edge = edge }
					return fields
				end, { theme = selected, motionLevel = "none" })
				w.engine.environment.poke(w.get("Plus", "TextButton"), "AbsolutePosition", w.Vector2.new(320, 240))
				w.engine.environment.poke(w.get("Plus", "TextButton"), "AbsoluteSize", w.Vector2.new(80, 44))
				w.engine.environment.poke(w.get("CalloutPanel", "Frame"), "AbsoluteSize", w.Vector2.new(280, 120))
				local outline: Path2D = w.get("Outline", "Path2D")
				local sides: { OverlayTypes.Edge } = { "bottom", "top", "leading", "trailing" }
				for _, side in sides do
					edge:set(side)
					expect(outline.Closed):toBe(true)
					expect(#outline:GetControlPoints()):toBe(11)
					selected:set(ornate)
					expect(outline.Closed):toBe(false)
					expect(#outline:GetControlPoints()):toBe(0)
					expect(outline.Visible):toBe(false)
					local arrow = w.get("Arrow", "Frame")
					local content: GuiObject = w.get("CalloutContent", "Frame")
					local artwork: GuiObject = w.get("ArrowArtwork", "Frame")
					expect(artwork:IsDescendantOf(w.get("CalloutPanel", "Frame"))):toBe(true)
					expect(artwork.ZIndex < content.ZIndex):toBe(true)
					expect(arrow.Size.X.Offset):toBe(32)
					expect(arrow.Size.Y.Offset):toBe(20)
					expect(arrow.Rotation):toBe(({ bottom = 0, top = 180, leading = 90, trailing = -90 })[side])
					expect(assert(w.get("ArrowArtwork", "Frame"):FindFirstChildWhichIsA("ImageLabel", true)).Image):toBe(
						"rbxassetid://70885878191900"
					)
					selected:set(framed)
					expect(outline.Visible):toBe(true)
					expect(outline.Closed):toBe(false)
					expect(#outline:GetControlPoints()):toBe(3)
					selected:set(neutral)
					expect(outline.Visible):toBe(true)
					expect(arrow.Rotation):toBe(45)
				end
				expect(outline.Closed):toBe(true)
				expect(#outline:GetControlPoints()):toBe(11)
				w.stop()
			end,
		})
		it("the panel and the tail both wait for the first styled frame and fade over the short duration", {
			id = "native_callout_help::native Callout: the plate and its tail arrive together::the panel and the tail both wait for the first styled frame and fade over the short duration",
			run = function()
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					local anchor = UI.Button "Plus" { label = "+" }
					return Host.Frame {
						Name = "Editor",
						Host.Frame { Name = "Bar", anchor },
						UI.Callout "Tip" {
							anchor = anchor :: GuiObject,
							isPresented = true,
							content = tip(Host),
							onRetire = function() end,
						},
					}
				end, nil, { runService = true })
				local panel, arrow = w.get("CalloutPanel", "Frame"), w.get("Arrow", "Frame")
				local content = w.get("CalloutContent", "Frame")
				local contentSize, contentAutomatic = content.Size, content.AutomaticSize
				expect(panel.Visible):toBe(false)
				expect(arrow.Visible):toBe(false)
				w.engine.environment.poke(panel, "AbsoluteSize", w.Vector2.new(280, 120))
				w.advance(1 / 60, 2)
				expect(fadeKit.of(panel)):toBe(1)
				expect(panel.Visible):toBe(true)
				expect(arrow.Visible):toBe(true)
				local previous, intermediate = 1, 0
				for _ = 1, math.ceil(themes.neutralPackage().metrics.motion.fast * 60) + 1 do
					w.advance(1 / 60)
					local alpha = fadeKit.of(panel)
					expect(content.Size):toBe(contentSize)
					expect(content.AutomaticSize):toBe(contentAutomatic)
					expect(alpha <= previous):toBe(true)
					expect(panel.Visible):toBe(arrow.Visible)
					if alpha > 0 and alpha < 1 then
						intermediate += 1
					end
					previous = alpha
				end
				expect(intermediate > 0):toBe(true)
				expect((fadeKit.of(panel))):toBe(0)
				w.stop()
			end,
		})
		it("the plate's own paint waits for its fade group's first drawn frame, so text and panel appear as one", {
			id = "native_callout_help::native Callout: the plate and its tail arrive together::the plate's own paint waits for its fade group's first drawn frame, so text and panel appear as one",
			run = function()
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					local anchor = UI.Button "Plus" { label = "+" }
					return Host.Frame {
						Name = "Editor",
						Host.Frame { Name = "Bar", anchor },
						UI.Callout "Tip" {
							anchor = anchor :: GuiObject,
							isPresented = true,
							content = tip(Host),
							onRetire = function() end,
						},
					}
				end, nil, { runService = true })
				local panel = w.get("CalloutPanel", "Frame")
				expect(panel.Visible):toBe(false)
				w.engine.environment.poke(panel, "AbsoluteSize", w.Vector2.new(280, 120))
				w.advance(0.01)
				local group = Nodes.as(panel:FindFirstChild("Fade"), "CanvasGroup")
				expect(group ~= nil and group:IsA("CanvasGroup")):toBe(true)
				expect((fadeKit.of(panel))):toBe(1)
				expect(group.GroupTransparency > 0.98):toBe(true)
				w.advance(1 / 60, 2)
				w.advance(0.01)
				expect(fadeKit.of(panel) < 1):toBe(true)
				expect(math.abs(group.GroupTransparency - fadeKit.of(panel)) < 1e-6):toBe(true)
				w.advance(0.2)
				expect((panel:FindFirstChild("Fade"))):toBeNil()
				expect((fadeKit.of(panel))):toBe(0)
				w.stop()
			end,
		})
	end)

	describe("touch contextual text placement", function()
		it("prefers above for default callouts, falls back and honors an explicit edge", {
			id = "native_callout_help::touch contextual text placement::prefers above for default callouts, falls back and honors an explicit edge",
			run = function()
				for _, edge in { "default", "bottom" } :: { "bottom" | "default" } do
					local w = mount(function(_, Host: RobloxHost, anchor: GuiObject)
						return {
							anchor = anchor,
							onRetire = function() end,
							content = tip(Host),
							edge = if edge == "default" then nil else edge,
						}
					end, { motionLevel = "none" })
					local anchor, panel = w.get("Plus", "TextButton"), w.get("CalloutPanel", "Frame")
					w.engine.environment.poke(anchor, "AbsolutePosition", Vector2.new(300, 250))
					w.engine.environment.poke(anchor, "AbsoluteSize", Vector2.new(80, 44))
					w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(280, 100))
					w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
					local _, y = corner(panel)
					expect(if edge == "default" then y + 100 < 250 else y > 294):toBe(true)
					w.engine.environment.poke(anchor, "AbsolutePosition", Vector2.new(300, 8))
					expect(select(2, corner(panel)) > 52):toBe(true)
					w.engine.environment.poke(anchor, "AbsolutePosition", Vector2.new(300, 250))
					w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.KeyboardAndMouse)
					expect(select(2, corner(panel)) > 294):toBe(true)
					w.stop()
				end
			end,
		})

		it("slides along its edge to clear what it is told to avoid, and stays when no place is clear", {
			id = "native_callout_help::touch contextual text placement::slides along its edge to clear what it is told to avoid, and stays when no place is clear",
			run = function()
				local request: placement.Request = {
					source = { x = 264.5, y = 16, w = 220, h = 44 },
					size = { w = 280, h = 228 },
					safe = { x = 8, y = 8, w = 733, h = 315 },
					edge = "top",
					gap = 19,
					tail = 16,
					tailInset = 12,
				}
				local plain = placement.solve(request)
				expect(plain.edge):toBe("bottom")
				expect(plain.x):toBe(234.5)
				request.avoid = { { x = 493, y = 271, w = 240, h = 44 } }
				request.avoidGap = 8
				local clear = placement.solve(request)
				expect(clear.x):toBe(205)
				expect(clear.y):toBe(plain.y)
				expect(clear.tailX):toBe(374.5)
				expect(clear.tailSuppressed):toBe(false)
				expect(clear.shift):toBe(-29.5)
				request.avoid = { { x = 493, y = 20, w = 240, h = 44 }, { x = 493, y = 400, w = 240, h = 44 } }
				expect(placement.solve(request).x):toBe(234.5)
				request.avoid = { { x = 493, y = 271, w = 240, h = 44 }, { x = 16, y = 200, w = 200, h = 44 } }
				expect(placement.solve(request).x):toBe(234.5)
				request.avoid = { { x = 300, y = 271, w = 400, h = 44 } }
				local far = placement.solve(request)
				expect(far.x):toBe(12)
				expect(far.tailX):toBe(272)
				expect(far.tailSuppressed):toBe(false)
				request.avoid = { { x = 250, y = 271, w = 480, h = 44 } }
				expect(placement.solve(request).x):toBe(234.5)
				request.avoid = { { x = 16, y = 200, w = 240, h = 44 } }
				expect(placement.solve(request).x):toBe(264)
				local side = placement.solve({
					source = { x = 40, y = 200, w = 44, h = 44 },
					size = { w = 200, h = 120 },
					safe = { x = 8, y = 8, w = 784, h = 584 },
					edge = "trailing",
					gap = 8,
					avoid = { { x = 150, y = 260, w = 120, h = 44 } },
					avoidGap = 8,
				})
				expect(side.x):toBe(92)
				expect(side.y):toBe(132)
			end,
		})

		it("keeps long-press help above and flips it when the top has no room", {
			id = "native_callout_help::touch contextual text placement::keeps long-press help above and flips it when the top has no room",
			run = function()
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame { UI.Button "HelpAnchor" { label = "Help", help = "Full action name" } }
				end, { motionLevel = "none" })
				local anchor = w.get("HelpAnchor", "TextButton")
				w.engine.environment.poke(anchor, "AbsolutePosition", Vector2.new(300, 200))
				w.engine.environment.poke(anchor, "AbsoluteSize", Vector2.new(80, 44))
				w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
				Nodes.fire(anchor.TouchLongPress, { Vector2.new(320, 220) }, w.Enum.UserInputState.Begin)
				local panel = w.get("Help", "Frame")
				w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(160, 32))
				expect(select(2, corner(panel)) + 32 < 200):toBe(true)
				w.engine.environment.poke(anchor, "AbsolutePosition", Vector2.new(300, 8))
				local x, y = corner(panel)
				expect(x >= 320 + 44 or x + 160 <= 320 - 44 or y >= 28 + 44):toBe(true)
				w.stop()
			end,
		})
	end)

	describe("help while using the pointer", function()
		it("waits for idle movement and all mouse buttons to be released, even over another row", {
			id = "native_callout_help::help while using the pointer::waits for idle movement and all mouse buttons to be released, even over another row",
			run = function()
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame {
						UI.Button "First" { label = "First", help = "First help" },
						UI.Button "Second" { label = "Second", help = "Second help" },
					}
				end, { motionLevel = "none" }, { pointer = true })
				local E = w.Enum
				w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.KeyboardAndMouse)
				w.size(w.get("First", "TextButton"), 200, 40)
				w.size(w.get("Second", "TextButton"), 200, 40)
				w.engine.environment.poke(w.get("First", "TextButton"), "GuiState", E.GuiState.Hover)
				w.advance(0.3)
				for step = 1, 4 do
					pointerInput.mouse(assert(w.inputParent), Vector2.new(10 + step, 10))
					w.advance(0.3)
					expect((w.find("Help"))):toBeNil()
				end
				w.advance(0.2)
				expect(w.get("HelpText", "TextLabel").Text):toBe("First help")
				Nodes.fire(w.input.InputChanged, { UserInputType = E.UserInputType.MouseWheel })
				expect((w.find("Help"))):toBeNil()
				w.at(w.get("First", "TextButton"), 0, -100)
				w.advance(1)
				expect((w.find("Help"))):toBeNil()
				Nodes.fire(w.input.InputBegan, { UserInputType = E.UserInputType.MouseButton1 })
				w.engine.environment.poke(w.get("First", "TextButton"), "GuiState", E.GuiState.Idle)
				w.engine.environment.poke(w.get("Second", "TextButton"), "GuiState", E.GuiState.Hover)
				w.advance(1)
				expect((w.find("Help"))):toBeNil()
				Nodes.fire(w.input.InputBegan, { UserInputType = E.UserInputType.MouseButton2 })
				Nodes.fire(w.input.InputEnded, { UserInputType = E.UserInputType.MouseButton1 })
				w.advance(1)
				expect((w.find("Help"))):toBeNil()
				Nodes.fire(w.input.InputEnded, { UserInputType = E.UserInputType.MouseButton2 })
				w.advance(0.3)
				expect((w.find("Help"))):toBeNil()
				w.advance(0.2)
				expect(w.get("HelpText", "TextLabel").Text):toBe("Second help")
				w.stop()
				expect((NativeEngine.connections(w.input.InputChanged))):toBe(0)
			end,
		})

		it("hides under a dialog that opens from its own control, and shows again after the dialog closes", {
			id = "native_callout_help::help while using the pointer::hides under a dialog that opens from its own control, and shows again after the dialog closes",
			run = function()
				local open = Compose.cell(false)
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame {
						UI.Button "Shop" { label = "Shop", help = "Open the shop" },
						UI.Dialog "Offers" {
							isPresented = open,
							title = "Offers",
							content = function(): Instance
								return UI.Button "Buy" { label = "Buy", help = "Buy the offer" }
							end,
						},
					}
				end, { motionLevel = "none" }, { pointer = true })
				local E = w.Enum
				w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.KeyboardAndMouse)
				w.engine.environment.poke(w.get("Shop", "TextButton"), "GuiState", E.GuiState.Hover)
				w.advance(1)
				expect(w.get("HelpText", "TextLabel").Text):toBe("Open the shop")
				open:set(true)
				w.advance(1)
				expect((w.find("Help"))):toBeNil()
				w.engine.environment.poke(w.get("Buy", "TextButton"), "GuiState", E.GuiState.Hover)
				w.advance(1)
				expect(w.get("HelpText", "TextLabel").Text):toBe("Buy the offer")
				w.engine.environment.poke(w.get("Buy", "TextButton"), "GuiState", E.GuiState.Idle)
				open:set(false)
				w.advance(1)
				expect(w.get("HelpText", "TextLabel").Text):toBe("Open the shop")
				w.stop()
			end,
		})

		it("shows for a control that joins an open dialog", {
			id = "native_callout_help::help while using the pointer::shows for a control that joins an open dialog",
			run = function()
				local loaded = Compose.cell(false)
				local w = assert(overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame {
						UI.Dialog "Offers" {
							isPresented = Compose.cell(true),
							title = "Offers",
							content = function(): Instance
								return Host.Frame "Stock" {
									Compose.show(loaded, function(): Instance
										return UI.Button "Buy" { label = "Buy", help = "Buy the offer" }
									end),
								}
							end,
						},
					}
				end, { motionLevel = "none" }, { pointer = true }))
				local E = w.Enum
				w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.KeyboardAndMouse)
				w.advance(1)
				loaded:set(true)
				w.advance(1)
				w.engine.environment.poke(assert(w.find("Buy")), "GuiState", E.GuiState.Hover)
				w.advance(1)
				expect(Nodes.as(w.find("HelpText"), "TextLabel").Text):toBe("Buy the offer")
				w.stop()
			end,
		})

		it("a mouse button already held when help installs suppresses it until a button is released", {
			id = "native_callout_help::help while using the pointer::a mouse button already held when help installs suppresses it until a button is released",
			run = function()
				local w = overlay.new(function(_: FacetControls, Host: RobloxHost)
					return Host.Frame {}
				end, { motionLevel = "none" })
				local E = w.Enum
				w.engine.environment.fakeOn(w.input, "GetMouseButtonsPressed", function()
					return { { UserInputType = E.UserInputType.MouseButton1 } }
				end)
				w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.KeyboardAndMouse)
				local stop = w.runtime.mount(function()
					return w.UI.Button "Late" { label = "Late", help = "Late help" }
				end, w.screen)
				w.engine.environment.poke(w.get("Late", "TextButton"), "GuiState", E.GuiState.Hover)
				w.advance(1)
				expect((w.find("Help"))):toBeNil()
				Nodes.fire(w.input.InputEnded, { UserInputType = E.UserInputType.MouseButton1 })
				w.advance(0.5)
				expect(w.get("HelpText", "TextLabel").Text):toBe("Late help")
				stop()
				w.stop()
			end,
		})

		it("shares native GUI mouse activity when plugin input bypasses UserInputService", {
			id = "native_callout_help::help while using the pointer::shares native GUI mouse activity when plugin input bypasses UserInputService",
			run = function()
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame {
						UI.Button "First" { label = "First", help = "First help" },
						UI.Button "Second" { label = "Second", help = "Second help" },
					}
				end, { motionLevel = "none" })
				local first, second, E = w.get("First", "TextButton"), w.get("Second", "TextButton"), w.Enum
				w.engine.environment.poke(first, "GuiState", E.GuiState.Hover)
				for _ = 1, 4 do
					Nodes.fire(first.MouseMoved, 10, 10)
					w.advance(0.3)
					expect((w.find("Help"))):toBeNil()
				end
				local button = { UserInputType = E.UserInputType.MouseButton1 }
				Nodes.fire(first.InputBegan, button)
				w.engine.environment.poke(first, "GuiState", E.GuiState.Idle)
				w.engine.environment.poke(second, "GuiState", E.GuiState.Hover)
				w.advance(1)
				expect((w.find("Help"))):toBeNil()
				Nodes.fire(first.InputEnded, button)
				w.advance(0.5)
				expect(w.get("HelpText", "TextLabel").Text):toBe("Second help")
				Nodes.fire(w.input.WindowFocusReleased)
				w.advance(1)
				expect((w.find("Help"))):toBeNil()
				Nodes.fire(w.input.WindowFocused)
				w.advance(0.3)
				expect((w.find("Help"))):toBeNil()
				w.advance(0.2)
				expect(w.get("HelpText", "TextLabel").Text):toBe("Second help")
				w.stop()
				expect((NativeEngine.connections(w.input.InputChanged))):toBe(0)
			end,
		})

		it("carries a nested stylesheet to its overlay without restyling sibling content", {
			id = "native_callout_help::help while using the pointer::carries a nested stylesheet to its overlay without restyling sibling content",
			run = function()
				local sheet: StyleSheet
				local link: StyleLink
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					sheet = Host.StyleSheet {}
					link = Host.StyleLink { StyleSheet = Compose.static(sheet) }
					return Host.Frame {
						sheet,
						link,
						UI.Button "Styled" { label = "Styled", help = "Styled help" },
					}
				end, { motionLevel = "none" })
				w.gui.SelectedObject = w.get("Styled", "TextButton")
				w.advance(0.5)
				local panel = w.get("Help", "Frame")
				local inherited = assert(assert(panel.Parent):FindFirstChildWhichIsA("StyleLink"))
				expect(inherited ~= nil):toBe(true)
				expect(inherited.StyleSheet):toBe(sheet)
				expect((w.screen:FindFirstChildWhichIsA("StyleLink"))):toBeNil()
				local replacement = w.engine.new("StyleSheet")
				link.StyleSheet = replacement
				expect(inherited.StyleSheet):toBe(replacement)
				w.gui.SelectedObject = nil
				expect((Nodes.isDestroyed(inherited))):toBe(true)
				expect((Nodes.isDestroyed(sheet))):toBe(false)
				w.stop()
			end,
		})

		it("falls back to sibling Form2 when its Form1 anchor hides and scales width for ten-foot", {
			id = "native_callout_help::help while using the pointer::falls back to sibling Form2 when its Form1 anchor hides and scales width for ten-foot",
			run = function()
				local form1Visible = Compose.cell(false)
				local form2Visible = Compose.cell(true)
				local form2Node: Frame? = nil
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					local anchor = UI.Button "GarageBtn" { label = "Garage" }
					local form1 = Host.Frame "Form1" {
						Visible = form1Visible,
						Size = NativeEngine.types.UDim2.fromOffset(120, 44),
						anchor,
					}
					local form2 = Host.Frame "Form2" {
						Visible = form2Visible,
						Position = NativeEngine.types.UDim2.fromOffset(300, 12),
						Size = NativeEngine.types.UDim2.fromOffset(44, 44),
						UI.Button "MenuBtn" { name = "Menu", icon = "menu" },
					}
					form2Node = form2
					local region = Host.Frame "TopbarNav" {
						Size = NativeEngine.types.UDim2.fromOffset(360, 56),
						form1,
						form2,
					}
					local tip = UI.Callout "RegionTip" {
						anchor = anchor,
						title = "Inspect Your Garage",
						onRetire = function() end,
					}
					return Host.Frame { region, tip }
				end, { motionLevel = "none" })
				if form2Node then
					w.engine.environment.poke(form2Node, "AbsoluteSize", NativeEngine.types.Vector2.new(44, 44))
				end
				expect(w.get("CalloutPanel", "Frame") ~= nil):toBeTrueWith("Form2 fallback mounted CalloutPanel")
				local desktopWidth = w.get("CalloutPanel", "Frame").Size.X.Offset
				expect(desktopWidth):toBe(280)
				w.stop()

				local tenFoot = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					local anchor = UI.Button "ConsoleGarage" {
						label = "Garage",
						Position = NativeEngine.types.UDim2.fromOffset(800, 40),
					}
					local tip = UI.Callout "ConsoleTip" {
						anchor = anchor,
						title = "Inspect Your Garage",
						onRetire = function() end,
					}
					return Host.Frame { anchor, tip }
				end, {
					motionLevel = "none",
					screen = NativeEngine.types.Vector2.new(1920, 1080),
				})
				tenFoot.engine.environment.poke(
					tenFoot.gui,
					"ViewportDisplaySize",
					NativeEngine.types.Enum.DisplaySize.Large
				)
				tenFoot.engine.environment.poke(tenFoot.input, "MouseEnabled", false)
				local consolePanel = tenFoot.get("CalloutPanel", "Frame")
				expect(consolePanel ~= nil):toBeTrueWith("Console CalloutPanel mounted")
				expect(consolePanel.Size.X.Offset > 280):toBeTrueWith("Console CalloutPanel wider than 280px")
				tenFoot.stop()
			end,
		})
	end)
end
