--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Actions = require("../tools/play/host/actions")
local QA = require("../tools/play/host/qa")
local Devices = require("../tools/play/host/devices")
local fixture = require("./play_actions_fixtures").fixture
local hostFixture = require("./play_actions_fixtures").hostFixture
return function(harness: Verify.Harness)
	harness:case("selected activation requires a native activation acknowledgment", function(t)
		local qa = hostFixture("console")
		qa.gamepadSelect = function()
			return true, "Buy"
		end
		local responses: { { activated: unknown } } = {
			{},
			{ activated = false },
			{ activated = { label = "Buy" } },
			{ activated = true },
		}
		for _, response in responses do
			qa.call = function(_self: QA.QA, command: string): unknown
				t:expect(command):toBe("activate")
				return response
			end
			t:expect((qa:gamepadActivate({ exact = "Buy" }))):toBe(response.activated == true)
		end
	end)

	for _, mode in { "mouse", "touch", "gamepad" } do
		for _, label in { "Home", "01  Overview" } do
			harness:case(
				mode .. " persistent " .. label .. " preserves root dismissal and checks actual reachability",
				function(t)
					local qa = fixture(mode, true, false, false, false)
					local template = assert(qa:first({ exact = "Quests" }))
					local open, child, covered, ambiguous = true, false, false, false
					local rootTaps, dismissTaps, hubTaps, hits, selections, coveredActivations = 0, 0, 0, 0, 0, 0
					local function find(query: QA.Query): QA.Info?
						local candidates: { string } = { label, "Shop", "×", "Back", "N / G • HUB", "Close" }
						for _, words in candidates do
							local visible = if words == "N / G • HUB"
								then not open
								elseif words == "Back" then covered and not ambiguous
								elseif words == "Close" then ambiguous
								else open
							local normalized = string.lower(words)
							local matches = if query.pattern
								then string.find(normalized, query.pattern) ~= nil
								else normalized == string.lower(query.exact or query.text or "")
							if visible and matches then
								local result = table.clone(template)
								result.label = words
								return result
							end
						end
						return nil
					end
					qa.first = function(_self: QA.QA, query: QA.Query): QA.Info?
						return find(query)
					end
					qa.reveal = function(_self: QA.QA, query: QA.Query): boolean
						return find(query) ~= nil
					end
					local function activate(query: QA.Query): (boolean, string)
						local target = find(query)
						if target == nil then
							return false, "missing"
						end
						if target.label == "Back" then
							covered = false
						elseif covered and mode ~= "gamepad" then
							return false, "control is covered"
						elseif target.label == label then
							if covered then
								coveredActivations += 1
								return true, "background gamepad activation"
							end
							rootTaps += 1
							child = false
						elseif target.label == "N / G • HUB" then
							hubTaps += 1
							open = true
						elseif target.label == "×" or target.label == "Close" then
							dismissTaps += 1
							open = false
						end
						return true, "activated"
					end
					qa.tap = function(_self: QA.QA, query: QA.Query): (boolean, string)
						return activate(query)
					end
					qa.reachable = function(_self: QA.QA, query: QA.Query): (boolean, string)
						hits += 1
						return find(query) ~= nil and not covered, "native hit result"
					end
					qa.gamepadActivate = qa.tap
					qa.gamepadSelect = function(_self: QA.QA, query: QA.Query): (boolean, string)
						selections += 1
						return find(query) ~= nil, "selection route"
					end
					qa.call = function(_self: QA.QA, _command: string, _fields: unknown?): unknown
						return { timedOut = false }
					end
					local navigation = Actions.captureRoot(qa)
					t:expect(assert(navigation.root).exact):toBe(label)
					child = true
					t:expect((Actions.returnToRoot(qa, navigation))):toBe(true)
					t:expect(child):toBe(false)
					t:expect(open):toBe(true)
					t:expect(dismissTaps):toBe(0)
					t:expect(rootTaps):toBe(1)
					local visibleFirst = qa.first
					local visibleReveal = qa.reveal
					local scrolledAway = true
					local scrolledTarget = label
					qa.first = function(self: QA.QA, query: QA.Query): QA.Info?
						if scrolledAway and query.exact == scrolledTarget then
							return nil
						end
						return visibleFirst(self, query)
					end
					qa.reveal = function(self: QA.QA, query: QA.Query): boolean
						if query.exact == scrolledTarget then
							scrolledAway = false
						end
						return visibleReveal(self, query)
					end
					t:expect((Actions.returnToRoot(qa, navigation))):toBe(true)
					t:expect(scrolledAway):toBe(false)
					t:expect(rootTaps):toBe(2)
					scrolledTarget = "Shop"
					scrolledAway = true
					t:expect((Actions.returned(qa, { exact = "Shop", role = "button" }, nil, navigation))):toBe(true)
					t:expect(scrolledAway):toBe(false)
					open = false
					t:expect((Actions.returnToRoot(qa, navigation))):toBe(true)
					t:expect(hubTaps):toBe(1)
					t:expect(rootTaps):toBe(3)
					covered = true
					t:expect((Actions.returned(qa, { exact = "Shop", role = "button" }, nil, navigation))):toBe(false)
					t:expect((Actions.returnToRoot(qa, navigation))):toBe(true)
					t:expect(rootTaps):toBe(4)
					t:expect(dismissTaps):toBe(0)
					t:expect((Actions.returned(qa, { exact = "Shop", role = "button" }, nil, navigation))):toBe(true)
					t:expect(hits > 0 and (if mode == "gamepad" then selections > 0 else selections == 0)):toBe(true)
					ambiguous = true
					local reserved = Actions.captureRoot(qa)
					covered = true
					local recovered, detail = Actions.returnToRoot(qa, reserved)
					t:expect(recovered):toBe(false)
					t:expect(string.find(detail, "ambiguous", 1, true) ~= nil):toBe(true)
					t:expect(dismissTaps):toBe(0)
					t:expect(coveredActivations):toBe(0)
				end
			)
		end
	end

	for _, mode in { "mouse", "touch", "gamepad" } do
		harness:case(mode .. " persistent navigation preserves the compact overflow return path", function(t)
			local qa = fixture(mode, false, true, false, false)
			qa.reachable = function(self: QA.QA, query: QA.Query): (boolean, string)
				return self:first(query) ~= nil, "native hit result"
			end
			local navigation: Actions.Navigation = {
				root = { role = "button", exact = "Home" },
				reserved = { ["×"] = true },
			}
			t:expect((Actions.returned(qa, { role = "button", exact = "Quests" }, nil, navigation))):toBe(true)
			t:expect(qa:first({ exact = "Close" })):toBe(nil)
			t:expect(qa:first({ exact = "More" }) ~= nil):toBe(true)
		end)
	end

	harness:case("QA reachability preserves a native occlusion rejection without activation", function(t)
		local qa = fixture("mouse", true, false, false, false)
		local query: QA.Query = { role = "button", text = "Shop" }
		local created = Nodes.invoke(QA.create, {
			session = {},
			probe = "probe",
			outputs = "out",
			captures = "captures",
			scratch = "scratch",
			shots = {},
			log = function(_message: string) end,
		}, Devices.get("desktop"))
		created.call = function(_self: QA.QA, command: string, fields: unknown?): unknown
			t:expect(command):toBe("reachable")
			t:expect(Nodes.fields(fields).query):toBe(query)
			return { reachable = false, reason = "covered by modal" }
		end
		local reachable, reason = created:reachable(query)
		t:expect(reachable):toBe(false)
		t:expect(reason):toBe("covered by modal")
		t:expect((Actions.returnToRoot(qa))):toBe(true)
	end)

	for _, device in { "desktop", "phone-portrait", "phone-small-portrait", "phone-small-landscape" } do
		harness:case(device .. " failed reveal never taps a different matching button", function(t)
			local qa = Nodes.invoke(QA.create, {
				session = {},
				probe = "probe",
				outputs = "out",
				captures = "captures",
				scratch = "scratch",
				shots = {},
				log = function(_message: string) end,
			}, Devices.get(device))
			local commands: { string } = {}
			local revealed = false
			qa.call = function(_self: QA.QA, command: string, _fields: unknown?): unknown
				table.insert(commands, command)
				if command == "reveal" then
					return { revealed = revealed }
				end
				return { tapped = true, activated = true }
			end
			local query: QA.Query = { role = "button", text = "Buy", near = "Selected item" }
			local tapped, reason = qa:tap(query)
			t:expect(tapped):toBe(false)
			t:expect(string.find(reason, "could not be revealed", 1, true) ~= nil):toBe(true)
			t:expect(commands):toEqual({ "reveal" })
			revealed = true
			t:expect((qa:tap(query))):toBe(true)
			t:expect(commands):toEqual({ "reveal", "reveal", "tap" })
		end)
	end

	for _, device in { "desktop", "phone-landscape", "phone-small-portrait", "phone-small-landscape" } do
		harness:case(device .. " explicit visible tap retains native hit bounds and requires activation", function(t)
			local qa = hostFixture(device)
			local query: QA.Query = { role = "button", exact = "Shop", near = "Menu" }
			local commands: { string } = {}
			local tapped: boolean? = true
			local activated: boolean? = true
			local includeInfo = true
			qa.call = function(_self: QA.QA, command: string, fields: unknown?): unknown
				t:expect(Nodes.fields(fields).query):toBe(query)
				table.insert(commands, command)
				if command == "reachable" then
					return { reachable = true }
				end
				t:expect(command):toBe("tap")
				return {
					tapped = tapped,
					activated = activated,
					info = if includeInfo
						then {
							path = "Menu.Shop",
							class = "TextButton",
							label = "Shop",
							button = true,
							selectable = true,
							interactable = true,
							rect = { x = 79, y = 317, width = 68, height = 41.667 },
						}
						else nil,
				}
			end
			local ok, label, info = qa:tapVisible(query)
			t:expect(ok):toBe(true)
			t:expect(label):toBe("Shop")
			t:expect(assert(info).rect.height):toBe(41.667)
			t:expect(commands):toEqual({ "reachable", "tap" })
			activated = false
			t:expect((qa:tapVisible(query))):toBe(false)
			activated = nil
			t:expect((qa:tapVisible(query))):toBe(false)
			activated, tapped = true, false
			t:expect((qa:tapVisible(query))):toBe(false)
			tapped, includeInfo = true, false
			t:expect((qa:tapVisible(query))):toBe(false)
		end)
		harness:case(device .. " explicit visible tap rejects occlusion without sending input", function(t)
			local qa = hostFixture(device)
			qa.call = function(_self: QA.QA, command: string, _fields: unknown?): unknown
				t:expect(command):toBe("reachable")
				return { reachable = false, reason = "covered by modal" }
			end
			local ok, reason, info = qa:tapVisible({ role = "button", exact = "Shop" })
			t:expect(ok):toBe(false)
			t:expect(reason):toBe("covered by modal")
			t:expect(info):toBe(nil)
		end)
	end

	harness:case("explicit visible tap does not replace console selection with pointer input", function(t)
		local qa = hostFixture("console")
		qa.call = function(_self: QA.QA, _command: string, _fields: unknown?): unknown
			error("unexpected native input", 0)
		end
		t:expect((qa:tapVisible({ role = "button", exact = "Shop" }))):toBe(false)
	end)

	for _, mode in { "mouse", "touch" } do
		harness:case(mode .. " input preparation sends no selection or key input", function(t)
			local qa = fixture(mode, true, false, false, false)
			qa.autoSelect = function(_self: QA.QA): QA.Info?
				error("unexpected selection", 0)
			end
			qa.press = function(_self: QA.QA, _key: string): (boolean, string)
				error("unexpected key", 0)
			end
			t:expect((Actions.prepareInput(qa))):toBe(true)
		end)
	end

	harness:case("gamepad preparation selects then sends one directional key without activation", function(t)
		local qa = fixture("gamepad", true, false, false, false)
		local selected, keys = false, 0
		qa.autoSelect = function(self: QA.QA): QA.Info?
			selected = true
			return self:first({ text = "Quests" })
		end
		qa.press = function(_self: QA.QA, key: string): (boolean, string)
			t:expect(selected):toBe(true)
			t:expect(key):toBe("Right")
			keys += 1
			return true, "direction sent"
		end
		t:expect((Actions.prepareInput(qa))):toBe(true)
		t:expect(keys):toBe(1)
		t:expect(qa:first({ text = "Quests" }) ~= nil):toBe(true)
	end)

	require("./play_actions_gamepad")(harness)
end
