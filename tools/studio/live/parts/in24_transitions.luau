--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local device = Kit.device
local centre = Kit.centre
local visibleNamed = Kit.visibleNamed
local Stacks = require(game:GetService("ReplicatedStorage").FacetLive.parts.in24_stacks)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type NavigationEntry = typeof(require("@repo/tools/typecheck/aliases").NavigationEntry)
type NavigationStackSpec = typeof(require("@repo/tools/typecheck/aliases").NavigationStackSpec)
type ShortcutHintActionProps = typeof(require("@repo/tools/typecheck/aliases").ShortcutHintActionProps)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Destination = typeof(require("@repo/tools/typecheck/aliases").Destination)
type PathCell = typeof(require("@repo/src/vendor/compose/src/core").cell<<{ NavigationEntry }>>({}))
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local onPhone = Stacks.onPhone
local backButton = Stacks.backButton
local cases: { Case } = {}

local function add(id: string, contracts: { string }, run: (LiveTest) -> ())
	table.insert(cases, { id = id, contracts = contracts, run = run, keepGallery = false })
end

add("stack-pop-retires-until-motion-ends", {}, function(t)
	local io = device(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		value.path = Compose.cell({})
		local props: NavigationStackSpec = {
			path = value.path,
			root = {
				title = "Plan",
				content = function(): Instance
					return UI.Button "Next" {
						label = "Next",
						onActivate = function()
							value.path:set({ { id = "detail", value = 1 } })
						end,
					}
				end,
			},
			destinations = {
				detail = {
					title = "Detail",
					content = function(): Instance
						return UI.Button "Inner" { label = "Inner" }
					end,
				} :: Destination,
			},
		}
		return UI.NavigationStack "Journey"(props)
	end, { size = Vector2.new(900, 600), frames = 20, motionLevel = "normal" })
	local gui = assert(stage:FindFirstAncestorWhichIsA("LayerCollector"))
	io.click(centre(t.as(visibleNamed(t, gui, "Next"), "TextButton")))
	t.settle(60)
	local inner = visibleNamed(t, gui, "Inner")
	t.check("the destination is pushed", inner ~= nil and #value.path:peek() == 1)
	value.path:set({})
	t.settle(2)
	t.check("right after the pop the page is still present while it leaves", inner and inner.Parent ~= nil)
	t.check(
		"the leaving page cannot hold the selection",
		inner
			and (
				not inner.Interactable
				or not inner.Selectable
				or not t.visible(inner)
				or GuiService.SelectedObject ~= inner
			)
	)
	t.settle(90)
	t.check("the popped page is gone once its motion ends", inner == nil or inner.Parent == nil)
	local baseline = #gui:GetDescendants()
	for _ = 1, 10 do
		value.path:set({ { id = "detail", value = 1 } })
		t.settle(3)
		value.path:set({})
		t.settle(3)
	end
	t.settle(120)
	t.note("churn", { baseline = baseline, now = #gui:GetDescendants() })
	t.check(
		"ten rapid push-pop cycles return to the baseline tree",
		#gui:GetDescendants() == baseline,
		{ baseline, #gui:GetDescendants() }
	)
end)

add("stack-rebuilt-prefix-enters-without-reversal", {}, function(t)
	local io = device(t)
	local viewport = workspace.CurrentCamera.ViewportSize
	local path: PathCell
	local equipmentBodies: { Instance } = {}
	local detailBody: GuiObject? = nil
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		path = Compose.cell<<{ NavigationEntry }>>({ { id = "equipment" } })
		local props: NavigationStackSpec = {
			path = path,
			backLabel = "Back",
			root = {
				title = "Camp",
				content = function(): Instance
					return UI.Text { text = "Camp" }
				end,
			},
			destinations = {
				equipment = {
					title = "Equipment",
					content = function(): Instance
						local body = UI.Button "Inspect" {
							label = "Inspect equipment",
							onActivate = function()
								path:set({ { id = "equipment" }, { id = "detail" } })
							end,
						}
						table.insert(equipmentBodies, body)
						return body
					end,
				} :: Destination,
				detail = {
					title = "Equipment detail",
					content = function(): Instance
						local body = Host.Frame "DetailBody" { Size = UDim2.fromScale(1, 1) }
						detailBody = body
						return body
					end,
				} :: Destination,
			},
		}
		return UI.NavigationStack "Journey"(props)
	end, {
		size = Vector2.new(math.min(900, viewport.X), math.min(600, viewport.Y - GuiService:GetGuiInset().Y)),
		frames = 90,
		motionLevel = "normal",
	})
	local gui = stage:FindFirstAncestorWhichIsA("LayerCollector")
	local inspect = visibleNamed(t, assert(gui), "Inspect")
	t.check("the original equipment page is actionable", inspect ~= nil and #equipmentBodies == 1)
	if not inspect then
		return
	end
	local samples: { number } = {}
	local watch = game:GetService("RunService").PreRender:Connect(function()
		local body = detailBody
		if body and body.Parent then
			table.insert(samples, body.AbsolutePosition.X - stage.AbsolutePosition.X)
		end
	end)
	io.click(centre(inspect))
	t.settle(180)
	watch:Disconnect()
	local minimum, reversal = math.huge, 0
	for index, position in samples do
		minimum = math.min(minimum, position)
		if index > 1 then
			reversal = math.max(reversal, position - samples[index - 1])
		end
	end
	t.note("replacement entry x positions", samples)
	t.check("native activation replaces the prefix and opens detail", #path:peek() == 2 and #equipmentBodies == 2)
	t.check("the entry motion is sampled across frames", #samples > 120, #samples)
	t.check("the incoming detail starts on the trailing side", #samples > 0 and samples[1] > 0.5, samples[1])
	t.check("the incoming detail never moves left of its resting edge", minimum >= -0.5, minimum)
	t.check("the incoming detail never reverses toward the right", reversal <= 0.5, reversal)
	t.check(
		"the incoming detail settles at its resting edge",
		#samples > 0 and math.abs(samples[#samples]) <= 0.5,
		samples[#samples]
	)
	local idleSpread = 0
	for index = math.max(1, #samples - 29), #samples do
		idleSpread = math.max(idleSpread, math.abs(samples[index] - samples[#samples]))
	end
	t.check("the last thirty frames stay settled", idleSpread <= 0.5, idleSpread)
	local retained = equipmentBodies[2]
	local back = backButton(t, assert(gui))
	t.check("the detail exposes native Back", back ~= nil)
	if back then
		io.click(centre(back))
		t.settle(120)
		t.check(
			"native Back returns to the replacement equipment entry",
			#path:peek() == 1 and visibleNamed(t, assert(gui), "Inspect") == retained
		)
		t.check("Back reuses the replacement page instance", #equipmentBodies == 2, #equipmentBodies)
		t.check("the retired detail is disposed", detailBody ~= nil and detailBody.Parent == nil)
	end
end)

add("stack-push-during-pop-keeps-incoming-in-front", {}, function(t)
	local io = device(t)
	local path: PathCell
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		path = Compose.cell<<{ NavigationEntry }>>({ { id = "menu" } })
		local props: NavigationStackSpec = {
			path = path,
			root = {
				content = function(): Instance
					return UI.Button "HUD" { label = "Open" }
				end,
			},
			destinations = {
				menu = {
					title = "Menu",
					content = function(): Instance
						return UI.Button "Garage" {
							label = "Garage",
							onActivate = function()
								path:set({})
								task.defer(function()
									path:set({ { id = "garage" } })
								end)
							end,
						}
					end,
				} :: Destination,
				garage = {
					title = "Garage",
					content = function(): Instance
						return UI.Button "Equip" { label = "Equip" }
					end,
				} :: Destination,
			},
		}
		return UI.NavigationStack "Journey"(props)
	end, { size = Vector2.new(600, 300), frames = 90, motionLevel = "normal" })
	local journey = t.get(stage, "Journey", "Frame")
	local menu = journey:FindFirstChild("menu") :: GuiObject
	local root = journey:FindFirstChild("@root") :: GuiObject
	local samples: { number } = {}
	local flashes, detached = 0, 0
	local watch = game:GetService("RunService").PreRender:Connect(function()
		local incoming = journey:FindFirstChild("garage") :: GuiObject?
		if incoming then
			table.insert(samples, incoming.Position.X.Scale)
			if root.Visible then
				flashes += 1
			end
			if menu.Parent and math.abs(menu.Position.X.Scale + 0.3 * (1 - incoming.Position.X.Scale)) > 0.001 then
				detached += 1
			end
		end
	end)
	io.click(centre(t.get(stage, "Garage", "TextButton")))
	t.settle(120)
	watch:Disconnect()
	t.note("interrupted pop entry positions", samples)
	t.check("native activation opens Garage", #path:peek() == 1 and path:peek()[1].id == "garage")
	t.check("the incoming page starts on the trailing side", #samples > 0 and samples[1] > 0.5, samples[1])
	t.check("the outgoing page follows the incoming page", detached == 0, detached)
	t.check("the HUD does not flash beneath the incoming page", flashes == 0, flashes)
	t.check("the incoming page settles", #samples > 0 and samples[#samples] == 0)
	t.check("the departing menu is disposed", menu.Parent == nil)
	local back = backButton(t, stage)
	t.check("Garage exposes Back", back ~= nil)
	if back then
		io.click(centre(back))
		t.settle(90)
		t.check("Back restores the HUD", #path:peek() == 0 and root.Visible)
	end
end)

local function hintProbe(t: LiveTest)
	local value = {}
	value.stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		value.action = Host.InputAction "Go" {
			Type = Enum.InputActionType.Bool,
			Host.InputBinding { KeyCode = Enum.KeyCode.K, DisplayName = "K" },
			Host.InputBinding { KeyCode = Enum.KeyCode.ButtonX },
		}
		value.shifted = Host.InputAction "Shifted" {
			Type = Enum.InputActionType.Bool,
			Host.InputBinding { KeyCode = Enum.KeyCode.J, PrimaryModifier = Enum.KeyCode.LeftShift },
			Host.InputBinding { KeyCode = Enum.KeyCode.J, PrimaryModifier = Enum.KeyCode.RightShift },
		}
		local action: InputAction = value.action
		local shifted: InputAction = value.shifted
		local hint: ShortcutHintActionProps = { action = action }
		local shiftedHint: ShortcutHintActionProps = { action = shifted }
		return Host.Frame "Holder" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Host.InputContext "Hints" { value.action, value.shifted },
			UI.VStack "Column" {
				UI.ShortcutHint "Hint"(hint),
				UI.ShortcutHint "ShiftHint"(shiftedHint),
			},
		}
	end, { frames = 16 })
	return value
end

local function hintText(root: Instance?): string
	local out = {}
	if root then
		for _, node in root:GetDescendants() do
			if node:IsA("TextLabel") and node.ContentText ~= "" then
				table.insert(out, node.ContentText)
			elseif node:IsA("ImageLabel") and node.Image ~= "" then
				table.insert(out, "image")
			end
		end
	end
	return table.concat(out, " ")
end

local function readHints(
	t: LiveTest,
	value: { read stage: Frame, read action: InputAction },
	where: string,
	key: string
)
	t.settle(10)
	local preferred = value.action.PreferredBinding
	t.note(`{where} preferred`, preferred and preferred.KeyCode)
	t.check(
		`{where}: the preferred binding is {key}`,
		preferred ~= nil and preferred.KeyCode.Name == key,
		preferred and preferred.KeyCode
	)
	local hint = t.find(value.stage, "Hint")
	t.note(`{where} hint`, hintText(hint))
	t.check(
		`{where}: the hint draws the preferred binding`,
		hint ~= nil and hint:FindFirstChild("PreferredBinding", true) ~= nil
	)
end

add("hint-follows-keyboard", {}, function(t)
	local io = device(t)
	local value = hintProbe(t)
	io.key(Enum.KeyCode.LeftShift)
	readHints(t, value, "keyboard and mouse", "K")
	local shifted = value.shifted.PreferredBinding
	t.check(
		"a shifted chord's preferred binding is one of its Shift siblings",
		shifted ~= nil
			and shifted.KeyCode == Enum.KeyCode.J
			and (
				shifted.PrimaryModifier == Enum.KeyCode.LeftShift
				or shifted.PrimaryModifier == Enum.KeyCode.RightShift
			),
		shifted and shifted.PrimaryModifier
	)
	local shiftHint = t.find(value.stage, "ShiftHint")
	t.note("shift hint", hintText(shiftHint))
	t.check(
		"the shifted hint names Shift",
		string.find(hintText(shiftHint), "Shift", 1, true) ~= nil,
		hintText(shiftHint)
	)
end)

add("pad-hint-follows-gamepad", {}, function(t)
	local io = device(t)
	local value = hintProbe(t)
	io.warm()
	readHints(t, value, "gamepad", "ButtonX")
end)

add(
	"touch-hint-with-no-touch-binding",
	{},
	onPhone(function(t: LiveTest)
		local value = hintProbe(t)
		t.settle(10)
		local preferred = value.action.PreferredBinding
		t.note("touch preferred", preferred and preferred.KeyCode)
		local hint = t.find(value.stage, "Hint")
		t.check("the hint stays drawable on a phone", hint ~= nil)
		t.note("touch hint", hintText(hint))
	end)
)

return { cases = cases }
