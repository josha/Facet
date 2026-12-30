--!strict
type SliderRangeProps = typeof(require("@repo/tools/typecheck/aliases").SliderRangeProps)

type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type TextPropsText = typeof(require("@repo/tools/typecheck/aliases").TextPropsText)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type ExampleContext = typeof(require("@repo/examples/types").Context)

return function(ctx: ExampleContext)
	local UI, Host, Compose: ComposeModule = ctx.UI, ctx.Host, ctx.Compose
	local UDim, UDim2, Vector2, Color3, Enum =
		ctx.types.UDim, ctx.types.UDim2, ctx.types.Vector2, ctx.types.Color3, ctx.types.Enum
	local volume, brightness, quality = Compose.cell(6), Compose.cell(40), Compose.cell("balanced")
	local advanced, vsync, telemetry = Compose.cell(false), Compose.cell(true), Compose.cell(false)
	local outlineOpen = Compose.cell(true)
	local progress, section, saved = Compose.cell(0.35), Compose.cell("browse"), Compose.cell(false)
	local TILT_ANGLES = { 0, 45, 90, 135, 180, 225, 270, 315 }
	local lapWindow = Compose.cell({ lower = 4, upper = 12 })
	local tiltBand = Compose.cell({ lower = 20, upper = 70 })
	local tilt, balance, boost = Compose.cell(0), Compose.cell(50), Compose.cell(35)
	local camera, steer = Compose.cell(60), Compose.cell(50)
	local function wide(use: Use)
		return use(assert(ctx.viewport)).width >= 900
	end
	local function columnSize(use: Use)
		return if wide(use) then UDim2.new(0.5, -12, 0, 0) else UDim2.new(1, 0, 0, 0)
	end
	local function divider()
		return Host.Frame "Divider" {
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = Color3.fromRGB(112, 120, 135),
			BackgroundTransparency = 0.6,
			BorderSizePixel = 0,
		}
	end
	local function strongDivider()
		local edge = Host.Frame "PaneEdge" { Size = UDim2.new(1, 0, 0, 1), BorderSizePixel = 0 }
		edge:AddTag("facet-divider")
		edge:AddTag("facet-divider-strong")
		return edge
	end
	local function label(
		name: string,
		text: TextPropsText,
		role: ("caption" | "label" | "body" | "heading" | "title" | "control" | "strong" | "numeral")?
	)
		return UI.Text {
			Name = name,
			text = text,
			textRole = role or "body",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextWrapped = true,
		}
	end
	local function reset()
		volume:set(6)
		brightness:set(40)
		quality:set("balanced")
		advanced:set(false)
		vsync:set(true)
		telemetry:set(false)
		progress:set(0.35)
		saved:set(false)
		lapWindow:set({ lower = 4, upper = 12 })
		tiltBand:set({ lower = 20, upper = 70 })
		tilt:set(0)
		balance:set(50)
		boost:set(35)
		camera:set(60)
		steer:set(50)
	end
	local function sliderShapes()
		local lapProps: SliderRangeProps = {
			LayoutOrder = 2,
			label = "Laps",
			value = lapWindow,
			min = 1,
			max = 20,
			step = 1,
			range = true,
			minGap = 2,
		}
		local tiltProps: SliderRangeProps = {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0.6, 0, 0, 0),
			value = tiltBand,
			min = 0,
			max = 100,
			step = 10,
			range = true,
			minGap = 10,
			rotation = tilt,
		}
		return Host.Frame "SliderShapes" {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Host.UIListLayout { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder },
			label("SlidersHeading", "Slider shapes", "heading"),
			UI.Slider "LapWindow"(lapProps),
			UI.Text "TiltCaption" {
				LayoutOrder = 3,
				text = "Tilt (a turned range)",
				textRole = "caption",
				role = "secondary",
			},
			Host.Frame "TiltStage" {
				LayoutOrder = 4,
				Size = UDim2.new(1, 0, 0, 160),
				BackgroundTransparency = 1,
				UI.Slider "Tilt"(tiltProps),
			},
			Host.Frame "BalanceRow" {
				LayoutOrder = 5,
				Size = UDim2.new(1, 0, 0, 180),
				BackgroundTransparency = 1,
				Host.UIListLayout {
					FillDirection = Enum.FillDirection.Horizontal,
					Padding = UDim.new(0, 16),
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
				},
				UI.Slider "Balance" {
					LayoutOrder = 1,
					label = "Rear",
					value = balance,
					min = 0,
					max = 100,
					step = 5,
					axis = "y",
				},
				UI.Text "BalanceNote" {
					LayoutOrder = 2,
					text = "Rear bias runs bottom to top, and Up raises it.",
					textRole = "caption",
					role = "secondary",
					TextWrapped = true,
					Size = UDim2.new(1, -80, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
				},
			},
			UI.Slider "Boost" {
				LayoutOrder = 6,
				label = "Boost",
				value = boost,
				min = 0,
				max = 100,
				step = 5,
				thumb = "auto",
				controlSize = "compact",
			},
			UI.Slider "Camera" {
				LayoutOrder = 7,
				label = "Camera",
				value = camera,
				min = 0,
				max = 100,
				step = 5,
				thumb = "none",
			},
			UI.Slider "Steer" {
				LayoutOrder = 8,
				label = "Steer",
				value = steer,
				min = 0,
				max = 100,
				step = 10,
				thumbContent = function(): Instance
					local knob = Host.Frame "Plate" {
						Size = UDim2.fromScale(1, 1),
						Host.UICorner { CornerRadius = UDim.new(1, 0) },
					}
					knob:AddTag("facet-slider-thumb")
					local target: GuiObject = knob
					ctx.runtime.mount(function()
						return ctx.Facet.themes.skin(
							ctx.runtime,
							ctx.theme,
							"sliderThumb",
							{ types = ctx.types, target = target }
						)
					end, knob)
					return Host.Frame "Knob" {
						Size = UDim2.fromOffset(24, 24),
						BackgroundTransparency = 1,
						knob,
					}
				end,
			},
		}
	end
	local function noop() end
	local navOptions = {
		{ value = "browse", label = "Browse", icon = "menu" },
		{ value = "compose", label = "Compose", icon = "edit" },
		{ value = "more", label = "More", icon = "more" },
	}
	local function plate(node: GuiObject): GuiObject
		node:AddTag("facet-control")
		ctx.runtime.mount(function()
			return ctx.Facet.themes.skin(ctx.runtime, ctx.theme, "control", { types = ctx.types, target = node })
		end, node)
		return node
	end

	return {
		UI = UI,
		Host = Host,
		UDim = UDim,
		UDim2 = UDim2,
		Vector2 = Vector2,
		Enum = Enum,
		volume = volume,
		brightness = brightness,
		quality = quality,
		advanced = advanced,
		vsync = vsync,
		telemetry = telemetry,
		outlineOpen = outlineOpen,
		progress = progress,
		section = section,
		saved = saved,
		TILT_ANGLES = TILT_ANGLES,
		lapWindow = lapWindow,
		tiltBand = tiltBand,
		tilt = tilt,
		balance = balance,
		boost = boost,
		camera = camera,
		steer = steer,
		wide = wide,
		columnSize = columnSize,
		divider = divider,
		strongDivider = strongDivider,
		label = label,
		reset = reset,
		sliderShapes = sliderShapes,
		noop = noop,
		navOptions = navOptions,
		plate = plate,
	}
end
