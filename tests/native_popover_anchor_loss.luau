--!strict
local Nodes = require("./lib/nodes")
local Shared = require("../src/ui/types")
local OverlayProps = require("../src/ui/overlay_props")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness, solve: typeof(require("../src/ui/overlay_placement").solve))
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local materialize = require("./lib/materialize")
	local Compose = require("../src/vendor/compose/src/core")
	local Vector2 = require("./lib/native_engine").types.Vector2
	local LIFT = require("./native_popover_fixtures").LIFT
	local corner = require("./native_popover_fixtures").corner
	local near = require("./native_popover_fixtures").near
	type Log = { changes: { boolean }, dismissed: { string } }
	local caller = require("./native_popover_fixtures").caller
	local content = require("./native_popover_fixtures").content
	type Builder = (FacetControls, RobloxHost) -> OverlayProps.PopoverSpec
	type MountOptions = Shared.Config & { extra: { (FacetControls, RobloxHost) -> Compose.Child }? }
	local mount = require("./native_popover_fixtures").mount

	describe("native Popover: sources, anchor loss and bounds", function()
		local scenario = Cases.bdd(it, "native_popover::native Popover: sources, anchor loss and bounds::")
		local function sourced(
			open: Compose.Input<boolean>,
			log: Log,
			change: (boolean) -> (),
			target: GuiObject
		): Builder
			return function(UI: FacetControls, Host: RobloxHost)
				local spec: OverlayProps.PopoverSpec = {
					isPresented = open,
					onPresentedChange = change,
					onDismiss = function(reason: string)
						table.insert(log.dismissed, reason)
					end,
					source = { node = target },
					content = function(): Instance
						return content(UI, Host)
					end,
				}
				return spec
			end
		end

		scenario("a node source follows its node; removing it releases at once and reports anchorLost once", function()
			local open, log, change = caller()
			local target: GuiObject
			local build: Builder = function(UI: FacetControls, Host: RobloxHost)
				target = Host.Frame "Target" {}
				local specOf = sourced(open, log, change, target)
				return specOf(UI, Host)
			end
			local options: MountOptions = {
				extra = {
					function(): Instance
						return target
					end,
				},
			}
			local w = mount(build, options)
			open:set(true)
			local panel = w.get("Panel", "Frame")
			expect(panel ~= nil):toBe(true)
			w.engine.environment.poke(target, "AbsolutePosition", Vector2.new(100, 100))
			w.engine.environment.poke(target, "AbsoluteSize", Vector2.new(80, 40))
			w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(200, 100))
			expect((near(select(2, corner(panel)), 148 + LIFT))):toBe(true)
			local holder = target.Parent
			target.Parent = nil
			expect((w.find("Panel"))):toBeNil()
			expect((table.concat(log.dismissed, ","))):toBe("anchorLost")
			expect((open:peek())):toBe(false)
			target.Parent = holder
			expect((w.find("Panel"))):toBeNil()
			open:set(true)
			expect(w.get("Panel", "Frame") ~= nil):toBe(true)
			w.stop()
		end)

		scenario("a rect source never draws a tail; crossOffset and edge reach the placement", function()
			local open = Compose.cell(true)
			local w = mount(function(UI: FacetControls, Host: RobloxHost)
				return {
					isPresented = open,
					source = { rect = { x = 300, y = 200, w = 40, h = 40 } },
					edge = "trailing",
					align = "start",
					crossOffset = 10,
					tail = true,
					content = function(): Instance
						return content(UI, Host)
					end,
				}
			end)
			local panel = w.get("Panel", "Frame")
			w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(120, 80))
			expect((w.find("Tail"))):toBeNil()
			local expected = solve({
				source = { x = 300, y = 200, w = 40, h = 40 },
				size = { w = 120, h = 80 },
				safe = { x = 8, y = 8, w = 800 - 16, h = 600 - 16 },
				edge = "trailing",
				align = "start",
				gap = 8,
				crossOffset = 10,
			})
			expect(expected.x):toBe(348)
			expect(panel.Position.X.Offset):toBe(expected.x)
			expect(panel.Position.Y.Offset):toBe(210)
			w.stop()
			local tailed = mount(function(UI: FacetControls, Host: RobloxHost)
				return {
					isPresented = Compose.cell(true),
					trigger = UI.Button "Open" { label = "Open" },
					content = function(): Instance
						return content(UI, Host)
					end,
				}
			end)
			local trigger = tailed.get("Open", "TextButton")
			tailed.engine.environment.poke(trigger, "AbsolutePosition", Vector2.new(300, 100))
			tailed.engine.environment.poke(trigger, "AbsoluteSize", Vector2.new(100, 44))
			tailed.engine.environment.poke(tailed.get("Panel", "Frame"), "AbsoluteSize", Vector2.new(160, 80))
			local tail = tailed.get("Tail", "Frame")
			expect(tail.Visible and tail.Size.X.Offset == 16 and tail:HasTag("facet-tail")):toBe(true)
			expect(tail:HasTag("facet-tail-edge-bottom") and not tail:HasTag("facet-tail-edge-top")):toBe(true)
			expect(tail.Position.X.Offset):toBe(350)
			expect((near(tail.Position.Y.Offset, 144 + 8 + LIFT))):toBe(true)
			expect((near(select(2, corner(tailed.get("Panel", "Frame"))), 144 + 8 + LIFT))):toBe(true)
			tailed.stop()
		end)

		scenario(
			"maxWidth and maxHeight bound the whole panel inside the live safe box, and the body scrolls",
			function()
				local w = mount(function(UI: FacetControls, Host: RobloxHost)
					return {
						isPresented = Compose.cell(true),
						source = { rect = { x = 100, y = 20, w = 40, h = 40 } },
						maxWidth = 220,
						maxHeight = 180,
						content = function(): Instance
							return content(UI, Host)
						end,
					}
				end)
				local body = w.get("Body", "ScrollingFrame")
				expect(body.ClassName):toBe("ScrollingFrame")
				expect(body.AutomaticCanvasSize):toBe(w.Enum.AutomaticSize.None)
				local limit = assert(body:FindFirstChildWhichIsA("UISizeConstraint"))
				expect(limit.MaxSize):toBe(w.Vector2.new(220 - 16 + body.ScrollBarThickness, 180 - 16))
				local flow = w.get("Flow", "Frame")
				expect(assert(flow:FindFirstChildWhichIsA("UISizeConstraint")).MaxSize.X):toBe(220 - 16)
				w.engine.environment.poke(flow, "AbsoluteSize", Vector2.new(200, 1050))
				expect(body.CanvasSize.Y.Offset):toBe(1050)
				local panel = w.get("Panel", "Frame")
				local margin = assert(panel:FindFirstChildWhichIsA("UIPadding"))
				expect(margin.PaddingLeft.Offset):toBe(8)
				expect(margin.PaddingRight.Offset + body.ScrollBarThickness):toBe(8)
				w.advance(0.5, 10)
				w.engine.environment.poke(flow, "AbsoluteSize", Vector2.new(200, 60))
				expect(body.Size.Y.Offset):toBe(60)
				expect(body.CanvasSize.Y.Offset):toBe(0)
				w.engine.environment.poke(flow, "AbsoluteSize", Vector2.new(200, 1050))
				expect(body.Size.Y.Offset):toBe(180 - 16)
				expect(body.AutomaticSize):toBe(w.Enum.AutomaticSize.X)
				w.engine.environment.poke(w.screen, "AbsoluteSize", Vector2.new(150, 600))
				expect(limit.MaxSize.X):toBe(150 - 16 - 16 + 4)
				w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(134, 164))
				expect(panel.Position.X.Offset + 134 <= 150 - 8):toBe(true)
				w.stop()
			end
		)

		scenario("content wider than the safe box keeps the panel inside it and scrolls sideways", function()
			local w = mount(function(UI: FacetControls, Host: RobloxHost)
				return {
					isPresented = Compose.cell(true),
					source = { rect = { x = 100, y = 20, w = 40, h = 40 } },
					maxWidth = 220,
					content = function(): Instance
						return content(UI, Host)
					end,
				}
			end)
			local body, flow, card = w.get("Body", "ScrollingFrame"), w.get("Flow", "Frame"), w.get("Card", "Frame")
			expect(body.AutomaticSize):toBe(w.Enum.AutomaticSize.X)
			expect(flow.AutomaticSize):toBe(w.Enum.AutomaticSize.XY)
			w.engine.environment.poke(card, "AbsoluteSize", Vector2.new(420, 60))
			expect(body.AutomaticSize):toBe(w.Enum.AutomaticSize.None)
			expect(body.Size.X.Offset):toBe(220 - 16 + body.ScrollBarThickness)
			expect(body.ScrollingDirection):toBe(w.Enum.ScrollingDirection.XY)
			expect(body.CanvasSize.X.Offset):toBe(420)
			expect(flow.Size.X.Offset):toBe(220 - 16)
			expect(flow.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
			w.engine.environment.poke(card, "AbsoluteSize", Vector2.new(120, 60))
			expect(body.AutomaticSize):toBe(w.Enum.AutomaticSize.X)
			expect(body.Size.X.Offset):toBe(0)
			expect(body.ScrollingDirection):toBe(w.Enum.ScrollingDirection.Y)
			expect(body.CanvasSize.X.Offset):toBe(0)
			expect(flow.AutomaticSize):toBe(w.Enum.AutomaticSize.XY)
			w.stop()
		end)
		scenario("the body is exactly as tall as its canvas while a presentation scale shrinks the panel", function()
			local w = mount(function(UI: FacetControls, Host: RobloxHost)
				return {
					isPresented = Compose.cell(true),
					source = { rect = { x = 100, y = 20, w = 40, h = 40 } },
					content = function(): Instance
						return content(UI, Host)
					end,
				}
			end)
			local body, flow = w.get("Body", "ScrollingFrame"), w.get("Flow", "Frame")
			w.engine.environment.poke(
				Nodes.as(Nodes.find(body, "LayoutUnit"), "Frame"),
				"AbsoluteSize",
				Vector2.new(90, 0.9)
			)
			w.engine.environment.poke(flow, "AbsoluteSize", Vector2.new(180, 32.4))
			w.engine.environment.poke(
				assert(flow:FindFirstChildWhichIsA("UIListLayout")),
				"AbsoluteContentSize",
				Vector2.new(180, 32.4)
			)
			expect(body.Size.Y.Offset):toBe(36)
			expect(body.CanvasSize.Y.Offset):toBe(0)
			w.stop()
		end)

		scenario(
			"measures the content at rest before the entrance and holds that height while the panel fades",
			function()
				local w = mount(function(UI: FacetControls, Host: RobloxHost)
					return {
						isPresented = Compose.cell(true),
						source = { rect = { x = 100, y = 20, w = 40, h = 40 } },
						content = function(): Instance
							return content(UI, Host)
						end,
					}
				end)
				local body, flow, panel =
					w.get("Body", "ScrollingFrame"), w.get("Flow", "Frame"), w.get("Panel", "Frame")
				local scale = materialize.of(panel)
				expect(scale.Scale):toBe(1)
				w.engine.environment.poke(flow, "AbsoluteSize", Vector2.new(180, 60))
				w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(196, 76))
				w.advance(1 / 60)
				w.engine.environment.poke(flow, "AbsoluteSize", Vector2.new(180, 96))
				w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(196, 112))
				w.advance(1 / 60)
				expect(scale.Scale):toBe(1)
				expect(body.Size.Y.Offset):toBe(96)
				w.advance(1 / 60)
				w.advance(1 / 60)
				expect(scale.Scale):toBe(1)
				expect(panel.AbsoluteSize):toBe(Vector2.new(196, 112))
				expect(panel.AutomaticSize):toBe(w.Enum.AutomaticSize.XY)
				expect(w.find("PresentationPaint")):toBeNil()
				expect(w.find("PresentationScale")):toBeNil()
				w.engine.environment.poke(flow, "AbsoluteSize", Vector2.new(180, 94))
				expect(body.Size.Y.Offset):toBe(96)
				w.advance(0.5, 10)
				expect(scale.Scale):toBe(1)
				expect(body.Size.Y.Offset):toBe(94)
				w.stop()
			end
		)

		scenario("under reduced motion shows whole, without a fade, once the panel has rested", function()
			local w = mount(function(UI: FacetControls, Host: RobloxHost)
				return {
					isPresented = Compose.cell(true),
					source = { rect = { x = 100, y = 20, w = 40, h = 40 } },
					content = function(): Instance
						return content(UI, Host)
					end,
				}
			end, { motionLevel = "none" })
			local flow, panel = w.get("Flow", "Frame"), w.get("Panel", "Frame")
			w.engine.environment.poke(flow, "AbsoluteSize", Vector2.new(180, 60))
			w.advance(1 / 60)
			w.engine.environment.poke(flow, "AbsoluteSize", Vector2.new(180, 96))
			w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(200, 120))
			w.advance(1 / 60, 3)
			local fade = Nodes.maybe(panel:FindFirstChild("FadePaint"), "UIGradient")
			expect(fade == nil or fade.Transparency.Keypoints[1].Value == 0):toBe(true)
			expect(panel:FindFirstChild("Fade")):toBeNil()
			w.stop()
		end)

		scenario("a source that never mounts waits without an error and warns once, naming the source", function()
			local function environmentOf(module: unknown): { [string]: unknown }
				assert(type(module) == "function")
				return getfenv(module)
			end
			local env = environmentOf(require("../src/ui/nav_popover"))
			local warnings: { string } = {}
			env.warn = function(...)
				local parts: { string } = {}
				for index = 1, select("#", ...) do
					table.insert(parts, tostring((select(index, ...))))
				end
				table.insert(warnings, table.concat(parts, " "))
			end
			local ok, err = pcall(function()
				local open = Compose.cell(true)
				local w = mount(function(UI: FacetControls, Host: RobloxHost)
					local nowhere: GuiObject = Host.Frame "Nowhere" {}
					return {
						isPresented = open,
						source = { node = nowhere },
						content = function(): Instance
							return content(UI, Host)
						end,
					}
				end)
				expect((w.find("Panel"))):toBeNil()
				open:set(false)
				open:set(true)
				expect((w.find("Panel"))):toBeNil()
				expect(#warnings):toBe(1)
				expect(string.find(warnings[1], "Nowhere", 1, true) ~= nil):toBe(true)
				w.stop()
			end)
			env.warn = nil
			if not ok then
				error(err, 0)
			end
		end)
	end)
end
