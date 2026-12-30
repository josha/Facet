--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local InputProps = require("../src/ui/input_props")
local FixtureBridge = require("@verify/src/roblox/fixture-bridge")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	local ComposeTypes = require("../src/vendor/compose/src/core")
	type Use = ComposeTypes.Use
	local Compose = require("../src/vendor/compose/src/core")
	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local world = require("./native_inputs_fixtures").world
	local find = require("./native_inputs_fixtures").find
	local scenario = Cases.bdd(it, "native_inputs::native input controls::")

	scenario("updates explicit shortcut alternatives without owning input bindings", function()
		local tracking: FixtureBridge.Tracking
		local separator, chords = Compose.cell(" or "), Compose.cell({ { "Ctrl", "K" }, { "F1" } })
		local node, stop, engine = world(function(UI: FacetControls)
			local props: InputProps.ShortcutHintKeysProps = { keys = chords, separator = separator }
			return UI.ShortcutHint(props)
		end, function(_, fixture)
			tracking = fixture.track()
			return {}
		end)
		expect(Nodes.as(node, "TextLabel").Text):toBe("Ctrl+K or F1")
		separator:set("ou")
		expect(Nodes.as(node, "TextLabel").Text):toBe("Ctrl+K ou F1")
		separator:set(" / ")
		chords:set({ { "Shift", "P" } })
		expect(Nodes.as(node, "TextLabel").Text):toBe("Shift+P")
		for _, instance in tracking.created do
			expect(instance.ClassName == "InputAction" or instance.ClassName == "InputContext"):toBe(false)
		end
		tracking.stop()
		stop()
		expect(function()
			world(function(UI: FacetControls)
				local props: InputProps.ShortcutHintKeysProps = { keys = { { "" } } }
				return UI.ShortcutHint(props)
			end)
		end):toThrow()
	end)

	scenario("borrows native preferred bindings and releases replaced hint observers", function()
		local action: InputAction
		local first: InputBinding
		local second: InputBinding
		local node, stop, engine = world(function(UI: FacetControls, engine)
			action, first, second = engine.new("InputAction"), engine.new("InputBinding"), engine.new("InputBinding")
			first.KeyCode, first.DisplayName = engine.types.Enum.KeyCode.F, ""
			second.KeyCode, second.DisplayName = engine.types.Enum.KeyCode.ButtonX, "Interact"
			engine.environment.poke(VerifyRoblox.assertInstance(action), "PreferredBinding", first)
			local props: InputProps.ShortcutHintActionProps = { action = action }
			return UI.ShortcutHint(props)
		end)
		expect(Nodes.as(find(node, "Key"), "TextLabel").Text):toBe("F")
		first.DisplayName = "Use"
		expect(Nodes.as(find(node, "Key"), "TextLabel").Text):toBe("Use")
		engine.environment.poke(VerifyRoblox.assertInstance(action), "PreferredBinding", second)
		expect(Nodes.as(find(node, "Key"), "TextLabel").Text):toBe("Interact")
		expect((engineLib.connections(first:GetPropertyChangedSignal("DisplayName")))):toBe(0)
		engine.environment.poke(VerifyRoblox.assertInstance(action), "PreferredBinding", nil)
		expect((find(node, "Key"))):toBe(nil)
		expect((engineLib.connections(second:GetPropertyChangedSignal("DisplayName")))):toBe(0)
		stop()
		expect(engine.environment.isAlive(VerifyRoblox.assertInstance(action))):toBe(true)
		expect((engineLib.connections(action:GetPropertyChangedSignal("PreferredBinding")))):toBe(0)
	end)

	scenario("hides a keyboard-only binding while the player uses a gamepad", function()
		local action: InputAction
		local keyboard: InputBinding
		local pad: InputBinding
		local input: UserInputService
		local node, stop, engine = world(function(UI: FacetControls, engine)
			action, keyboard, pad = engine.new("InputAction"), engine.new("InputBinding"), engine.new("InputBinding")
			keyboard.KeyCode, keyboard.DisplayName = engine.types.Enum.KeyCode.Slash, "/"
			pad.KeyCode, pad.DisplayName = engine.types.Enum.KeyCode.ButtonY, "Search"
			engine.environment.poke(VerifyRoblox.assertInstance(action), "PreferredBinding", keyboard)
			local props: InputProps.ShortcutHintActionProps = { action = action }
			return UI.ShortcutHint(props)
		end, function(engine)
			input = engine.new("UserInputService")
			local service = VerifyRoblox.assertInstance(input)
			engine.environment.poke(service, "PreferredInput", engine.types.Enum.PreferredInput.Gamepad)
			engine.environment.poke(service, "GamepadEnabled", true)
			return { services = { UserInputService = input } }
		end)
		expect((find(node, "Key"))):toBe(nil)
		expect(node.BackgroundTransparency):toBe(1)
		engine.environment.poke(VerifyRoblox.assertInstance(action), "PreferredBinding", pad)
		expect(Nodes.as(find(node, "Key"), "TextLabel").Text):toBe("Search")
		expect(node.BackgroundTransparency):toBe(0)
		local service = VerifyRoblox.assertInstance(input)
		engine.environment.poke(service, "PreferredInput", engine.types.Enum.PreferredInput.KeyboardAndMouse)
		engine.environment.poke(service, "GamepadEnabled", false)
		engine.environment.poke(VerifyRoblox.assertInstance(action), "PreferredBinding", keyboard)
		expect(Nodes.as(find(node, "Key"), "TextLabel").Text):toBe("/")
		stop()
	end)

	scenario("names whitespace and named keys instead of showing the layout character", function()
		local action: InputAction
		local binding: InputBinding
		local keyCodes: typeof(Enum.KeyCode)
		local node, stop, engine = world(function(UI: FacetControls, engine)
			action, binding = engine.new("InputAction"), engine.new("InputBinding")
			keyCodes = engine.types.Enum.KeyCode
			binding.KeyCode, binding.DisplayName = keyCodes.Space, ""
			engine.environment.poke(VerifyRoblox.assertInstance(action), "PreferredBinding", binding)
			local props: InputProps.ShortcutHintActionProps = { action = action }
			return UI.ShortcutHint(props)
		end, function(engine)
			local input = engine.new("UserInputService")
			engine.environment.fakeOn(input, "GetImageForKeyCode", function()
				return ""
			end)
			engine.environment.fakeOn(input, "GetStringForKeyCode", function(_self: unknown, code: EnumItem): string
				return if code.Name == "Space" then " " elseif code.Name == "Q" then "A" else ""
			end)
			return { services = { UserInputService = input } }
		end)
		expect(Nodes.as(find(node, "Key"), "TextLabel").Text):toBe("Space")
		binding.KeyCode = keyCodes.LeftShift
		expect(Nodes.as(find(node, "Key"), "TextLabel").Text):toBe("Shift")
		binding.KeyCode = keyCodes.Q
		expect(Nodes.as(find(node, "Key"), "TextLabel").Text):toBe("A")
		stop()
	end)

	it("keeps compact controller glyphs as readable as console control text", {
		id = "native_inputs::ten-foot-controller-glyph",
		run = function()
			local distance = Compose.cell<<"near" | "ten-foot">>("ten-foot")
			local binding: InputBinding? = nil
			local node, stop, engine, _, ctx = world(function(UI, engine)
				local action: InputAction = engine.new("InputAction")
				local nativeBinding: InputBinding = engine.new("InputBinding")
				binding = nativeBinding
				nativeBinding.KeyCode = engine.types.Enum.KeyCode.ButtonX
				engine.environment.poke(VerifyRoblox.assertInstance(action), "PreferredBinding", nativeBinding)
				return UI.ShortcutHint { action = action, controlSize = "compact" }
			end, function(engine)
				local input: UserInputService = engine.new("UserInputService")
				engine.environment.fakeOn(input, "GetImageForKeyCode", function()
					return "rbxasset://textures/ui/Controls/XboxController/ButtonX@2x.png"
				end)
				return {
					services = { UserInputService = input },
					environment = {
						preferredInput = "Gamepad",
						viewingDistance = distance,
					},
				}
			end)
			local glyph = Nodes.as(find(node, "Glyph"), "ImageLabel")
			expect(glyph.Size.X.Offset >= ctx.metric("typography.control.size")):toBe(true)
			expect(ctx.metric("typography.caption.size") >= 24):toBe(true)
			expect(ctx.metric("typography.body.size") >= 28):toBe(true)
			expect(find(node, "Key")):toBe(nil)
			Nodes.merge(assert(binding), { DisplayImage = VerifyRoblox.datatypes.Content.fromUri("rbxassetid://123") })
			glyph = Nodes.as(find(node, "Glyph"), "ImageLabel")
			expect(glyph:HasTag("facet-shortcut-glyph")):toBe(true)
			expect(glyph.Size.X.Offset >= ctx.metric("typography.control.size")):toBe(true)
			distance:set("near")
			expect(glyph.Size.X.Offset):toBe(ctx.controlSize("compact", "iconSize"))
			stop()
		end,
	})

	scenario("inks a platform glyph with the cap text color, so a white console glyph reads on a light cap", function()
		local node, stop = world(function(UI: FacetControls, engine)
			local action, binding = engine.new("InputAction"), engine.new("InputBinding")
			binding.KeyCode = engine.types.Enum.KeyCode.ButtonY
			engine.environment.poke(VerifyRoblox.assertInstance(action), "PreferredBinding", binding)
			local props: InputProps.ShortcutHintActionProps = { action = action }
			return UI.ShortcutHint(props)
		end, function(engine)
			local input = engine.new("UserInputService")
			input.GetImageForKeyCode = function(_self: unknown, code: EnumItem): string
				return if code.Name == "ButtonY"
					then "rbxasset://textures/ui/Controls/XboxController/ButtonY@2x.png"
					else ""
			end
			return { services = { UserInputService = input } }
		end)
		local glyph = Nodes.as(find(node, "Glyph"), "ImageLabel")
		expect(glyph.Image):toBe("rbxasset://textures/ui/Controls/XboxController/ButtonY@2x.png")
		expect(glyph:HasTag("facet-shortcut-glyph")):toBe(true)
		stop()
	end)

	scenario("cap = false draws the keys or the platform glyph without the key cap", function()
		local keys, stopKeys = world(function(UI: FacetControls)
			local props: InputProps.ShortcutHintKeysProps = { keys = { { "E" } }, cap = false }
			return UI.ShortcutHint(props)
		end)
		expect(keys.BackgroundTransparency):toBe(1)
		expect(keys:HasTag("facet-shortcut-hint-bare")):toBe(true)
		stopKeys()
		local glyph, stopGlyph = world(function(UI: FacetControls, engine)
			local action, binding = engine.new("InputAction"), engine.new("InputBinding")
			binding.KeyCode = engine.types.Enum.KeyCode.ButtonY
			engine.environment.poke(VerifyRoblox.assertInstance(action), "PreferredBinding", binding)
			local props: InputProps.ShortcutHintActionProps = { action = action, cap = false }
			return UI.ShortcutHint(props)
		end)
		expect(glyph.BackgroundTransparency):toBe(1)
		expect(glyph:HasTag("facet-shortcut-hint-bare")):toBe(true)
		stopGlyph()
		local capped, stopCapped = world(function(UI: FacetControls)
			local props: InputProps.ShortcutHintKeysProps = { keys = { { "E" } } }
			return UI.ShortcutHint(props)
		end)
		expect(capped.BackgroundTransparency):toBe(0)
		expect(capped:HasTag("facet-shortcut-hint-bare")):toBe(false)
		stopCapped()
	end)

	scenario("keeps an authored circle axis dominant instead of fitting inside a zero box", function()
		for _, case: { x: number, y: number, axis: "Width" | "Height" } in
			typed<<{ { x: number, y: number, axis: "Width" | "Height" } }>>({
				{ x = 32, y = 0, axis = "Width" },
				{ x = 0, y = 72, axis = "Height" },
			})
		do
			local node, stop, engine = world(function(UI: FacetControls, engine)
				return UI.Button {
					label = "Close",
					shape = "circle",
					controlSize = "compact",
					Size = engine.types.UDim2.fromOffset(case.x, case.y),
				}
			end)
			local aspect = assert(node:FindFirstChildWhichIsA("UIAspectRatioConstraint"))
			expect(aspect.AspectRatio):toBe(1)
			expect(aspect.AspectType):toBe(engine.types.Enum.AspectType.ScaleWithParentSize)
			expect(aspect.DominantAxis):toBe(assert(engine.types.Enum.DominantAxis:FromName(case.axis)))
			expect(node.Size.X.Offset):toBe(case.x)
			expect(node.Size.Y.Offset):toBe(case.y)
			stop()
		end
		local node, stop, engine = world(function(UI: FacetControls, engine)
			return UI.Button {
				label = "Close",
				shape = "circle",
				Size = engine.types.UDim2.fromOffset(40, 40),
			}
		end)
		expect(assert(node:FindFirstChildWhichIsA("UIAspectRatioConstraint")).AspectType):toBe(
			engine.types.Enum.AspectType.FitWithinMaxSize
		)
		stop()
	end)

	scenario("names a circle with a caption label inside the Button and respects disabled", function()
		local count, enabled = 0, Compose.cell(true)
		local node, stop = world(function(UI: FacetControls)
			return UI.Button {
				name = "Shop",
				icon = "view.grid",
				shape = "circle",
				caption = "Shop",
				enabled = enabled,
				onActivate = function()
					count += 1
				end,
			}
		end)
		local caption = Nodes.as(find(node, "Caption"), "TextLabel")
		expect(caption.Text):toBe("Shop")
		expect(caption.ClassName):toBe("TextLabel")
		expect(caption.Parent):toBe(node)
		expect(node.ClipsDescendants):toBe(false)
		Nodes.fire(Nodes.as(node, "TextButton").Activated)
		expect(count):toBe(1)
		enabled:set(false)
		Nodes.fire(Nodes.as(node, "TextButton").Activated)
		expect(count):toBe(1)
		stop()
	end)

	scenario("shows a Button's shortcut hint at the trailing edge only while the input has a binding", function()
		local input: UserInputService
		local action: InputAction
		local PAD = "rbxasset://textures/ui/Controls/XboxController/ButtonX@2x.png"
		local function image(_self: unknown, code: EnumItem): string
			return if code.Name == "ButtonX" then PAD else ""
		end
		local function text(_self: unknown, code: EnumItem): string
			return if code.Name == "B" then "B" else ""
		end
		local node, stop, engine = world(function(UI: FacetControls, engine)
			action = engine.new("InputAction")
			return UI.Button { label = "Boost", icon = "flag", shortcutHint = action }
		end, function(engine)
			input = engine.new("UserInputService")
			engine.environment.fakeOn(input, "GetImageForKeyCode", image)
			engine.environment.fakeOn(input, "GetStringForKeyCode", text)
			return { services = { UserInputService = input } }
		end)
		local P = engine.types.Enum.PreferredInput
		local function prefer(kind: EnumItem)
			engine.environment.poke(VerifyRoblox.assertInstance(input), "PreferredInput", kind)
		end
		local function bind(binding: unknown)
			engine.environment.poke(VerifyRoblox.assertInstance(action), "PreferredBinding", binding)
		end
		local binding = engine.new("InputBinding")
		binding.KeyCode = engine.types.Enum.KeyCode.ButtonX
		bind(binding)
		local content = Nodes.as(find(node, "Content"), "Frame")
		local hint = Nodes.as(find(node, "ShortcutHint"), "Frame")
		expect(hint.Parent):toBe(content)
		expect(hint:HasTag("facet-shortcut-hint-bare")):toBe(true)
		expect(find(content, "LeadingIcon") ~= nil):toBe(true)
		expect(Nodes.as(find(content, "Title"), "TextLabel").Text):toBe("Boost")
		for _, child in content:GetChildren() do
			if child:IsA("GuiObject") and child ~= hint then
				expect(child.LayoutOrder < hint.LayoutOrder):toBe(true)
			end
		end
		prefer(P.Gamepad)
		expect(hint.Visible):toBe(true)
		expect(Nodes.as(find(hint, "Glyph"), "ImageLabel").Image):toBe(PAD)
		local key = engine.new("InputBinding")
		key.KeyCode = engine.types.Enum.KeyCode.B
		prefer(P.KeyboardAndMouse)
		bind(key)
		expect(hint.Visible):toBe(true)
		expect(Nodes.as(find(hint, "Key"), "TextLabel").Text):toBe("B")
		expect(find(hint, "Glyph")):toBeNil()
		local K = engine.types.Enum.KeyCode
		local arrows: { { key: Enum.KeyCode, text: string } } = {
			{ key = K.Left, text = "←" },
			{ key = K.Right, text = "→" },
			{ key = K.Up, text = "↑" },
			{ key = K.Down, text = "↓" },
		}
		for _, arrow in arrows do
			local arrowKey = engine.new("InputBinding")
			arrowKey.KeyCode = arrow.key
			bind(arrowKey)
			expect(Nodes.as(find(hint, "Key"), "TextLabel").Text):toBe(arrow.text)
		end
		bind(key)
		bind(binding)
		prefer(P.Touch)
		expect(hint.Visible):toBe(false)
		prefer(P.Gamepad)
		bind(nil)
		expect(hint.Visible):toBe(false)
		bind(binding)
		expect(hint.Visible):toBe(true)
		action.Enabled = false
		expect(hint.Visible):toBe(false)
		action.Enabled = true
		expect(hint.Visible):toBe(true)
		stop()

		local plain, stopPlain = world(function(UI: FacetControls)
			return UI.Button { label = "Boost" }
		end)
		expect(Nodes.as(plain, "TextButton").Text):toBe("Boost")
		expect(find(plain, "ShortcutHint")):toBeNil()
		expect(find(plain, "Content")):toBeNil()
		stopPlain()

		expect(function()
			world(function(UI: FacetControls)
				return Nodes.invoke(UI.Button, { label = "Boost", shortcutHint = "Boost" })
			end)
		end):toThrow("shortcutHint must be a native InputAction")
	end)

	scenario("follows a shortcut hint action that arrives after the Button is built", function()
		local slot = Compose.cell<<InputAction?>>(nil)
		local standalone: GuiObject
		local node, stop, engine = world(function(UI: FacetControls, _engine, runtime)
			standalone = UI.ShortcutHint "Standalone" { action = slot, cap = false }
			return Facet.host(runtime).Frame "Row" {
				UI.Button "Boost" {
					label = "Boost",
					shortcutHint = function(use: Use): InputAction?
						return use(slot)
					end,
				},
				standalone,
			}
		end)
		local K = engine.types.Enum.KeyCode
		local function action(code: Enum.KeyCode): InputAction
			local made = engine.new("InputAction")
			local binding = engine.new("InputBinding")
			binding.KeyCode = code
			engine.environment.poke(made, "PreferredBinding", binding)
			return made
		end
		local hint = Nodes.as(find(Nodes.as(find(node, "Content"), "Frame"), "ShortcutHint"), "Frame")
		expect(hint.Visible):toBe(false)
		expect(find(standalone, "Key")):toBeNil()
		local boost = Nodes.as(action(K.B), "InputAction")
		slot:set(boost)
		expect(hint.Visible):toBe(true)
		expect(Nodes.as(find(hint, "Key"), "TextLabel").Text):toBe("B")
		expect(Nodes.as(find(standalone, "Key"), "TextLabel").Text):toBe("B")
		local nitro = Nodes.as(action(K.N), "InputAction")
		slot:set(nitro)
		expect(Nodes.as(find(hint, "Key"), "TextLabel").Text):toBe("N")
		expect(Nodes.as(find(standalone, "Key"), "TextLabel").Text):toBe("N")
		boost.Enabled = false
		expect(hint.Visible):toBe(true)
		nitro.Enabled = false
		expect(hint.Visible):toBe(false)
		nitro.Enabled = true
		expect(hint.Visible):toBe(true)
		slot:set(nil)
		expect(hint.Visible):toBe(false)
		expect(find(standalone, "Key")):toBeNil()
		stop()
	end)

	scenario("places a circle Button's shortcut hint on its rim beside the icon and caption", function()
		local node, stop, engine = world(function(UI: FacetControls, engine)
			return UI.Button {
				name = "Boost",
				icon = "flag",
				shape = "circle",
				caption = "Boost",
				shortcutHint = engine.new("InputAction"),
			}
		end)
		local hint = Nodes.as(find(node, "ShortcutHint"), "Frame")
		local rim = 0.5 + 0.5 * math.sqrt(0.5)
		expect(hint.Parent):toBe(node)
		expect(hint:HasTag("facet-button-outside")):toBe(true)
		expect(hint:HasTag("facet-shortcut-hint-bare")):toBe(true)
		expect(hint.AnchorPoint):toBe(engine.types.Vector2.new(0.5, 0.5))
		expect(math.abs(hint.Position.X.Scale - rim) < 1e-6):toBe(true)
		expect(math.abs(hint.Position.Y.Scale - rim) < 1e-6):toBe(true)
		expect(find(Nodes.as(find(node, "Content"), "Frame"), "ShortcutHint")):toBeNil()
		expect(find(Nodes.as(find(node, "Content"), "Frame"), "LeadingIcon") ~= nil):toBe(true)
		expect(Nodes.as(find(node, "Caption"), "TextLabel"):HasTag("facet-button-outside")):toBe(true)
		expect(node.ClipsDescendants):toBe(false)
		stop()
	end)
end
