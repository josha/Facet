--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	local Facet = require("../src")
	type Use = Facet.Use
	local Compose = Facet.Compose
	local engineLib = require("./lib/native_engine")
	local overlay = require("./lib/overlay_world")
	local composeMount = require("../src/compose_mount")
	local engineTypes = engineLib.types
	local Color3 = engineTypes.Color3
	local UDim2 = engineTypes.UDim2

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
			Verify.expect(first ~= nil and afterNil ~= nil and rowA ~= nil and rowB ~= nil and last ~= nil):toBe(true)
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
				explicitH:IsA("Frame") and inferredV:IsA("Frame") and explicitV:IsA("Frame") and legacyY:IsA("Frame")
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
end
