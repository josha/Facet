--!strict
type ChipCellProps = typeof(require("@repo/tools/typecheck/aliases").ChipCellProps)

type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ControlSize = "xsmall" | "compact" | "regular" | "large"
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Value<T> = typeof(require("@repo/examples/types").Value<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type ExampleContext = typeof(require("@repo/examples/types").Context)

return function(ctx: ExampleContext)
	local UI, Compose: ComposeModule = ctx.UI, ctx.Compose
	local Host = ctx.Host
	local sceneViewport: ReadOnlyValue<{ width: number, height: number }> = assert(ctx.sceneViewport or ctx.viewport)
	local nativeTypes = ctx.types
	local UDim, UDim2, Vector2, Color3, Enum =
		nativeTypes.UDim, nativeTypes.UDim2, nativeTypes.Vector2, nativeTypes.Color3, nativeTypes.Enum
	local function ordered(children: { Instance }): { Instance }
		local index = 0
		for _, child in children do
			if child:IsA("GuiObject") then
				index += 1
				ctx.runtime.decorate(child, { LayoutOrder = index })
			end
		end
		return children
	end
	local function wide(use: Use)
		return use(sceneViewport).width >= 1000
	end
	local function sectionWidth(use: Use)
		return if wide(use) then UDim2.new(0.5, -12, 0, 0) else UDim2.new(1, 0, 0, 0)
	end
	local signal = Compose.cell
	local busy = signal(false)
	local enabled = signal(true)
	local count = signal(0)
	local status = signal("Ready to race.")
	local favorites = signal(false)
	local weather = signal("any")
	local noTarget: string? = nil
	local scrollTarget: Value<string?> = signal(noTarget)
	local scrollProgress = signal(0)
	local heroVisible = signal(true)
	local rowVolume = signal(60)
	local assist = signal(true)
	local confirming = signal(false)
	local tokens = signal({ "Rain", "No assists", "Friends" })
	local editingTags = signal(false)
	local noTags: { [string]: boolean } = {}
	local chosenTags = signal(noTags)
	local noDriver: string? = nil
	local driver: Value<string?> = signal(noDriver)

	local timer = { mounted = false, seconds = 0 }
	local readRung = function(): ControlSize?
		return nil
	end
	local setRung = function(_rung: ControlSize) end
	local function VocabularySection()
		local initialRung: ControlSize = "compact"
		local rung: Value<ControlSize> = Compose.cell(initialRung)
		readRung = function(): ControlSize?
			return rung:peek()
		end
		setRung = function(value: ControlSize)
			rung:set(value)
		end
		Compose.cleanup(function()
			readRung = function(): ControlSize?
				return nil
			end
			setRung = function(_value) end
		end)
		local function rungButton(step: ControlSize): TextButton
			return UI.Button("Rung" .. step:sub(1, 1):upper() .. step:sub(2))({
				label = step,
				controlSize = step,
				appearance = if step == "large" then "emphasis" else "standard",
				enabled = enabled,
				onActivate = function()
					rung:set(step)
					status:set(step .. " size chosen.")
				end,
			})
		end
		local ladder = { rungButton("xsmall"), rungButton("compact"), rungButton("regular"), rungButton("large") }
		local looks: { Instance } = {}
		local chips: { Instance } = {}
		for _, word in { "standard", "emphasis", "soft", "utility", "link", "inverse" } do
			table.insert(
				looks,
				UI.Button {
					Name = "Look" .. word:sub(1, 1):upper() .. word:sub(2),
					label = word,
					appearance = word,
					underline = if word == "link" then "hover" else nil,
					controlSize = rung,
					enabled = enabled,
					onActivate = function()
						status:set(word .. " emphasis chosen.")
					end,
				}
			)
		end
		local sizedChips: { { label: string, size: ControlSize } } = {
			{ label = "Dry", size = "compact" },
			{ label = "Wet", size = "regular" },
			{ label = "Snow", size = "large" },
		}
		for _, entry in sizedChips do
			local chipProps: ChipCellProps = {
				Name = "Chip" .. entry.label,
				label = entry.label,
				selected = Compose.cell(entry.label == "Dry"),
				controlSize = entry.size,
				appearance = if entry.label == "Snow" then "utility" else "standard",
			}
			table.insert(chips, UI.Chip(chipProps))
		end
		return Host.Frame "Vocabulary" {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			table.unpack(ordered({
				Host.UIListLayout {
					FillDirection = Enum.FillDirection.Vertical,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 16),
				},
				UI.Text "CapVocabulary" {
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					text = function(use: Use)
						return `The appearance row uses the {use(rung)} size. Compact plates keep full-size tap targets.`
					end,
					textRole = "caption",
					TextWrapped = true,
					TextYAlignment = Enum.TextYAlignment.Top,
					textAlign = "start",
				},
				Host.Frame "SizeLadder" {
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					table.unpack(ordered({
						Host.UIListLayout {
							FillDirection = Enum.FillDirection.Horizontal,
							SortOrder = Enum.SortOrder.LayoutOrder,
							Padding = UDim.new(0, 8),
							VerticalAlignment = Enum.VerticalAlignment.Center,
							Wraps = true,
						},
						table.unpack(ladder),
					})),
				},
				Host.Frame "Appearances" {
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					table.unpack(ordered({
						Host.UIListLayout {
							FillDirection = Enum.FillDirection.Horizontal,
							SortOrder = Enum.SortOrder.LayoutOrder,
							Padding = UDim.new(0, 8),
							Wraps = true,
						},
						table.unpack(looks),
					})),
				},
				Host.Frame "SizedChips" {
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					table.unpack(ordered({
						Host.UIListLayout {
							FillDirection = Enum.FillDirection.Horizontal,
							SortOrder = Enum.SortOrder.LayoutOrder,
							Padding = UDim.new(0, 8),
							VerticalAlignment = Enum.VerticalAlignment.Center,
							Wraps = true,
						},
						table.unpack(chips),
					})),
				},
				UI.Button "IconLabelled" {
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					label = "Go",
					icon = "facet:search",
					controlSize = rung,
					enabled = enabled,
					onActivate = function()
						status:set("Race search opened.")
					end,
				},
				Host.Frame "IconForms" {
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					table.unpack(ordered({
						Host.UIListLayout {
							FillDirection = Enum.FillDirection.Horizontal,
							SortOrder = Enum.SortOrder.LayoutOrder,
							Padding = UDim.new(0, 8),
							Wraps = true,
						},
						UI.Button "IconOnly" {
							icon = "close",
							name = "Dismiss the race card",
							corners = "pill",
							controlSize = rung,
							enabled = enabled,
							onActivate = function()
								status:set("Race card dismissed.")
							end,
						},
						UI.Button "SquareAction" {
							label = "Square",
							corners = "square",
							controlSize = rung,
							appearance = "utility",
							enabled = enabled,
							onActivate = function()
								status:set("Square action chosen.")
							end,
						},
					})),
				},
				Host.ImageLabel "OverMedia" {
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 0, 96),
					Image = "rbxthumb://type=AvatarHeadShot&id=1&w=420&h=420",
					ScaleType = Enum.ScaleType.Crop,
					UI.Button "OverMediaAction" {
						label = "Play this replay",
						controlSize = "large",
						enabled = enabled,
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						onActivate = function()
							status:set("Replay opened.")
						end,
					},
				},
			})),
		}
	end

	local function openDialog()
		confirming:set(true)
	end
	local function reset()
		tokens:set({ "Rain", "No assists", "Friends" })
		driver:set(nil)
		editingTags:set(false)
		chosenTags:set({})
		setRung("compact")
		busy:set(false)
		enabled:set(true)
		count:set(0)
		favorites:set(false)
		weather:set("any")
		status:set("Ready to race.")
		confirming:set(false)
	end

	local function sizeNow()
		return readRung()
	end
	local function chooseSize(value: ControlSize)
		setRung(value)
	end
	return {
		UI = UI,
		Compose = Compose,
		Host = Host,
		sceneViewport = sceneViewport,
		UDim = UDim,
		UDim2 = UDim2,
		Vector2 = Vector2,
		Color3 = Color3,
		Enum = Enum,
		ordered = ordered,
		wide = wide,
		sectionWidth = sectionWidth,
		busy = busy,
		enabled = enabled,
		count = count,
		status = status,
		favorites = favorites,
		weather = weather,
		scrollTarget = scrollTarget,
		scrollProgress = scrollProgress,
		heroVisible = heroVisible,
		rowVolume = rowVolume,
		assist = assist,
		confirming = confirming,
		tokens = tokens,
		editingTags = editingTags,
		chosenTags = chosenTags,
		driver = driver,
		timer = timer,
		VocabularySection = VocabularySection,
		openDialog = openDialog,
		reset = reset,
		sizeNow = sizeNow,
		chooseSize = chooseSize,
	}
end
