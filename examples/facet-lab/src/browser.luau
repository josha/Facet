--!strict
local BrowserTypes = require("./browser_types")
export type Context = BrowserTypes.Context
export type CatalogData = BrowserTypes.CatalogData
export type MountOpts = BrowserTypes.MountOpts

local browser = {}

local catalog = require("./catalog")
type Choice = { axis: string?, value: unknown, state: catalog.State? }
type Reply = { ok: boolean, reason: string?, id: string?, page: string?, section: string?, current: string? }

local function list<T>(items: { T }?): { T }
	return items or {}
end

function browser.mount(opts: MountOpts)
	local navigation = require("./browser_navigation")(opts)
	local session = navigation.pagesUI.examples.session
	local app = session.app
	local ctx = session.ctx
	local cat = session.cat
	local settings = session.settings
	local state = session.state
	local logical = session.logical
	local pageState = session.pageState
	local isValid = session.isValid
	local show = navigation.pagesUI.examples.show
	local themeChoice = navigation.pagesUI.themeChoice
	local setTheme = navigation.pagesUI.setTheme
	return {
		state = state,
		settings = settings,
		setTheme = setTheme,
		themes = function()
			local entries = {}
			for name, package in ctx.packages do
				local palettes = {}
				for _, palette in package.style.themes do
					table.insert(palettes, palette.name)
				end
				table.insert(entries, { id = name, themes = palettes })
			end
			return { entries = entries, current = themeChoice:peek() }
		end,
		pageIds = function(): { string }
			local ids = {}
			for _, family in cat.families do
				for _, page in family.pages do
					table.insert(ids, page.id)
				end
			end
			return ids
		end,
		pages = cat.pages,
		open = function(id: string): Reply
			if cat.pages[id] == nil then
				return { ok = false, reason = "unknown page" }
			end
			app.runtime:batch(function()
				state.top:set("catalog")
				state.selected:set(id)
				if #state.compactPath:peek() == 0 then
					state.compactPath:set({ { id = "page" } })
				end
			end)
			return { ok = true, id = id }
		end,
		section = function(name: string): Reply
			local page = cat.pages[state.selected:peek()]
			local data = page.data
			local exists = name == "overview"
				or (name == "examples" and data.scenarios ~= nil)
				or (
					name == "editing"
					and (
						page.id == "Table"
						or page.id == "VirtualList"
						or page.id == "VirtualGrid"
						or page.id == "Outline"
					)
				)
			if exists and name == "examples" then
				pageState(page).examples:set(true)
			end
			return { ok = exists, page = page.id, section = name }
		end,

		probe = function(): { string }
			local page = cat.pages[state.selected:peek()]
			local data = page.data
			if data == nil or data.base == nil then
				return {}
			end
			local ps = pageState(page)
			local axes, states = list(data.axes), list(data.states)
			local choices: { Choice } = {}
			for _, axis in axes do
				for _, value in axis.values do
					table.insert(choices, { axis = axis.key, value = value })
				end
			end
			for _, st in states do
				if not st.matrixOnly then
					table.insert(choices, { state = st })
				end
			end
			local refused = {}
			local function try(list: { Choice })
				local values, active = {}, {}
				for _, axis in axes do
					values[axis.key] = axis.values[1]
				end
				for _, choice in list do
					if choice.axis then
						values[choice.axis] = choice.value
					else
						table.insert(active, assert(choice.state))
					end
				end
				if not isValid(page, values, active) then
					return
				end
				state.errors[page.id] = {}
				app.runtime:batch(function()
					for _, axis in axes do
						ps.axis[axis.key]:set(values[axis.key])
					end
					for _, st in states do
						ps.flags[st.name]:set(table.find(active, st) ~= nil)
					end
				end)
				task.wait()
				local err = state.errors[page.id].playground
				if err then
					local parts = {}
					for key, value in values do
						table.insert(parts, `{key}={value}`)
					end
					for _, st in active do
						table.insert(parts, `+{st.name}`)
					end
					table.sort(parts)
					table.insert(refused, `{table.concat(parts, " ")}: {string.sub(err, 1, 120)}`)
				end
			end
			for i, a in choices do
				try({ a })
				for j = i + 1, #choices do
					local b = choices[j]
					if not (a.axis and b.axis and a.axis == b.axis) then
						try({ a, b })
					end
				end
			end
			state.errors[page.id] = {}
			app.runtime:batch(function()
				for _, axis in axes do
					ps.axis[axis.key]:set(axis.values[1])
				end
				for _, st in states do
					ps.flags[st.name]:set(false)
				end
			end)
			return refused
		end,

		configure = function(command: string): Reply
			local page = cat.pages[state.selected:peek()]
			local ps = pageState(page)
			local function allowed(key: string?, value: unknown, flag: string?): boolean
				local axes, active = {}, {}
				for name, cell in ps.axis do
					axes[name] = if name == key then value else cell:peek()
				end
				for _, st in list(page.data.states) do
					if (st.name == flag and value == true) or (st.name ~= flag and ps.flags[st.name]:peek()) then
						table.insert(active, st)
					end
				end
				return isValid(page, axes, active)
			end

			local name, json = string.match(command, "^value:([^=]+)=(.*)$")
			if name then
				local cell = ps.values[name]
				if cell == nil then
					return { ok = false, reason = "no such value" }
				end
				cell:set(game:GetService("HttpService"):JSONDecode(assert(json)))
				return { ok = true }
			end
			local sign, flag = string.match(command, "^([%+%-])(.+)$")
			if sign and flag and ps.flags[flag] then
				if sign == "+" and not allowed(nil, true, flag) then
					return { ok = false, reason = "disabled configuration" }
				end
				ps.flags[flag]:set(sign == "+")
				return { ok = true }
			end
			local key, value = string.match(command, "^([^=]+)=(.*)$")
			if key and ps.axis[key] then
				for _, axis in list(page.data.axes) do
					local options: { unknown } = if axis.key == key then axis.values else {}
					for _, v in options do
						if tostring(v) == value then
							if not allowed(key, v, nil) then
								return { ok = false, reason = "disabled configuration" }
							end
							ps.axis[key]:set(v)
							return { ok = true }
						end
					end
				end
				return { ok = false, reason = "unknown option" }
			end
			return { ok = false, reason = "unknown command" }
		end,
		report = function()
			local page = cat.pages[state.selected:peek()]
			local ps = pageState(page)
			local config: { [string]: boolean | string } = {}
			local values = {}
			for key, cell in ps.axis do
				config[key] = tostring(cell:peek())
			end
			for key, cell in ps.flags do
				if cell:peek() then
					config["+" .. key] = true
				end
			end
			for key, cell in ps.values do
				values[key] = show(cell:peek())
			end
			local total = 0
			for _, errs in state.errors do
				for _ in errs do
					total += 1
				end
			end
			local errors: { [string]: string } = state.errors[page.id] or {}
			local selected = game:GetService("GuiService").SelectedObject
			return {
				top = state.top:peek(),
				page = page.id,
				selected = if selected then selected:GetFullName() else nil,
				config = config,
				values = values,
				examples = ps.examples:peek(),
				errors = errors,
				pageErrors = state.errors,
				totalErrors = total,
				missing = cat.missing,
				log = ps.log:peek(),
				logical = logical:peek(),
			}
		end,
	}
end

return browser
