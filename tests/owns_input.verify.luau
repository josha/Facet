--!strict
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)

	local Compose = require("../src/vendor/compose/src/core")
	local Facet = require("../src")
	local RadialTypes = require("../src/ui/radial_types")
	local RadialProps = require("../src/ui/radial_props")
	local overlay = require("./lib/overlay_world")
	local expect = Verify.expect

	type Readable = Compose.ReadOnlyValue<boolean>
	type Probe = { owns: Readable, suspended: Readable }

	local function world(build: (FacetControls, RobloxHost) -> Instance)
		local probe = {} :: Probe
		local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
			local env = UI.environment()
			probe.owns = env.ownsInput
			probe.suspended = env.gameplaySuspended
			return build(UI, Host)
		end, { motionLevel = "none" })
		return w, probe
	end

	verifyHarness:suite("environment.ownsInput", function()
		verifyHarness:case("is true while a Dialog is open and false at rest", {
			id = "owns_input::dialog",
			run = function(check: Verify.Context)
				local open: BooleanCell = Compose.cell(false)
				local w, probe = world(function(UI: FacetControls, Host: RobloxHost): Instance
					return UI.Dialog "Confirm" {
						isPresented = open,
						title = "Confirm",
						content = function(): Instance
							return Host.TextLabel "Line" { Text = "Line" }
						end,
					}
				end)
				check:defer(w.stop)
				expect(probe.owns:peek()):toBe(false)
				open:set(true)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(true)
				expect(probe.suspended:peek()):toBe(true)
				open:set(false)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(false)
				expect(probe.suspended:peek()):toBe(false)
			end,
		})

		verifyHarness:case("is true while a Sheet or a Menu is open", {
			id = "owns_input::sheet and menu",
			run = function(check: Verify.Context)
				local sheet: BooleanCell = Compose.cell(false)
				local menu: BooleanCell = Compose.cell(false)
				local items: { Facet.MenuItem } = { { id = "one", label = "One", onSelect = function() end } }
				local w, probe = world(function(UI: FacetControls, Host: RobloxHost): Instance
					return Host.Frame "Root" {
						UI.Sheet "Shop" {
							isPresented = sheet,
							title = "Shop",
							content = function(): Instance
								return Host.TextLabel "Line" { Text = "Line" }
							end,
						},
						UI.Menu "More" {
							label = "More",
							isPresented = menu,
							items = items,
						},
					}
				end)
				check:defer(w.stop)
				expect(probe.owns:peek()):toBe(false)
				sheet:set(true)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(true)
				sheet:set(false)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(false)
				menu:set(true)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(true)
				menu:set(false)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(false)
			end,
		})

		verifyHarness:case("is true for an open RadialMenu, which does not suspend gameplay", {
			id = "owns_input::radial",
			run = function(check: Verify.Context)
				local open: BooleanCell = Compose.cell(false)
				local action: RadialTypes.RadialAction<string> = { id = "Wave", label = "Wave" }
				local radial: RadialProps.RadialMenuSpec<string> = { isPresented = open, items = { action } }
				local w, probe = world(function(UI: FacetControls): Instance
					return (UI.RadialMenu :: any)(radial)
				end)
				check:defer(w.stop)
				open:set(true)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(true)
				expect(probe.suspended:peek()):toBe(false)
				open:set(false)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(false)
			end,
		})

		verifyHarness:case("is true while a TextInput has focus, without suspending gameplay", {
			id = "owns_input::text input",
			run = function(check: Verify.Context)
				local value = Compose.cell("")
				local shown: BooleanCell = Compose.cell(true)
				local w, probe = world(function(UI: FacetControls, Host: RobloxHost): Instance
					return Host.Frame "Root" {
						Compose.show(function(use: Compose.Use): boolean
							return use(shown)
						end, function(): Instance
							return UI.TextInput "Name" { value = value, placeholder = "Name" }
						end),
					}
				end)
				check:defer(w.stop)
				local function field(): TextBox
					local found = w.find("Name")
					local box = if found:IsA("TextBox") then found else found:FindFirstChildWhichIsA("TextBox", true)
					return assert(box) :: TextBox
				end
				expect(probe.owns:peek()):toBe(false)
				local box = field() :: any
				box.Focused:Fire()
				expect(probe.owns:peek()):toBe(true)
				expect(probe.suspended:peek()):toBe(false)
				box.Focused:Fire()
				box.FocusLost:Fire(false)
				expect(probe.owns:peek()):toBe(false)
				box.Focused:Fire()
				expect(probe.owns:peek()):toBe(true)
				shown:set(false)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(false)
			end,
		})

		verifyHarness:case("stays true until the last owner releases", {
			id = "owns_input::stacked owners",
			run = function(check: Verify.Context)
				local open: BooleanCell = Compose.cell(false)
				local value = Compose.cell("")
				local w, probe = world(function(UI: FacetControls): Instance
					return UI.Dialog "Rename" {
						isPresented = open,
						title = "Rename",
						content = function(): Instance
							return UI.TextInput "Name" { value = value }
						end,
					}
				end)
				check:defer(w.stop)
				open:set(true)
				w.advance(1, 4)
				local found = w.find("Name")
				local box: any = if found:IsA("TextBox") then found else found:FindFirstChildWhichIsA("TextBox", true)
				box.Focused:Fire()
				box.FocusLost:Fire(false)
				expect(probe.owns:peek()):toBe(true)
				open:set(false)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(false)
			end,
		})
	end)
end
