--!strict
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type LiveModule = typeof(require("@repo/tools/studio/live"))
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local storage = game:GetService("ReplicatedStorage")
local loadFocus: (Instance) -> typeof(require("@repo/tools/studio/live/focus")) = require
local loadScreen: (Instance) -> typeof(require("@repo/examples/gallery/client/screen")) = require
type PageReport = { current: string?, demo: { active: string? }? }
type PageIdentity = (PageReport) -> string
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local pageIdentity = (require :: (ModuleScript) -> PageIdentity)(storage.FacetLive.focus_page :: ModuleScript)

type Case = typeof(require("@repo/tools/typecheck/live").Case)
type Focus = typeof(require("@repo/tools/studio/live/focus"))
local focusModule: Focus, focusRoot: Instance
type Atlas = typeof(focusModule.atlas(focusRoot, "", {}, {}))
type Moves = index<index<Atlas, "moves">, string>
type Offsets = index<index<Atlas, "offsets">, string>
type Scenes = index<index<Atlas, "scenes">, string>
type Fixture =
	{ read groups: { read [number]: { read id: string, read tabs: { read [number]: { read id: string } } } }? }
local loadFixture: (Instance) -> Fixture = require
local cases: { Case } = {}

local function api(command: string, argument: unknown): PageReport
	local live = (require :: (Instance) -> { invoke: (Instance, string, unknown?) -> PageReport })(
		game:GetService("ReplicatedStorage"):WaitForChild("FacetLive")
	)
	return live.invoke(assert(workspace:WaitForChild("FacetShowcaseAPI")), command, argument)
end

local function pages(): { { id: string, tab: string? } }
	local screen = loadScreen(storage:WaitForChild("Gallery"):WaitForChild("screen"))
	local scenarios = storage:WaitForChild("FacetScenarios")
	local out: { { id: string, tab: string? } } = {}
	local listed = screen.list()
	local added = workspace:GetAttribute("Facet_Demos")
	if type(added) == "string" then
		for _, demo in HttpService:JSONDecode(added) do
			table.insert(listed, demo)
		end
	end
	for _, entry in listed do
		local module = if entry.kind == "fixture" then scenarios:FindFirstChild(entry.module) else nil
		local fixture = if module then loadFixture(module) else nil
		if fixture and fixture.groups then
			for _, group in fixture.groups do
				for _, tab in group.tabs do
					table.insert(out, { id = entry.id, tab = `{group.id}/{tab.id}` })
				end
			end
		else
			table.insert(out, { id = entry.id })
		end
	end
	return out
end

local restCase: Case = {
	id = "focus-rest-tracks-targets-while-activity-runs",
	contracts = {},
	input = "pointer",
	run = function(t: LiveTest)
		local focus = (require :: (ModuleScript) -> typeof(require("../focus")))(storage.FacetLive.focus)
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame {
				Size = UDim2.fromScale(1, 1),
				UI.ProgressView "Activity" { Size = UDim2.fromOffset(280, 6) },
				UI.Button "Target" {
					label = "Continue",
					Position = UDim2.fromOffset(0, 60),
					Size = UDim2.fromOffset(160, 44),
				},
			}
		end, { motionLevel = "normal" })
		local fill: GuiObject = t.get(stage, "Fill1", "GuiObject")
		assert(fill)
		local previous, moving = fill.AbsolutePosition, false
		local run = game:GetService("RunService")
		local activity = run.PreRender:Connect(function()
			local now = fill.AbsolutePosition
			moving = moving or now ~= previous
			previous = now
		end)
		local settled, detail = pcall(focus.settle, stage)
		activity:Disconnect()
		local scale = Instance.new("UIScale")
		scale.Parent = assert(t.find(stage, "Target"))
		local alternate = false
		local motion = run.PreRender:Connect(function()
			alternate = not alternate
			scale.Scale = if alternate then 0.99 else 1
		end)
		local unstable = pcall(focus.settle, stage)
		motion:Disconnect()
		scale:Destroy()
		local restored, restoredDetail = pcall(focus.settle, stage)
		t.check("activity art is moving during the focus rest check", moving)
		t.check("stable focus geometry settles while activity art moves", settled, detail)
		t.check("a moving focus target still fails the rest check", not unstable)
		t.check("the restored target settles again", restored, restoredDetail)
		t.cleanup()
	end,
}
table.insert(cases, restCase)

type WalkOptions = {
	read device: string?,
	read resumePaths: { string }?,
	read up: number?,
	read keys: boolean?,
	read stick: boolean?,
	read only: string?,
	read pages: { string }?,
	read start: number?,
}
local selection: WalkOptions = shared.FacetFocusWalk or {}
for index, page in pages() do
	local name = if page.tab then `{page.id}/{page.tab}` else page.id
	if
		(selection.only and not string.find(name, selection.only, 1, true))
		or (selection.pages and not table.find(selection.pages, name))
		or index < (selection.start or 1)
	then
		continue
	end
	local families: { string } = if selection.keys
		then { "keys" }
		elseif selection.stick == false then { "dpad" }
		else { "dpad", "stick" }
	for _, family in families do
		local case: Case = {
			id = if family == "stick" then `focus-walk/{name}/stick` else `focus-walk/{name}`,
			contracts = {},
			input = if shared.FacetFocusWalk and shared.FacetFocusWalk.keys == true then "pointer" else "gamepad",
			run = function(t: LiveTest)
				local live = (require :: (Instance) -> LiveModule)(storage.FacetLive)
				local focus: Focus = shared.FacetFocusRecorder or loadFocus(storage.FacetLive.focus)
				local layer = (Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui):WaitForChild("FacetGallery")
				local options: WalkOptions = shared.FacetFocusWalk or {}
				local prefix = if options.device then `{options.device}--` else ""
				api("device", options.device or "automatic")
				local function open()
					api("show", page.id)
					t.settle(30)
					if page.tab then
						local group = string.split(page.tab, "/")[1]
						api("tab", group)
						t.settle(10)
						api("tab", page.tab)
						t.settle(30)
					end
					focus.rest(layer)
					focus.settle(layer)
				end
				local function restore()
					game:GetService("GuiService").SelectedObject = nil
					api("show", if page.id == "hud" then "garage" else "hud")
					t.settle(10)
					open()
				end
				open()
				local identity = pageIdentity(api("report", nil))
				local function onPage(): boolean
					return pageIdentity(api("report", nil)) == identity
				end
				local lint = focus.lint(layer)
				t.check(`{name} lint`, #lint == 0, lint)
				local stops = focus.stops(layer)
				local paths = focus.paths(layer, stops)
				local atlas: Atlas = if options.resumePaths
					then shared.FacetFocusAtlas
					else focus.atlas(layer, name, stops, paths)
				if options.resumePaths then
					assert(atlas and atlas.page == name, "focus walk resume atlas does not match the page")
					focus.adopt(layer, atlas)
				end
				local file = prefix .. string.gsub(name, "[^%w%-]", "_")
				local function merge(family: string, moves: Moves, offsets: Offsets, scenes: Scenes)
					atlas.moves[family] = atlas.moves[family] or {}
					atlas.offsets[family] = atlas.offsets[family] or {}
					atlas.scenes[family] = atlas.scenes[family] or {}
					for path, row in moves do
						atlas.moves[family][path] = row
						atlas.offsets[family][path] = offsets[path]
						atlas.scenes[family][path] = scenes[path]
					end
				end
				if family == "keys" then
					merge(
						"keys",
						focus.walk(
							layer,
							stops,
							paths,
							{ "Up", "Down", "Left", "Right" },
							atlas,
							restore,
							options.resumePaths,
							onPage
						)
					)
					file ..= "--keys"
				elseif family == "dpad" then
					merge(
						"dpad",
						focus.walk(
							layer,
							stops,
							paths,
							{ "DPadDown", "DPadLeft", "DPadRight" },
							atlas,
							restore,
							options.resumePaths,
							onPage
						)
					)
					if options.up then
						local moves: { [string]: string? } = {}
						local offsets: { [string]: index<index<Offsets, string>, string> } = {}
						local scenes: { [string]: index<index<Scenes, string>, string> } = {}
						live.signal("focus-upstream", function()
							moves, offsets, scenes = focus.walkUp(layer, stops, paths, options.up, atlas, restore)
						end)
						for path, target in moves do
							atlas.moves.dpad[path] = atlas.moves.dpad[path] or {}
							atlas.moves.dpad[path].DPadUp = target
							atlas.offsets.dpad[path].DPadUp = offsets[path]
							if scenes[path] then
								atlas.scenes.dpad[path] = atlas.scenes.dpad[path] or {}
								atlas.scenes.dpad[path].DPadUp = scenes[path]
							end
						end
					end
				else
					merge(
						"stick",
						focus.walk(
							layer,
							stops,
							paths,
							{ "StickUp", "StickDown", "StickLeft", "StickRight" },
							atlas,
							restore,
							options.resumePaths,
							onPage
						)
					)
					file ..= "--stick"
				end
				live.save(file, HttpService:JSONEncode(atlas), "atlas")
				t.note(`{name} stops`, #atlas.stops)
			end,
		}
		table.insert(cases, case)
	end
end

return cases
