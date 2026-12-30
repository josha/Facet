--!strict
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local LogService = game:GetService("LogService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local storage = game:GetService("ReplicatedStorage")
local loadFacet: (Instance) -> FacetModule = require
local loadCases: (Instance) -> { Case } = require
local ATTACHMENTS = (require :: (ModuleScript) -> typeof(require("@repo/tools/studio/live/attachment_limits")))(
	script:WaitForChild("attachment_limits") :: ModuleScript
)
local LiveEnvironment = require(game:GetService("ReplicatedStorage").FacetLive.parts.live_environment)
local LiveInput = require(game:GetService("ReplicatedStorage").FacetLive.parts.live_input)
local LiveCase = require(game:GetService("ReplicatedStorage").FacetLive.parts.live_case)
type FacetModule = typeof(require("@repo/tools/typecheck/aliases").FacetModule)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type Record = typeof(require("@repo/tools/typecheck/live").Record)
type Test = typeof(require("@repo/tools/typecheck/live").Test)
type ThemeEntry = typeof(require("@repo/tools/typecheck/live").ThemeEntry)
type VerifyContext = typeof(require("@repo/tools/typecheck/live").VerifyContext)
type VerifyReport = typeof(require("@repo/tools/typecheck/live").VerifyReport)
type ReportOptions = LiveEnvironment.ReportOptions

local virtualInput = LiveEnvironment.virtualInput
local Verify = LiveEnvironment.Verify
local VerifyRoblox = LiveEnvironment.VerifyRoblox
local traceback = LiveEnvironment.traceback
local themeModules = LiveEnvironment.themeModules
local environment = LiveEnvironment.environment
local click = LiveInput.click
local press = LiveInput.press
local invoke = LiveInput.invoke
local baselineDevice = LiveCase.baselineDevice
local buildCase = LiveCase.buildCase

local live = { caseSelection = true }

local function newCase(Facet: FacetModule, themes: { ThemeEntry }, record: Record, context: VerifyContext?): Test
	return buildCase(Facet, themes, record, context, {
		get = function()
			return shared.FacetLiveHold
		end,
		set = function(hold)
			shared.FacetLiveHold = hold
		end,
	})
end

live.context = newCase
live.click = click

function live.press(names: { string }, frames: number?): string
	return press(names, frames, shared.FacetLiveSession)
end
live.invoke = invoke
live.themes = themeModules

function live.cases(suite: string): { Case }
	local module = script:WaitForChild("suites"):FindFirstChild(suite)
	assert(module and module:IsA("ModuleScript"), "unknown live suite " .. suite)
	return loadCases(module)
end

local function reportEnvironment(suite: string): { [string]: string }
	local values: unknown = environment()
	assert(type(values) == "table")
	local fields: { [string]: string } = { suite = suite }
	for key, value in values do
		fields[tostring(key)] = if type(value) == "table" then HttpService:JSONEncode(value) else tostring(value)
	end
	return fields
end

local function baseline()
	local input = game:GetService("UserInputService")
	assert(
		not input.VREnabled,
		"Studio started play in VR, which disables GUI selection; set the Device Simulator to a non-VR device before the run"
	)
	if baselineDevice.current == "keep" then
		return
	end
	local simulated = false
	pcall(function()
		local simulator = game:GetService("StudioDeviceSimulatorService")
		if baselineDevice.current == "none" then
			simulator:StopSimulationAsync()
		else
			simulator:SetDeviceAsync(baselineDevice.current)
			simulated = true
		end
	end)
	local viewport, topbar, inset, steady =
		workspace.CurrentCamera.ViewportSize, GuiService.TopbarInset, GuiService:GetGuiInset(), 0
	for frame = 1, 240 do
		RunService.RenderStepped:Wait()
		local now = workspace.CurrentCamera.ViewportSize
		local band, origin = GuiService.TopbarInset, GuiService:GetGuiInset()
		local registered, enabled = pcall(function(): boolean
			return game:GetService("StarterGui"):GetCore("TopbarEnabled")
		end)
		local coreReady = simulated or registered and (enabled == false or band.Min.X > 0 and band.Width > 0)
		steady = if coreReady and now == viewport and band == topbar and origin == inset then steady + 1 else 0
		viewport, topbar, inset = now, band, origin
		if not simulated and input.PreferredInput ~= Enum.PreferredInput.KeyboardAndMouse and frame % 10 == 1 then
			steady = 0
			pcall(function()
				local virtual = virtualInput()
				virtual:SendMousePosition(Vector2.new(4 + frame % 7, 4))
			end)
		end
		if steady >= 30 then
			break
		end
	end
	assert(steady >= 30, "native viewport and CoreGui insets did not settle before the live case")
end
local active: VerifyContext? = nil

local function attachNotes(context: VerifyContext, record: Record)
	if next(record.notes) ~= nil then
		context:attach("notes.json", "application/json", HttpService:JSONEncode(record.notes))
	end
end

local GAMEPAD_SUITES: { [string]: boolean } =
	{ focus_opened = true, focus_probe = true, focus_walk = true, gamepad_walk = true }

local GAMEPAD_CASES: { [string]: boolean } = {
	["needs_live_c/card-rail-distant-and-shelves"] = true,
	["needs_live_c/gallery-previews-keep-page-and-pad-routes"] = true,
	["needs_live_c/playlist-pad-reorder-and-tray-walk"] = true,
	["needs_live_c/radial-retiring-branch-refuses-selection"] = true,
	["ports_pickers/picker-menu-scroll-live"] = true,
}

local function inputCapability(): string
	local input = game:GetService("UserInputService")
	return if baselineDevice.current ~= "none" and input.GamepadEnabled then "input-gamepad" else "input-pointer"
end

local function inputRequirement(suite: string, case: Case): string
	local input = case.input
		or (
			if GAMEPAD_SUITES[suite]
					or GAMEPAD_CASES[`{suite}/{case.id}`]
					or string.sub(case.id, 1, 4) == "pad-"
				then "gamepad"
				else "pointer"
		)
	return "input-" .. input
end

function live.report(suite: string, options: ReportOptions?): VerifyReport
	local config: ReportOptions = options or {}
	local runId, progressToken = config.runId, config.progressToken
	local Facet = loadFacet(storage:WaitForChild("Facet"))
	local themes = themeModules(Facet)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local hidden: { ScreenGui } = {}
	local harness =
		Verify.createHarness({ now = os.clock, source = suite, prefixIds = false, attachments = ATTACHMENTS })
	baselineDevice.current = config.device or "none"
	baseline()
	harness:afterEach(function()
		for _, gui in hidden do
			gui.Enabled = true
		end
		table.clear(hidden)
	end)
	local keepGallery = if config.keepGallery ~= nil then config.keepGallery else suite ~= "layout_geometry"
	local capabilities = { "roblox-client", inputCapability() }
	local records = {}
	local selected = {}
	for _, case in live.cases(suite) do
		local run = case.run
		if not run then
			continue
		end
		if not config.only or string.find(case.id, config.only, 1, true) then
			table.insert(selected, case.id)
		end
		local requirements = { "roblox-client", inputRequirement(suite, case) }
		for _, requirement in case.requires or {} do
			table.insert(requirements, requirement)
		end
		harness:case(case.id, {
			id = case.id,
			requires = requirements,
			run = function(context: VerifyContext)
				local caseKeepGallery = if case.keepGallery == nil then keepGallery else case.keepGallery
				for _, gui in playerGui:GetChildren() do
					if
						gui:IsA("ScreenGui")
						and gui.Enabled
						and (
							(
								string.sub(gui.Name, 1, 12) == "FacetGallery"
								and not (if case.probe then false else caseKeepGallery)
							) or (string.sub(gui.Name, 1, 9) == "Facet_Lab" and suite ~= "lab")
						)
					then
						gui.Enabled = false
						table.insert(hidden, gui)
					end
				end
				local record: Record = { id = case.id, contracts = case.contracts or {}, checks = {}, notes = {} }
				table.insert(records, record)
				local t = newCase(Facet, themes, record, context)
				active = context
				context:defer(function()
					active = nil
					if not record.held then
						t.cleanup()
					end
				end)
				baseline()
				local ran, problem = xpcall(function(): boolean
					context:step(case.id, function()
						run(t)
					end)
					return true
				end, traceback)
				attachNotes(context, record)
				if not ran then
					error(problem, 0)
				end
				if case.probe then
					context:expect(next(record.notes) ~= nil):toBe(true)
				else
					context:expect(#record.checks):toBeGreaterThan(0)
				end
			end,
		})
	end
	assert(#selected > 0, "no live cases matched the selection")
	local report = harness:run({
		executor = "roblox-studio",
		environment = reportEnvironment(suite),
		capabilities = capabilities,
		selection = { ids = config.ids or selected },
		progress = if runId and progressToken
			then VerifyRoblox.progressChannel.publisher(runId, progressToken, function(message, context)
				LogService:GetLogger(VerifyRoblox.progressChannel.LOGGER)
					:Info(message, context :: { [string]: unknown })
			end)
			else nil,
	})
	return report
end

function live.begin(suite: string, id: string, config: { device: string? }?): string
	live.release()
	baselineDevice.current = if config then config.device or "none" else baselineDevice.current
	local Facet = loadFacet(storage:WaitForChild("Facet"))
	local found: Case?
	for _, case in live.cases(suite) do
		if case.id == id then
			found = case
		end
	end
	local setup = if found then found.setup else nil
	assert(found and setup, "no interactive case " .. id)
	local chosen: Case = found
	local record: Record = { id = chosen.id, contracts = chosen.contracts or {}, checks = {}, notes = {}, steps = {} }
	local t = newCase(Facet, themeModules(Facet), record)
	do
		local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		local hidden = {}
		for _, gui in playerGui:GetChildren() do
			if
				gui:IsA("ScreenGui")
				and gui.Enabled
				and (
					(string.sub(gui.Name, 1, 12) == "FacetGallery" and not chosen.keepGallery)
					or string.sub(gui.Name, 1, 9) == "Facet_Lab"
				)
			then
				gui.Enabled = false
				table.insert(hidden, gui)
			end
		end
		t.cleanup = (function(inner: () -> ())
			return function()
				local ok, problem = pcall(inner)
				for _, gui in hidden do
					gui.Enabled = true
				end
				table.clear(hidden)
				if not ok then
					error(problem, 0)
				end
			end
		end)(t.cleanup)
	end
	local ready = false
	local value
	local harness = Verify.createHarness({ source = suite, now = os.clock, prefixIds = false })
	harness:case(id, {
		id = id,
		run = function(context: VerifyContext)
			context:defer(function()
				if not ready then
					t.cleanup()
				end
			end)
			value = setup(t)
			shared.FacetLiveHold = { cleanup = t.cleanup, value = value }
			shared.FacetLiveSession = { suite = suite, case = chosen, record = record, t = t, value = value }
			ready = true
		end,
	})
	local report = harness:run({
		executor = "roblox-studio",
		environment = reportEnvironment(suite),
		capabilities = { "roblox-client" },
	})
	assert(report.passed == 1, Verify.format(report))
	return Verify.format(report)
end

function live.step(name: string): string
	local session = assert(shared.FacetLiveSession, "call live.begin first")
	local before = #session.record.checks
	table.insert(session.record.steps, name)
	local ok, problem = xpcall(session.case.steps[name], traceback, session.t, session.value)
	if not ok then
		session.t.check(name .. " ran", false, tostring(problem))
	end
	local lines = {}
	for index = before + 1, #session.record.checks do
		local check = session.record.checks[index]
		table.insert(lines, `{if check.ok then "ok  " else "FAIL"} {check.name} {HttpService:JSONEncode(check.detail)}`)
	end
	return table.concat(lines, "\n")
end

function live.finish(): string
	local session = assert(shared.FacetLiveSession, "call live.begin first")
	shared.FacetLiveSession = nil
	local record: Record = session.record
	local harness = Verify.createHarness({
		now = os.clock,
		source = session.suite,
		prefixIds = false,
		attachments = ATTACHMENTS,
	})
	harness:case(record.id, {
		id = record.id,
		run = function(context: VerifyContext)
			context:defer(live.release)
			attachNotes(context, record)
			context:expect(#record.checks):toBeGreaterThan(0)
			for _, check in record.checks do
				pcall(function()
					context:step(check.name, function()
						context:expect(check.ok):toBeTrueWith(HttpService:JSONEncode(check.detail))
					end)
				end)
			end
		end,
	})
	local report = harness:run({
		executor = "roblox-studio",
		environment = reportEnvironment(session.suite),
		capabilities = { "roblox-client" },
	})
	return HttpService:JSONEncode(Verify.decode(report))
end

function live.release()
	local hold = shared.FacetLiveHold
	shared.FacetLiveHold = nil
	if hold then
		hold.cleanup()
	end
end

function live.save(name: string, json: string, dir: string?): number
	assert(active, "live.save needs a running case")
	active:attach(`{dir or "live"}/{name}.json`, "application/json", json)
	return #json
end

function live.case(source: string, id: string, body: () -> ()): string
	local harness =
		Verify.createHarness({ now = os.clock, source = source, prefixIds = false, attachments = ATTACHMENTS })
	harness:case(id, {
		id = id,
		run = function(context: VerifyContext)
			active = context
			context:defer(function()
				active = nil
			end)
			body()
		end,
	})
	local report = harness:run({
		executor = "roblox-studio",
		environment = reportEnvironment(source),
		capabilities = { "roblox-client" },
	})
	return HttpService:JSONEncode(Verify.decode(report))
end

local function collect(...: unknown): { [number]: unknown, n: number }
	return table.pack(...)
end

function live.signal(name: string, body: () -> ...unknown): ...unknown
	local context = assert(active, "live.signal needs a running case")
	local results: { [number]: unknown, n: number }
	context:step(name, function()
		results = collect(body())
	end)
	return table.unpack(results, 1, results.n)
end

return live
