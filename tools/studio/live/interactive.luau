--!strict
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local Verify: typeof(require("@verify/src/core")) =
	require(game.ReplicatedStorage:WaitForChild("FacetVerify"):WaitForChild("core"))
local DriverKit = require(game:GetService("ReplicatedStorage").FacetLive.parts.driver_kit)
local collectionDrivers = require(game:GetService("ReplicatedStorage").FacetLive.parts.drivers_collections)
local controlDrivers = require(game:GetService("ReplicatedStorage").FacetLive.parts.drivers_controls)
local transferDrivers = require(game:GetService("ReplicatedStorage").FacetLive.parts.drivers_transfers)

type LiveModule = typeof(require("@repo/tools/studio/live"))
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type VerifyReport = typeof(require("@repo/tools/typecheck/live").VerifyReport)
type PointerHost = DriverKit.PointerHost
type Pointer = DriverKit.Pointer
type Drivers = DriverKit.Drivers
type Options = DriverKit.Options
type Session = { t: LiveTest, value: never }
type Registry = {
	drivers: Drivers,
	requirements: { [string]: string },
	pointer: (PointerHost) -> Pointer,
}

local settle = DriverKit.settle
local gui = DriverKit.gui
local centre = DriverKit.centre
local pointer = DriverKit.pointer

return function(live: LiveModule, suite: string, options: Options): VerifyReport | Registry
	local automaticReport: VerifyReport? = nil
	if options.complete and suite ~= "haptics_pair" then
		local ids = {}
		local hasInteractive = false
		for _, case in live.cases(suite) do
			if case.run then
				table.insert(ids, case.id)
			end
			hasInteractive = hasInteractive or case.setup ~= nil
		end
		if #ids > 0 then
			local selected = table.clone(options)
			selected.ids = ids
			automaticReport = Verify.decode(live.report(suite, selected))
		end
		if not hasInteractive then
			return assert(automaticReport, "the live suite registers no cases")
		end
	end
	if not options.registerOnly and suite ~= "haptics_pair" then
		local interactive = false
		for _, case in live.cases(suite) do
			if case.setup and (not options.only or string.find(case.id, options.only, 1, true)) then
				interactive = true
				break
			end
		end
		if not interactive then
			return live.report(suite, options)
		end
	end
	if not options.registerOnly and options.device ~= "keep" then
		local simulator = game:GetService("StudioDeviceSimulatorService")
		if options.device == nil or options.device == "none" then
			simulator:StopSimulationAsync()
		else
			simulator:SetDeviceAsync(options.device)
		end
		settle(60)
	end
	local keyboardInput = UserInputService.KeyboardEnabled
		and UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad
	local driverSession: DriverKit.Session = {
		live = live,
		options = options,
		keyboardInput = keyboardInput,
		press = function(t: LiveTest, names: { string }, frames: number?)
			DriverKit.press(live, t, names, frames)
		end,
		notes = function()
			return shared.FacetLiveSession.record.notes
		end,
		points = function()
			return shared.FacetLiveSession.record.notes.points
		end,
	}
	local drivers: Drivers = {}
	local groups: { (DriverKit.Session) -> Drivers } = { collectionDrivers, controlDrivers, transferDrivers }
	for _, build in groups do
		for id, driver in build(driverSession) do
			drivers[id] = driver
		end
	end
	local gamepad: { [string]: boolean } = {
		["color-grid-wraps-two-dimensions"] = true,
		["dialog-body-pad-scrolls-then-moves"] = true,
		["menu-real-pad-opens-and-closes"] = true,
		["popover-real-pad-and-trigger-click"] = true,
		["dialog-short-room-pad-walk"] = true,
		["sheet-short-room-pad-walk"] = true,
		["dtp-ten-foot-pad-open-and-back"] = true,
		["color-ten-foot-pad-open-and-back"] = true,
		["color-ten-foot-center"] = true,
		["card-keys-enter-and-stay-inside"] = true,
		["shuffle-gamepad"] = true,
		["board-command-gamepad"] = true,
		["reward-gamepad"] = true,
		["keyboard-gamepad-place-and-cancel"] = true,
		["zoom-gamepad"] = true,
		["travel-gamepad"] = true,
		["vote-pad-reaches-and-proposes"] = true,
		["radial-list-scrolls-selection-into-view"] = true,
		["category-strip-dpad-keeps-page"] = true,
		["grabber-activation-cycles-detents"] = true,
		["list-keyboard-and-dpad"] = true,
		["scroll-into-view-by-gamepad"] = true,
		["sidebar-dpad-to-collections"] = true,
		["power-off-traversal"] = true,
		["sheet-traps-and-orders-selection"] = true,
		["alert-selection-stays-inside"] = true,
		["confirm-dialog-left-right"] = true,
	}
	local requirements: { [string]: string } = {
		["board-typing-advances-native-selection"] = "input-keyboard",
		["fields-visible-lines"] = "input-keyboard",
		["number-step-buttons"] = "input-keyboard",
		["slider-landing-live"] = "input-keyboard",
		["files-linked-input"] = "input-keyboard",
		["files-nested-touch-handoff"] = "input-native-touch",
		["dtp-native-navigation"] = "input-keyboard",
		["dtp-menu-centred"] = "input-keyboard",
		["chip-edit-live"] = "input-keyboard",
		["pagination-neighbours-arrive-and-land"] = "input-keyboard",
		["menu-lands-on-selected-and-walks-bounded"] = "input-keyboard",
		["choices-vote-row-inside-the-page"] = "input-keyboard",
		["collection-immediate-touch-transfer"] = "input-native-touch",
		["tray-grows-with-text-size"] = "input-native-settings",
		["text-edit-carries-gamepad-connect"] = "input-native-controller-connect",
		["radial-hot-switch-keeps-open"] = "input-native-controller-connect",
		["input-fact-follows-device"] = "input-native-controller-connect",
	}
	local keyboardCases: { string } = {
		"board-typing-pointer-and-text-entry",
		"return-and-space-activate-once",
		"shift-return-opens-row-menu",
		"tray-keys-and-hover",
		"header-sort-keys",
		"left-reaches-this-rows-minus",
		"collapsed-column-leaves-the-ring",
		"return-toggles-multi-selection",
		"horizontal-list-keys",
		"chrome-strips-dpad",
		"form-controls-reach-by-arrows",
		"slider-between-controls-by-arrows",
		"hud-dpad-reaches-actions-390",
		"hud-dpad-reaches-actions-1920",
		"recipe-rail-tab-scrolls-tail",
		"showcase-rail-tail-inside-clips",
		"inner-tabs-widen-to-engine-words",
	}
	for _, id in keyboardCases do
		requirements[id] = "input-keyboard"
	end
	requirements["touch-drag-scrolls-reorderable-list"] = "input-native-touch"
	requirements["mail-swipe-and-tap"] = "input-native-touch"
	requirements["slider-rotation-live"] = "input-mouse"
	requirements["zoom-pointer"] = "input-mouse"
	requirements["zoom-collection-capture-camera"] = "input-mouse"
	for id in gamepad do
		requirements[id] = "input-gamepad"
	end
	if options.registerOnly then
		return { drivers = drivers, requirements = requirements, pointer = pointer }
	end
	local capabilities = { "roblox-client", "input-pointer" }
	if UserInputService.MouseEnabled then
		table.insert(capabilities, "input-mouse")
	end
	if type(options.changeNativeTextSize) == "function" then
		table.insert(capabilities, "input-native-settings")
	end
	if type(options.connectGamepad) == "function" and type(options.disconnectGamepad) == "function" then
		table.insert(capabilities, "input-native-controller-connect")
	end
	if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
		table.insert(capabilities, "input-native-touch")
	end
	if keyboardInput then
		table.insert(capabilities, "input-keyboard")
	end
	if options.device == "keep" and UserInputService.GamepadEnabled then
		table.insert(capabilities, "input-gamepad")
	end
	local reports = {}
	if automaticReport then
		table.insert(reports, automaticReport)
	end
	if suite == "haptics_pair" then
		live.release()
		table.insert(reports, Verify.decode(live.report("haptics_setup", { device = options.device or "none" })))
		local fixture =
			assert(Players.LocalPlayer.PlayerGui:FindFirstChild("FacetLive"), "haptics fixture did not mount")
		local io = pointer({ note = function(_name: string, _value: unknown) end })
		for _, name in { "Press", "Release", "Selection", "Custom" } do
			local button = gui(fixture:FindFirstChild(name, true))
			local parent = button.Parent
			while parent do
				if parent:IsA("ScrollingFrame") then
					local below = button.AbsolutePosition.Y
						+ button.AbsoluteSize.Y
						- parent.AbsolutePosition.Y
						- parent.AbsoluteWindowSize.Y
					if below > 0 then
						parent.CanvasPosition += Vector2.new(0, below)
					end
				end
				parent = parent.Parent
			end
			settle(12)
			io.click(centre(button))
		end
		table.insert(reports, Verify.decode(live.report("haptics_verify", { device = "keep" })))
		live.release()
		return Verify.merge(reports, "roblox-studio", { suite = suite, inputMode = "continuous-native" })
	end
	local unavailable = Verify.createHarness({ source = suite, now = os.clock, prefixIds = false })
	local selected = 0
	for _, case in live.cases(suite) do
		if not case.setup or (options.only and not string.find(case.id, options.only, 1, true)) then
			continue
		end
		selected += 1
		local caseId: string = case.id
		local required = requirements[caseId]
		if required and not table.find(capabilities, required) then
			unavailable:case(caseId, {
				id = caseId,
				requires = { required },
				run = function()
					error("missing input capability", 0)
				end,
			})
			continue
		end
		local touch = case.id == "touch-drag-scrolls-reorderable-list"
			or case.id == "mail-swipe-and-tap"
			or case.id == "collection-immediate-touch-transfer"
			or case.id == "files-nested-touch-handoff"
		if options.device ~= "keep" then
			local simulator = game:GetService("StudioDeviceSimulatorService")
			if touch then
				simulator:SetDeviceAsync("iphone_14")
				simulator:SetOrientationAsync(Enum.ScreenOrientation.Portrait)
			elseif options.device == nil or options.device == "none" then
				simulator:StopSimulationAsync()
			else
				simulator:SetDeviceAsync(options.device)
			end
			settle(60)
		end
		if case.id == "power-off-traversal" and not table.find(capabilities, "input-keyboard") then
			unavailable:case("power-off-traversal-tab", {
				id = "power-off-traversal-tab",
				requires = { "input-keyboard" },
				run = function()
					error("Controller Emulator consumes Tab; run the keyboard phase outside console emulation", 0)
				end,
			})
		end
		if required == "input-keyboard" then
			live.press({ "LeftShift" })
		end
		local began, problem = pcall(live.begin, suite, case.id, options)
		if not began then
			table.insert(
				reports,
				Verify.decode(HttpService:JSONDecode(live.case(suite, case.id, function()
					error(problem, 0)
				end)))
			)
			continue
		end
		local session: Session = shared.FacetLiveSession
		local cleanInput: (() -> ())? = nil
		local ran, errorMessage = xpcall(function(): boolean
			local driver = assert(drivers[case.id], "no native input driver for " .. case.id)
			local io = pointer(session.t)
			cleanInput = io.cleanup
			driver(session.t, session.value, io)
			return true
		end, function(problem: unknown): string
			return debug.traceback(tostring(problem), 2)
		end)
		if cleanInput then
			local released, releaseError = pcall(function(): unknown
				assert(cleanInput)()
				return nil
			end)
			session.t.check("native input released after driver", released, releaseError)
		end
		if not ran then
			session.t.check("native input driver completed", false, errorMessage)
		end
		table.insert(reports, Verify.decode(HttpService:JSONDecode(live.finish())))
	end
	if selected == 0 then
		return Verify.decode(live.report(suite, options))
	end
	table.insert(
		reports,
		unavailable:run({ executor = "roblox-studio", capabilities = capabilities, environment = { suite = suite } })
	)
	return Verify.merge(
		reports,
		"roblox-studio",
		{ suite = suite, device = options.device or "none", inputMode = "interactive-native" }
	)
end
