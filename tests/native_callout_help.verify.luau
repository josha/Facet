--!strict
local Nodes = require("./lib/nodes")
local NativeEngine = require("./lib/native_engine")
local NavigationProps = require("../src/ui/navigation_props")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type OverlayAction = typeof(require("@repo/tools/typecheck/aliases").OverlayAction)
	local Compose = require("../src/vendor/compose/src/core")
	local overlay = require("./lib/overlay_world")
	local TIP = require("./native_callout_help_fixtures").TIP
	local edgeCell = require("./native_callout_help_fixtures").edgeCell
	local tip = require("./native_callout_help_fixtures").tip
	local mount = require("./native_callout_help_fixtures").mount
	local buttons = require("./native_callout_help_fixtures").buttons

	describe("native Callout: callbacks during a show never strand or double-close a plate", function()
		local scenario = Cases.bdd(
			it,
			"native_callout_help::native Callout: callbacks during a show never strand or double-close a plate::"
		)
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
							anchor = Nodes.as(first, "GuiObject"),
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
						anchor = Nodes.as(second, "GuiObject"),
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

		scenario("dismissing from inside the plate hands the selection to the anchor at once", function()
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
		end)

		scenario("disposal inside onShow releases the queue slot", function()
			local w = pair(function(state)
				state.gate:set(false)
			end)
			expect((w.find("Body"))):toBeNil()
			expect(w.get("SecondBody", "TextLabel") ~= nil):toBe(true)
			expect(#w.all("CalloutPanel", "GuiObject")):toBe(1)
			w.stop()
		end)

		scenario("an ordinary throw in onShow still shows the plate and keeps the slot accounting", function()
			local failures: { string } = {}
			local reports: { string } = {}
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				local first = UI.Button "Plus" { label = "+" }
				local second = UI.Button "Share" { label = "Share" }
				return Host.Frame {
					Name = "Editor",
					Host.Frame { Name = "Bar", first, second },
					UI.Callout "First" {
						anchor = Nodes.as(first, "GuiObject"),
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
						anchor = Nodes.as(second, "GuiObject"),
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
		end)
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
								anchor = Nodes.as(anchor, "GuiObject"),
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
		local scenario = Cases.bdd(it, "native_callout_help::native Callout: rich parts::")
		it("side callouts use the available height and react to edge changes", function(own)
			local edge = edgeCell("trailing")
			local w = Nodes.invoke(mount, function(_: unknown, _: unknown, anchor: GuiObject)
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
		scenario("the full composition paints every part, and one or two actions replace the bottom dismiss", function()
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
							role = "default",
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
		end)

		scenario("an action retires its own generation once, and never a newer one it presented", function()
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
								anchor = Nodes.as(anchor, "GuiObject"),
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
		end)

		scenario("a throwing action still retires the presentation it belonged to, exactly once", function()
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
		end)

		scenario("a disabled action cannot fire", function()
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
		end)

		scenario(
			"closeButton adds a top close and keeps the legacy bottom dismiss when there are no actions",
			function()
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
			end
		)

		scenario("an empty composition and malformed parts are refused by name", function()
			local print = function() end
			local malformed: { Nodes.Fields } = {
				{},
				{ closeButton = true },
				{ media = { image = "x", aspectRatio = 1, height = 20 } },
				{ media = { image = "x" } },
				{ media = { image = "x", aspectRatio = -1 } },
				{ media = { image = "x", height = 10, scaleMode = "tile" } },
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
				{ actions = { { id = "A", label = "A", onActivate = print, role = "primary" } } },
				{ closeButton = "yes", title = "T" },
				{ title = 4 },
			}
			for index, bad in malformed do
				local ok = pcall(function()
					Nodes.invoke(mount, function(_: unknown, _: unknown, anchor: GuiObject)
						local fields: { [string]: unknown } = {}
						Nodes.merge(fields, bad)
						Nodes.merge(fields, { anchor = anchor, onRetire = function() end })
						return fields
					end).stop()
				end)
				expect(`case {index}: {ok}`):toBe(`case {index}: false`)
			end
		end)
	end)

	require("./native_callout_help_structured_help")(verifyHarness)

	require("./native_callout_help_touch_placement")(verifyHarness, require("../src/ui/overlay_placement").solve)
end
