--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local storage = game:GetService("ReplicatedStorage")
type LiveEnvironment = typeof(require("@repo/tools/typecheck/live").MountEnvironment)
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local add = Kit.add(cases)

type Built = (() -> unknown) | { screen: () -> unknown }

local function mountModule(
	t: LiveTest,
	kind: string,
	name: string,
	size: Vector2,
	theme: LiveTheme?
): (Frame?, string?, FacetControls?)
	local controls: FacetControls?
	local function build(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule, env: LiveEnvironment)
		controls = UI
		local context = t.context(UI, Host, Compose, env)
		if name == "outpost_terminal" then
			context.outpostRemote = {
				FireServer = function() end,
				OnClientEvent = Instance.new("BindableEvent").Event,
			} :: never
		end
		if context.reducedMotion == nil then
			context.reducedMotion = Compose.cell(true)
		end
		local module = assert(context.load)(kind, name)
		local result = module.build(context)
		if type(result) == "function" then
			return result()
		end
		return result.screen()
	end
	local ok, stage = pcall(function()
		return t.mount(build, { size = size, theme = theme, frames = 16 })
	end)
	if not ok then
		return nil, tostring(stage), nil
	end
	return stage, nil, controls
end

local FIT_SIZES = {
	Vector2.new(390, 844),
	Vector2.new(844, 390),
	Vector2.new(1280, 720),
	Vector2.new(1920, 1080),
}

local EXAMPLES = {
	"01_temperature_converter",
	"02_playlist_table",
	"03_settings_sync",
	"04_confirm_dialog",
	"05_word_game",
	"06_tile_game",
	"07_match3",
}

local OFF_SCREEN_BY_DESIGN = {
	world_markers = true,
	hud = true,
	outpost_terminal = true,
}

local function fitRun(t: LiveTest, kind: string, name: string, size: Vector2, theme: LiveTheme, label: string)
	local where = `{label} {kind}/{name} {size.X}x{size.Y}`
	local errors: { [string]: number } = {}
	local messages = game:GetService("LogService").MessageOut:Connect(function(message: string, level: Enum.MessageType)
		if level == Enum.MessageType.MessageError then
			errors[message] = (errors[message] or 0) + 1
		end
	end)
	local stage, problem, controls = mountModule(t, kind, name, size, theme)
	t.check(where .. " mounts", stage ~= nil, problem and string.sub(problem, 1, 300))
	if not stage then
		t.cleanup()
		messages:Disconnect()
		return
	end
	t.settle(10)
	local found = t.offenders(stage, stage)
	if #found.lateral + #found.clipped > 0 then
		t.settle(30)
		found = t.offenders(stage, stage)
	end
	if controls and #found.clipped > 0 then
		for _, node in stage:GetDescendants() do
			if not (node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox")) then
				continue
			end
			local suspected = false
			for _, clip in found.clipped do
				if node.Name == clip[1] and node.ContentText == clip[2] then
					suspected = true
					break
				end
			end
			if suspected then
				local positions: { [ScrollingFrame]: Vector2 } = {}
				local parent = node.Parent
				while parent do
					if parent:IsA("ScrollingFrame") then
						positions[parent] = parent.CanvasPosition
					end
					parent = parent.Parent
				end
				controls.scrollToVisible(node, nil, { animated = false })
				t.settle(12)
				for frame, position in positions do
					frame.CanvasPosition = position
				end
				t.settle(2)
			end
		end
		found = t.offenders(stage, stage)
	end
	local zero: { string } = {}
	for _, node in stage:GetDescendants() do
		if
			node:IsA("GuiButton")
			and t.visible(node)
			and t.as(node, "TextButton").Active
			and t.as(node, "TextButton").Selectable
		then
			if t.as(node, "TextButton").AbsoluteSize.X < 1 or t.as(node, "TextButton").AbsoluteSize.Y < 1 then
				local positions: { [ScrollingFrame]: Vector2 } = {}
				local parent = node.Parent
				while parent do
					if parent:IsA("ScrollingFrame") then
						positions[parent] = parent.CanvasPosition
					end
					parent = parent.Parent
				end
				if controls then
					controls.scrollToVisible(node, nil, { animated = false })
					t.settle(12)
				end
				if t.as(node, "GuiBase2d").AbsoluteSize.X < 1 or t.as(node, "GuiBase2d").AbsoluteSize.Y < 1 then
					zero[#zero + 1] = node:GetFullName()
				end
				for frame, position in positions do
					frame.CanvasPosition = position
				end
				t.settle(2)
			end
		end
	end
	if not OFF_SCREEN_BY_DESIGN[name] then
		t.check(where .. " nothing crosses a lateral edge", #found.lateral == 0, found.lateral)
	else
		t.note(where .. " lateral", #found.lateral)
	end
	t.check(where .. " no undisclosed text clip", #found.clipped == 0, found.clipped)
	t.check(where .. " no visible selectable control has a zero rectangle", #zero == 0, zero)
	t.cleanup()
	t.settle(2)
	messages:Disconnect()
	t.check(where .. " has no native errors", next(errors) == nil, errors)
end

add("every-scenario-and-example-fits", {}, function(t)
	local registry = (require :: (Instance) -> { order: { string } })(storage:WaitForChild("FacetScenarios"))
	local neutral = t.themes[1]
	for _, size in FIT_SIZES do
		for _, name in registry.order do
			fitRun(t, "scenario", name, size, neutral.package, neutral.name)
		end
		for _, name in EXAMPLES do
			fitRun(t, "example", name, size, neutral.package, neutral.name)
		end
	end
	for index = 2, #t.themes do
		local theme = t.themes[index]
		for _, name in registry.order do
			fitRun(t, "scenario", name, Vector2.new(1280, 720), theme.package, theme.name)
		end
		for _, name in EXAMPLES do
			fitRun(t, "example", name, Vector2.new(1280, 720), theme.package, theme.name)
		end
	end
	t.note("preferred text size", t.environment.preferredTextSize)
end)

add("native-identity-adaptive-layout", { "UI.Picker", "UI.AvatarGroup" }, function(t)
	local registry = (require :: (Instance) -> { order: { string } })(storage:WaitForChild("FacetScenarios"))
	local neutral = t.themes[1]
	for _, name in registry.order do
		fitRun(t, "scenario", name, Vector2.new(390, 844), neutral.package, neutral.name)
		if name == "identity" then
			break
		end
	end
end)

return { cases = cases }
