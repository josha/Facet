--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Lute = require("@verify/src/lute")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)

	local Facet = require("../src")
	local Headless = require("../src/headless")
	local engineLib = require("./lib/native_engine")
	local Compose = Facet.Compose
	local expect = Verify.expect
	local facet = (Facet :: unknown) :: Headless.Facet

	local function world(): Headless.World
		return (Headless.world(({ lute = Lute, roblox = VerifyRoblox } :: unknown) :: Headless.Verify<unknown>))
	end

	local function screen(build: (FacetControls, BooleanCell) -> Instance): Headless.Screen
		return function(controls: unknown, presented: Headless.Cell): unknown
			return build((controls :: unknown) :: FacetControls, (presented :: unknown) :: BooleanCell)
		end
	end

	local function Counter(UI: FacetControls): Instance
		local count = Compose.cell(0)
		return UI.Screen "Counter" {
			UI.Text "Count" {
				text = function(use: Facet.Use): string
					return `Count: {use(count)}`
				end,
			},
			UI.Button "Add" {
				label = "Add one",
				onActivate = function()
					count:update(function(n: number): number
						return n + 1
					end)
				end,
			},
		}
	end

	local function Shop(UI: FacetControls, presented: BooleanCell): Instance
		return UI.Sheet "Shop" {
			isPresented = presented,
			title = "Shop",
			content = function(): Instance
				return UI.Button "Buy" { label = "Buy" }
			end,
		}
	end

	verifyHarness:suite("headless mounting from the package", function()
		verifyHarness:case("a world mounts a screen through Facet.app and leaves nothing", {
			id = "headless_mount::world",
			run = function()
				local at = world()
				local before = at.census()
				local parent = at.new("Folder")
				local runtime = Facet.Roblox.createRuntime((at.engine :: unknown) :: engineLib.Engine)
				local app = Facet.app({
					runtime = runtime,
					types = (at.types :: unknown) :: typeof(engineLib.types),
					parent = Nodes.as(parent, "Folder"),
				})
				local stop, gui = app.mount(function(): Instance
					return Counter(app.UI)
				end)
				local counter = Nodes.as(gui:FindFirstChild("Counter"), "Frame")
				Nodes.fire(Nodes.as(counter:FindFirstChild("Add", true), "TextButton").Activated)
				expect(Nodes.as(counter:FindFirstChild("Count", true), "TextLabel").Text):toBe("Count: 1")
				stop()
				app.dispose()
				runtime:dispose()
				at.engine.destroy(parent)
				expect(at.census().live):toBe(before.live)
				expect(at.census().connections):toBe(before.connections)
			end,
		})

		verifyHarness:case("mountEach opens and closes every screen and sheet in name order", {
			id = "headless_mount::mountEach clean",
			run = function()
				local seen: { boolean } = {}
				local report = Headless.mountEach(facet, world(), {
					Counter = screen(Counter),
					Shop = screen(function(UI: FacetControls, presented: BooleanCell): Instance
						Compose.watch(function(use: Facet.Use)
							table.insert(seen, use(presented))
						end)
						return Shop(UI, presented)
					end),
				})
				expect(report.ok):toBeTrueWith(report.text)
				expect(report.text):toBe("ok Counter\nok Shop")
				expect(#report.results):toBe(2)
				expect(table.concat({ tostring(seen[1]), tostring(seen[2]), tostring(seen[3]) }, ",")):toBe(
					"false,true,false"
				)
			end,
		})

		verifyHarness:case("mountEach reports a build error, a leaked object and a leaked connection by name", {
			id = "headless_mount::mountEach failures",
			run = function()
				local at = world()
				local outside = Nodes.as(at.new("Folder"), "Folder")
				local function Broken(_UI: FacetControls): Instance
					error("no data", 0)
				end
				local function LeaksConnection(UI: FacetControls): Instance
					local gui = Nodes.as(at.services().GuiService, "GuiService")
					gui:GetPropertyChangedSignal("TouchControlsEnabled"):Connect(function() end)
					return Counter(UI)
				end
				local function LeaksObject(UI: FacetControls): Instance
					local stray = Nodes.as(at.new("Frame"), "Frame")
					stray.Parent = outside
					return Counter(UI)
				end
				local screens: { [string]: Headless.Screen } = {}
				screens.Broken = screen(Broken)
				screens.ReturnsNothing = function(): unknown
					return nil
				end
				screens.Counter = screen(Counter)
				screens.LeaksConnection = screen(LeaksConnection)
				screens.LeaksObject = screen(LeaksObject)
				local report = Headless.mountEach(facet, at, screens)
				expect(report.ok):toBe(false)
				local byName: { [string]: Headless.MountResult } = {}
				for _, result in report.results do
					byName[result.name] = result
				end
				expect(byName.Counter.ok):toBe(true)
				expect(byName.Broken.ok):toBe(false)
				expect(string.find(byName.Broken.failures[1], "Broken: the screen failed: ", 1, true) ~= nil):toBeTrueWith(
					byName.Broken.failures[1]
				)
				expect(string.find(byName.Broken.failures[1], "no data", 1, true) ~= nil):toBeTrueWith(
					byName.Broken.failures[1]
				)
				expect(
					string.find(byName.ReturnsNothing.failures[1], "the screen function returned nothing", 1, true)
						~= nil
				):toBeTrueWith(byName.ReturnsNothing.failures[1])
				expect(byName.LeaksObject.leaked.live):toBe(1)
				expect(byName.LeaksObject.failures[1]):toBe("LeaksObject: 1 object(s) were still alive after teardown")
				expect(byName.LeaksConnection.leaked.connections):toBe(1)
				expect(string.find(report.text, "FAILED LeaksConnection: 1 connection(s)", 1, true) ~= nil):toBeTrueWith(
					report.text
				)
				expect(string.find(report.text, "ok Counter", 1, true) ~= nil):toBeTrueWith(report.text)
			end,
		})

		verifyHarness:case(
			"mountEach reports a Sheet or an Alert that fails to build, then calls the caller's handler",
			{
				id = "headless_mount::mountEach surface failures",
				run = function()
					local heard: { string } = {}
					local screens: { [string]: Headless.Screen } = {}
					screens.Alert = screen(function(UI: FacetControls, presented: BooleanCell): Instance
						return UI.Alert "Stop" {
							isPresented = presented,
							title = "Stop",
							content = function(): Instance
								error("alert boom", 0)
							end,
						}
					end)
					screens.Counter = screen(Counter)
					screens.Sheet = screen(function(UI: FacetControls, presented: BooleanCell): Instance
						return UI.Sheet "Shop" {
							isPresented = presented,
							title = "Shop",
							content = function(): Instance
								error("content boom", 0)
							end,
						}
					end)
					local options: Headless.MountOptions = {
						app = {
							onError = function(problem: unknown)
								table.insert(heard, tostring(problem))
							end,
						},
					}
					local report = Headless.mountEach(facet, world(), screens, options)
					expect(report.ok):toBe(false)
					local byName: { [string]: Headless.MountResult } = {}
					for _, result in report.results do
						byName[result.name] = result
					end
					expect(byName.Counter.ok):toBe(true)
					local causes: { [string]: string } = { Alert = "alert boom", Sheet = "content boom" }
					for name, cause in causes do
						local result = byName[name]
						expect(result.ok):toBe(false)
						expect(#result.failures >= 1):toBe(true)
						local first = result.failures[1]
						expect(string.find(first, `{name}: a surface failed to build: `, 1, true) ~= nil):toBeTrueWith(
							first
						)
						expect(string.find(first, cause, 1, true) ~= nil):toBeTrueWith(first)
					end
					expect(#heard):toBe(2)
					expect(string.find(table.concat(heard, "|"), "alert boom", 1, true) ~= nil):toBe(true)
					expect(string.find(table.concat(heard, "|"), "content boom", 1, true) ~= nil):toBe(true)
					local quiet = Headless.mountEach(facet, world(), screens)
					expect(quiet.ok):toBe(false)
					expect(#quiet.failures >= 2):toBe(true)
				end,
			}
		)

		verifyHarness:case("mountEach names what stays under the mount parent and a dispose that fails", {
			id = "headless_mount::mountEach leftovers",
			run = function()
				local at = world()
				local screens: { [string]: Headless.Screen } = {}
				screens.LeavesChild = function(
					_controls: unknown,
					_presented: Headless.Cell,
					app: Headless.App
				): unknown
					local mounted = (app :: unknown) :: Facet.App
					local stray = (at.new("Folder") :: unknown) :: Folder
					stray.Name = "Stray"
					mounted.mount(function(): Instance
						return mounted.UI.Screen "Kept" {}
					end)
					local host = stray.Parent
					stray.Parent = (mounted.sheet().Parent :: Instance?) or host
					return mounted.UI.Screen "Root" {}
				end
				screens.BadCleanup = screen(function(UI: FacetControls): Instance
					Compose.cleanup(function()
						error("cleanup boom", 0)
					end)
					return Counter(UI)
				end)
				screens.BadDispose = function(_controls: unknown, _presented: Headless.Cell, app: Headless.App): unknown
					local mounted = (app :: unknown) :: Facet.App
					local done = false
					mounted.runtime.onFrame(function()
						if done then
							return
						end
						done = true
						mounted.mount(function(): Instance
							Compose.cleanup(function()
								error("second mount boom", 0)
							end)
							return mounted.UI.Screen "Second" {}
						end)
					end)
					return mounted.UI.Screen "Root" {}
				end
				screens.BadRuntime = function(_controls: unknown, _presented: Headless.Cell, app: Headless.App): unknown
					local mounted = (app :: unknown) :: Facet.App
					local runtime = mounted.runtime
					local dispose = runtime.dispose
					runtime.dispose = function(self: Facet.Runtime): ()
						dispose(self)
						error("runtime boom", 0)
					end
					return mounted.UI.Screen "Root" {}
				end
				local report = Headless.mountEach(facet, at, screens)
				expect(report.ok):toBe(false)
				local byName: { [string]: Headless.MountResult } = {}
				for _, result in report.results do
					byName[result.name] = result
				end
				local leftovers = table.concat(byName.LeavesChild.failures, "\n")
				expect(
					string.find(leftovers, "LeavesChild: 1 object(s) stayed under the mount parent: Stray", 1, true)
						~= nil
				):toBeTrueWith(leftovers)
				local cleanup = table.concat(byName.BadCleanup.failures, "\n")
				expect(string.find(cleanup, "BadCleanup: the screen failed: ", 1, true) ~= nil):toBeTrueWith(cleanup)
				expect(string.find(cleanup, "cleanup boom", 1, true) ~= nil):toBeTrueWith(cleanup)
				local dispose = table.concat(byName.BadDispose.failures, "\n")
				expect(string.find(dispose, "BadDispose: app.dispose failed: ", 1, true) ~= nil):toBeTrueWith(dispose)
				expect(string.find(dispose, "second mount boom", 1, true) ~= nil):toBeTrueWith(dispose)
				local runtime = table.concat(byName.BadRuntime.failures, "\n")
				expect(runtime):toBe("BadRuntime: runtime:dispose failed: runtime boom")
			end,
		})

		verifyHarness:case("mountEach refuses an empty registry", {
			id = "headless_mount::mountEach empty",
			run = function()
				local report = Headless.mountEach(facet, world(), {})
				expect(report.ok):toBe(false)
				expect(string.find(report.text, "no screens", 1, true) ~= nil):toBeTrueWith(report.text)
			end,
		})
	end)
end
