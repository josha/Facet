--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Facet = require("../src")
local nativeApp = require("../bench/native_app")
local overlay = require("./lib/overlay_world")

return function(harness: Verify.Harness)
	harness:case("cooldown sweeps follow the model and keep native activation", {
		id = "native_game_hud::cooldown",
		run = function()
			local remaining = Facet.Compose.cell(6)
			local total = Facet.Compose.cell(12)
			local charges = Facet.Compose.cell(2)
			local count = 0
			local w = overlay.new(function(UI: Facet.Controls)
				return UI.Button "Action" {
					label = "Use",
					icon = "bolt",
					charges = charges,
					cooldown = { remaining = remaining, total = total },
					onActivate = function()
						count += 1
					end,
				}
			end)
			local cover = w.get("Cooldown", "Frame")
			local action, track, bar =
				w.get("Action", "TextButton"), w.get("CooldownTrack", "Frame"), w.get("CooldownBar", "Frame")
			Verify.expect(assert(cover.Parent).Name):toBe("CooldownBounds")
			Verify.expect(cover.Size):toBe(w.engine.types.UDim2.fromScale(1, 1))
			Verify.expect(track:HasTag("facet-cooldown-track")):toBe(true)
			Verify.expect(bar:HasTag("facet-cooldown-bar")):toBe(true)
			Verify.expect(bar.Size.X.Scale):toBe(0.5)
			Verify.expect(track.Selectable):toBe(false)
			Verify.expect(action:HasTag("facet-disabled")):toBe(false)
			Verify.expect(w.find("CooldownWipe")):toBeNil()
			remaining:set(0)
			w.advance(0.01)
			Verify.expect(bar.Size.X.Scale > 0.5 and bar.Size.X.Scale < 1):toBe(true)
			w.advance(1)
			Verify.expect(track.Visible):toBe(false)
			remaining:set(24)
			w.advance(1)
			Verify.expect(bar.Size.X.Scale):toBe(0)
			total:set(48)
			w.advance(1)
			Verify.expect(bar.Size.X.Scale):toBe(0.5)
			charges:set(0)
			Verify.expect(w.get("Charges", "TextLabel").Text):toBe("0")
			Verify.expect(action:HasTag("facet-disabled")):toBe(true)
			remaining:set(0)
			Verify.expect(action:HasTag("facet-disabled")):toBe(false)
			for _, mode in
				{ w.Enum.PreferredInput.KeyboardAndMouse, w.Enum.PreferredInput.Gamepad, w.Enum.PreferredInput.Touch }
			do
				w.engine.environment.poke(w.input, "PreferredInput", mode)
				Nodes.fire(w.get("Action", "TextButton").Activated, nil, 1)
			end
			Verify.expect(count):toBe(3)
			w.stop()
		end,
	})
	harness:case("an icon-only cooldown sweeps the remaining time clockwise from the top", {
		id = "native_game_hud::cooldown-wipe",
		run = function()
			local remaining = Facet.Compose.cell(3)
			local w = overlay.new(function(UI: Facet.Controls)
				return UI.Button "Action" {
					icon = "bolt",
					shape = "circle",
					name = "Use",
					cooldown = { remaining = remaining, total = 8 },
				}
			end, { motionLevel = "none" })
			local right, left = w.get("CooldownRight", "Frame"), w.get("CooldownLeft", "Frame")
			Verify.expect(w.find("CooldownTrack")):toBeNil()
			Verify.expect(w.get("Action", "TextButton"):HasTag("facet-disabled")):toBe(false)
			Verify.expect(right.Visible):toBe(false)
			Verify.expect(left.Visible):toBe(true)
			Verify.expect(
				assert(assert(left:FindFirstChildWhichIsA("Frame")):FindFirstChildWhichIsA("UIGradient")).Rotation
			)
				:toBe(225)
			Verify.expect(assert(left:FindFirstChildWhichIsA("Frame")):HasTag("facet-scrim")):toBe(true)
			remaining:set(6)
			Verify.expect(right.Visible):toBe(true)
			Verify.expect(
				assert(assert(right:FindFirstChildWhichIsA("Frame")):FindFirstChildWhichIsA("UIGradient")).Rotation
			)
				:toBe(90)
			Verify.expect(
				assert(assert(left:FindFirstChildWhichIsA("Frame")):FindFirstChildWhichIsA("UIGradient")).Rotation
			)
				:toBe(180)
			remaining:set(0)
			Verify.expect(right.Visible or left.Visible):toBe(false)
			w.stop()
		end,
	})
	harness:case("cooldown uses theme duration and reduced motion", {
		id = "native_game_hud::cooldown-motion",
		run = function()
			for _, motion in { "normal", "none" } do
				local remaining = Facet.Compose.cell(10)
				local theme = Facet.themes.neutralPackage()
				theme.metrics.motion.fast = 0.8
				local w = overlay.new(function(UI: Facet.Controls)
					return UI.Button { label = "Action", cooldown = { remaining = remaining, total = 10 } }
				end, { theme = theme, motionLevel = motion })
				remaining:set(0)
				w.advance(0.4)
				local fraction = 1 - w.get("CooldownBar", "Frame").Size.X.Scale
				Verify.expect(if motion == "none" then fraction == 0 else math.abs(fraction - 0.5) < 1e-6):toBe(true)
				w.advance(0.4)
				Verify.expect(w.get("CooldownBar", "Frame").Size.X.Scale):toBe(1)
				w.stop()
			end
		end,
	})
	harness:case("cooldown rejects invalid model values", {
		id = "native_game_hud::cooldown-validation",
		run = function(test)
			local values = {
				{ remaining = math.huge, total = 10, charges = 1 },
				{ remaining = 0 / 0, total = 10, charges = 1 },
				{ remaining = 5, total = 0, charges = 1 },
				{ remaining = 5, total = -1, charges = 1 },
				{ remaining = 5, total = math.huge, charges = 1 },
				{ remaining = 5, total = 0 / 0, charges = 1 },
				{ remaining = 5, total = 10, charges = -1 },
				{ remaining = 5, total = 10, charges = 1.5 },
			}
			for _, value in values do
				local state = nativeApp()
				test:defer(state.dispose)
				Verify.expect(function()
					state.runtime.mount(function()
						return state.UI.Button {
							label = "Action",
							cooldown = { remaining = value.remaining, total = value.total },
							charges = value.charges,
						}
					end, state.target)
				end):toThrow()
			end
		end,
	})
	harness:case("cooldown footprint stays near Button and tears down", {
		id = "native_game_hud::footprint",
		run = function()
			local counts: { number } = {}
			for _, decorated in { false, true } do
				local state = nativeApp()
				local stop = state.runtime.mount(function()
					return state.UI.Button {
						label = "Action",
						icon = "bolt",
						cooldown = if decorated then { remaining = state.Compose.cell(6), total = 12 } else nil,
						charges = if decorated then state.Compose.cell(2) else nil,
					}
				end, state.target)
				table.insert(counts, #state.target:GetDescendants())
				stop()
				state.dispose()
				Verify.expect(state.engine.census().connections):toBe(0)
			end
			Verify.expect(counts[2] - counts[1]):toBe(10)
		end,
	})
	harness:case("rich help shares hover focus and long press placement", {
		id = "native_game_hud::rich-help",
		run = function()
			for _, mode in { "hover", "focus", "touch" } do
				local cost = Facet.Compose.cell("Cost: 12")
				local help: Facet.HelpSpec = {
					title = "Action details",
					body = "A short description.",
					rows = { { label = "Range", value = "Near" } },
					cost = cost,
					cooldown = "Cooldown: 8 seconds",
					flavour = "A quiet detail.",
				}
				local w = overlay.new(function(UI: Facet.Controls)
					return UI.Button "Action" { label = "Action", help = help }
				end, { motionLevel = "none" })
				local anchor = w.get("Action", "TextButton")
				w.engine.environment.poke(anchor, "AbsolutePosition", w.Vector2.new(300, 200))
				w.engine.environment.poke(anchor, "AbsoluteSize", w.Vector2.new(64, 64))
				if mode == "touch" then
					w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
					Nodes.fire(anchor.TouchLongPress, { w.Vector2.new(320, 220) }, w.Enum.UserInputState.Begin)
				elseif mode == "focus" then
					w.gui.SelectedObject = anchor
				else
					w.engine.environment.poke(anchor, "GuiState", w.Enum.GuiState.Hover)
				end
				w.advance(0.5)
				Verify.expect(w.get("HelpRow1", "TextLabel").Text):toBe("Range: Near")
				Verify.expect(w.get("HelpFlavour", "TextLabel").Text):toBe("A quiet detail.")
				cost:set("Cost: 9")
				Verify.expect(w.get("HelpCost", "TextLabel").Text):toBe("Cost: 9")
				Verify.expect(w.get("HelpCooldown", "TextLabel").Text):toBe("Cooldown: 8 seconds")
				w.engine.environment.poke(w.get("Help", "Frame"), "AbsoluteSize", w.Vector2.new(240, 180))
				w.advance(1 / 60, 2)
				Verify.expect(w.get("Help", "Frame"):HasTag("facet-tooltip")):toBe(true)
				w.engine.environment.poke(w.screen, "AbsoluteSize", w.Vector2.new(360, 640))
				local panel = w.get("Help", "Frame")
				local x = panel.Position.X.Offset - panel.AnchorPoint.X * panel.AbsoluteSize.X
				local y = panel.Position.Y.Offset - panel.AnchorPoint.Y * panel.AbsoluteSize.Y
				Verify.expect(x >= 8 and x + 240 <= 352):toBe(true)
				Verify.expect(y >= 8 and y + 180 <= 632):toBe(true)
				w.stop()
			end
		end,
	})
	harness:case("help lines carry theme tones and drop an empty value", {
		id = "native_game_hud::help-tones",
		run = function()
			local help: Facet.HelpSpec = {
				title = "Ashen Longsword",
				titleTone = "rare",
				body = "Two-hand sword",
				rows = {
					{ label = "+4 Strength", value = "", tone = "positive" },
					{ label = "Requires level 12", value = "", tone = "negative" },
					{ label = "Range", value = "Near" },
				},
			}
			local w = overlay.new(function(UI: Facet.Controls)
				return UI.Button "Item" { label = "Item", help = help }
			end, { motionLevel = "none" })
			local anchor = w.get("Item", "TextButton")
			w.engine.environment.poke(anchor, "GuiState", w.Enum.GuiState.Hover)
			w.advance(0.5)
			Verify.expect(w.get("HelpTitle", "TextLabel"):HasTag("facet-tone-rare")):toBe(true)
			Verify.expect(w.get("HelpRow1", "TextLabel").Text):toBe("+4 Strength")
			Verify.expect(w.get("HelpRow1", "TextLabel"):HasTag("facet-tone-positive")):toBe(true)
			Verify.expect(w.get("HelpRow2", "TextLabel").Text):toBe("Requires level 12")
			Verify.expect(w.get("HelpRow2", "TextLabel"):HasTag("facet-tone-negative")):toBe(true)
			Verify.expect(w.get("HelpRow3", "TextLabel").Text):toBe("Range: Near")
			for _, tag in w.get("HelpRow3", "TextLabel"):GetTags() do
				Verify.expect(string.sub(tag, 1, 11) == "facet-tone-"):toBe(false)
			end
			w.stop()
			for _, bad in
				{
					{ title = "A", titleTone = "", body = "B" },
					{ title = "A", titleTone = "2nd", body = "B" },
					{ body = "B", rows = { { label = "L", value = "V", tone = 4 } } },
					{ body = "B", rows = { { label = "L", value = "V", colour = "red" } } },
				}
			do
				local raised = pcall(function()
					local probe = overlay.new(function(UI: Facet.Controls)
						return UI.Button "Bad" { label = "Bad", help = (bad :: unknown) :: Facet.HelpSpec }
					end, { motionLevel = "none" })
					probe.stop()
				end)
				Verify.expect(raised):toBe(false)
			end
		end,
	})
	harness:case("world portals share the sheet provider and lifetime for both surfaces", {
		id = "native_game_hud::world-surfaces",
		run = function()
			local state = nativeApp()
			local Host = state.Host
			local sheet: StyleSheet
			local source: StyleLink
			local billboard: BillboardGui
			local surface: SurfaceGui
			local stop = state.runtime.mount(function()
				sheet = Host.StyleSheet {}
				source = Host.StyleLink { StyleSheet = state.Compose.static(sheet) }
				billboard = Host.BillboardGui "Nameplate" {}
				surface = Host.SurfaceGui "Prompt" {}
				return Host.Folder {
					billboard,
					surface,
					Host.ScreenGui {
						sheet,
						source,
						state.UI.provide(function()
							return state.UI.worldSurface(billboard, function()
								Verify.expect(Facet.controls(state.runtime)):toBe(state.UI)
								return state.UI.Text { text = "Nameplate" }
							end)
						end),
						state.UI.worldSurface(surface, function()
							return state.UI.Button { label = "Interact" }
						end),
					},
				}
			end, state.target)
			for _, layer in { billboard, surface } do
				local inherited = assert(layer:FindFirstChildWhichIsA("StyleLink"))
				assert(inherited and inherited:IsA("StyleLink"))
				Verify.expect(inherited.StyleSheet):toBe(sheet)
			end
			local replacement: StyleSheet = state.engine.new("StyleSheet")
			source.StyleSheet = replacement
			local inherited = assert(billboard:FindFirstChildWhichIsA("StyleLink"))
			assert(inherited and inherited:IsA("StyleLink"))
			Verify.expect(inherited.StyleSheet):toBe(replacement)
			stop()
			replacement:Destroy()
			state.dispose()
			Verify.expect(state.engine.census().connections):toBe(0)
		end,
	})
	harness:case("removing world content preserves borrowed layers and their children", {
		id = "native_game_hud::borrowed-world-surfaces",
		run = function()
			for _, kind in { "BillboardGui", "SurfaceGui" } do
				local state = nativeApp()
				local layer: BillboardGui | SurfaceGui = state.engine.new(kind)
				layer.Parent = state.target
				local retained: TextLabel = state.engine.new("TextLabel")
				retained.Parent = layer
				local shown = state.Compose.cell(true)
				local stop = state.runtime.mount(function()
					local sheet = state.Host.StyleSheet {}
					return state.Host.ScreenGui {
						sheet,
						state.Host.StyleLink { StyleSheet = state.Compose.static(sheet) },
						state.Compose.show(shown, function()
							return state.UI.worldSurface(layer, function()
								return state.UI.Text { text = "Nameplate" }
							end)
						end),
					}
				end, state.target)
				Verify.expect(#layer:GetChildren()):toBe(3)
				shown:set(false)
				Verify.expect(#layer:GetChildren()):toBe(1)
				Verify.expect(retained.Parent):toBe(layer)
				shown:set(true)
				Verify.expect(#layer:GetChildren()):toBe(3)
				stop()
				Verify.expect(layer.Parent):toBe(state.target)
				Verify.expect(#layer:GetChildren()):toBe(1)
				layer:Destroy()
				state.dispose()
				Verify.expect(state.engine.census().connections):toBe(0)
			end
		end,
	})
	harness:case("world surface performance scene updates 64 portals without rebuilding layers", {
		id = "native_game_hud::world-perf",
		run = function()
			local state = nativeApp()
			local build = require("../examples/performance/world_surfaces")
			local step: () -> ()
			local stop = state.runtime.mount(function()
				local part = state.Host.Part { Anchored = true }
				local scene, update = build({
					runtime = state.runtime,
					UI = state.UI,
					Host = Facet.host(state.runtime),
					parent = state.target,
					adornee = part,
					size = state.types.UDim2.fromOffset(160, 40),
					count = 64,
				})
				step = update
				return state.Host.Folder { part, scene }
			end, state.target)
			local count = #state.target:GetDescendants()
			for _ = 1, 10 do
				step()
			end
			Verify.expect(#state.target:GetDescendants()):toBe(count)
			local layers = 0
			for _, node in state.target:GetChildren() do
				if node:IsA("BillboardGui") then
					layers += 1
					local text = assert(node:FindFirstChildWhichIsA("TextLabel"))
					assert(text and text:IsA("TextLabel"))
					Verify.expect(string.find(text.Text, ": 10", 1, true) ~= nil):toBe(true)
				end
			end
			Verify.expect(layers):toBe(64)
			stop()
			Verify.expect(#state.target:GetChildren()):toBe(0)
			state.dispose()
			Verify.expect(state.engine.census().connections):toBe(0)
		end,
	})
end
