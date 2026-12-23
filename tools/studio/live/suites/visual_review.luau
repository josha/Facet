--!strict
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type RadialMenuBuilder = typeof(require("@repo/tools/typecheck/aliases").RadialMenuBuilder)
type StringRadialItem = typeof(require("@repo/tools/typecheck/aliases").StringRadialItem)
type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)

type Case = typeof(require("@repo/tools/typecheck/live").Case)
local cases: { Case } = {}

local function register(case: Case)
	table.insert(cases, case)
end

local function themeOf(t: LiveTest): LiveTheme?
	local options = shared.FacetVisual or {}
	for _, entry in t.themes do
		if entry.name == options.theme then
			return entry.package
		end
	end
	return nil
end

local function sizeOf(): Vector2
	local options = shared.FacetVisual or {}
	return Vector2.new(options.width or 1200, options.height or 700)
end

register({
	id = "changed-controls-board",
	contracts = {},
	setup = function(t: LiveTest)
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			local pages: { Tab } = {}
			for _, id in { "one", "two", "three" } do
				table.insert(pages, {
					id = id,
					label = id,
					content = Host.Frame {
						BackgroundTransparency = 1,
						Size = UDim2.fromScale(1, 1),
						UI.Text { text = "Page " .. id },
					},
				})
			end
			local wide = sizeOf().X >= 700
			local long = "A long description that does not fit on one line of this header and must wrap inside it"
			return UI.Screen "Board" {
				padding = "m",
				UI.ScrollView "ReviewScroll" {
					gap = "m",
					Size = UDim2.fromScale(1, 1),
					UI.Text { text = "Button: icon and label at an authored 52 px width", textRole = "caption" },
					UI.HStack {
						gap = "s",
						UI.Button "Tight" {
							icon = "chevron.leading",
							label = "Back",
							Size = UDim2.fromOffset(52, 44),
							AutomaticSize = Enum.AutomaticSize.None,
						},
						UI.Button "Both" {
							icon = "chevron.leading",
							trailingIcon = "chevron.trailing",
							label = "Step",
							Size = UDim2.fromOffset(52, 44),
							AutomaticSize = Enum.AutomaticSize.None,
						},
						UI.Button "Wide" { icon = "chevron.leading", label = "Back to the lobby" },
					},
					UI.Text { text = "DisclosureGroup: long description", textRole = "caption" },
					UI.DisclosureGroup "Trailing" {
						Size = UDim2.fromOffset(if wide then 420 else 340, 0),
						label = "Details",
						description = long,
						chevronPosition = "trailing",
						appearance = "contained",
						expanded = Compose.cell(false),
						content = function(): Instance
							return UI.Text { text = "Body" }
						end,
					},
					UI.DisclosureGroup "Leading" {
						Size = UDim2.fromOffset(if wide then 420 else 340, 0),
						label = "Details",
						description = long,
						chevronPosition = "leading",
						appearance = "contained",
						expanded = Compose.cell(true),
						content = function(): Instance
							return UI.Text { text = "Body" }
						end,
					},
					UI.Text { text = "Slider: range fill under the handles", textRole = "caption" },
					UI.Slider "Range" {
						Size = UDim2.fromOffset(if wide then 420 else 320, 0),
						value = Compose.cell({ lower = 4, upper = 12 }),
						min = 1,
						max = 20,
						range = true :: true,
					},
					UI.Text { text = "Stepper and PageView dots", textRole = "caption" },
					UI.Stepper "Step" { value = Compose.cell(10), max = 10 },
					Host.Frame {
						Size = UDim2.fromOffset(if wide then 420 else 320, 160),
						BackgroundTransparency = 1,
						UI.PageView "Courses" { pages = pages, selection = Compose.cell("one") },
					},
				},
			}
		end, { size = sizeOf(), theme = themeOf(t), frames = 20 })
		return { stage = stage }
	end,
	steps = {
		held = function(t: LiveTest, value: { stage: Frame })
			t.check("the board is mounted", value.stage ~= nil)
			local scroll = t.get(value.stage, "ReviewScroll", "ScrollingFrame")
			t.check("native wheel input reaches the lower controls", scroll.CanvasPosition.Y > 0, scroll.CanvasPosition)
			t.inside(
				"the PageView is reachable inside the review viewport",
				t.get(value.stage, "Courses", "Frame"),
				scroll,
				1
			)
		end,
	},
})

register({
	id = "radial-menu-board",
	contracts = {},
	setup = function(t: LiveTest)
		local options = shared.FacetVisual or {}
		local open: BooleanCell
		local selected: StringCell
		local stage = t.mount(function(UI: FacetControls, _Host: RobloxHost, Compose: ComposeModule)
			open = Compose.cell(false)
			selected = Compose.cell("")
			local items: { StringRadialItem } = {}
			for _, entry in
				{
					{ "N", "chevron.up" },
					{ "E", "chevron.trailing" },
					{ "S", "chevron.down" },
					{ "W", "chevron.leading" },
				}
			do
				table.insert(items, {
					id = entry[1],
					slot = entry[1] :: "N" | "E" | "S" | "W",
					label = options.label or entry[1],
					icon = entry[2],
					labelStyle = if options.iconOnly then "icon" :: "icon" else nil,
					completion = "stay" :: "stay",
					onSelect = function()
						selected:set(entry[1])
					end,
				})
			end
			local build: RadialMenuBuilder = UI.RadialMenu
			return build<<string>>({ isPresented = open, items = items, preset = options.preset }, "Quick")
		end, { size = sizeOf(), theme = themeOf(t), frames = 20 })
		open:set(true)
		t.settle(60)
		return { stage = stage, selected = selected }
	end,
	steps = {
		held = function(t: LiveTest, value: { stage: Frame, selected: StringCell })
			t.check("the board is mounted", value.stage ~= nil)
			t.check(
				"native pointer input activates the north command",
				value.selected:peek() == "N",
				value.selected:peek()
			)
			for _, id in { "N", "E", "S", "W" } do
				local item = t.maybe(t.find(value.stage, id), "TextButton")
				local caption = item and (t.find(item, "Title") or item)
				local icon = item and t.find(item, "LeadingIcon")
				local namedIcon = icon ~= nil
					and t.visible(icon)
					and t.as(icon, "ImageLabel").AbsoluteSize.X > 0
					and t.as(icon, "ImageLabel").AbsoluteSize.Y > 0
				t.check(
					id .. " keeps its command name",
					item ~= nil and item:GetAttribute("label") == ((shared.FacetVisual or {}).label or id)
				)
				t.check(
					id .. " presents a fitting caption or icon",
					item ~= nil
						and t.visible(item)
						and ((caption ~= nil and t.fits(t.as(caption, "TextLabel"))) or namedIcon),
					caption
						and {
							t.as(caption, "TextLabel").ContentText,
							t.as(caption, "TextLabel").TextBounds,
							t.as(caption, "TextLabel").AbsoluteSize,
						}
				)
				if namedIcon then
					t.inside(id .. " icon stays inside its target", t.as(icon, "ImageLabel"), assert(item), 1)
				end
			end
		end,
	},
})

return cases
