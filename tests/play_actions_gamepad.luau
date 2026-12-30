--!strict
local Verify = require("@verify/src/core")
local Actions = require("../tools/play/host/actions")
local QA = require("../tools/play/host/qa")
local Route = require("../tools/play/host/route")
local Check = require("../tools/play/host/check")
local fixture = require("./play_actions_fixtures").fixture
return function(harness: Verify.Harness)
	harness:case("gamepad preparation permits no selectable controls and propagates key failure", function(t)
		local qa = fixture("gamepad", true, false, false, false)
		local keys = 0
		qa.autoSelect = function(_self: QA.QA): QA.Info?
			return nil
		end
		qa.press = function(_self: QA.QA, _key: string): (boolean, string)
			keys += 1
			return false, "input blocked"
		end
		t:expect((Actions.prepareInput(qa))):toBe(true)
		t:expect(keys):toBe(0)
		qa.autoSelect = function(self: QA.QA): QA.Info?
			return self:first({ text = "Quests" })
		end
		local prepared, detail = Actions.prepareInput(qa)
		t:expect(prepared):toBe(false)
		t:expect(detail):toBe("input blocked")
		t:expect(keys):toBe(1)
	end)

	for _, mode in { "mouse", "gamepad" } do
		for _, outcome in { "recovered", "trapped", "missing" } do
			harness:case(
				mode .. " universal failure cleanup " .. outcome .. " preserves the original failure",
				function(t)
					local action = if mode == "gamepad" and outcome == "recovered" then "Boosts" else "Shop"
					local qa = fixture(mode, true, false, false, outcome == "trapped", nil, nil, "×", action)
					local taps, pads = 0, 0
					local tap, activate, first = qa.tap, qa.gamepadActivate, qa.first
					qa.tap = function(self: QA.QA, query: QA.Query): (boolean, string)
						if query.exact == "×" then
							taps += 1
						end
						return tap(self, query)
					end
					qa.gamepadActivate = function(self: QA.QA, query: QA.Query): (boolean, string)
						if query.exact == "×" then
							pads += 1
						end
						return activate(self, query)
					end
					qa.first = function(self: QA.QA, query: QA.Query): QA.Info?
						if outcome == "missing" and query.exact == "×" then
							return nil
						end
						if action == "Boosts" and string.lower(query.text or query.exact or "") == "shop" then
							local opener = first(self, { text = "Boosts" })
							if opener == nil then
								return nil
							end
							local shop = table.clone(opener)
							shop.label, shop.path = "Shop", "Shop"
							return shop
						end
						return first(self, query)
					end
					local reveal = qa.reveal
					qa.reveal = function(self: QA.QA, query: QA.Query): boolean
						if action == "Boosts" and string.lower(query.text or query.exact or "") == "shop" then
							return self:first(query) ~= nil
						end
						return reveal(self, query)
					end
					qa.dump = function(_self: QA.QA, _screen: string): ()
						error("original offscreen failure", 0)
					end
					qa.call = function(_self: QA.QA, _command: string, _fields: unknown?): unknown
						return { timedOut = false }
					end
					local screen = "universal-" .. string.lower(action)
					local chosen = Route.case("route-" .. screen, screen, function(active, context)
						Check.tap(active, context, { role = "button", text = string.lower(action) }, "use " .. action)
						active:sleep(0.5)
						active:dump(screen)
					end)
					local host: Verify.CaseHost = {
						name = "universal-cleanup",
						capabilities = {},
						environment = {},
						now = os.clock,
						invoke = function(_request)
							error("unexpected host operation", 0)
						end,
					}
					local report = Verify.runCase({
						name = chosen.id,
						run = function(context)
							chosen.run(qa, context)
						end,
					}, host)
					local body, cleanup = false, false
					for _, failure in report.results[1].failures do
						body = body or string.find(failure.message, "original offscreen failure", 1, true) ~= nil
						cleanup = cleanup or failure.phase == "cleanup"
					end
					t:expect(body):toBe(true)
					t:expect(cleanup):toBe(outcome ~= "recovered")
					local attempts = if outcome == "missing" then 0 elseif outcome == "trapped" then 8 else 1
					t:expect(taps):toBe(if mode == "mouse" then attempts else 0)
					t:expect(pads):toBe(if mode == "gamepad" then attempts else 0)
					t:expect(qa:first({ role = "button", exact = "Close" })):toBe(nil)
					if action == "Boosts" then
						t:expect(assert(qa:selected()).label):toBe("Boosts")
						t:expect((Actions.returned(qa, { role = "button", text = "Shop" }))):toBe(false)
						t:expect((Actions.returned(qa, { role = "button", text = "Boosts" }))):toBe(true)
					end
				end
			)
		end
	end

	for _, mode in { "mouse", "touch", "gamepad" } do
		harness:case(mode .. " return rechecks an outgoing control that disappears before activation", function(t)
			local qa = fixture(mode, true, false, false, false)
			local target = qa:first({ exact = "quests" })
			local present, settles = true, 0
			qa.first = function(_self: QA.QA, query: QA.Query): QA.Info?
				return if present and query.exact == "Close" then target else nil
			end
			qa.tap = function(_self: QA.QA, _query: QA.Query): (boolean, string)
				present = false
				return false, "no visible element matches"
			end
			qa.gamepadActivate = qa.tap
			qa.call = function(_self: QA.QA, _command: string, _fields: unknown?): unknown
				settles += 1
				return { timedOut = false }
			end
			t:expect((Actions.returnToRoot(qa))):toBe(true)
			t:expect(settles):toBe(1)
		end)
	end

	harness:case("return fails when the queried control remains unactivatable", function(t)
		local qa = fixture("mouse", true, false, false, false)
		qa:tap({ exact = "quests" })
		qa.tap = function(_self: QA.QA, _query: QA.Query): (boolean, string)
			return false, "control is covered"
		end
		local returned, detail = Actions.returnToRoot(qa)
		t:expect(returned):toBe(false)
		t:expect(detail):toBe("control is covered")
	end)

	harness:case("return follows Back after an outgoing Close disappears", function(t)
		local qa = fixture("mouse", true, false, false, false)
		local target = qa:first({ exact = "quests" })
		local current, taps = "Close", {}
		qa.first = function(_self: QA.QA, query: QA.Query): QA.Info?
			return if query.exact == current then target else nil
		end
		qa.tap = function(_self: QA.QA, query: QA.Query): (boolean, string)
			table.insert(taps, query.exact)
			if current == "Close" then
				current = "Back"
				return false, "no visible element matches"
			end
			current = ""
			return true, "activated"
		end
		qa.call = function(_self: QA.QA, _command: string, _fields: unknown?): unknown
			return { timedOut = false }
		end
		t:expect((Actions.returnToRoot(qa))):toBe(true)
		t:expect(table.concat(taps, ",")):toBe("Close,Back")
	end)

	for _, timedOut in { false, true } do
		harness:case(
			if timedOut
				then "return fails when native settlement times out"
				else "return attempts are bounded for a trapping control",
			function(t)
				local qa = fixture("mouse", true, false, false, not timedOut)
				qa:tap({ exact = "quests" })
				local attempts = 0
				qa.call = function(_self: QA.QA, _command: string, _fields: unknown?): unknown
					attempts += 1
					return { timedOut = timedOut }
				end
				t:expect((Actions.returnToRoot(qa))):toBe(false)
				t:expect(attempts):toBe(if timedOut then 1 else 8)
			end
		)
	end

	harness:case("text visibility does not scroll or open overflow", function(t)
		local qa = fixture("mouse", false, true, false, false)
		local reveals = 0
		qa.reveal = function(_self: QA.QA, _query: QA.Query): boolean
			reveals += 1
			return true
		end
		t:expect(Actions.reveal(qa, { role = "text", exact = "hidden balance" })):toBe(false)
		t:expect(reveals):toBe(0)
		t:expect(qa:first({ exact = "close" })):toBe(nil)
	end)

	harness:case("an overflow action that leaves the menu unchanged fails", function(t)
		local qa = fixture("mouse", false, true, false, false, nil, true)
		t:expect((Actions.tap(qa, { role = "button", text = "quests" }))):toBe(false)
	end)

	harness:case("a missing return control cannot be supplied by opening overflow", function(t)
		local qa = fixture("mouse", false, true, false, false)
		t:expect(Actions.reveal(qa, { role = "button", exact = "close" })):toBe(false)
		t:expect(qa:first({ exact = "close" })):toBe(nil)
	end)

	harness:case("gamepad focus cannot alias a sibling with the same instance path", function(t)
		local qa = fixture("gamepad", false, true, false, false)
		local wrong = table.clone(assert(qa:first({ exact = "more" })))
		wrong.label = "Shop"
		qa.selected = function(_self: QA.QA): QA.Info?
			return wrong
		end
		t:expect((Actions.returned(qa, { role = "button", text = "quests" }))):toBe(false)
	end)

	for _, label in { "Menu", "More actions", "More (3)", "Options" } do
		harness:case("discovers overflow named " .. label, function(t)
			local qa = fixture("mouse", false, true, false, false, label)
			t:expect((Actions.returned(qa, { role = "button", text = "quests" }))):toBe(true)
		end)
	end

	for _, mode in { "mouse", "touch", "gamepad" } do
		for _, flat in { true, false } do
			harness:case(mode .. (if flat then " flat dock" else " overflow menu"), function(t)
				local qa = fixture(mode, flat, not flat, false, false)
				local query: QA.Query = { role = "button", text = "quests" }
				t:expect((Actions.tap(qa, query))):toBe(true)
				t:expect((qa:tap({ exact = "close" }))):toBe(true)
				t:expect((Actions.returned(qa, query))):toBe(true)
				t:expect(qa:first({ exact = "close" })):toBe(nil)
			end)
		end
		harness:case(mode .. " hidden action without overflow fails", function(t)
			local qa = fixture(mode, false, false, true, false)
			local query: QA.Query = { role = "button", text = "quests" }
			t:expect(Actions.reveal(qa, query)):toBe(false)
			t:expect((Actions.returned(qa, query))):toBe(false)
		end)
		harness:case(mode .. " overflow without the action fails", function(t)
			local qa = fixture(mode, false, true, true, false)
			t:expect((Actions.returned(qa, { role = "button", text = "quests" }))):toBe(false)
		end)
		harness:case(mode .. " trapping overflow fails", function(t)
			local qa = fixture(mode, false, true, false, true)
			t:expect((Actions.returned(qa, { role = "button", text = "quests" }))):toBe(false)
		end)
		harness:case(mode .. " stale menu after action fails", function(t)
			local qa = fixture(mode, false, true, false, false)
			local query: QA.Query = { role = "button", text = "quests" }
			t:expect(Actions.reveal(qa, query)):toBe(true)
			t:expect((Actions.returned(qa, query))):toBe(false)
		end)
	end
end
