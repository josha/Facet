--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Facet = require("../src")
local Compose = require("../src/vendor/compose/src/core")
local world = require("./lib/overlay_world")

return function(harness: Verify.Harness)
	local function page(name: string): Facet.NavigationPath
		return { { id = name } }
	end
	local function setup(t: Verify.Context, keys: boolean, onBack: ((unknown) -> boolean)?)
		local open = Compose.cell(true)
		local path = Compose.cell<<Facet.NavigationPath>>(page("details"))
		local log: { string } = {}
		local over = Compose.cell(false)
		local w = world.new(function(UI, Host)
			local function content(): Instance
				return UI.Button "Row" { label = "Row" }
			end
			return Host.Frame {
				UI.Dialog "Preferences" {
					isPresented = open,
					title = "Preferences",
					bodyHeight = 300,
					onPresentedChange = function(value: boolean)
						open:set(value)
					end,
					onDismiss = function(reason: string)
						table.insert(log, reason)
					end,
					content = function()
						return UI.NavigationStack {
							path = path,
							root = { content = content },
							destinations = { details = { title = "Details", content = content, onBack = onBack } },
						}
					end,
				},
				UI.Dialog "Over" {
					isPresented = over,
					title = "Over",
					onPresentedChange = function(value: boolean)
						over:set(value)
					end,
				},
			}
		end, { motionLevel = "none" }, { inputs = keys })
		t:defer(w.stop)
		w.advance(0.1)
		return w, open, path, log, over
	end
	local function escape(w: world.World)
		local event = {
			KeyCode = w.Enum.KeyCode.Escape,
			UserInputType = w.Enum.UserInputType.Keyboard,
			IsModifierKeyDown = function(): boolean
				return false
			end,
		}
		Nodes.fire(w.input.InputBegan, event, true)
		Nodes.fire(w.input.InputEnded, event, true)
	end
	local function button(w: world.World)
		local action = w.action("ModalBack")
		Nodes.fire(action.Pressed)
		Nodes.fire(action.Released)
	end

	for _, name in { "Escape", "ButtonB" } do
		local press = if name == "Escape" then escape else button
		harness:case(`{name} leaves a child page before it closes the Dialog`, function(t)
			local w, open, path, log = setup(t, name == "Escape")
			press(w)
			t:expect(#path:peek()):toBe(0)
			t:expect(open:peek()):toBe(true)
			t:expect(log):toEqual({})
			w.advance(0.1)
			press(w)
			t:expect(open:peek()):toBe(false)
			t:expect(log):toEqual({ "cancel" })
		end)
	end

	harness:case("a child page that refuses Back keeps the page and the Dialog", function(t)
		local asked = 0
		local w, open, path = setup(t, true, function(): boolean
			asked += 1
			return false
		end)
		escape(w)
		t:expect(asked):toBe(1)
		t:expect(#path:peek()):toBe(1)
		t:expect(open:peek()):toBe(true)
	end)

	harness:case("Back closes a Dialog above another Dialog's child page and leaves that page", function(t)
		local w, open, path, _, over = setup(t, true)
		over:set(true)
		w.advance(0.1)
		escape(w)
		t:expect(over:peek()):toBe(false)
		t:expect(#path:peek()):toBe(1)
		t:expect(open:peek()):toBe(true)
	end)
end
