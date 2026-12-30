--!strict
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type ExampleContext = typeof(require("@repo/examples/types").Context)

return {
	title = "Adaptive controls",
	build = function(ctx: ExampleContext)
		local parts = require("./adaptive_sliders")(ctx)
		local UI = parts.UI
		local Host = parts.Host
		local UDim = parts.UDim
		local UDim2 = parts.UDim2
		local Vector2 = parts.Vector2
		local Enum = parts.Enum
		local volume = parts.volume
		local brightness = parts.brightness
		local quality = parts.quality
		local advanced = parts.advanced
		local vsync = parts.vsync
		local telemetry = parts.telemetry
		local outlineOpen = parts.outlineOpen
		local progress = parts.progress
		local section = parts.section
		local saved = parts.saved
		local TILT_ANGLES = parts.TILT_ANGLES
		local lapWindow = parts.lapWindow
		local tiltBand = parts.tiltBand
		local tilt = parts.tilt
		local balance = parts.balance
		local boost = parts.boost
		local camera = parts.camera
		local steer = parts.steer
		local wide = parts.wide
		local columnSize = parts.columnSize
		local divider = parts.divider
		local strongDivider = parts.strongDivider
		local label = parts.label
		local reset = parts.reset
		local sliderShapes = parts.sliderShapes
		local noop = parts.noop
		local navOptions = parts.navOptions
		local plate = parts.plate
		local function screen()
			local stats: { GuiObject } = {}
			local tiles: { GuiObject } = {}
			for i = 1, 12 do
				local value = label("Value", "S" .. i, "caption")
				ctx.runtime.decorate(value, {
					Size = UDim2.new(1, 0, 0, 30),
					TextXAlignment = Enum.TextXAlignment.Center,
				})
				table.insert(
					stats,
					plate(Host.Frame {
						Name = "Stat" .. i,
						LayoutOrder = i,
						Size = UDim2.fromOffset(72, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						value,
					})
				)
			end
			for i, count in { "3", "9", "1", "7" } do
				local tile = Host.Frame {
					Name = "Tile" .. i,
					LayoutOrder = i,
					Size = UDim2.new(0.25, -6, 0, 44),
					UI.Badge "Count" {
						label = count,
						status = "info",
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -6, 0.5, 0),
					},
				}
				table.insert(tiles, plate(tile))
			end
			local media = Host.Frame "Media" {
				Size = UDim2.new(1, 0, 0, 0),
				Host.UIAspectRatioConstraint { AspectRatio = 16 / 9, DominantAxis = Enum.DominantAxis.Width },
			}
			media:AddTag("facet-panel")
			return Host.Frame "AdaptiveScreen" {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Host.UIListLayout {
					SortOrder = Enum.SortOrder.LayoutOrder,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					Padding = UDim.new(0, 16),
				},
				UI.ScrollView "BodyScroll" {
					LayoutOrder = 1,
					padding = 16,
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ScrollBarThickness = 4,
					ScrollBarImageTransparency = 0.4,
					VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
					UI.fill(),
					Host.Frame "Body" {
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						BackgroundTransparency = 1,
						Host.UIListLayout "Columns" {
							FillDirection = function(use: Use)
								return if wide(use) then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
							end,
							Padding = UDim.new(0, 24),
							SortOrder = Enum.SortOrder.LayoutOrder,
						},
						Host.Frame "Settings" {
							Size = columnSize,
							AutomaticSize = Enum.AutomaticSize.Y,
							BackgroundTransparency = 1,
							LayoutOrder = 1,
							Host.UIListLayout { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder },
							label("Heading", "Settings", "heading"),
							divider(),
							UI.Stepper "Volume" {
								label = "Volume",
								value = volume,
								min = 0,
								max = 10,
								step = 1,
							},
							UI.Slider "Brightness" {
								label = "Brightness",
								value = brightness,
								min = 0,
								max = 100,
								step = 5,
							},
							sliderShapes(),
							UI.Picker "Quality" {
								label = "Quality",
								selected = quality,
								options = {
									{ value = "performance", label = "Performance" },
									{ value = "balanced", label = "Balanced" },
									{ value = "fidelity", label = "Fidelity" },
								},
							},
							divider(),
							label("NavHeading", "Icon segments, and the vertical rail", "caption"),
							UI.Picker "NavPill" {
								selected = section,
								options = navOptions,
								style = "segmented",
								iconOnly = true,
							},
							UI.HStack "NavRailRow" {
								Size = UDim2.fromScale(1, 0),
								AutomaticSize = Enum.AutomaticSize.Y,
								BackgroundTransparency = 1,
								UI.Picker "NavRail" {
									Size = UDim2.fromOffset(0, 0),
									AutomaticSize = Enum.AutomaticSize.XY,
									selected = section,
									options = navOptions,
									style = "segmented",
									axis = "y",
									iconOnly = true,
								},
								UI.Text "NavReadout" {
									text = function(use: Use)
										return `Selected: {use(section)} — the pill and the rail share this selection.`
									end,
									textRole = "caption",
									role = "secondary",
									TextWrapped = true,
									Size = UDim2.new(1, 0, 0, 0),
									AutomaticSize = Enum.AutomaticSize.Y,
									Host.UIFlexItem { FlexMode = Enum.UIFlexMode.Fill },
								},
							},
							divider(),
							UI.DisclosureGroup "Advanced" {
								label = "Advanced",
								description = "Optional rendering and privacy settings",
								icon = "settings",
								chevronPosition = "trailing",
								appearance = "divided",
								expanded = advanced,
								content = function(): Instance
									return Host.Frame "AdvancedBody" {
										Size = UDim2.new(1, 0, 0, 0),
										AutomaticSize = Enum.AutomaticSize.Y,
										BackgroundTransparency = 1,
										Host.UIListLayout {
											SortOrder = Enum.SortOrder.LayoutOrder,
											Padding = UDim.new(0, 8),
										},
										UI.Toggle "Vsync" {
											LayoutOrder = 1,
											label = "Vertical sync",
											value = vsync,
											controlSize = "large",
											hint = "Keep frames aligned with the display",
										},
										UI.Toggle "Telemetry" {
											LayoutOrder = 2,
											label = "Share telemetry",
											value = telemetry,
											presentation = "checkbox",
											hint = "Send anonymous play statistics",
											indicatorPosition = "leading",
										},
									}
								end,
							},
							strongDivider(),
							UI.DisclosureGroup "Outline" {
								label = "Components",
								appearance = "outline",
								textSize = "label",
								indent = "m",
								expanded = outlineOpen,
								content = function(): Instance
									return Host.Frame "OutlineRows" {
										Size = UDim2.new(1, 0, 0, 0),
										AutomaticSize = Enum.AutomaticSize.Y,
										BackgroundTransparency = 1,
										Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder },
										UI.Button "OutlineButton" {
											LayoutOrder = 1,
											label = "Button",
											appearance = "link",
											underline = "hover",
										},
										UI.Button "OutlineChip" {
											LayoutOrder = 2,
											label = "Chip",
											appearance = "link",
											underline = "hover",
										},
									}
								end,
							},
						},
						Host.Frame "Hud" {
							Size = columnSize,
							AutomaticSize = Enum.AutomaticSize.Y,
							BackgroundTransparency = 1,
							LayoutOrder = 2,
							Host.UIListLayout { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder },
							label("HudHeading", "Status", "heading"),
							divider(),
							Host.Frame "Toolbar" {
								Size = UDim2.new(1, 0, 0, 40),
								BackgroundTransparency = 1,
								UI.Button "TbBack" {
									label = "Back",
									Size = UDim2.fromOffset(76, 40),
									onActivate = noop,
								},
								UI.Button "TbPlay" {
									label = "Play",
									Position = UDim2.fromOffset(84, 0),
									Size = UDim2.fromOffset(80, 40),
									onActivate = function()
										progress:set(math.min(1, progress:peek() + 0.1))
									end,
								},
								UI.Button "TbMore" {
									label = "More",
									icon = "more",
									AnchorPoint = Vector2.new(1, 0),
									Position = UDim2.fromScale(1, 0),
									Size = UDim2.fromOffset(0, 40),
									AutomaticSize = Enum.AutomaticSize.X,
									onActivate = noop,
								},
							},
							Host.Frame "CompactRow" {
								Size = UDim2.new(1, 0, 0, 40),
								BackgroundTransparency = 1,
								Host.UIListLayout {
									SortOrder = Enum.SortOrder.LayoutOrder,
									FillDirection = Enum.FillDirection.Horizontal,
									Padding = UDim.new(0, 6),
								},
								UI.Button "CmpRoomy" {
									LayoutOrder = 1,
									label = "Edit item",
									Size = UDim2.new(1, -174, 0, 40),
									onActivate = noop,
									Host.UIFlexItem { FlexMode = Enum.UIFlexMode.Shrink },
								},
								UI.Button "CmpText" {
									LayoutOrder = 2,
									label = "Ed",
									Size = UDim2.fromOffset(52, 40),
									onActivate = noop,
								},
								UI.Button "CmpIcon" {
									LayoutOrder = 3,
									label = "Edit",
									icon = "edit",
									Size = UDim2.fromOffset(52, 40),
									onActivate = noop,
								},
								UI.Button "CmpNone" {
									LayoutOrder = 4,
									label = "Edit item",
									TextTruncate = Enum.TextTruncate.AtEnd,
									Size = UDim2.fromOffset(52, 40),
									onActivate = noop,
								},
							},
							UI.ProgressView "Download" {
								label = "Download",
								value = progress,
								showValue = true,
							},
							label("SaveLabel", function(use: Use)
								return if use(saved) then "Settings saved." else "Save changes"
							end),
							media,
							Host.Frame "Stats" {
								Size = UDim2.new(1, 0, 0, 0),
								AutomaticSize = Enum.AutomaticSize.Y,
								BackgroundTransparency = 1,
								Host.UIListLayout {
									SortOrder = Enum.SortOrder.LayoutOrder,
									FillDirection = Enum.FillDirection.Horizontal,
									Wraps = true,
									Padding = UDim.new(0, 4),
								},
								table.unpack(stats),
							},
							Host.Frame "Tiles" {
								Size = UDim2.new(1, 0, 0, 44),
								BackgroundTransparency = 1,
								Host.UIListLayout {
									SortOrder = Enum.SortOrder.LayoutOrder,
									FillDirection = Enum.FillDirection.Horizontal,
									Padding = UDim.new(0, 8),
								},
								table.unpack(tiles),
							},
							divider(),
							label("VocabHeading", "Layout vocabulary", "heading"),
							Host.Frame "Legend" {
								Size = UDim2.new(1, 0, 0, 24),
								BackgroundTransparency = 1,
								Host.UIGridLayout {
									SortOrder = Enum.SortOrder.LayoutOrder,
									CellSize = UDim2.new(1 / 3, -4, 1, 0),
									CellPadding = UDim2.fromOffset(6, 0),
								},
								label("LegendLow", "Optional", "caption"),
								label("LegendMid", "Useful", "caption"),
								label("LegendHigh", "Essential", "caption"),
							},
							Host.Frame "Shrink" {
								Size = UDim2.new(1, 0, 0, 24),
								BackgroundTransparency = 1,
								Host.UIListLayout {
									SortOrder = Enum.SortOrder.LayoutOrder,
									FillDirection = Enum.FillDirection.Horizontal,
									HorizontalFlex = Enum.UIFlexAlignment.Fill,
									Padding = UDim.new(0, 6),
								},
								plate(Host.Frame {
									LayoutOrder = 1,
									Name = "Optional",
									Size = UDim2.fromOffset(140, 24),
									Host.UIFlexItem { FlexMode = Enum.UIFlexMode.Shrink, ShrinkRatio = 2 },
								}),
								plate(Host.Frame {
									LayoutOrder = 2,
									Name = "Useful",
									Size = UDim2.fromOffset(140, 24),
									Host.UIFlexItem { FlexMode = Enum.UIFlexMode.Shrink, ShrinkRatio = 1 },
								}),
								plate(Host.Frame {
									LayoutOrder = 3,
									Name = "Essential",
									Size = UDim2.fromOffset(140, 16),
									Host.UIFlexItem { FlexMode = Enum.UIFlexMode.None },
								}),
							},
							label("SpecTitle", "Row grid", "caption"),
							Host.Frame "Specs" {
								Size = UDim2.new(1, 0, 0, 48),
								BackgroundTransparency = 1,
								Host.UIGridLayout {
									SortOrder = Enum.SortOrder.LayoutOrder,
									CellSize = UDim2.new(0.5, -4, 0, 24),
									CellPadding = UDim2.fromOffset(8, 0),
								},
								label("SpecAKey", "Columns", "caption"),
								label("SpecAVal", "align", "caption"),
								label("SpecBKey", "Span", "caption"),
								label("SpecBVal", "the header", "caption"),
							},
						},
					},
				},
				Host.Frame "Actions" {
					LayoutOrder = 2,
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					Host.UISizeConstraint { MaxSize = Vector2.new(620, math.huge) },
					Host.UIListLayout {
						SortOrder = Enum.SortOrder.LayoutOrder,
						FillDirection = Enum.FillDirection.Horizontal,
						Padding = UDim.new(0, 8),
					},
					UI.Button "Save" {
						LayoutOrder = 1,
						Size = UDim2.new(1 / 3, -6, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						label = "Save changes",
						compactLabel = "Save",
						onActivate = function()
							saved:set(true)
						end,
					},
					UI.Button "Reset" {
						LayoutOrder = 2,
						Size = UDim2.new(1 / 3, -6, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						label = "Reset to defaults",
						compactLabel = "Reset",
						role = "cancel",
						onActivate = reset,
					},
					UI.Button "Delete" {
						LayoutOrder = 3,
						Size = UDim2.new(1 / 3, -6, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						label = "Delete profile",
						compactLabel = "Delete",
						role = "destructive",
						onActivate = function()
							reset()
						end,
					},
				},
			}
		end
		return {
			screen = screen,
			reset = reset,
			steps = {
				sliderBand = function()
					local current = lapWindow:peek()
					lapWindow:set(if current.lower == 4 then { lower = 2, upper = 18 } else { lower = 4, upper = 12 })
					return { band = `{lapWindow:peek().lower}-{lapWindow:peek().upper}` }
				end,
				sliderTilt = function()
					local at = table.find(TILT_ANGLES, tilt:peek()) or 1
					tilt:set(TILT_ANGLES[(at % #TILT_ANGLES) + 1])
					return { degrees = tilt:peek() }
				end,
				sliderAxis = function()
					balance:set(if balance:peek() >= 90 then 10 else 90)
					return { rear = balance:peek() }
				end,
			},
			report = function()
				return {
					volume = volume:peek(),
					brightness = brightness:peek(),
					quality = quality:peek(),
					progress = progress:peek(),
					advanced = advanced:peek(),
					vsync = vsync:peek(),
					telemetry = telemetry:peek(),
					saved = saved:peek(),
					nav = section:peek(),
					band = lapWindow:peek(),
					tiltBand = tiltBand:peek(),
					tilt = tilt:peek(),
					rear = balance:peek(),
					boost = boost:peek(),
					camera = camera:peek(),
					steer = steer:peek(),
				}
			end,
		}
	end,
}
