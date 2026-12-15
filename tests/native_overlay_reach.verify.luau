--!strict
local FixtureRoblox = require("@verify/src/roblox")
local VerifyRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)

	local Facet = require("../src")
	local Compose = require("../src/vendor/compose/src/core")
	local overlay = require("./lib/overlay_world")
	local datatypes = require("./lib/native_engine").types
	local UDim2, Vector2 = datatypes.UDim2, datatypes.Vector2

	local BUTTON_PLACEMENT = "240,136 240,194"
	local LONG = "Coastal circuit, reverse layout, lap fourteen"

	local function place(node: any, environment: VerifyRoblox.Environment)
		environment.poke(node, "AbsolutePosition", Vector2.new(300, 200))
		environment.poke(node, "AbsoluteSize", Vector2.new(80, 44))
	end

	local function longPress(w: any, node: any)
		node.TouchLongPress:Fire({ Vector2.new(320, 220) }, w.Enum.UserInputState.Begin)
		w.advance(0.05)
	end

	local function tap(w: any)
		w.input.InputBegan:Fire({ UserInputType = w.Enum.UserInputType.Touch }, false)
		w.advance(0.3)
	end

	verifyHarness:suite("help reachability: every input class can open every help", function()
		local function helped(): (any, { number })
			local count = { 0 }
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame {
					Name = "Screen",
					UI.Button "Post" {
						label = "Post",
						help = "Posts it",
						onActivate = function()
							count[1] += 1
						end,
					},
				}
			end, { motionLevel = "none" })
			place(w.find("Post"), w.engine.environment)
			return w, count
		end

		verifyHarness:case("a keyboard selection lands on the button", {
			id = "native_overlay_reach::help reachability: every input class can open every help::a keyboard selection lands on the button",
			run = function()
				local w = helped()
				w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.KeyboardAndMouse)
				w.gui.SelectedObject = w.find("Post")
				w.advance(0.5)
				Verify.expect(w.find("HelpText") ~= nil):toBe(true)
				w.stop()
			end,
		})

		verifyHarness:case("a touch long-press opens it at once, and the next tap closes it", {
			id = "native_overlay_reach::help reachability: every input class can open every help::a touch long-press opens it at once, and the next tap closes it",
			run = function()
				local w, count = helped()
				w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
				local post = w.find("Post")
				w.engine.environment.poke(post, "GuiState", w.Enum.GuiState.Hover)
				w.advance(0.5)
				Verify.expect((w.find("HelpText"))):toBeNil()
				longPress(w, post)
				Verify.expect(w.find("HelpText").Text):toBe("Posts it")
				post.Activated:Fire()
				Verify.expect(count[1]):toBe(0)
				tap(w)
				Verify.expect((w.find("HelpText"))):toBeNil()
				post.InputBegan:Fire({ UserInputType = w.Enum.UserInputType.Touch })
				post.Activated:Fire()
				Verify.expect(count[1]):toBe(1)
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("full-value disclosure of truncated text", function()
		local function label(spec: { [any]: any }): any
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame { Name = "Screen", UI.Text "Name"(spec) }
			end, { motionLevel = "none" })
			place(w.find("Name"), w.engine.environment)
			return w
		end

		verifyHarness:case(
			"touch long-press on a truncated label shows it until the next tap (the label is not Active, so the engine long-press is hit-tested)",
			{
				id = "native_overlay_reach::full-value disclosure of truncated text::touch long-press on a truncated label shows it until the next tap (the label is not Active, so the engine long-press is hit-tested)",
				run = function()
					local w = label({ text = LONG, truncate = "end" :: "end", disclose = true })
					w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
					local name = w.find("Name")
					w.engine.environment.poke(name, "TextFits", false)
					longPress(w, name)
					Verify.expect((w.find("Disclosure"))):toBeNil()
					w.input.TouchLongPress:Fire({ Vector2.new(500, 500) }, w.Enum.UserInputState.Begin, false)
					w.advance(0.05)
					Verify.expect((w.find("Disclosure"))):toBeNil()
					w.input.TouchLongPress:Fire({ Vector2.new(320, 220) }, w.Enum.UserInputState.Begin, false)
					w.advance(0.05)
					Verify.expect(w.find("HelpText").Text):toBe(LONG)
					tap(w)
					Verify.expect((w.find("Disclosure"))):toBeNil()
					w.stop()
				end,
			}
		)

		verifyHarness:case(
			"a long-press on a label inside a scrolling list, which never reaches the input actions, discloses it",
			{
				id = "native_overlay_reach::full-value disclosure of truncated text::a long-press on a label inside a scrolling list, which never reaches the input actions, discloses it",
				run = function()
					local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
						return Host.Frame {
							Name = "Screen",
							UI.ScrollView {
								Name = "List",
								UI.Text "Name" { text = LONG, truncate = "end", disclose = true },
							},
						}
					end, { motionLevel = "none" })
					local name = w.find("Name")
					place(name, w.engine.environment)
					Verify.expect(name.Active):toBe(false)
					Verify.expect(name:FindFirstAncestorWhichIsA("ScrollingFrame") ~= nil):toBe(true)
					w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
					w.engine.environment.poke(name, "TextFits", false)
					w.input.TouchLongPress:Fire({ Vector2.new(320, 220) }, w.Enum.UserInputState.Begin, false)
					w.advance(0.05)
					Verify.expect(w.find("HelpText").Text):toBe(LONG)
					w.input.TouchLongPress:Fire({ Vector2.new(320, 220) }, w.Enum.UserInputState.End, false)
					w.advance(0.05)
					Verify.expect(w.find("HelpText").Text):toBe(LONG)
					tap(w)
					Verify.expect((w.find("Disclosure"))):toBeNil()
					w.stop()
				end,
			}
		)

		verifyHarness:case("an Active label is served by the engine-wide long-press and ignores its own", {
			id = "native_overlay_reach::full-value disclosure of truncated text::an Active label is served by the engine-wide long-press and ignores its own",
			run = function()
				local w = label({ text = LONG, truncate = "end", disclose = true })
				w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
				local name = w.find("Name")
				w.engine.environment.poke(name, "TextFits", false)
				name.Active = true
				longPress(w, name)
				Verify.expect((w.find("Disclosure"))):toBeNil()
				w.input.TouchLongPress:Fire({ Vector2.new(320, 220) }, w.Enum.UserInputState.Begin, false)
				w.advance(0.05)
				Verify.expect(w.find("HelpText").Text):toBe(LONG)
				tap(w)
				Verify.expect((w.find("Disclosure"))):toBeNil()
				w.stop()
			end,
		})

		verifyHarness:case(
			"an Active label's help sits where a label that is not Active puts it, on a notched device too; a button's is unchanged",
			{
				id = "native_overlay_reach::full-value disclosure of truncated text::an Active label's help sits where a label that is not Active puts it, on a notched device too; a button's is unchanged",
				run = function()
					local function corner(panel: GuiObject): string
						return `{panel.Position.X.Offset - panel.AnchorPoint.X * panel.AbsoluteSize.X},{panel.Position.Y.Offset - panel.AnchorPoint.Y * panel.AbsoluteSize.Y}`
					end
					local function placed(ignore: boolean, kind: string): string
						local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
							if kind == "button" then
								return Host.Frame { Name = "Screen", UI.Button "Name" { label = "", help = LONG } }
							end
							return Host.Frame {
								Name = "Screen",
								UI.Text "Name" { text = LONG, truncate = "end", disclose = true },
							}
						end, { motionLevel = "none" })
						w.engine.environment.fakeOn(VerifyRoblox.assertInstance(w.gui), "GetGuiInset", function()
							return Vector2.new(0, 58), Vector2.zero
						end)
						w.engine.environment.fakeOn(VerifyRoblox.assertInstance(w.gui), "GetInsetArea", function()
							return w.engine.types.Rect.new(-47, -58, 753, 542)
						end)
						w.screen.IgnoreGuiInset = ignore
						local name = w.find("Name")
						place(name, w.engine.environment)
						w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
						if kind ~= "button" then
							w.engine.environment.poke(name, "TextFits", false)
						end
						local finger = Vector2.new(320, 220) - (if ignore then Vector2.new(0, 58) else Vector2.zero)
						local own = finger + Vector2.new(0, 58)
						if kind == "button" then
							name.TouchLongPress:Fire({ own }, w.Enum.UserInputState.Begin)
						else
							if kind == "active" then
								name.Active = true
								name.TouchLongPress:Fire({ own }, w.Enum.UserInputState.Begin)
							end
							w.input.TouchLongPress:Fire({ finger }, w.Enum.UserInputState.Begin, false)
						end
						w.advance(0.05)
						local panel = assert(w.find("Disclosure") or w.find("Help"))
						w.size(panel, 160, 32)
						local at = corner(panel)
						w.stop()
						return at
					end
					for _, ignore in { true, false } do
						Verify.expect(`{ignore} {placed(ignore, "active")}`)
							:toBe(`{ignore} {placed(ignore, "engine-wide")}`)
					end
					Verify.expect(`{placed(true, "button")} {placed(false, "button")}`):toBe(BUTTON_PLACEMENT)
				end,
			}
		)

		verifyHarness:case("a keyboard or gamepad selection on the row that holds the label discloses it", {
			id = "native_overlay_reach::full-value disclosure of truncated text::a keyboard or gamepad selection on the row that holds the label discloses it",
			run = function()
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame {
						Name = "Screen",
						UI.Button "Row" {
							label = "",
							UI.Text "Name" { text = LONG, truncate = "end" :: "end", disclose = true },
						},
					}
				end, { motionLevel = "none" })
				place(w.find("Name"), w.engine.environment)
				w.engine.environment.poke(w.find("Name"), "TextFits", false)
				w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
				w.gui.SelectedObject = w.find("Row")
				w.advance(0.5)
				Verify.expect(w.find("HelpText").Text):toBe(LONG)
				w.stop()
			end,
		})

		verifyHarness:case("a truncated Button label outranks its help on the same engagement", {
			id = "native_overlay_reach::full-value disclosure of truncated text::a truncated Button label outranks its help on the same engagement",
			run = function()
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame {
						Name = "Screen",
						UI.Button "Post" { label = LONG, disclose = true, help = "Posts it" },
					}
				end, { motionLevel = "none" })
				local post = w.find("Post")
				place(post, w.engine.environment)
				w.engine.environment.poke(post, "TextFits", false)
				w.gui.SelectedObject = post
				w.advance(0.5)
				local texts = {}
				for _, node in w.findAll("HelpText") do
					table.insert(texts, node.Text)
				end
				Verify.expect(texts):toEqual({ LONG })
				w.engine.environment.poke(post, "TextFits", true)
				w.advance(0.5)
				texts = {}
				for _, node in w.findAll("HelpText") do
					table.insert(texts, node.Text)
				end
				Verify.expect(texts):toEqual({ "Posts it" })
				w.stop()
			end,
		})

		verifyHarness:case(
			"a Toggle's truncated label discloses its whole value; without disclose it stays plate-less",
			{
				id = "native_overlay_reach::full-value disclosure of truncated text::a Toggle's truncated label discloses its whole value; without disclose it stays plate-less",
				run = function()
					for _, case: { disclose: boolean?, hint: string? } in
						{ { disclose = true }, { disclose = true, hint = "Shown on the HUD" }, {} } :: { { disclose: boolean?, hint: string? } }
					do
						local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
							return Host.Frame {
								Name = "Screen",
								UI.Toggle "Music" {
									label = LONG,
									value = Compose.cell(false),
									disclose = case.disclose,
									hint = case.hint,
								},
							}
						end, { motionLevel = "none" })
						local music = w.find("Music")
						place(music, w.engine.environment)
						local title = music:FindFirstChild("Title", true)
						w.engine.environment.poke(music, "TextFits", title ~= nil)
						if title then
							w.engine.environment.poke(title, "TextFits", false)
						end
						w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
						w.gui.SelectedObject = music
						w.advance(0.5)
						local help = w.find("HelpText")
						local where = if case.hint then "hint" elseif case.disclose then "plain" else "undisclosed"
						Verify.expect(`{where}: {if help then help.Text else "none"}`)
							:toBe(`{where}: {if case.disclose then LONG else "none"}`)
						w.stop()
					end
				end,
			}
		)
	end)

	verifyHarness:suite("auto reveal of truncated text (restored from 0.11)", function()
		local function revealing(count: number, reduced: boolean): any
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				local children: { Facet.Child } = {}
				for index = 1, count do
					table.insert(children, UI.Text("Name" .. index)({ text = LONG, reveal = "auto" }))
				end
				return Host.Frame { Name = "Screen", table.unpack(children) }
			end, { motionLevel = if reduced then "none" else "normal" })
			for index = 1, count do
				local name = w.find("Name" .. index)
				place(name, w.engine.environment)
				w.engine.environment.poke(name, "TextFits", false)
			end
			return w
		end

		verifyHarness:case("rests in its ellipsis, slides its whole value left to the tail, holds, and slides back", {
			id = "native_overlay_reach::auto reveal of truncated text (restored from 0.11)::rests in its ellipsis, slides its whole value left to the tail, holds, and slides back",
			run = function()
				local w = revealing(1, false)
				local name = w.find("Name1")
				Verify.expect(name.TextTruncate):toBe(w.Enum.TextTruncate.AtEnd)
				w.advance(1, 60)
				Verify.expect((w.find("Reveal"))):toBeNil()
				w.advance(0.3, 18)
				local window = w.find("Reveal")
				Verify.expect(window ~= nil and window.ClipsDescendants):toBe(true)
				Verify.expect(window.Size.Y.Scale):toBe(0)
				local full = window:FindFirstChild("Full")
				Verify.expect(full.Text):toBe(LONG)
				Verify.expect(full.Size.Y.Scale == 1 and full.AutomaticSize == w.Enum.AutomaticSize.X):toBe(true)
				Verify.expect(name:FindFirstChild("RevealHold") ~= nil):toBe(true)
				w.engine.environment.poke(FixtureRoblox.assertInstance(window), "AbsoluteSize", Vector2.new(80, 20))
				w.engine.environment.poke(FixtureRoblox.assertInstance(full), "AbsoluteSize", Vector2.new(320, 20))
				w.advance(1, 60)
				Verify.expect(full.Position.X.Scale < 0):toBe(true)
				w.advance(10.5, 630)
				Verify.expect(math.abs(full.Position.X.Scale + 242 / 80) < 1e-4):toBe(true)
				w.advance(13, 780)
				Verify.expect((w.find("Reveal"))):toBeNil()
				Verify.expect((name:FindFirstChild("RevealHold"))):toBeNil()
				w.stop()
			end,
		})

		verifyHarness:case(
			"stays still under reduced motion, when the text fits, and while its disclosure plate shows",
			{
				id = "native_overlay_reach::auto reveal of truncated text (restored from 0.11)::stays still under reduced motion, when the text fits, and while its disclosure plate shows",
				run = function()
					local reduced = revealing(1, true)
					reduced.advance(2, 120)
					Verify.expect((reduced.find("Reveal"))):toBeNil()
					reduced.stop()
					local fits = revealing(1, false)
					fits.engine.environment.poke(fits.find("Name1"), "TextFits", true)
					fits.advance(2, 120)
					Verify.expect((fits.find("Reveal"))):toBeNil()
					fits.stop()
					local plate = revealing(1, false)
					plate.engine.environment.poke(
						plate.input,
						"PreferredInput",
						plate.Enum.PreferredInput.KeyboardAndMouse
					)
					plate.engine.environment.poke(plate.find("Name1"), "GuiState", plate.Enum.GuiState.Hover)
					plate.advance(2, 120)
					Verify.expect(plate.find("HelpText").Text):toBe(LONG)
					Verify.expect((plate.find("Reveal"))):toBeNil()
					plate.stop()
				end,
			}
		)
	end)
end
