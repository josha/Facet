--!strict
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local commands = require("../../tools/facet/commands")
local Loader = require("../lib/loader")
local Run = require("../../tools/facet/lib/run")
local Files = require("../../tools/facet/lib/files")
local Json = require("../../tools/facet/lib/json")
local ControlProps = require("../../tools/facet/lib/control_props")

return function(harness: Verify.Harness)
	local test = Bdd.create(harness)
	local describe, it, expect = test.describe, test.it, test.expect

	it(
		"verify accepts BOM and mixed public reactive types and audits saved evidence without Studio",
		function(_own, context)
			local directory = Files.temporaryDirectory("facet-verify-consumer")
			context:defer(function()
				Files.remove(directory)
			end)
			local source = Files.join(directory, "main.client.luau")
			local project = Files.join(directory, "default.project.json")
			local dump = Files.join(directory, "dump.json")
			local text = [=[--!strict
local Facet = require(game.ReplicatedStorage.Packages.Facet)
local Compose = Facet.Compose
local app = Facet.app()
local UI = app.UI
local Host = Facet.host(app.runtime)
local UserInputService = game:GetService("UserInputService")
UserInputService.InputBegan:Connect(function() end)
UserInputService.InputBegan:Connect(function() end)
type Entry = { id: string, title: string }
local initial: { Entry } = {}
local entries = Compose.cell(initial)
local busy = Compose.cell(false)
local initialBalances: { [string]: number } = { Credits = 0 }
local balances = Compose.cell(initialBalances)
local key = Compose.cell("Credits")
app.mount(function()
        UI.VStack "Width" { width = "fill", align = "stretch", UI.Text "Child" { text = "Ready",} }
        UI.HStack "Height" { height = 64, align = "stretch", UI.Text "Child" { text = "Ready",} }
        UI.HStack "GrowWidth" { width = "fill", UI.Text "Child" { text = "Ready", UI.fill() } }
        UI.VStack "GrowHeight" { height = "fill", UI.Text "Child" { text = "Ready", UI.fill() } }
        UI.Text "NativeWidth" { text = "Ready", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }
        UI.Text "NativeHeight" { text = "Ready", Size = UDim2.fromOffset(0, 48), AutomaticSize = Enum.AutomaticSize.X }
        UI.Text "Fixed" { text = "Ready", Size = UDim2.fromOffset(160, 48), AutomaticSize = Enum.AutomaticSize.None }
        UI.VStack "ContainerOptions" { gap = "s", padding = "m", align = "center", distribute = "start", maxWidth = 480, UI.Text "Child" { text = "Ready",} }
        UI.Text "NativePadding" { text = "Ready", Host.UIPadding { PaddingLeft = UDim.new(0, 8) } }
        UI.Text "NativeLimit" { text = "Ready", Host.UISizeConstraint { MaxSize = Vector2.new(480, math.huge) } }
        UI.VStack "Width" { width = "fill", align = "stretch", UI.Button "Child" {} }
        UI.HStack "Height" { height = 64, align = "stretch", UI.Button "Child" {} }
        UI.HStack "GrowWidth" { width = "fill", UI.Button "Child" { UI.fill() } }
        UI.VStack "GrowHeight" { height = "fill", UI.Button "Child" { UI.fill() } }
        UI.Button "NativeWidth" { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }
        UI.Button "NativeHeight" { Size = UDim2.fromOffset(0, 48), AutomaticSize = Enum.AutomaticSize.X }
        UI.Button "Fixed" { Size = UDim2.fromOffset(160, 48), AutomaticSize = Enum.AutomaticSize.None }
        UI.VStack "ContainerOptions" { gap = "s", padding = "m", align = "center", distribute = "start", maxWidth = 480, UI.Button "Child" {} }
        UI.Button "NativePadding" { Host.UIPadding { PaddingLeft = UDim.new(0, 8) } }
        UI.Button "NativeLimit" { Host.UISizeConstraint { MaxSize = Vector2.new(480, math.huge) } }
    local spec: Facet.KeyedCollectionSpec<Entry, string> = {
        from = entries, key = "id", itemSize = 64,
        render = function(current)
            return UI.Button "Entry" {
                label = function(use: Facet.Use)
                    return use(current).title .. tostring(use(balances)[use(key)] or 0)
                end,
                enabled = function(use: Facet.Use) return not use(busy) end,
            }
        end,
    }
    return UI.Screen "Root" { UI.VirtualList "Entries" (spec) }
end)
]=]
			Files.write(source, "\239\187\191" .. text)
			Files.write(
				project,
				Json.encode({
					name = "Consumer",
					tree = {
						["$className"] = "DataModel",
						ReplicatedStorage = {
							Packages = {
								["$className"] = "Folder",
								Facet = { ["$path"] = Files.join(Files.cwd(), "src") },
							},
						},
						StarterPlayer = { StarterPlayerScripts = { Main = { ["$path"] = source } } },
					},
				})
			)
			local Look = require("../../tools/facet/lib/look")
			Files.write(dump, Look.sample(false))
			local command = {
				Run.lute(),
				"run",
				"tools/facet",
				"verify",
				source,
				"--project",
				project,
				"--out",
				Files.join(directory, "out"),
				"--static",
			}
			local static = Run.capture(command)
			expect(static.ok):toBeTrueWith(static.stdout .. static.stderr)
			expect(Files.read(source)):toBe(text)
			expect(string.find(static.stdout, "not checked (--static)", 1, true) ~= nil):toBeTrueWith(static.stdout)
			expect(string.find(static.stdout, "facet lint:", 1, true) == nil):toBeTrueWith(static.stdout)
			expect(string.find(static.stdout, "verify: PASS", 1, true) ~= nil):toBeTrueWith(static.stdout)
			expect(string.find(static.stdout, "Let controls own activation", 1, true) ~= nil):toBeTrueWith(
				static.stdout
			)
			table.remove(command)
			for _, argument in { "--dump", dump, "--device", "desktop" } do
				table.insert(command, argument)
			end
			local saved = Run.capture(command)
			expect(string.find(saved.stdout, "saved evidence only", 1, true) ~= nil):toBeTrueWith(saved.stdout)
			expect(
				string.find(
					saved.stdout,
					"warning [raw-input] 2 finding(s); read artifacts/facet-lint/report.txt",
					1,
					true
				) ~= nil
			):toBeTrueWith(saved.stdout)
			expect({
				output = "saved",
				found = string.find(saved.stdout, "Let controls own activation", 1, true),
			}):toEqual({ output = "saved" })
			Files.write(dump, Look.sample(true))
			local weak = Run.capture(command)
			expect(not weak.ok):toBeTrueWith(weak.stdout)
			expect(string.find(weak.stdout, "verify: FAIL", 1, true) ~= nil):toBeTrueWith(weak.stdout)
			expect(string.find(weak.stdout, "[text-truncated]", 1, true) ~= nil):toBeTrueWith(weak.stdout)
			expect({ output = "weak", found = string.find(weak.stdout, "Let controls own activation", 1, true) }):toEqual({
				output = "weak",
			})
			local children: { string } = {}
			for index = 1, 8 do
				table.insert(children, ('UI.Text { Name = "Bad%d", text = 1 },'):format(index))
			end
			Files.write(
				source,
				text .. "\napp.mount(function() return UI.VStack {\n" .. table.concat(children, "\n") .. "\n} end)\n"
			)
			local invalid =
				Run.capture({ Run.lute(), "run", "tools/facet", "lint", source, "--types", "--project", project })
			expect(not invalid.ok):toBeTrueWith(invalid.stdout .. invalid.stderr)
			expect(string.find(invalid.stdout, "and 3 more", 1, true) ~= nil):toBeTrueWith(invalid.stdout)
			expect({ output = "invalid", found = string.find(invalid.stdout, "Available overloads", 1, true) }):toEqual({
				output = "invalid",
			})
			expect({ output = "invalid", found = string.find(invalid.stdout, "None of the overloads", 1, true) }):toEqual({
				output = "invalid",
			})
			local report = Files.read("artifacts/facet-lint/report.txt")
			local _, widths = string.gsub(report, "error %[types%]", "")
			expect(widths):toBe(8)
			Files.write(source, text .. '\nUI.VirtualList(42, "BadList")\n')
			local overloaded =
				Run.capture({ Run.lute(), "run", "tools/facet", "lint", source, "--types", "--project", project })
			expect(overloaded.ok):toBe(false)
			local overloads = Files.read("artifacts/facet-lint/report.txt")
			expect(string.find(overloads, "error [types]", 1, true) ~= nil):toBeTrueWith(overloads)
		end
	)

	it("author docs bound broad reads and return paths for a batch", function()
		local compact = Run.capture({
			Run.lute(),
			"run",
			"tools/facet",
			"docs",
			"Screen",
			"Sheet",
			"VStack",
			"HStack",
			"Text",
			"Button",
			"VirtualGrid",
			"Card",
			"Notice",
			"Sheet and overlay focus",
			"Selection and gamepad focus",
			"Typed collections",
		})
		expect(compact.ok):toBe(true)
		expect(#compact.stdout <= 4096):toBe(true)
		expect(string.find(compact.stdout, "Open one path", 1, true) ~= nil):toBe(true)
		local full = Run.capture({ Run.lute(), "run", "tools/facet", "docs", "VirtualList", "VirtualGrid", "--full" })
		expect(full.ok):toBe(true)
		local _, lists = string.gsub(full.stdout, "VirtualList.card %-", "")
		local _, grids = string.gsub(full.stdout, "VirtualGrid.card %-", "")
		expect(lists):toBe(1)
		expect(grids):toBe(1)
		expect(string.find(full.stdout, "```luau", 1, true) == nil):toBe(true)
		local card = Run.capture({ Run.lute(), "run", "tools/facet", "docs", "VirtualGrid.card" })
		expect(card.ok):toBe(true)
		expect(string.find(card.stdout, "minColumnWidth", 1, true) ~= nil):toBe(true)
	end)

	it("author setup and task recipes fit a short first read", function()
		local info = Run.capture({ Run.lute(), "run", "tools/facet", "info" })
		expect(info.ok):toBe(true)
		expect(#info.stdout < 3200):toBe(true)
		local recipes = Run.capture({ Run.lute(), "run", "tools/facet", "docs", "Tasks.collection-detail" })
		expect(recipes.ok):toBe(true)
		expect(#recipes.stdout <= 2048):toBe(true)
		expect(string.find(recipes.stdout, "Facet.ReadOnlyValue<Item>", 1, true) ~= nil):toBe(true)
	end)

	it("lint keeps all error locations and full details when it shortens cyclic type errors", function(_own, context)
		local temporary = Files.temporaryDirectory("facet-lint-output")
		local directory = Files.join("artifacts/verify", Files.name(temporary))
		Files.remove(temporary)
		context:defer(function()
			Files.remove(directory)
		end)
		local source = Files.join(directory, "fault.luau")
		local project = Files.join(directory, "default.project.json")
		Files.write(
			source,
			[=[--!strict
local Facet = require(game.ReplicatedStorage.Packages.Facet)
local app = Facet.app()
local UI = app.UI
type Entry = { id: string, title: string }
local entries: { Entry } = {}
local initial: { name: string, enabled: boolean }? = nil
local state = Facet.Compose.cell(initial)
local wrong: Facet.ReadOnlyValue<Entry> = state
app.mount(function()
    local spec: Facet.KeyedCollectionSpec<Entry, string> = {
        from = Facet.Compose.cell(entries), key = "id", itemSize = 64,
        render = function(current)
            return UI.Text "Status" {
                text = function(use)
                    local entry, snapshot = use(current), use(state)
                    return if snapshot then snapshot.name .. entry.title else "Waiting"
                end,
            }
        end,
    }
    return UI.VirtualList "Entries" (spec)
end)
]=]
		)
		Files.write(
			project,
			Json.encode({
				name = "LintOutput",
				tree = {
					["$className"] = "DataModel",
					ReplicatedStorage = {
						Packages = {
							["$className"] = "Folder",
							Facet = { ["$path"] = Files.join(Files.cwd(), "src") },
						},
					},
					StarterPlayer = {
						StarterPlayerScripts = { Fault = { ["$path"] = Files.join(Files.cwd(), source) } },
					},
				},
			})
		)
		local argv = { Run.lute(), "run", "tools/facet", "lint", source, "--types", "--project", project }
		local compact = Run.capture(argv)
		table.insert(argv, "--verbose")
		local full = Run.capture(argv)
		expect(compact.ok):toBe(false)
		expect(full.ok):toBe(false)
		expect(string.find(compact.stdout, "function(use: Facet.Use)", 1, true) ~= nil):toBeTrueWith(
			compact.stdout .. compact.stderr
		)
		expect(string.find(compact.stdout, "[shortened]", 1, true) ~= nil):toBeTrueWith(
			compact.stdout .. compact.stderr
		)
		expect(#compact.stdout < #full.stdout):toBeTrueWith(
			`compact={#compact.stdout}, full={#full.stdout}\n{full.stdout}`
		)
		local report = Files.read("artifacts/facet-lint/report.txt")
		local _, reportLocations = string.gsub(report, ": error %[types%]", "")
		local _, fullLocations = string.gsub(full.stdout, ": error %[types%]", "")
		expect(reportLocations):toBe(fullLocations)
		expect(string.find(compact.stdout, "artifacts/facet-lint/report.txt", 1, true) ~= nil):toBeTrueWith(
			compact.stdout
		)
		expect(string.match(report, "t%d+ where t%d+ =") ~= nil):toBeTrueWith(report)
	end)

	it("the public surface checker detects removed, added and changed exports", function()
		local result = Run.capture({ Run.lute(), "run", "tools/engine/check_public_surface.luau", "--selftest" })
		expect(result.ok):toBe(true)
		expect(string.find(result.stdout, "SELFTEST PASS", 1, true) ~= nil):toBe(true)
	end)

	it("property origins use table syntax and refresh between scans", {
		id = "tools/commands::props::syntax and freshness",
		run = function(_own, context)
			local root = Files.temporaryDirectory("facet-prop-syntax")
			context:defer(function()
				Files.remove(root)
			end)
			local paths: { [string]: boolean } = { ["src/ui/engine_types.luau"] = true }
			for _, family in ControlProps.FAMILIES do
				for _, module in family.modules do
					paths["src/ui/" .. string.sub(module, 3) .. ".luau"] = true
				end
			end
			for path in paths do
				Files.copy(path, Files.join(root, path))
			end
			local path = Files.join(root, "src/ui/input_types.luau")
			local source = Files.text(path)
			local header = "export type EnabledOptions%s*=%s*{"
			local function withFields(fields: string): string
				return (
					string.gsub(source, header, function()
						return "export type EnabledOptions = {" .. fields
					end, 1)
				)
			end
			Files.write(
				path,
				withFields([[
	astProbe: <T>(value: { nestedProbe: T, labelProbe: "},<" }) -> (T, string);
	astOther: { [string]: { value: number } };
]])
			)
			local origins = ControlProps.optionOrigins(root)
			expect(origins.ButtonProps.astProbe):toBe("EnabledOptions")
			expect(origins.ButtonProps.astOther):toBe("EnabledOptions")
			expect(origins.ButtonProps.nestedProbe):toBe(nil)
			expect(origins.ButtonProps.labelProbe):toBe(nil)
			Files.write(path, withFields(" astReplacement: boolean;\n"))
			local refreshed = ControlProps.optionOrigins(root)
			expect(refreshed.ButtonProps.astProbe):toBe(nil)
			expect(refreshed.ButtonProps.astReplacement):toBe("EnabledOptions")
			expect(ControlProps.optionOrigins(".").ButtonProps.astReplacement):toBe(nil)
			for _, definition in { "{} & {}", "{} | {}", "string" } do
				local renamed = string.gsub(source, "export type EnabledOptions", "type OriginalEnabledOptions", 1)
				Files.write(path, "export type EnabledOptions = " .. definition .. "\n" .. renamed)
				local ok, problem = pcall(ControlProps.optionOrigins, root)
				expect(ok):toBe(false)
				expect(string.find(tostring(problem), "must be one table type", 1, true) ~= nil):toBe(true)
			end
		end,
	})

	it("module loader resolves an explicit Luau file before directory candidates", {
		id = "tools/commands::loader::explicit Luau file",
		run = function()
			local loader = Loader.new()
			local explicit = loader.require("src/ui/rich_text.luau")
			expect(loader.require("src/ui/rich_text")):toBe(explicit)
			expect(type(explicit)):toBe("table")
		end,
	})

	it("module loader reports a missing explicit Luau file", {
		id = "tools/commands::loader::missing Luau file",
		run = function()
			local ok, failure = pcall(Loader.new().require, "tests/lib/missing-macos-loader-fixture.luau")
			expect(ok):toBe(false)
			expect(string.find(tostring(failure), "no module at ", 1, true) ~= nil):toBe(true)
		end,
	})

	for _, command in commands do
		local register = command.register
		if register then
			describe(command.name, function()
				register(harness, "tools/commands::" .. command.name .. "::")
			end)
		end
	end
end
