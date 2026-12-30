--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")

return function(harness: Verify.Harness)
	local Facet = require("../src")
	local Editor = require("../src/vendor/compose/design-editor")
	local workspace = require("./compose_design_host_fixtures").workspace
	local button = require("./compose_design_host_fixtures").button
	local label = require("./compose_design_host_fixtures").label

	harness:case("opens two registered Designs and eight sample states through editor commands and controls", {
		id = "compose_design_host::registry samples and previews",
		run = function(test: Verify.Context)
			local host = workspace(test)
			local captured: { string } = {}
			local options: Facet.DesignStudioOptions = {
				registry = host.options.registry,
				samples = host.options.samples,
				capture = function(name: string, frame: Facet.DesignStudioFrame): { string }
					table.insert(captured, name .. "/" .. frame.device.id)
					return { "captures/" .. name .. ".png" }
				end,
			}
			local kit = host.surface.composeDesign(options)
			Verify.expect(host.created()):toBe(0)
			local editor = kit.edit(host.parent, "Emblem")
			test:defer(editor.dispose)
			Verify.expect(host.created()):toBe(1)
			Verify.expect(#host.parent:GetChildren()):toBe(1)
			local read = editor.execute({ action = "Read" })
			Verify.expect(read.ok):toBe(true)
			Verify.expect(read.design):toBe("Emblem")
			Verify.expect(read.previews.Sample):toBe("Emblem/Ready")
			Verify.expect(#read.previewChoices.Sample):toBe(8)
			for _, sample in options.samples do
				local choice = sample.design .. "/" .. sample.name
				local result = editor.execute({ action = "Preview", name = "Sample", choice = choice })
				Verify.expect(result.ok):toBe(true)
				Verify.expect(result.design):toBe("Emblem")
				Verify.expect(result.previews.Sample):toBe(choice)
				Verify.expect(label(editor)):toBe(sample.props.label)
			end
			for _, choice in read.previewChoices.Sample do
				host.engine.environment.fire(button(editor, "Sample"), "Activated")
				local result = editor.execute({ action = "Read" })
				Verify.expect(result.previews.Sample):toBe(choice)
				Verify.expect(button(editor, "Sample").Text):toBe(choice)
				Verify.expect(label(editor)):toBe(string.gsub(choice, "/", " "))
			end
			for _, id in read.devices do
				local result = editor.execute({ action = "Device", id = id })
				Verify.expect(result.ok):toBe(true)
				Verify.expect(result.device):toBe(id)
				Verify.expect(editor.canvas.current().device.id):toBe(id)
				Verify.expect(label(editor)):toBe("Bulletin Failed")
			end
			for _, id in read.devices do
				host.engine.environment.fire(button(editor, "Device"), "Activated")
				Verify.expect(editor.execute({ action = "Read" }).device):toBe(id)
				Verify.expect(button(editor, "Device").Text):toBe(editor.canvas.current().device.name)
			end
			for _, name in { "Theme", "Text size" } do
				local choices = read.previewChoices[name]
				for _, choice in choices do
					local result = editor.execute({ action = "Preview", name = name, choice = choice })
					Verify.expect(result.ok):toBe(true)
					Verify.expect(result.previews[name]):toBe(choice)
					Verify.expect(button(editor, name).Text):toBe(choice)
					if name == "Text size" then
						Verify.expect(host.environments[#host.environments].preferredTextSize:peek()):toBe(choice)
					else
						for _, frame in editor.canvas.frames() do
							local sheet = assert(
								VerifyRoblox.assertInstance(frame.root):FindFirstChildWhichIsA("StyleSheet", true)
							)
							assert(sheet)
							local surface = assert(sheet.Parent)
							Verify.expect(surface.Name):toBe("FacetTheme")
							Verify.expect(surface:HasTag("facet-surface")):toBe(true)
							for _, palette in host.surface.themes.neutralPackage().style.themes do
								if palette.name == choice then
									local background = palette.colors.surface
									Verify.expect(sheet:GetAttribute("FacetColor_surface"))
										:toBe(host.engine.types.Color3.new(background.r, background.g, background.b))
									local color = palette.colors.content
									Verify.expect(sheet:GetAttribute("FacetColor_content"))
										:toBe(host.engine.types.Color3.new(color.r, color.g, color.b))
								end
							end
						end
					end
				end
				for _, choice in choices do
					host.engine.environment.fire(button(editor, name), "Activated")
					Verify.expect(editor.execute({ action = "Read" }).previews[name]):toBe(choice)
					Verify.expect(button(editor, name).Text):toBe(choice)
				end
			end
			local capture = editor.execute({ action = "Capture", name = "HostSample" })
			Verify.expect(capture.ok):toBe(true)
			Verify.expect(capture.files[1]):toBe("captures/HostSample.png")
			Verify.expect(captured[1]):toBe("HostSample/" .. editor.canvas.current().device.id)
			host.engine.environment.fire(button(editor, "Capture"), "Activated")
			Verify.expect(#captured):toBe(2)
			local invalid = editor.execute({ action = "Preview", name = "Sample", choice = "Missing" })
			Verify.expect(invalid.ok):toBe(false)
			Verify.expect(invalid.previews.Sample):toBe("Bulletin/Failed")
			Verify.expect(editor.execute({ action = "Close" }).closed):toBe(true)
			Verify.expect(#host.parent:GetChildren()):toBe(0)
			Verify.expect(editor.execute({ action = "Read" }).closed):toBe(true)
			Verify.expect(editor.execute({ action = "Close" }).ok):toBe(true)
			Verify.expect(editor.execute({ action = "Device", id = read.devices[1] }).ok):toBe(false)
			Verify.expect(host.created()):toBe(1)
			Verify.expect(host.disposed()):toBe(1)
		end,
	})

	harness:case("uses configured stages and previews and closes from its visible control", {
		id = "compose_design_host::configured previews and visible close",
		run = function(test: Verify.Context)
			local host = workspace(test)
			local options: Facet.DesignStudioOptions = {
				registry = host.options.registry,
				samples = host.options.samples,
				stages = { Editor.devices.get("monitor"), Editor.devices.get("phone-portrait") },
				themes = { "Dark", "Light" },
				textSizes = { "Largest", "Medium" },
			}
			local editor = host.surface.composeDesign(options).edit(host.parent, "Bulletin")
			test:defer(editor.dispose)
			local read = editor.execute({ action = "Read" })
			Verify.expect(read.design):toBe("Bulletin")
			Verify.expect(read.device):toBe("monitor")
			Verify.expect(#read.devices):toBe(2)
			Verify.expect(read.previews.Theme):toBe("Dark")
			Verify.expect(read.previews["Text size"]):toBe("Largest")
			Verify.expect(#read.previewChoices["Text size"]):toBe(2)
			Verify.expect(label(editor)):toBe("Bulletin Ready")
			host.engine.environment.fire(button(editor, "Device"), "Activated")
			Verify.expect(editor.execute({ action = "Read" }).device):toBe("phone-portrait")
			host.engine.environment.fire(button(editor, "Theme"), "Activated")
			host.engine.environment.fire(button(editor, "Text size"), "Activated")
			Verify.expect(editor.execute({ action = "Read" }).previews.Theme):toBe("Light")
			Verify.expect(editor.execute({ action = "Read" }).previews["Text size"]):toBe("Medium")
			host.engine.environment.fire(button(editor, "Close"), "Activated")
			Verify.expect(editor.execute({ action = "Read" }).closed):toBe(true)
			Verify.expect(#host.parent:GetChildren()):toBe(0)
			Verify.expect(host.disposed()):toBe(1)
		end,
	})

	harness:case("opens a host workspace with its own kinds and design tokens and no registry", {
		id = "compose_design_host::host extension and tokens",
		run = function(test: Verify.Context)
			local host = workspace(test)
			local kind: Facet.DesignKind = {
				fields = { label = { type = "string" } },
				defaults = { label = "Emblem" },
				children = "none",
				category = "Game",
				call = "Game.Emblem",
				build = function(
					props: { [string]: Facet.DesignResolved },
					_children: { unknown },
					name: string
				): unknown
					local label = props.label.literal
					assert(type(label) == "string")
					return { name = name, label = label }
				end,
			}
			local options: Facet.DesignStudioOptions = {
				extension = { kinds = { Emblem = kind }, prelude = { 'local Game = require "../GameComponents"' } },
				tokens = { path = "T.", require = 'local T = require "../DesignTokens"' },
				resolveToken = function(name: string): Facet.DesignResolved
					assert(name == "space.md", "Unknown token: " .. name)
					return { literal = 17 }
				end,
				tokenPaths = { "space.md" },
			}
			local editor = host.surface.composeDesign(options).edit(host.parent, "Badge")
			test:defer(editor.dispose)
			Verify.expect(editor.execute({ action = "Read" }).design):toBe("Badge")
			local library = editor.session.library
			Verify.expect(library.kinds.Emblem ~= nil):toBe(true)
			local Design = host.surface.design().Design
			local emblem = Design.document.new("Badge", library, "Emblem")
			local code = Design.emit(emblem, library)
			for _, expected in { 'local Game = require "../GameComponents"', 'Game.Emblem "Emblem"' } do
				Verify.expect(string.find(code, expected, 1, true) ~= nil):toBe(true)
			end
			Verify.expect(Design.emit(Design.parse(code, library), library)):toBe(code)
			local stack = Design.document.new("Spaced", library, "VStack")
			stack = Design.document.change(stack, library, "n1", "gap", { token = "space.md" })
			local spaced = Design.emit(stack, library)
			for _, expected in { 'local T = require "../DesignTokens"', "T.space.md" } do
				Verify.expect(string.find(spaced, expected, 1, true) ~= nil):toBe(true)
			end
			Verify.expect(Design.emit(Design.parse(spaced, library), library)):toBe(spaced)
			editor.dispose()
			Verify.expect(#host.parent:GetChildren()):toBe(0)
			local source = spaced
			local fresh = workspace(test)
			local linked = fresh.surface.composeDesign(options).edit(fresh.parent, "Spaced", {
				read = function(): string
					return source
				end,
				write = function(_expected: string, generated: string): boolean
					source = generated
					return true
				end,
				watch = function(): () -> ()
					return function() end
				end,
			})
			test:defer(linked.dispose)
			local stage = VerifyRoblox.assertInstance(assert(linked.canvas.current().stage).nodes.n1)
			local layout = assert(stage:FindFirstChildWhichIsA("UIListLayout"))
			Verify.expect(layout.Padding):toBe(fresh.engine.types.UDim.new(0, 17))
			Verify.expect(source):toBe(spaced)
			linked.dispose()
			Verify.expect(#fresh.parent:GetChildren()):toBe(0)
		end,
	})

	harness:case("builds host kinds with the workspace theme motion in every editor render", {
		id = "compose_design_host::host kinds inherit workspace theme motion",
		run = function(test: Verify.Context)
			local host = workspace(test)
			local neutral = host.surface.themes.neutralPackage()
			local definition = table.clone(neutral)
			definition.identity = {
				id = "host-motion",
				displayName = "Host motion",
				version = "1",
				schemaVersion = neutral.schema,
			}
			definition.metrics = table.clone(neutral.metrics)
			definition.metrics.motion = table.clone(neutral.metrics.motion)
			local durations = table.clone(assert(neutral.metrics.motion.durations))
			durations.hostSweep = 0.75
			definition.metrics.motion.durations = durations
			local theme, report = Nodes.invoke(host.surface.themes.define, definition)
			Verify.expect(report.ok):toBe(true)
			local package = assert(theme)
			local builds = 0
			local failures: { string } = {}
			local kind: Facet.DesignKind = {
				fields = { label = { type = "string" } },
				defaults = { label = "Sweep" },
				children = "none",
				category = "Game",
				call = "Game.Sweep",
				build = function(
					_props: { [string]: Facet.DesignResolved },
					_children: { unknown },
					name: string
				): unknown
					builds += 1
					local ok, result = pcall(function(): unknown
						local UI = host.surface.controls(host.runtime)
						UI.sequence({ steps = { { duration = "hostSweep" } } })
						return UI.Text(name) { text = "Sweep" }
					end)
					if not ok then
						table.insert(failures, tostring(result))
						error(result, 0)
					end
					return result
				end,
			}
			local editor = host.surface
				.composeDesign({
					extension = { kinds = { Sweep = kind } },
					theme = package,
					stages = Editor.devices.all,
				})
				.edit(host.parent, "Sweeping")
			test:defer(editor.dispose)
			local Design = host.surface.design().Design
			local document = Design.document.new("Sweeping", editor.session.library, "VStack")
			document = Design.document.insert(document, editor.session.library, "n1", "Sweep")
			editor.session.document:set(document)
			local function step(label: string, result: Facet.DesignStudioResult)
				Verify.expect(`{label}: {if result.ok then "ok" else result.problem}`):toBe(`{label}: ok`)
			end
			for _, palette in package.style.themes do
				step(palette.name, editor.execute({ action = "Preview", name = "Theme", choice = palette.name }))
				for _, device in editor.execute({ action = "Read" }).devices do
					step(device, editor.execute({ action = "Device", id = device }))
				end
			end
			step("Rename", editor.execute({ action = "Rename", name = "Swept" }))
			Verify.expect(table.concat(failures, "\n")):toBe("")
			Verify.expect(editor.execute({ action = "Read" }).problem):toBe(nil)
			Verify.expect(builds > 1):toBe(true)
		end,
	})

	harness:case("retains the base Facet workspace and exposes its editor", {
		id = "compose_design_host::base workspace editor",
		run = function(test: Verify.Context)
			local host = workspace(test)
			local editor = host.surface.composeDesign().edit(host.parent, "Panel")
			test:defer(editor.dispose)
			Verify.expect(editor.execute({ action = "Read" }).design):toBe("Panel")
			Verify.expect(editor.session.library.name):toBe("Facet")
			Verify.expect(editor.session.document:peek().root.kind):toBe("Screen")
			Verify.expect(editor.execute({ action = "Capture", name = "Panel" }).ok):toBe(false)
			editor.dispose()
			Verify.expect(#host.parent:GetChildren()):toBe(0)
			Verify.expect(host.disposed()):toBe(1)
		end,
	})

	harness:case("rejects invalid host configuration and releases failed workspaces", {
		id = "compose_design_host::invalid configuration cleanup",
		run = function(test: Verify.Context)
			local host = workspace(test)
			local unknown: Facet.DesignStudioOptions = {
				registry = host.options.registry,
				samples = { { design = "Missing", name = "Ready", props = {} } },
			}
			Verify.expect(pcall(host.surface.composeDesign, unknown)):toBe(false)
			local duplicate: Facet.DesignStudioOptions = {
				registry = host.options.registry,
				samples = { host.options.samples[1], host.options.samples[1] },
			}
			Verify.expect(pcall(host.surface.composeDesign, duplicate)):toBe(false)
			local options: Facet.DesignStudioOptions = {
				registry = host.options.registry,
				samples = host.options.samples,
			}
			options.stages = {}
			Verify.expect(pcall(host.surface.composeDesign, options)):toBe(false)
			options.stages = nil
			options.resolution = { X = -1, Y = 540 }
			Verify.expect(pcall(host.surface.composeDesign, options)):toBe(false)
			options.resolution = { X = 960, Y = 540 }
			options.stages = { Editor.devices.get("monitor") }
			Verify.expect(pcall(host.surface.composeDesign, options)):toBe(false)
			options.resolution = nil
			options.stages = nil
			options.themes = { "Missing" }
			local valid, problem = pcall(host.surface.composeDesign, options)
			Verify.expect(valid):toBe(false)
			Verify.expect(string.find(tostring(problem), "Unknown workspace theme: Missing", 1, true) ~= nil):toBe(true)
			local theme = host.surface.themes.neutralPackage()
			local invalidThemes: { { string | Facet.DesignStudioTheme } } = {
				{},
				{ { name = "", theme = theme } },
				{ "Dark", { name = "Dark", theme = theme } },
				{ { name = "Same", theme = theme }, { name = "Same", theme = theme } },
			}
			for _, choices in invalidThemes do
				options.themes = choices
				Verify.expect(pcall(host.surface.composeDesign, options)):toBe(false)
			end
			options.themes = nil
			options.textSizes = { "Missing" }
			Verify.expect(pcall(host.surface.composeDesign, options)):toBe(false)
			options.textSizes = nil
			local kit = host.surface.composeDesign(options)
			Verify.expect(pcall(function()
				return kit.edit(host.parent, "Missing")
			end)):toBe(false)
			Verify.expect(host.created()):toBe(0)
			options.samples[1].props.label = 42
			Verify.expect(pcall(function()
				return kit.edit(host.parent, "Emblem")
			end)):toBe(false)
			Verify.expect(host.created()):toBe(1)
			Verify.expect(host.disposed()):toBe(1)
			Verify.expect(#host.parent:GetChildren()):toBe(0)
			local collision = workspace(test)
			local conflict: Facet.DesignStudioOptions = {
				registry = { Text = collision.options.registry.Emblem },
				samples = { { design = "Text", name = "Ready", props = { label = "Ready" } } },
			}
			local conflicting = collision.surface.composeDesign(conflict)
			Verify.expect(pcall(function()
				return conflicting.edit(collision.parent, "Text")
			end)):toBe(false)
			Verify.expect(collision.created()):toBe(1)
			Verify.expect(collision.disposed()):toBe(1)
			Verify.expect(#collision.parent:GetChildren()):toBe(0)
		end,
	})
end
