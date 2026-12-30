--!strict
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local storage = game:GetService("ReplicatedStorage")
local loadScreen: (Instance) -> typeof(require("@repo/examples/gallery/client/screen")) = require
local function gallery(): ScreenGui
	local layer = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("FacetGallery")
	assert(layer:IsA("ScreenGui"), "FacetGallery is not a ScreenGui")
	return layer
end
type LiveModule = typeof(require("@repo/tools/studio/live"))
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type ShowcaseReport = typeof(require("@repo/tools/typecheck/live").ShowcaseReport)

local cases: { Case } = {}

local function add(id: string, contracts: { string }, run: (LiveTest) -> (), keepGallery: boolean?)
	table.insert(cases, { id = id, contracts = contracts, run = run, keepGallery = keepGallery })
end

local function api(command: string, argument: unknown?): ShowcaseReport
	local live = (require :: (Instance) -> { invoke: (Instance, string, unknown?) -> ShowcaseReport })(
		game:GetService("ReplicatedStorage"):WaitForChild("FacetLive")
	)
	return live.invoke(workspace:WaitForChild("FacetShowcaseAPI"), command, argument)
end

local function press(name: string): Instance?
	local live = (require :: (Instance) -> LiveModule)(storage:WaitForChild("FacetLive"))
	live.press({ name })
	return GuiService.SelectedObject
end

local function controls(t: LiveTest, layer: Instance): { GuiObject }
	local out: { GuiObject } = {}
	for _, node in layer:GetDescendants() do
		if
			(node:IsA("GuiButton") or node:IsA("TextBox"))
			and node.Selectable
			and node.Interactable
			and t.visible(node)
			and t.clipped(node)
		then
			table.insert(out, node :: GuiObject)
		end
	end
	return out
end

local function walk(t: LiveTest, id: string, direction: string, limit: number, seen: { [Instance]: boolean }): number
	local layer = gallery()
	local shown = api("show", id)
	if not (shown and shown.ok) then
		t.check(`{id} shows`, false, shown)
		return 0
	end
	t.settle(30)
	local pool = controls(t, layer)
	table.sort(pool, function(a: GuiObject, b: GuiObject)
		if math.abs(a.AbsolutePosition.Y - b.AbsolutePosition.Y) > 4 then
			return a.AbsolutePosition.Y < b.AbsolutePosition.Y
		end
		return a.AbsolutePosition.X < b.AbsolutePosition.X
	end)
	local start: GuiObject? = nil
	for _, node in pool do
		if not node:IsDescendantOf((layer:FindFirstChild("Demos", true) or layer) :: Instance) then
			continue
		end
		start = node
		break
	end
	start = start or pool[1]
	if start == nil then
		t.check(`{id} has a selectable control`, false)
		return 0
	end
	local delivered = 0
	local watch = UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Gamepad1 then
			delivered += 1
		end
	end)
	GuiService.SelectedObject = start
	t.settle(3)
	local visited: { [Instance]: boolean } = { [start] = true }
	local order = { start.Name }
	local lost, stuck = 0, 0
	local previous: GuiObject = start
	for _ = 1, limit do
		local selected = press(direction)
		if selected == nil then
			lost += 1
			break
		end
		t.check(
			`{id} {selected.Name} reached by {direction} is on screen`,
			t.visible(selected :: GuiObject) and t.clipped(selected :: GuiObject) ~= nil
		)
		if selected == previous then
			stuck += 1
			break
		end
		visited[selected] = true
		table.insert(order, selected.Name)
		previous = selected :: GuiObject
	end
	watch:Disconnect()
	local count = 0
	for _ in visited do
		count += 1
	end
	t.note(
		`{id} {direction} walk`,
		{ order = order, visited = count, pool = #pool, ended = if stuck > 0 then "edge" else "limit" }
	)
	t.check(`{id} {direction} arrives as real Gamepad1 input`, delivered > 0, delivered)
	t.check(`{id} {direction} never drops the selection`, lost == 0, lost)
	for node in visited do
		seen[node] = true
	end
	GuiService.SelectedObject = nil
	return #pool
end

local function demos(): { string }
	local screen = loadScreen(storage:WaitForChild("Gallery"):WaitForChild("screen"))
	local out: { string } = {}
	for _, entry in screen.list() do
		table.insert(out, if type(entry) == "table" then entry.id else entry)
	end
	return out
end

add("showcase-pages-load", {}, function(t)
	local lab = storage:FindFirstChild("Lab")
	local client = lab and lab:FindFirstChild("client")
	t.check("Lab client has its Showcase dependency", client == nil or storage:FindFirstChild("FacetShowcase") ~= nil)
	local errors: { string } = {}
	local connection = game:GetService("ScriptContext").Error:Connect(function(message: string)
		table.insert(errors, message)
	end)
	for _, id in demos() do
		local shown = api("show", id)
		t.settle(30)
		local report = api("report", nil)
		t.check(`{id} loads`, shown.ok and report.mounted == id and report.error == nil, report)
	end
	connection:Disconnect()
	t.check("Showcase pages raise no script errors", #errors == 0, errors)
end)

add("gallery-dpad-walk", {}, function(t: LiveTest)
	for _, id in demos() do
		local seen: { [Instance]: boolean } = {}
		local pool = math.max(walk(t, id, "DPadDown", 40, seen), walk(t, id, "DPadRight", 12, seen))
		local count = 0
		for _ in seen do
			count += 1
		end
		t.check(`{id} the d-pad moves the selection from control to control`, count >= math.min(3, pool), count)
	end
end)

add("picker-activates-by-pad", {}, function(t: LiveTest)
	local layer = gallery()
	api("show", "all-controls")
	t.settle(30)
	local tab: GuiButton? = nil
	for _, node in layer:GetDescendants() do
		if node:IsA("GuiButton") and node.Name == "choices" and t.visible(node) then
			tab = node
			break
		end
	end
	t.check("the Choices tab is on screen", tab ~= nil)
	if tab == nil then
		return
	end
	GuiService.SelectedObject = tab
	t.settle(3)
	press("ButtonA")
	t.settle(20)
	local option: GuiButton?, trigger: GuiButton? = nil, nil
	for _, node in layer:GetDescendants() do
		if node:IsA("GuiButton") and t.visible(node) then
			if option == nil and node:HasTag("facet-segment") and not node:HasTag("facet-segment-current") then
				option = node
			elseif trigger == nil and node:HasTag("facet-disclosure") then
				trigger = node
			end
		end
	end
	t.check("ButtonA on the Choices tab shows its page", option ~= nil and trigger ~= nil)
	if option then
		GuiService.SelectedObject = option
		t.settle(3)
		press("ButtonA")
		t.settle(5)
		t.check(`ButtonA on segment {option.Name} makes it current`, option:HasTag("facet-segment-current"))
	end
	if trigger then
		local fired = 0
		local connection = trigger.Activated:Connect(function()
			fired += 1
		end)
		GuiService.SelectedObject = trigger
		t.settle(3)
		press("ButtonA")
		connection:Disconnect()
		t.check(`ButtonA on the selected {trigger.Name} activates it once`, fired == 1, fired)
		press("ButtonB")
	end
	GuiService.SelectedObject = nil
end)

return { api = api, cases = cases, controls = controls, press = press }
