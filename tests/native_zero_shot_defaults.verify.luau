--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	local Facet = require("../src")
	type Use = Facet.Use
	local Compose = Facet.Compose
	local Roblox = require("@verify/src/roblox")
	local engineLib = require("./lib/native_engine")
	local overlay = require("./lib/overlay_world")
	local reservations = require("../src/ui/reservations")
	local composeMount = require("../src/compose_mount")
	local engineTypes = engineLib.types
	local Color3 = engineTypes.Color3
	local UDim2 = engineTypes.UDim2
	local Vector2 = engineTypes.Vector2

	verifyHarness:suite("zero-shot defaults and ergonomics", function()
		verifyHarness:case(
			"Dialog and Sheet default to a dimmed backdrop scrim with opt-out and nested ZIndex stacking",
			function()
				local sheetOpen = Compose.cell(true)
				local dialogOpen = Compose.cell(false)
				local w = overlay.new(function(UI, Host)
					return Host.Frame "Container" {
						Size = UDim2.fromScale(1, 1),
						UI.Sheet "Shop" {
							isPresented = sheetOpen,
							placement = "center",
							title = "Shop",
							content = function()
								return Host.TextLabel "Copy" { Text = "Items" }
							end,
						},
						UI.Dialog "Confirm" {
							isPresented = dialogOpen,
							title = "Buy item?",
							content = function()
								return Host.TextLabel "Ask" { Text = "Spend 100 coins?" }
							end,
						},
					}
				end, { motionLevel = "none" })
				local sheetModal = w.get("Modal", "Frame")
				local sheetScrim = Nodes.as(sheetModal:FindFirstChild("Scrim"), "ScrollingFrame")
				Verify.expect(sheetScrim ~= nil and sheetScrim:HasTag("facet-scrim"))
					:toBeTrueWith(`sheetScrim={tostring(sheetScrim)}`)
				dialogOpen:set(true)
				w.advance(1 / 60, 2)
				local dialogModal = w.get("DialogModal", "Frame")
				local dialogScrim = Nodes.as(dialogModal:FindFirstChild("Scrim"), "ScrollingFrame")
				Verify.expect(dialogModal ~= nil and dialogScrim ~= nil and dialogScrim:HasTag("facet-scrim"))
					:toBeTrueWith(`dialogModal={tostring(dialogModal)} dialogScrim={tostring(dialogScrim)}`)
				Verify.expect(dialogModal.ZIndex > sheetModal.ZIndex)
					:toBeTrueWith(`dialogZ={dialogModal.ZIndex} sheetZ={sheetModal.ZIndex}`)
				w.stop()

				local plain = overlay.new(function(UI, Host)
					return UI.Dialog "NoScrim" {
						isPresented = Compose.cell(true),
						scrim = false,
						title = "Plain",
						content = function()
							return Host.TextLabel "Copy" { Text = "Clear" }
						end,
					}
				end, { motionLevel = "none" })
				local plainScrim = plain.get("Scrim", "ScrollingFrame")
				Verify.expect(plainScrim:HasTag("facet-scrim")):toBe(false)
				Verify.expect(plainScrim.BackgroundTransparency):toBe(1)
				plain.stop()

				local noneSheet = overlay.new(function(UI, Host)
					return UI.Sheet "NoScrimSheet" {
						isPresented = Compose.cell(true),
						placement = "center",
						scrim = "none",
						title = "Clear",
						content = function()
							return Host.TextLabel "Copy" { Text = "Clear" }
						end,
					}
				end, { motionLevel = "none" })
				local noneScrim = Nodes.as(noneSheet.find("Scrim"), "ScrollingFrame")
				Verify.expect(noneScrim:HasTag("facet-scrim")):toBe(false)
				Verify.expect(noneScrim.BackgroundTransparency):toBe(1)
				noneSheet.stop()

				local darkDialog = overlay.new(function(UI, Host)
					return UI.Dialog "DarkScrim" {
						isPresented = Compose.cell(true),
						scrim = "dark",
						title = "Dark",
						content = function()
							return Host.TextLabel "Copy" { Text = "Dim" }
						end,
					}
				end, { motionLevel = "none" })
				darkDialog.engine.environment.poke(
					assert(darkDialog.find("Panel")),
					"AbsoluteSize",
					Vector2.new(400, 180)
				)
				darkDialog.advance(1 / 60, 4)
				local darkScrim = Nodes.as(darkDialog.find("Scrim"), "ScrollingFrame")
				Verify.expect(darkScrim.BackgroundTransparency < 1)
					:toBeTrueWith(`darkScrim={darkScrim.BackgroundTransparency}`)
				darkDialog.stop()
			end
		)

		verifyHarness:case(
			"Button shortcut renders adaptive desktop/gamepad hints and hides on touch; modals show DismissHint",
			function()
				local pressed = 0
				local w = overlay.new(function(UI, Host)
					return Host.Frame "Root" {
						Size = UDim2.fromScale(1, 1),
						UI.Button "Interact" {
							label = "Interact",
							shortcut = { key = engineTypes.Enum.KeyCode.E, gamepad = engineTypes.Enum.KeyCode.ButtonX },
							onActivate = function()
								pressed += 1
							end,
						},
						UI.Button "HiddenHint" {
							label = "Silent",
							shortcut = { key = engineTypes.Enum.KeyCode.F, showHint = false },
							onActivate = function() end,
						},
						UI.Dialog "Modal" {
							isPresented = Compose.cell(true),
							title = "Settings",
							content = function()
								return Host.TextLabel "Body" { Text = "Options" }
							end,
						},
						UI.Sheet "SheetModal" {
							isPresented = Compose.cell(true),
							placement = "center",
							title = "Garage",
							content = function()
								return Host.TextLabel "SheetBody" { Text = "Karts" }
							end,
						},
					}
				end, { motionLevel = "none" })
				local P = w.Enum.PreferredInput
				local btn = w.get("Interact", "TextButton")
				local hint = Nodes.as(btn:FindFirstChild("ShortcutHint", true), "Frame")
				local silent = w.get("HiddenHint", "TextButton")
				Verify.expect(hint ~= nil):toBe(true)
				Verify.expect(silent:FindFirstChild("ShortcutHint", true)):toBe(nil)
				local dismissHints: { GuiObject } = {}
				for _, node in w.screen:GetDescendants() do
					if node.Name == "DismissHint" and node:IsA("GuiObject") then
						table.insert(dismissHints, node)
					end
				end
				Verify.expect(#dismissHints >= 2):toBe(true)

				w.engine.environment.poke(w.input, "PreferredInput", P.KeyboardAndMouse)
				w.advance(1 / 60, 2)
				Verify.expect(hint.Visible):toBe(true)
				local keyLabel = Nodes.as(hint:FindFirstChild("Key", true), "TextLabel")
				Verify.expect(keyLabel ~= nil and keyLabel:IsA("TextLabel") and keyLabel.Text == "E"):toBe(true)
				for _, dismissHint in dismissHints do
					Verify.expect(dismissHint.Visible):toBe(false)
					Verify.expect(dismissHint:FindFirstChild("Key", true)):toBe(nil)
				end

				w.engine.environment.poke(w.input, "PreferredInput", P.Gamepad)
				w.advance(1 / 60, 2)
				Verify.expect(hint.Visible):toBe(true)
				local padLabel = Nodes.as(hint:FindFirstChild("Key", true), "TextLabel")
				Verify.expect(padLabel ~= nil and padLabel:IsA("TextLabel") and padLabel.Text == "X"):toBe(true)
				for _, dismissHint in dismissHints do
					Verify.expect(dismissHint.Visible):toBe(true)
					local bLabel = Nodes.as(dismissHint:FindFirstChild("Key", true), "TextLabel")
					Verify.expect(bLabel ~= nil and bLabel:IsA("TextLabel") and bLabel.Text == "B"):toBe(true)
				end

				w.engine.environment.poke(w.input, "PreferredInput", P.Touch)
				w.advance(1 / 60, 2)
				Verify.expect(hint.Visible):toBe(false)
				for _, dismissHint in dismissHints do
					Verify.expect(dismissHint.Visible):toBe(false)
				end
				Verify.expect(pressed):toBe(0)
				w.stop()
			end
		)

		verifyHarness:case("Composition publishes top and bottom HUD reservations for portrait toasts", function()
			local roots: { Roblox.Instance } = {}
			local viewport = { X = 390, Y = 844 }
			local engine, bridge = engineLib.new({
				layout = {
					roots = function()
						return roots
					end,
					viewport = function()
						return viewport
					end,
				},
			})
			local T = engine.types
			local player: PlayerGui = engine.new("PlayerGui")
			player.Parent = engine.new("DataModel")
			table.insert(roots, Roblox.assertInstance(player))
			local runtime = Facet.Roblox.createRuntime(engine)
			local Host = Facet.host(runtime)
			local UI = Facet.controls(runtime, { types = T, motionLevel = "none" })
			local screen: ScreenGui? = nil
			local stop = runtime.mount(function()
				local gui = Host.ScreenGui "HudGui" {
					ScreenInsets = T.Enum.ScreenInsets.None,
					UI.Composition "Hud" {
						UI.Region "TopPill" {
							zone = "top",
							rank = 1,
							Host.Frame "Pill" { Size = T.UDim2.fromOffset(180, 40) },
						},
						UI.Region "BottomDock" {
							zone = "bottom",
							rank = 2,
							Host.Frame "Dock" { Size = T.UDim2.fromOffset(260, 56) },
						},
					},
				}
				screen = gui
				return gui
			end, player)
			for _ = 1, 8 do
				assert(bridge.layout).step()
				engine.heartbeat:Fire(1 / 60)
			end
			local target = assert(screen)
			local topRes = reservations.reserved(target, "top")
			local bottomRes = reservations.reserved(target, "bottom")
			Verify.expect(topRes >= 40):toBeTrueWith(`topRes={topRes}`)
			Verify.expect(bottomRes >= 56):toBeTrueWith(`bottomRes={bottomRes}`)
			stop()
			runtime:dispose()
			bridge.close()
		end)

		verifyHarness:case(
			"enforces ten-foot activation with mouse+gamepad and legibility floors on explicit textSize",
			function()
				Verify.expect(Facet.adaptive.isTenFoot({
					displaySize = "Large",
					mouse = true,
					touch = false,
					preferredInput = "Gamepad",
				})):toBe(true)
				Verify.expect(Facet.adaptive.isTenFoot({
					displaySize = "Large",
					mouse = true,
					touch = false,
					preferredInput = "KeyboardAndMouse",
				})):toBe(false)

				local w = overlay.new(function(UI, Host)
					return Host.Frame "Sizes" {
						UI.Text "SmallCopy" { text = "Tiny", textSize = 10 },
						UI.Button "SmallBtn" { label = "Go", textSize = 11 },
					}
				end, { motionLevel = "none" })
				local copy = w.get("SmallCopy", "TextLabel")
				local btn = w.get("SmallBtn", "TextButton")
				Verify.expect(copy.TextSize >= 14):toBe(true)
				Verify.expect(btn.TextSize >= 14):toBe(true)
				w.engine.environment.poke(w.gui, "ViewportDisplaySize", w.Enum.DisplaySize.Large)
				w.engine.environment.poke(w.input, "MouseEnabled", true)
				w.engine.environment.poke(w.input, "TouchEnabled", false)
				w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
				w.advance(1 / 60, 2)
				Verify.expect(copy.TextSize >= 24):toBe(true)
				Verify.expect(btn.TextSize >= 24):toBe(true)
				w.stop()
			end
		)

		verifyHarness:case(
			"Facet.themes.quick, Facet.present, reactive actions, empty Label, writable Dialog, and Region auto-reveal",
			function()
				local theme = Facet.themes.quick({
					id = "neon-racer",
					mode = "dark",
					surface = Color3.fromRGB(16, 20, 36),
					accent = "#00D4FF",
					font = "TitilliumWeb",
					displayFont = "Sarpanch",
					finish = "glow",
					radii = 10,
				})
				Verify.expect(theme.identity.id):toBe("neon-racer")
				Verify.expect(theme.style.defaultTheme):toBe("Dark")
				Verify.expect(theme.metrics.radii.control):toBe(10)
				Verify.expect(theme.style.themes[1].colors.onAccent ~= nil):toBe(true)

				local initialModal: string? = "shop"
				local active = Compose.cell(initialModal)
				local step = Compose.cell(1)
				local dialogCell = Compose.cell(true)
				local w = overlay.new(function(UI, Host)
					return Host.Frame "Root" {
						Size = UDim2.fromScale(1, 1),
						UI.Label "IconBadge" { title = "", icon = "star", iconRole = "danger" },
						UI.Badge "DangerBadge" { label = "Alert", status = "danger" },
						UI.Region "ActionBar" {
							zone = "topbar",
							rank = 1,
							trailing = true,
							Host.Frame "Full" { Size = UDim2.fromOffset(300, 36) },
							UI.Button "CompactMenu" { icon = "menu", name = "Menu" },
						},
						UI.Sheet "ShopSheet" {
							isPresented = Facet.present(active, "shop"),
							placement = "center",
							title = "Shop",
							actions = function(use: Use): { Facet.OverlayAction }
								local n = use(step)
								return {
									{
										id = `act_{n}`,
										label = `Step {n}`,
										role = "default",
										onActivate = function() end,
									},
								}
							end,
							content = function()
								return Host.TextLabel "ShopBody" { Text = "Shop" }
							end,
						},
						UI.Sheet "GarageSheet" {
							isPresented = Facet.present(active, "garage"),
							placement = "center",
							title = "Garage",
							content = function()
								return Host.TextLabel "GarageBody" { Text = "Garage" }
							end,
						},
						UI.Dialog "WritableDialog" {
							isPresented = dialogCell,
							title = "Notice",
							actions = function(use: Use): { Facet.DialogAction }
								local n = use(step)
								return {
									{ id = `ok_{n}`, label = `OK {n}`, role = "default", onActivate = function() end },
								}
							end,
							content = function()
								return Host.TextLabel "DlgBody" { Text = "Hello" }
							end,
						},
					}
				end, { motionLevel = "none", theme = theme })

				local label = w.get("IconBadge", "Frame")
				local titleNode = Nodes.as(label:FindFirstChild("Title"), "TextLabel")
				Verify.expect(titleNode ~= nil and titleNode:IsA("TextLabel") and titleNode.Visible == false):toBe(true)
				Verify.expect(label:GetAttribute("AccessibleLabel")):toBe("star")
				local actionBar = w.get("ActionBar", "Frame")
				Verify.expect(actionBar:FindFirstChild("RevealHost")):toBe(nil)
				Verify.expect(w.get("DangerBadge", "TextLabel"):HasTag("facet-status-error")):toBe(true)

				local toastApp = Facet.app({
					runtime = w.runtime,
					types = engineTypes,
					parent = w.screen,
					theme = theme,
				})
				local t1 = toastApp.presentToast("Saved!")
				local t2 = toastApp.presentToast({ message = "Warning!", status = "danger", position = "top" })
				Verify.expect(t1.dismiss()):toBe(true)
				Verify.expect(t2.dismiss()):toBe(true)
				local hostRef = Facet.host(w.runtime)
				Verify.expect(Facet.host(toastApp)):toBe(hostRef)
				Compose.withRootOwner(function(rootOwner)
					local built = hostRef.Frame({
						Name = "HostBox",
						hostRef.UICorner({ Name = "HostCorner" }),
					})
					Verify.expect(built.Name):toBe("HostBox")
					Verify.expect(built:FindFirstChild("HostCorner") ~= nil):toBe(true)
					Compose.owner.dispose(rootOwner)
				end)
				toastApp.dispose()

				Verify.expect(w.get("act_1", "TextButton") ~= nil):toBe(true)
				Verify.expect(w.get("ok_1", "TextButton") ~= nil):toBe(true)
				step:set(2)
				w.advance(1 / 60, 2)
				Verify.expect(w.get("act_2", "TextButton") ~= nil):toBe(true)
				Verify.expect(w.get("ok_2", "TextButton") ~= nil):toBe(true)

				active:set("garage")
				w.advance(1 / 60, 2)
				Verify.expect(active:peek()):toBe("garage")
				Verify.expect(w.get("GarageBody", "TextLabel") ~= nil):toBe(true)

				active:set(nil)
				w.advance(1 / 60, 2)
				local dialogModal = w.get("DialogModal", "Frame")
				local dismiss = Nodes.as(dialogModal:FindFirstChild("DismissTarget", true), "TextButton")
				assert(dismiss and dismiss:IsA("TextButton"))
				Nodes.fire(dismiss.Activated)
				w.advance(1 / 60, 2)
				Verify.expect(dialogCell:peek()):toBe(false)
				w.stop()
			end
		)

		verifyHarness:case(
			"reactive cell children in VStack/fragment/Sheet and getter Popover.source work safely",
			function()
				local mode = Compose.cell("one")
				local sheetOpen = Compose.cell(true)
				local popOpen = Compose.cell(false)
				local anchorRef: GuiObject? = nil
				local initialDirect: Instance? = nil
				local initialFrag: Instance? = nil
				local initialSheet: Instance? = nil
				local directCell = Compose.cell(initialDirect)
				local fragCell = Compose.cell(initialFrag)
				local sheetCell = Compose.cell(initialSheet)
				local directTwo: Instance? = nil
				local fragTwo: Instance? = nil
				local sheetTwo: Instance? = nil
				local w = overlay.new(function(UI, Host)
					local btn = UI.Button "PopAnchor" { label = "Menu" }
					anchorRef = btn
					directCell:set(Host.TextLabel "Direct_one" { Text = "one" })
					fragCell:set(Host.TextLabel "Frag_one" { Text = "one" })
					sheetCell:set(Host.TextLabel "Sheet_one" { Text = "one" })
					directTwo = Host.TextLabel "Direct_two" { Text = "two" }
					fragTwo = Host.TextLabel "Frag_two" { Text = "two" }
					sheetTwo = Host.TextLabel "Sheet_two" { Text = "two" }
					return Host.Frame "Root" {
						Size = UDim2.fromScale(1, 1),
						btn,
						UI.VStack "StackHost" {
							directCell,
						},
						UI.Sheet "FormulaSheet" {
							isPresented = sheetOpen,
							placement = "center",
							title = "Formula Sheet",
							content = function()
								return sheetCell
							end,
						},
						UI.Popover "GetterPop" {
							isPresented = popOpen,
							onPresentedChange = function(v: boolean)
								popOpen:set(v)
							end,
							source = function()
								return anchorRef
							end,
							content = function()
								return Compose.show(function(use: Use)
									return use(mode) == "two"
								end, function()
									return Host.TextLabel "Pop_two" { Text = "two" }
								end)
							end,
						},
					}
				end, { motionLevel = "none" })

				Verify.expect(w.get("Direct_one", "TextLabel") ~= nil):toBe(true)
				Verify.expect(w.get("Sheet_one", "TextLabel") ~= nil):toBe(true)

				directCell:set(directTwo)
				sheetCell:set(sheetTwo)
				mode:set("two")
				w.advance(1 / 60, 2)
				Verify.expect(w.get("Direct_two", "TextLabel") ~= nil):toBe(true)
				Verify.expect(w.find("Direct_one")):toBe(nil)
				Verify.expect(w.get("Sheet_two", "TextLabel") ~= nil):toBe(true)

				sheetOpen:set(false)
				popOpen:set(true)
				w.advance(1 / 60, 2)
				Verify.expect(w.get("Pop_two", "TextLabel") ~= nil):toBe(true)
				w.stop()
			end
		)

		verifyHarness:case(
			"layout containers normalize nil holes, false entries, nested arrays, and invalid children without crashing",
			function()
				local w = overlay.new(function(UI, Host)
					local spec: { [number]: unknown } = {
						Host.TextLabel "First" { Text = "1" },
						nil,
						Host.TextLabel "AfterNil" { Text = "2" },
						false,
						{
							Host.TextLabel "RowA" { Text = "A" },
							false,
							{ Host.TextLabel "RowB" { Text = "B" } },
						},
						Host.TextLabel "Last" { Text = "3" },
					}
					local co = coroutine.create(function(props: Facet.StackProps): Frame
						return UI.VStack "SafeStack"(props)
					end)
					local ok, built = coroutine.resume(co, spec)
					assert(ok and typeof(built) == "Instance" and built:IsA("Frame"))
					return built
				end, { motionLevel = "none" })

				local first = Nodes.as(w.find("First"), "TextLabel")
				local afterNil = Nodes.as(w.find("AfterNil"), "TextLabel")
				local rowA = Nodes.as(w.find("RowA"), "TextLabel")
				local rowB = Nodes.as(w.find("RowB"), "TextLabel")
				local last = Nodes.as(w.find("Last"), "TextLabel")
				Verify.expect(first ~= nil and afterNil ~= nil and rowA ~= nil and rowB ~= nil and last ~= nil)
					:toBe(true)
				Verify.expect(first.LayoutOrder < afterNil.LayoutOrder):toBe(true)
				Verify.expect(afterNil.LayoutOrder < rowA.LayoutOrder):toBe(true)
				Verify.expect(rowA.LayoutOrder < rowB.LayoutOrder):toBe(true)
				Verify.expect(rowB.LayoutOrder < last.LayoutOrder):toBe(true)
				w.stop()
			end
		)

		verifyHarness:case(
			"UI.Stat formats numbers safely without float leaks and supports reactive stacked and inline layouts",
			function()
				local coins = Compose.cell(12450.73)
				local speed = Compose.cell(98.41)
				local lap = Compose.cell("2 / 3")
				local w = overlay.new(function(UI)
					return UI.VStack "Stats" {
						UI.Stat "Coins" {
							icon = "coin",
							label = "Coins",
							value = coins,
							surface = "panel",
							status = "accent",
						},
						UI.Stat "CompactCoins" {
							icon = "coin",
							value = coins,
							format = "compact",
							prefix = "$",
							layout = "inline",
							surface = "panel",
						},
						UI.Stat "Speed" {
							label = "MPH",
							value = speed,
							format = "integer",
							suffix = " MPH",
						},
						UI.Stat "Lap" {
							label = "Lap",
							value = lap,
						},
						UI.Stat "Clock" {
							label = "Time",
							value = 125.9,
							format = "duration",
						},
						UI.Stat "NonFinite" {
							value = math.nan,
						},
					}
				end, { motionLevel = "none" })

				local function valueText(name: string): string
					local node = w.get(name, "Frame")
					local value = Nodes.as(node:FindFirstChild("Value", true), "TextLabel")
					assert(value ~= nil and value:IsA("TextLabel"))
					return value.Text
				end

				Verify.expect(valueText("Coins")):toBe("12,451")
				Verify.expect(valueText("CompactCoins")):toBe("$12.5K")
				Verify.expect(valueText("Speed")):toBe("98 MPH")
				Verify.expect(valueText("Lap")):toBe("2 / 3")
				Verify.expect(valueText("Clock")):toBe("2:05")
				Verify.expect(valueText("NonFinite")):toBe("--")

				coins:set(999.2)
				speed:set(142.8)
				w.advance(1 / 60, 2)
				Verify.expect(valueText("Coins")):toBe("999")
				Verify.expect(valueText("CompactCoins")):toBe("$999")
				Verify.expect(valueText("Speed")):toBe("143 MPH")

				local coinsStat = w.get("Coins", "Frame")
				Verify.expect(coinsStat:FindFirstChild("Readout") ~= nil):toBe(true)
				Verify.expect(coinsStat:FindFirstChild("Icon") ~= nil):toBe(true)
				Verify.expect(w.get("CompactCoins", "Frame"):FindFirstChild("Readout")):toBe(nil)
				w.stop()
			end
		)

		verifyHarness:case(
			"v0.22.21 polish: wrapped text in stretched VStack, Grid fitItems, Stat tier, zero-arg child builders, quick disabled contrast",
			function()
				local theme = Facet.themes.quick({
					id = "polish-check",
					surface = Color3.fromRGB(16, 20, 36),
					accent = Color3.fromRGB(0, 212, 255),
					finish = "glow",
				})
				local extra = theme.style.themes[1].extra
				Verify.expect(extra ~= nil and extra.disabledContentOpacity == 0.28):toBe(true)

				local showThird = Compose.cell(false)
				local w = overlay.new(function(UI, Host)
					local builderSpec: { [number]: unknown } = {
						function()
							return {
								Host.Frame "BuiltOne" {},
								false,
								Host.Frame "BuiltTwo" {},
							}
						end,
					}
					local co = coroutine.create(function(props: Facet.StackProps): Frame
						return UI.VStack "BuilderStack"(props)
					end)
					local okBuilder, builderStack = coroutine.resume(co, builderSpec)
					assert(okBuilder and typeof(builderStack) == "Instance" and builderStack:IsA("Frame"))
					return Host.Frame "Root" {
						Size = UDim2.fromScale(1, 1),

						Host.Frame "StretchedColumn" {
							Size = UDim2.fromOffset(224, 200),
							Host.UIListLayout {
								FillDirection = engineTypes.Enum.FillDirection.Vertical,
								HorizontalFlex = engineTypes.Enum.UIFlexAlignment.Fill,
							},
							UI.VStack "NestedVStack" {
								UI.Text "WrappedCopy" {
									text = "Browse karts, try a preview drive, customize liveries, and tune upgrades here.",
									wrap = true,
								},
							},
						},

						UI.Grid "BalancedGrid" {
							minCellWidth = 100,
							fitItems = true,
							gap = 0,
							cellHeight = 40,
							Host.Frame "CardA" {},
							Host.Frame "CardB" {},
							Host.Frame "CardC" { Visible = showThird },
						},

						UI.Stat "PrimaryStat" {
							icon = "coin",
							value = 2500,
							format = "compact",
							tier = "primary",
						},
						UI.Stat "SecondaryStat" {
							icon = "clock",
							value = 12,
							label = "Races",
							tier = "secondary",
						},

						builderStack,
					}
				end, { motionLevel = "none", theme = theme })

				local wrapped = assert(w.find("WrappedCopy"))
				assert(wrapped:IsA("TextLabel"))
				Verify.expect(wrapped.Size.X.Scale):toBe(1)
				Verify.expect(wrapped.Size.X.Offset):toBe(0)
				Verify.expect(wrapped.AutomaticSize):toBe(engineTypes.Enum.AutomaticSize.Y)

				local balanced = assert(w.find("BalancedGrid"))
				local gridLayout = assert(balanced:FindFirstChildWhichIsA("UIGridLayout"))
				assert(gridLayout ~= nil)
				w.engine.environment.poke(balanced, "AbsoluteSize", w.engine.types.Vector2.new(430, 40))
				w.advance(1 / 60, 2)
				Verify.expect(gridLayout.FillDirectionMaxCells):toBe(2)
				Verify.expect(gridLayout.CellSize.X.Scale):toBeCloseTo(0.5, 1e-4)
				showThird:set(true)
				w.advance(1 / 60, 2)
				Verify.expect(gridLayout.FillDirectionMaxCells):toBe(3)
				Verify.expect(gridLayout.CellSize.X.Scale):toBeCloseTo(1 / 3, 1e-4)

				local pStat = assert(w.find("PrimaryStat"))
				local pVal = assert(pStat:FindFirstChild("Value", true))
				local pIcon = assert(pStat:FindFirstChild("Icon", true))
				assert(pVal ~= nil and pIcon ~= nil)
				Verify.expect(pVal:HasTag("facet-type-title")):toBe(true)
				Verify.expect(pIcon:HasTag("facet-icon-accent")):toBe(true)

				local sStat = assert(w.find("SecondaryStat"))
				local sVal = assert(sStat:FindFirstChild("Value", true))
				local sIcon = assert(sStat:FindFirstChild("Icon", true))
				assert(sVal ~= nil and sIcon ~= nil)
				Verify.expect(sVal:HasTag("facet-type-strong")):toBe(true)
				Verify.expect(sVal:HasTag("facet-secondary")):toBe(true)
				Verify.expect(sIcon:HasTag("facet-icon-neutral")):toBe(true)

				local builderStack = assert(w.find("BuilderStack"))
				Verify.expect(builderStack:FindFirstChild("BuiltOne") ~= nil):toBe(true)
				Verify.expect(builderStack:FindFirstChild("BuiltTwo") ~= nil):toBe(true)
				w.stop()
			end
		)

		verifyHarness:case(
			"mounts shared StyleSheet in PlayerScripts when PlayerGui belongs to a Player and keeps plain layout containers transparent without StyleSheet",
			function()
				local engine, bridge = engineLib.new()
				local runtime = Facet.Roblox.createRuntime(engine)
				local player = engine.new("Player")
				local playerScripts = engine.new("PlayerScripts")
				playerScripts.Parent = player
				local playerGui = engine.new("PlayerGui")
				playerGui.Parent = player
				local folder = engine.new("Folder")
				local app = Facet.app({
					parent = playerGui,
					runtime = runtime,
					types = engine.types,
					motionLevel = "none",
				})
				local UI = app.UI
				local stop, screen = app.mount(function()
					return UI.ZStack "Root" {
						width = "fill",
						height = "fill",
						UI.Composition "Hud" {
							UI.Region "Top" {
								zone = "topLeft",
								rank = 1,
								UI.HStack "PlainRow" {
									UI.VStack "PlainCol" {
										UI.Text "Copy" { text = "Live" },
									},
									UI.VStack "PanelCol" {
										surface = "panel",
										UI.Text "PanelCopy" { text = "Card" },
									},
								},
							},
						},
					}
				end)
				local sheet = app.sheet()
				Verify.expect(sheet.Parent):toBe(playerScripts)
				Verify.expect(playerGui:FindFirstChildWhichIsA("ScreenGui")):toBe(screen)
				local link = assert(screen:FindFirstChildOfClass("StyleLink"))
				assert(link ~= nil and link:IsA("StyleLink"))
				Verify.expect(link.StyleSheet):toBe(sheet)

				for _, name in { "Root", "Hud", "Top", "PlainRow", "PlainCol" } do
					local node = Nodes.as(screen:FindFirstChild(name, true), "Frame")
					assert(node ~= nil and node:IsA("GuiObject"), `missing {name}`)
					Verify.expect(node.BackgroundTransparency):toBe(1)
					Verify.expect(node.BorderSizePixel):toBe(0)
					Verify.expect(node:HasTag("facet-layout")):toBe(true)
				end
				local row = Nodes.as(screen:FindFirstChild("PlainRow", true), "Frame")
				assert(row ~= nil and row:IsA("GuiObject"))
				Facet.tag(row, "game-card")
				Verify.expect(row:HasTag("game-card")):toBe(true)
				Verify.expect(row.BackgroundTransparency):toBe(0)
				local panel = Nodes.as(screen:FindFirstChild("PanelCol", true), "Frame")
				assert(panel ~= nil and panel:IsA("GuiObject"))
				Verify.expect(panel.BackgroundTransparency):toBe(0)
				Verify.expect(panel:HasTag("facet-panel")):toBe(true)

				stop()
				app.dispose()

				local folderApp = Facet.app({
					parent = folder,
					runtime = runtime,
					types = engine.types,
					motionLevel = "none",
				})
				Verify.expect(folderApp.sheet().Parent):toBe(folder)
				folderApp.dispose()
				runtime:dispose()
				bridge.close()
			end
		)

		verifyHarness:case("compose_mount.rojoTree builds the nested vendor/compose/src Rojo subtree", function()
			local tree = composeMount.rojoTree(".lpm/facet@v0.22.22", ".lpm/compose@v0.9.2")
			Verify.expect(tree["$path"]):toBe(".lpm/facet@v0.22.22")
			Verify.expect(tree.vendor["$className"]):toBe("Folder")
			Verify.expect(tree.vendor.compose["$className"]):toBe("Folder")
			Verify.expect(tree.vendor.compose.src["$path"]):toBe(".lpm/compose@v0.9.2/src")

			local normalized = composeMount.rojoTree("./.lpm/facet@v0.22.22/", "./.lpm/compose@v0.9.2/src/")
			Verify.expect(normalized["$path"]):toBe(".lpm/facet@v0.22.22")
			Verify.expect(normalized.vendor.compose.src["$path"]):toBe(".lpm/compose@v0.9.2/src")
		end)

		verifyHarness:case(
			"UI.Divider supports explicit orientation, rejects conflicting orientation+axis, and infers vertical inside HStack",
			function()
				local w = overlay.new(function(UI)
					return UI.VStack "Stack" {
						width = 240,
						UI.Divider "ExplicitH" { orientation = "horizontal", thickness = 2 },
						UI.HStack "HuggingRow" {
							width = "hug",
							height = 32,
							UI.Text "Left" { text = "A" },
							UI.Divider "InferredV" {},
							UI.Divider "ExplicitV" { orientation = "vertical", thickness = 2 },
							UI.Divider "LegacyAxisY" { axis = "y" },
							UI.Text "Right" { text = "B" },
						},
					}
				end, { motionLevel = "none" })

				local explicitH = w.get("ExplicitH", "Frame")
				local inferredV = w.get("InferredV", "Frame")
				local explicitV = w.get("ExplicitV", "Frame")
				local legacyY = w.get("LegacyAxisY", "Frame")
				assert(
					explicitH:IsA("Frame")
						and inferredV:IsA("Frame")
						and explicitV:IsA("Frame")
						and legacyY:IsA("Frame")
				)
				Verify.expect(explicitH.Size):toBe(UDim2.new(1, 0, 0, 2))
				Verify.expect(inferredV.Size):toBe(UDim2.new(0, 1, 1, 0))
				Verify.expect(explicitV.Size):toBe(UDim2.new(0, 2, 1, 0))
				Verify.expect(legacyY.Size):toBe(UDim2.new(1, 0, 0, 1))

				Verify.expect(function()
					Compose.withRootOwner(function()
						w.UI.Divider({ orientation = "vertical", axis = "x" })
					end)
				end):toThrow("set either orientation or axis, not both")

				w.stop()
			end
		)
	end)
end
