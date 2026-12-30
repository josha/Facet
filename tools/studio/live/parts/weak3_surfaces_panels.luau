--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local visibleNamed = Kit.visibleNamed
local partOf = Kit.partOf
local found = Kit.found
local overlap = Kit.overlap
type LiveRect = typeof(require("@repo/tools/typecheck/live").Rect)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type StringPickerSpec = typeof(require("@repo/tools/typecheck/aliases").StringPickerSpec)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type PickerOption = typeof(require("@repo/tools/typecheck/aliases").PickerOption)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local add = Kit.add(cases)

local function picker(UI: FacetControls, props: StringPickerSpec, name: string?): GuiObject
	return UI.Picker(props, name)
end

local function textSizeOf(node: TextLabel | TextButton): number
	local ok, value = pcall(function()
		return node:GetStyled("TextSize")
	end)
	return if ok and type(value) == "number" then value else node.TextSize
end

local function midline(rect: LiveRect): number
	return rect.y + rect.h / 2
end

local function host(t: LiveTest)
	return {
		viewport = workspace.CurrentCamera.ViewportSize,
		preferred = tostring(UserInputService.PreferredInput),
		touch = UserInputService.TouchEnabled,
		mouse = UserInputService.MouseEnabled,
		gamepad = UserInputService.GamepadEnabled,
		tenFoot = GuiService:IsTenFootInterface(),
		textSize = tostring(GuiService.PreferredTextSize),
	}
end

local function unemulated(t: LiveTest)
	pcall(function()
		game:GetService("StudioDeviceSimulatorService"):StopSimulationAsync()
	end)
	t.settle(30)
end

add("dialog-actions-stack-and-row", {}, function(t)
	local noop = function() end
	local long = string.rep("Withdraw from the championship ", 3)
	local forms: {
		{
			name: string,
			spec: {
				width: "narrow"?,
				actionLayout: "row"?,
				actions: { { id: string, label: string, onActivate: () -> () } },
			},
			stacks: boolean,
		}
	} =
		{
			{
				name = "three automatic",
				spec = {
					actions = {
						{ id = "A", label = "One", onActivate = noop },
						{ id = "B", label = "Two", onActivate = noop },
						{ id = "C", label = "Three", onActivate = noop },
					},
				},
				stacks = true,
			},
			{
				name = "narrow explicit row of long labels",
				spec = {
					width = "narrow" :: "narrow",
					actionLayout = "row" :: "row",
					actions = {
						{ id = "A", label = long, onActivate = noop },
						{ id = "B", label = long, onActivate = noop },
					},
				},
				stacks = true,
			},
			{
				name = "explicit row of Yes and No",
				spec = {
					actionLayout = "row" :: "row",
					actions = {
						{ id = "A", label = "Yes", onActivate = noop },
						{ id = "B", label = "No", onActivate = noop },
					},
				},
				stacks = false,
			},
		}
	t.note("host", host(t))
	for _, form in forms do
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			local spec = {
				isPresented = Compose.cell(true),
				onPresentedChange = noop,
				title = "Leave the race?",
				content = function()
					return UI.Text {
						Name = "Line",
						text = "Your lap will not count.",
						TextWrapped = true,
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
					}
				end,
			}
			spec.width = form.spec.width
			spec.actionLayout = form.spec.actionLayout
			spec.actions = form.spec.actions
			return Host.Frame "Board" {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				UI.Dialog "Confirm"(spec),
			}
		end, { size = Vector2.new(1280, 720), frames = 30 })
		local panel = t.maybe(visibleNamed(t, stage, "Panel"), "Frame")
		local actions = panel and partOf(panel, "Actions")
		local a = actions and partOf(actions, "A")
		local b = actions and partOf(actions, "B")
		if found(t, `{form.name}: the dialog, A and B were found`, { "a", "b" }, { a = a, b = b }) then
			t.stable(panel)
			local ra, rb = t.rect(assert(a)), t.rect(assert(b))
			t.note(`{form.name} rects`, { A = ra, B = rb, panel = t.rect(assert(panel)) })
			if form.stacks then
				t.check(`{form.name}: B stacks below A`, rb.y >= ra.b - 0.5, { a = ra, b = rb })
			else
				t.near(`{form.name}: A and B share one row`, rb.y, ra.y, 0.5)
				t.check(`{form.name}: A and B sit side by side`, not overlap(ra, rb), { a = ra, b = rb })
			end
			for _, node in { a, b } do
				local words: (TextLabel | TextButton)? = nil
				for _, item in node:GetDescendants() do
					if item:IsA("TextLabel") and item.ContentText ~= "" then
						words = item
					end
				end
				if node:IsA("TextButton") and node.ContentText ~= "" then
					words = node
				end
				if form.stacks and form.spec.width == "narrow" then
					t.note(`{form.name}: {node.Name} label bounds`, words and { words.TextBounds, words.AbsoluteSize })
				else
					t.check(
						`{form.name}: the {node.Name} label is measured by the engine and fits its button`,
						words ~= nil and t.fits(words),
						words and { words.TextBounds, words.AbsoluteSize }
					)
				end
				t.inside(`{form.name}: {node.Name} inside the panel`, t.as(node, "TextButton"), assert(panel), 1)
			end
		end
		t.cleanup()
	end
end)

add("picker-panel-widest-row", {}, function(t)
	t.note("host", host(t))
	local open: BooleanCell
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		open = Compose.cell(false)
		return picker(UI, {
			Position = UDim2.fromOffset(40, 40),
			Size = UDim2.fromOffset(160, 0),
			style = "menu" :: "menu",
			label = "Driver",
			selected = Compose.cell("a"),
			isPresented = open,
			options = {
				{ value = "a", label = "Ada", avatar = { name = "Ada" }, badge = 3, icon = "settings" } :: PickerOption,
				{ value = "b", label = "Bo", avatar = { name = "Bo" }, meta = "Crew", icon = "settings" } :: PickerOption,
				{ value = "c", label = "Cy", avatar = { name = "Cy" }, icon = "settings" } :: PickerOption,
			},
		}, "P")
	end, { size = Vector2.new(1280, 720), frames = 20 })
	open:set(true)
	t.settle(20)
	local panel = t.as(visibleNamed(t, stage, "MenuPanel"), "Frame")
	if found(t, "desktop: the menu panel opened", { "panel" }, { panel = panel }) then
		t.stable(panel)
		local p = t.rect(panel)
		local labels = 0
		for _, id in { "a", "b", "c" } do
			local row = partOf(panel, id)
			if not row then
				t.check(`desktop: row {id} exists`, false)
				continue
			end
			local r = t.rect(row)
			t.check(`desktop: row {id} is inside the panel across`, r.x >= p.x - 0.5 and r.r <= p.r + 0.5, {
				row = { r.x, r.r },
				panel = { p.x, p.r },
			})
			local cut: { { unknown } } = {}
			for _, node in row:GetDescendants() do
				if node:IsA("GuiObject") and t.visible(node) and node.AbsoluteSize.X > 0.5 then
					local n = t.rect(node)
					if n.x < p.x - 0.5 or n.r > p.r + 0.5 then
						table.insert(cut, { node.Name, n.x, n.r })
					end
					if node:IsA("TextLabel") and node.ContentText ~= "" then
						if node.ContentText == ({ a = "Ada", b = "Bo", c = "Cy" })[id] then
							labels += 1
						end
						if not t.fits(node) then
							table.insert(cut, { node.Name, node.ContentText, node.TextBounds, node.AbsoluteSize })
						end
					end
				end
			end
			t.check(`desktop: avatar, icon, meta and badge of row {id} fit inside the panel`, #cut == 0, cut)
		end
		t.check("desktop: three option labels are drawn", labels == 3, labels)
	end
	open:set(false)
end)

add("navigation-link-one-line", {}, function(t)
	t.note("host", host(t))
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		return picker(UI, {
			Position = UDim2.fromOffset(40, 40),
			Size = UDim2.fromOffset(480, 0),
			label = "Track",
			style = "navigationLink" :: "navigationLink",
			selected = Compose.cell("normal"),
			options = {
				{ value = "easy", label = "Easy" } :: PickerOption,
				{ value = "normal", label = "Normal" } :: PickerOption,
				{ value = "hard", label = "Hard" } :: PickerOption,
			},
		}, "P")
	end, { size = Vector2.new(1400, 700), frames = 20 })
	local root = t.maybe(t.find(stage, "P"), "TextButton")
	local trailing = t.as(partOf(root, "Trailing"), "TextLabel")
	local title = nil
	if root then
		for _, node in root:GetDescendants() do
			if node:IsA("TextLabel") and node.ContentText == "Track" then
				title = node
			end
		end
		if root:IsA("TextButton") and root.ContentText == "Track" then
			title = root
		end
	end
	if
		found(t, "the title and the value were found", { "title", "trailing" }, { title = title, trailing = trailing })
	then
		t.stable(trailing)
		local l, v = t.rect(assert(title)), t.rect(trailing)
		t.note("rects", { title = l, value = v, row = t.rect(assert(root)) })
		t.check("the title and the value share one line", v.y < l.b and l.y < v.b, { title = l, value = v })
		t.check("the value sits after the title", v.x >= l.x + 0.5, { title = l.x, value = v.x })
		t.check("the value reads Normal", trailing.ContentText == "Normal", trailing.ContentText)
		t.check("both words fit their boxes", t.fits(trailing) and (title == root or t.fits(assert(title))), {
			trailing.TextBounds,
			trailing.AbsoluteSize,
		})
	end
end)

return {
	cases = cases,
	host = host,
	midline = midline,
	picker = picker,
	textSizeOf = textSizeOf,
	unemulated = unemulated,
}
