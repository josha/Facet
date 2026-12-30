--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local device = Kit.device
local centre = Kit.centre
local selectedName = Kit.selectedName
local visibleNamed = Kit.visibleNamed
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type RadialSpec = typeof(require("@repo/tools/typecheck/aliases").StringRadialSpec)
type RadialMenuBuilder = typeof(require("@repo/tools/typecheck/aliases").RadialMenuBuilder)
type StringRadialItem = typeof(require("@repo/tools/typecheck/aliases").StringRadialItem)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type StringRadialAction = typeof(require("@repo/tools/typecheck/aliases").StringRadialAction)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local add = Kit.add(cases)

local function interactive<V>(
	id: string,
	contracts: { string },
	setup: (LiveTest) -> V,
	steps: { read [string]: (LiveTest, V) -> () },
	keepGallery: boolean?
)
	table.insert(cases, { id = id, contracts = contracts, setup = setup, steps = steps, keepGallery = keepGallery })
end

local COMPASS =
	{ { "N", "chevron.up" }, { "E", "chevron.trailing" }, { "S", "chevron.down" }, { "W", "chevron.leading" } }

type RadialOptions = {
	read theme: LiveTheme?,
	read scale: number?,
	read iconOnly: boolean?,
	read size: Vector2?,
	read preset: index<RadialSpec, "preset">,
	read anchor: index<RadialSpec, "anchor">,
}
local liveTest: LiveTest
type Io = typeof(device(liveTest))
type HotSwitch = {
	fired: { string },
	open: BooleanCell,
	stage: Frame,
	panel: GuiObject?,
	sectors: { [string]: Sector },
	io: Io,
}
type Sector = { slot: Instance?, sector: Instance?, button: Instance?, paint: Instance? }

local function radial(t: LiveTest, options: RadialOptions?)
	local config: RadialOptions = options or {}
	local fired: { string } = {}
	local open: BooleanCell = t.Facet.Compose.cell(false)
	local stage = t.mount(function(UI: FacetControls)
		local items: { StringRadialItem } = {}
		for _, entry in COMPASS do
			local item: StringRadialAction = {
				id = entry[1],
				label = entry[1],
				icon = entry[2],
				labelStyle = if config.iconOnly then "icon" :: "icon" else nil,
				completion = "stay" :: "stay",
				slot = entry[1] :: "N" | "E" | "S" | "W",
				onSelect = function()
					table.insert(fired, entry[1])
				end,
			}
			table.insert(items, item)
		end
		local build: RadialMenuBuilder = UI.RadialMenu
		return build<<string>>({
			isPresented = open,
			items = items,
			preset = config.preset,
			anchor = config.anchor,
		}, "Quick")
	end, {
		size = (config.size or Vector2.new(800, 600)) / (config.scale or 1),
		theme = config.theme,
		frames = 20,
	})
	if config.scale then
		local scale = Instance.new("UIScale")
		scale.Name = "ViewingDistance"
		scale.Scale = config.scale
		scale.Parent = stage
		t.settle(4)
	end
	local gui = assert(stage:FindFirstAncestorWhichIsA("LayerCollector"))
	open:set(true)
	t.settle(60)
	local panel = visibleNamed(t, gui, "RadialPanel")
	t.check("the radial menu presents", panel ~= nil)
	if panel then
		t.stable(panel, 6)
	end
	local sectors: { [string]: Sector } = {}
	for _, entry in COMPASS do
		local slot = panel and panel:FindFirstChild("SectorSlot/" .. entry[1])
		local sector = slot and slot:FindFirstChild("Sector-" .. entry[1])
		local button = sector and sector:FindFirstChild(entry[1])
		sectors[entry[1]] =
			{ slot = slot, sector = sector, button = button, paint = sector and sector:FindFirstChild("Paint") }
	end
	return { fired = fired, open = open, stage = stage, gui = gui, panel = panel, sectors = sectors }
end

local function layoutWatch(root: Instance): () -> number
	local count = 0
	local connections = {}
	for _, node in root:GetDescendants() do
		if node:IsA("GuiObject") then
			table.insert(
				connections,
				node:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
					count += 1
				end)
			)
			table.insert(
				connections,
				node:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
					count += 1
				end)
			)
		end
	end
	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		return count
	end
end

add("pad-radial-held-dpad-steps-once", {}, function(t: LiveTest)
	local io = device(t)
	local menu = radial(t)
	local north, east = t.maybe(menu.sectors.N.button, "GuiObject"), menu.sectors.E.button
	if not (north and east) then
		t.check("the compass buttons mount", false)
		return
	end
	io.warm()
	GuiService.SelectedObject = north
	t.settle(4)
	local visited: { string } = {}
	local watch = GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		table.insert(visited, selectedName())
	end)
	io.padHold("DPadDown", true)
	t.settle(4)
	local landed = selectedName()
	local stopLayout = layoutWatch(assert(menu.panel))
	table.clear(visited)
	t.settle(60)
	local layoutChanges = stopLayout()
	local held = table.clone(visited)
	io.padHold("DPadDown", false)
	t.settle(4)
	watch:Disconnect()
	t.note("held d-pad", { landed = landed, during = held, layoutChanges = layoutChanges })
	t.check("the first DPadDown step leaves North", landed ~= "N" and landed ~= "nil", landed)
	t.check("there is still a stop below the one it landed on", landed ~= "S", landed)
	t.note("engine repeat stops during the hold", held)
	local inside = true
	for _, name in held do
		if not (menu.sectors[name] or name == "Center") then
			inside = false
		end
	end
	t.check("any engine repeat during the hold stays on the ring's own stops", inside, held)
	t.check("the held d-pad changes no ring geometry across 60 frames", layoutChanges == 0, layoutChanges)
	t.check("holding the d-pad fires no item", #menu.fired == 0, menu.fired)
	GuiService.SelectedObject = nil
end)

add("pad-radial-held-stick-rests", {}, function(t: LiveTest)
	local io = device(t)
	local menu = radial(t)
	local south = t.maybe(menu.sectors.S.button, "GuiObject")
	if not south then
		t.check("the compass buttons mount", false)
		return
	end
	io.warm()
	GuiService.SelectedObject = south
	t.settle(4)
	local visited: { string } = {}
	local watch = GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		table.insert(visited, selectedName())
	end)
	io.padHold("StickUp", true)
	t.settle(12)
	local aimed = selectedName()
	table.clear(visited)
	local stopLayout = layoutWatch(assert(menu.panel))
	t.settle(60)
	local layoutChanges = stopLayout()
	local held = table.clone(visited)
	io.padHold("StickUp", false)
	t.settle(6)
	watch:Disconnect()
	t.note("held stick", { aimed = aimed, during = held, layoutChanges = layoutChanges, afterRelease = selectedName() })
	t.check("the stick aim leaves South for a ring stop", aimed ~= "nil" and aimed ~= "S", aimed)
	t.check("there is still a stop above the one it landed on", aimed ~= "N", aimed)
	t.check("a held, unchanged stick moves the selection no further across 60 frames", #held == 0, held)
	t.check("a held, unchanged stick changes no ring geometry across 60 frames", layoutChanges == 0, layoutChanges)
	t.check("the menu is still open", t.visible(assert(menu.panel)))
	t.check("holding the stick fires no item", #menu.fired == 0, menu.fired)
	io.pad("DPadDown")
	t.check(
		"after release the d-pad steps the ring again",
		selectedName() ~= aimed and selectedName() ~= "nil",
		{ aimed, selectedName() }
	)
	GuiService.SelectedObject = nil
end)

add("radial-icons-centred-on-paint", {}, function(t: LiveTest)
	for _, entry in t.themes do
		for _, scale in { 1, 1.5 } do
			for _, iconOnly in { false, true } do
				local where = `{entry.name} x{scale}{if iconOnly then " icon-only" else ""}`
				local menu =
					radial(t, { theme = entry.package, scale = if scale ~= 1 then scale else nil, iconOnly = iconOnly })
				local expected = if entry.name == "glossy_mobile" then "list" else "radial"
				local presentation = menu.panel and menu.panel:GetAttribute("Presentation")
				t.check(`{where} uses the expected {expected} presentation`, presentation == expected, presentation)
				for id, parts in menu.sectors do
					local button, paint = t.maybe(parts.button, "TextButton"), parts.paint
					if not (button and paint) then
						t.check(`{where} {id} sector mounts`, false)
						continue
					end
					local icon = t.maybe(button:FindFirstChild("LeadingIcon", true), "ImageLabel")
					local title = t.maybe(button:FindFirstChild("Title", true), "TextLabel")
					local b = t.rect(button)
					local middle = Vector2.new(b.x + b.w / 2, b.y + b.h / 2)
					if presentation == "list" then
						t.inside(`{where} {id} row stays in the list`, button, assert(menu.panel), 1)
						t.check(`{where} {id} row has a usable height`, b.h >= 44 * scale - 0.5, b.h)
						t.check(`{where} {id} list row keeps its label`, title ~= nil and title.ContentText == id)
						if title then
							t.check(
								`{where} {id} list label fits`,
								t.fits(title),
								{ title.TextBounds, title.AbsoluteSize }
							)
							t.inside(`{where} {id} list label stays in its row`, title, button, 1)
						end
						t.check(
							`{where} {id} list row has an image icon`,
							icon ~= nil and icon:IsA("ImageLabel") and icon.Image ~= ""
						)
						if icon then
							local i = t.rect(icon)
							t.near(`{where} {id} list icon is square`, i.w, i.h, 0.5)
							t.near(`{where} {id} list icon centred vertically`, i.y + i.h / 2, middle.Y, 1.5)
							t.inside(`{where} {id} list icon stays in its row`, icon, button, 0.5)
						end
						continue
					end
					t.inside(`{where} {id} button on its painted surface`, button, t.as(paint, "Frame"), 1)
					local wordsVisible = title ~= nil and title.ContentText ~= "" and t.visible(title)
					if not iconOnly and wordsVisible then
						t.check(
							`{where} {id} shows its complete label and no icon`,
							assert(title).ContentText == id and not (icon and t.visible(icon))
						)
						local words = t.rect(assert(title))
						t.check(
							`{where} {id} label fits`,
							t.fits(assert(title)),
							{ assert(title).TextBounds, assert(title).AbsoluteSize }
						)
						t.near(`{where} {id} label centred horizontally`, words.x + words.w / 2, middle.X, 1.5)
						t.near(`{where} {id} label centred vertically`, words.y + words.h / 2, middle.Y, 1.5)
						continue
					end
					t.check(`{where} {id} compact form has no painted caption`, not wordsVisible)
					local caption = t.maybe(button:FindFirstChild("CaptionMeasure"), "TextLabel")
					t.check(
						`{where} {id} compact form retains its complete action name`,
						caption ~= nil and caption.ContentText == id and caption.TextTruncate == Enum.TextTruncate.None
					)
					t.check(
						`{where} {id} has an image icon`,
						icon ~= nil and icon:IsA("ImageLabel") and icon.Image ~= "" and t.visible(icon)
					)
					if not icon then
						continue
					end
					local i = t.rect(icon)
					t.near(`{where} {id} icon is square`, i.w, i.h, 0.5)
					local metric = icon:GetStyled("Size").X.Offset
					t.near(`{where} {id} icon paints at the theme icon size`, i.w, metric * scale, 0.75)
					t.check(
						`{where} {id} icon is a usable square of at least {12 * scale} px`,
						i.w >= 12 * scale - 0.5,
						i.w
					)
					t.near(`{where} {id} icon centred horizontally`, i.x + i.w / 2, middle.X, 1.5)
					t.near(`{where} {id} icon centred vertically`, i.y + i.h / 2, middle.Y, 1.5)
					t.inside(`{where} {id} icon inside its button`, icon, button, 0.5)
				end
				t.cleanup()
			end
		end
	end
end)

add("pad-radial-selection-on-paint", {}, function(t: LiveTest)
	local io = device(t)
	io.warm()
	local menu = radial(t, { anchor = { x = 400, y = 300 } })
	t.check(
		"the centered menu uses its ring presentation",
		t.as(menu.panel, "ScrollingFrame"):GetAttribute("Presentation") == "radial",
		t.as(menu.panel, "ScrollingFrame"):GetAttribute("Presentation")
	)
	GuiService.SelectedObject = t.as(menu.sectors.N.button, "TextButton")
	t.settle(4)
	local seen: { [string]: string } = {}
	for _, key in { "DPadRight", "DPadDown", "DPadLeft", "StickUp" } do
		if key == "StickUp" then
			io.padHold(key, true)
			t.settle(8)
			io.padHold(key, false)
			t.settle(6)
		else
			io.pad(key)
		end
		local selected = GuiService.SelectedObject
		local parts = selected and menu.sectors[selected.Name]
		seen[key] = selectedName()
		t.check(`{key} selects a ring button`, parts ~= nil and parts.button == selected, selectedName())
		if selected and parts and parts.paint then
			t.inside(
				`{key} the selection ring's target {selected.Name} sits on its painted surface`,
				selected,
				t.as(parts.paint, "Frame"),
				1
			)
			t.check(
				`{key} the selected button keeps the engine selection ring`,
				selected.Selectable and (selected.SelectionImageObject :: GuiObject?) == nil,
				selected.SelectionImageObject
			)
		end
	end
	t.note("selection walk", seen)
	GuiService.SelectedObject = nil
end)

interactive("radial-hot-switch-keeps-open", {}, function(t: LiveTest): HotSwitch
	pcall(function()
		game:GetService("StudioDeviceSimulatorService"):StopSimulationAsync()
	end)
	t.settle(40)
	local io = device(t)
	local ring = radial(t)
	local menu: HotSwitch = {
		fired = ring.fired,
		open = ring.open,
		stage = ring.stage,
		panel = nil,
		sectors = ring.sectors,
		io = io,
	}
	menu.open:set(false)
	t.settle(40)
	local launcher = t.maybe(t.find(menu.stage, "Launcher"), "GuiObject")
	t.check("the launcher mounts", launcher ~= nil)
	if launcher then
		io.click(centre(launcher))
		t.settle(40)
	end
	menu.panel = visibleNamed(t, ring.gui, "RadialPanel")
	t.check("a mouse click opens the ring", menu.panel ~= nil and menu.open:peek() == true)
	t.check(
		"the engine reports keyboard and mouse",
		UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse,
		UserInputService.PreferredInput
	)
	t.check("no gamepad is connected yet", not UserInputService.GamepadEnabled)
	return menu
end, {
	afterPlug = function(t: LiveTest, menu: HotSwitch)
		t.settle(10)
		t.check("the Controller Emulator connected a gamepad", UserInputService.GamepadEnabled)
		menu.io.warm()
		t.settle(20)
		t.check(
			"a gamepad press flips the engine to gamepad",
			UserInputService.PreferredInput == Enum.PreferredInput.Gamepad,
			UserInputService.PreferredInput
		)
		t.check(
			"the ring stays open across the flip to gamepad",
			menu.open:peek() == true and t.visible(assert(menu.panel))
		)
		menu.io.pad("DPadRight")
		t.check("the pad steers the ring that the mouse opened", menu.sectors[selectedName()] ~= nil, selectedName())
	end,
	afterUnplug = function(t: LiveTest, menu: HotSwitch)
		t.settle(20)
		t.note(
			"after unplug",
			{ preferred = UserInputService.PreferredInput, gamepad = UserInputService.GamepadEnabled }
		)
		t.check("the gamepad is gone", not UserInputService.GamepadEnabled)
		t.check(
			"the engine leaves gamepad",
			UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad,
			UserInputService.PreferredInput
		)
		t.check("the ring stays open across the flip back", menu.open:peek() == true and t.visible(assert(menu.panel)))
		t.check("no item fired during the switches", #menu.fired == 0, menu.fired)
		GuiService.SelectedObject = nil
	end,
})

return { cases = cases }
