--!strict
local Verify = require("@verify/src/core")
local Lute = require("@verify/src/lute")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)

	local Facet = require("../src")
	local Headless = require("../src/headless")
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
				local runtime = Facet.Roblox.createRuntime(at.engine :: any)
				local app = Facet.app({ runtime = runtime, types = at.types :: any, parent = parent :: any })
				local stop, gui = app.mount(function(): Instance
					return Counter(app.UI)
				end)
				local counter: any = gui:FindFirstChild("Counter")
				counter:FindFirstChild("Add", true).Activated:Fire()
				expect(counter:FindFirstChild("Count", true).Text):toBe("Count: 1")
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
				local outside = at.new("Folder")
				local function Broken(_UI: FacetControls): Instance
					error("no data", 0)
				end
				local function LeaksConnection(UI: FacetControls): Instance
					local gui: any = at.services().GuiService
					gui:GetPropertyChangedSignal("TouchControlsEnabled"):Connect(function() end)
					return Counter(UI)
				end
				local function LeaksObject(UI: FacetControls): Instance
					local stray: any = at.new("Frame")
					stray.Parent = outside
					return Counter(UI)
				end
				local screens: { [string]: Headless.Screen } = {}
				screens.Broken = screen(Broken)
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
				expect(byName.LeaksObject.leaked.live):toBe(1)
				expect(byName.LeaksObject.failures[1]):toBe("LeaksObject: 1 object(s) were still alive after teardown")
				expect(byName.LeaksConnection.leaked.connections):toBe(1)
				expect(string.find(report.text, "FAILED LeaksConnection: 1 connection(s)", 1, true) ~= nil):toBeTrueWith(
					report.text
				)
				expect(string.find(report.text, "ok Counter", 1, true) ~= nil):toBeTrueWith(report.text)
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
