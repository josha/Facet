--!strict
local Nodes = require("./lib/nodes")
local QA = require("../tools/play/host/qa")
local Devices = require("../tools/play/host/devices")
local function hostFixture(device: string): QA.QA
	return Nodes.invoke(QA.create, {
		session = {},
		probe = "probe",
		outputs = "out",
		captures = "captures",
		scratch = "scratch",
		shots = {},
		log = function(_message: string) end,
	}, Devices.get(device))
end
local function fixture(
	mode: string,
	flat: boolean,
	menu: boolean,
	hidden: boolean,
	trap: boolean,
	menuLabel: string?,
	noAction: boolean?,
	dismissLabel: string?,
	actionLabel: string?
): QA.QA
	local page = "hub"
	local more = menuLabel or "More"
	local dismiss = dismissLabel or "Close"
	local action = actionLabel or "Quests"
	local selection = if flat then action else more
	local function info(words: string): QA.Info
		return {
			path = words,
			class = "TextButton",
			label = words,
			rect = { x = 0, y = 0, width = 100, height = 48 },
			selectable = true,
			interactable = true,
			button = true,
		}
	end
	local function find(query: QA.Query): QA.Info?
		for _, word in { action, more, dismiss } do
			local visible = if word == more
				then menu and page == "hub"
				elseif word == dismiss then page ~= "hub"
				else not hidden and (flat and page == "hub" or page == "menu")
			local matches = if query.pattern
				then string.find(string.lower(word), query.pattern) ~= nil
				else string.lower(word) == string.lower(query.exact or query.text or "")
			if visible and matches then
				return info(word)
			end
		end
		return nil
	end
	local function tap(query: QA.Query): (boolean, string)
		local found = find(query)
		if found == nil then
			return false, "missing"
		end
		if found.label == more then
			page = "menu"
			selection = dismiss
		elseif found.label == action then
			if not noAction then
				page = "action"
			end
			selection = dismiss
		elseif not trap then
			page = "hub"
			selection = if flat then action else more
		end
		return true, "activated"
	end
	local qa =
		hostFixture(if mode == "gamepad" then "console" elseif mode == "touch" then "phone-portrait" else "desktop")
	return Nodes.merge(qa, {
		device = { mode = mode },
		first = function(_self: QA.QA, query: QA.Query): QA.Info?
			return find(query)
		end,
		waitFor = function(_self: QA.QA, query: QA.Query, _seconds: number?): QA.Info?
			return find(query)
		end,
		texts = function(_self: QA.QA): { string }
			local words = {}
			for _, label in { action, more, dismiss } do
				if find({ exact = string.lower(label) }) then
					table.insert(words, label)
				end
			end
			return words
		end,
		sleep = function(_self: QA.QA, _seconds: number) end,
		reveal = function(_self: QA.QA, query: QA.Query): boolean
			return find(query) ~= nil
		end,
		tap = function(_self: QA.QA, query: QA.Query): (boolean, string)
			return tap(query)
		end,
		press = function(_self: QA.QA, _key: string): (boolean, string)
			return tap({ exact = "close" })
		end,
		selected = function(_self: QA.QA): QA.Info?
			return info(selection)
		end,
		gamepadSelect = function(_self: QA.QA, query: QA.Query): (boolean, string)
			local found = find(query)
			if found then
				selection = found.label
			end
			return found ~= nil, "selection path"
		end,
		gamepadActivate = function(_self: QA.QA, query: QA.Query): (boolean, string)
			return tap(query)
		end,
	})
end
return { fixture = fixture, hostFixture = hostFixture }
