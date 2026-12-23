--!strict
local Nodes = require("./lib/nodes")

local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")
local Lute = require("@verify/src/lute")

type HostModules = typeof(require("./fixtures/design_host_modules"))

return function(harness: Verify.Harness)
	local Facet = require("../src")
	local Editor = require("../src/vendor/compose/design-editor")
	local engines = require("./lib/native_engine")
	local Loader = require("./lib/loader")

	local function workspace(test: Verify.Context)
		local engine = engines.new()
		local globals = (table.clone(engine.types) :: unknown) :: { [string]: unknown }
		local services: { [string]: unknown } = {}
		local function service(name: string): unknown
			if name == "CollectionService" then
				return nil
			end
			if not services[name] then
				services[name] = engine.new(name)
			end
			return services[name]
		end
		globals.game = {
			GetService = function(_self: unknown, name: string): unknown
				return service(name)
			end,
		}
		local loader = Lute.loader.new({
			globals = globals,
			files = Loader.mounted(),
		})
		local modules = loader.require("tests/fixtures/design_host_modules") :: HostModules
		local loaded = modules.Facet
		local runtime = loaded.Roblox.createRuntime(engine)
		local dispose = runtime.dispose
		local disposed = 0
		runtime.dispose = function(self)
			disposed += 1
			dispose(self)
		end
		test:defer(function()
			runtime:dispose()
		end)
		local roblox = table.clone(loaded.Roblox)
		local created = 0
		roblox.createRuntime = function()
			created += 1
			return runtime
		end
		roblox.designEnvironment = function()
			local types = engine.types
			return loaded.Roblox.designEnvironment({
				service = service,
				values = {
					vector2 = types.Vector2.new,
					vector3 = types.Vector3.new,
					udim = types.UDim.new,
					udim2 = types.UDim2.new,
					color = types.Color3.new,
					font = function(family: string, weight: string): unknown
						return types.Font.new(family, types.Enum.FontWeight:FromName(weight))
					end,
					enum = function(name: string, item: string): unknown
						return types.Enum[name][item]
					end,
					cframe = function(): unknown
						return types.CFrame.new()
					end,
					raycastParams = function(): unknown
						return nil
					end,
				},
			})
		end
		local surface = loaded.bind(loaded.Compose, roblox)
		surface.designEditor(function(): Facet.DesignEditorModule
			return modules.Editor
		end)
		local registry: { [string]: Facet.DesignRegistered } = {}
		local samples: { Facet.DesignStudioSample } = {}
		local environments: { Facet.Environment } = {}
		for _, name in { "Emblem", "Bulletin" } do
			local inputs: { Facet.DesignInput } = {
				{ id = "label", kind = "value", type = "string", required = true, preview = "Ready" },
			}
			registry[name] = {
				contract = {
					inputs = inputs,
					outputs = {},
				},
				call = "Components." .. name,
				prelude = { "local Components = require(game.ReplicatedStorage.Components)" },
				build = function(controls: unknown, props: { [string]: unknown }, nodeName: string): unknown
					local UI = controls :: Facet.Controls
					local label = props.label
					assert(type(label) == "string")
					table.insert(environments, UI.environment())
					return UI.Text(nodeName) { text = label }
				end,
			}
			for _, state in { "Ready", "Busy", "Empty", "Failed" } do
				table.insert(samples, { design = name, name = state, props = { label = name .. " " .. state } })
			end
		end
		local parent = engine.new("ScreenGui")
		test:defer(function()
			parent:Destroy()
		end)
		return {
			surface = surface,
			engine = engine,
			runtime = runtime,
			parent = parent,
			services = services,
			environments = environments,
			options = { registry = registry, samples = samples },
			created = function(): number
				return created
			end,
			disposed = function(): number
				return disposed
			end,
		}
	end

	local function button(editor: Facet.DesignStudioEditor, name: string): VerifyRoblox.Instance
		local root = VerifyRoblox.assertInstance(editor.root)
		local found = root:FindFirstChild(name, true)
		assert(found and found:IsA("TextButton"), "Missing visible control: " .. name)
		Verify.expect(found.Visible):toBe(true)
		return found
	end

	local function label(editor: Facet.DesignStudioEditor): string
		local stage = assert(editor.canvas.current().stage)
		local text = VerifyRoblox.assertInstance(assert(stage.nodes.n1))
		local value = text.Text
		assert(type(value) == "string")
		return value
	end

	harness:suite("host Compose Design workspace", function()
		harness:case("fills only the selected linked design's slot on its device", {
			id = "compose_design_host::linked slot samples",
			run = function(test: Verify.Context)
				local author = workspace(test)
				local draft = author.surface.composeDesign().edit(author.parent, "Panel")
				local Design = author.surface.design().Design
				local library = draft.session.library
				local doc = Design.document.new("Panel", library, "VStack")
				local input: Facet.DesignInput = { id = "content", kind = "value", type = "slot", required = true }
				table.insert(doc.contract.inputs, input)
				local linked = Design.document.insertSlot(doc, library, "n1", "content")
				local source = Design.emit(linked, library)
				draft.dispose()
				local host = workspace(test)
				local Host = host.runtime.constructors
				local kit = host.surface.composeDesign({
					slotSamples = {
						Panel = {
							content = function(
								projected: Facet.DesignLibrary,
								device: Facet.DesignStudioStage
							): unknown
								assert(projected.kinds.Text and device.id ~= "")
								return Host.Frame({ Name = "LinkedContent" })
							end,
						},
						Other = {
							content = function(): unknown
								error("Used a different design's content")
							end,
						},
					},
				})
				local editor = kit.edit(host.parent, "Panel", {
					read = function(): string
						return source
					end,
					write = function(): boolean
						error("Preview wrote the linked source")
					end,
					watch = function(): () -> ()
						return function() end
					end,
				})
				test:defer(editor.dispose)
				local canvas = assert(host.parent:FindFirstChild("FacetTheme", true))
				Verify.expect(canvas:FindFirstChild("LinkedContent", true) ~= nil):toBe(true)
				editor.dispose()
				Verify.expect(#host.parent:GetChildren()):toBe(0)
			end,
		})

		harness:case("keeps a presented dialog inside the device canvas", {
			id = "compose_design_host::device overlay parent",
			run = function(test: Verify.Context)
				local author = workspace(test)
				local kit = author.surface.composeDesign()
				local draft = kit.edit(author.parent, "Emblem")
				local Design = author.surface.design().Design
				local doc = Design.document.new("Emblem", draft.session.library, "Dialog")
				doc.root.props.actionLabel = nil
				doc.root.props.actions = { literal = { { id = "save", label = "Save" } } }
				local source = Design.emit(doc, draft.session.library)
				draft.dispose()
				local host = workspace(test)
				local editor = host.surface.composeDesign().edit(host.parent, "Emblem", {
					read = function(): string
						return source
					end,
					write = function(): boolean
						return false
					end,
					watch = function(): () -> ()
						return function() end
					end,
				})
				test:defer(editor.dispose)
				local canvas = Nodes.as(host.parent:FindFirstChild("FacetTheme", true), "Frame")
				local overlay = assert(host.parent:FindFirstChild("OverlayArrival", true), "missing overlay")
				Verify.expect(overlay:IsDescendantOf(canvas)):toBe(true)
				Verify.expect(canvas.ClipsDescendants):toBe(true)
				Verify.expect(overlay:FindFirstChild("ActionLabel", true) == nil):toBe(true)
				Verify.expect(overlay:FindFirstChild("save", true) ~= nil):toBe(true)
				editor.dispose()
				Verify.expect(#host.parent:GetChildren()):toBe(0)
			end,
		})

		harness:case("switches named theme packages in the retained preview graph", {
			id = "compose_design_host::retained package switching",
			run = function(test: Verify.Context)
				local host = workspace(test)
				local base = host.surface.themes.neutralPackage()
				local choices: { string | Facet.DesignStudioTheme } = {}
				for index, name in { "Blue", "Purple" } do
					local definition: Facet.ThemeDefinition = {
						base = base,
						identity = { id = string.lower(name), displayName = name },
						style = {
							defaultTheme = "Dark",
							themes = {
								{ name = "Dark", colors = { accent = { r = 0.3, g = 0.2, b = index * 0.3 } } },
							},
						},
						metrics = { space = { m = index * 12 } },
						icons = { preview = "rbxassetid://" .. tostring(index) },
					}
					local package, report = host.surface.themes.define(definition)
					Verify.expect(report.ok):toBe(true)
					table.insert(choices, { name = name, theme = assert(package) })
				end
				local first = choices[1]
				assert(type(first) == "table")
				table.insert(choices, "Dark")
				local builds = 0
				host.options.registry.Emblem.build = function(
					controls: unknown,
					_props: { [string]: unknown },
					name: string
				): unknown
					local UI = controls :: Facet.Controls
					builds += 1
					return UI.VStack(name) {
						gap = "m",
						UI.Button "PreviewButton" { label = "Preview", icon = "preview" },
					}
				end
				local source = ""
				local writes = 0
				local editor = host.surface
					.composeDesign({
						registry = host.options.registry,
						samples = host.options.samples,
						theme = first.theme,
						themes = choices,
						resolution = { X = 960, Y = 540 },
					})
					.edit(host.parent, "Emblem", {
						read = function(): string
							return source
						end,
						write = function(expected: string, generated: string): boolean
							Verify.expect(expected):toBe(source)
							source = generated
							writes += 1
							return true
						end,
						watch = function(): () -> ()
							return function() end
						end,
					})
				test:defer(editor.dispose)
				Verify.expect(editor.execute({ action = "Rename", name = "Authored" }).ok):toBe(true)
				local session = editor.session
				local Design = host.surface.design().Design
				local buttonDocument = Design.document.new("IconSample", session.library, "Button")
				buttonDocument.root.props.label = { literal = "Preview" }
				buttonDocument.root.props.icon = { literal = "preview" }
				local code = Design.emit(buttonDocument, session.library)
				Verify.expect(Design.parse(code, session.library).root.props.icon.literal):toBe("preview")
				local document = session.document:peek()
				local original = source
				local originalWrites = writes
				local frame = editor.canvas.current()
				local root = VerifyRoblox.assertInstance(assert(frame.stage).nodes.n1)
				local control = assert(root:FindFirstChild("PreviewButton", true))
				local icon = assert(control:FindFirstChildWhichIsA("ImageLabel", true))
				local layout = assert(root:FindFirstChildWhichIsA("UIListLayout"))
				local wrapper = assert(root.Parent)
				local sheet = assert(wrapper:FindFirstChildWhichIsA("StyleSheet"))
				local link = assert(wrapper:FindFirstChildWhichIsA("StyleLink"))
				local originalBuilds = builds
				for _, name in { "Blue", "Purple", "Blue", "Dark" } do
					local index = if name == "Purple" then 2 else 1
					local result = editor.execute({ action = "Preview", name = "Theme", choice = name })
					Verify.expect(result.ok):toBe(true)
					Verify.expect(result.previews.Theme):toBe(name)
					local current = VerifyRoblox.assertInstance(assert(editor.canvas.current().stage).nodes.n1)
					Verify.expect(rawequal(current, root)):toBe(true)
					Verify.expect(rawequal(current:FindFirstChild("PreviewButton", true), control)):toBe(true)
					Verify.expect(rawequal(control:FindFirstChildWhichIsA("ImageLabel", true), icon)):toBe(true)
					Verify.expect(rawequal(current.Parent, wrapper)):toBe(true)
					Verify.expect(icon.Parent ~= nil and wrapper.Parent ~= nil):toBe(true)
					Verify.expect(rawequal(wrapper:FindFirstChildWhichIsA("StyleSheet"), sheet)):toBe(true)
					Verify.expect(rawequal(link.StyleSheet, sheet)):toBe(true)
					Verify.expect(layout.Padding):toBe(host.engine.types.UDim.new(0, index * 12))
					Verify.expect(icon.Image):toBe("rbxassetid://" .. tostring(index))
					Verify.expect(sheet:GetAttribute("FacetColor_accent"))
						:toBe(host.engine.types.Color3.new(0.3, 0.2, index * 0.3))
					Verify.expect(builds):toBe(originalBuilds)
					Verify.expect(rawequal(editor.session, session)):toBe(true)
					Verify.expect(rawequal(session.document:peek(), document)):toBe(true)
					Verify.expect(session.canUndo:peek()):toBe(true)
					Verify.expect(session.canRedo:peek()):toBe(false)
					Verify.expect(source):toBe(original)
					Verify.expect(writes):toBe(originalWrites)
				end
				local invalid = editor.execute({ action = "Preview", name = "Theme", choice = "Missing" })
				Verify.expect(invalid.ok):toBe(false)
				Verify.expect(string.find(invalid.problem or "", "Unknown choice for Theme", 1, true) ~= nil):toBe(true)
				Verify.expect(invalid.previews.Theme):toBe("Dark")
				Verify.expect(rawequal(assert(editor.canvas.current().stage).nodes.n1, root)):toBe(true)
				Verify.expect(editor.execute({ action = "Undo" }).ok):toBe(true)
				Verify.expect(session.document:peek().root.name):toBe("Emblem")
				Verify.expect(session.canUndo:peek()):toBe(false)
				Verify.expect(editor.execute({ action = "Redo" }).ok):toBe(true)
				Verify.expect(source):toBe(original)
				editor.dispose()
				Verify.expect(root.Parent):toBe(nil)
				Verify.expect(icon.Parent):toBe(nil)
				Verify.expect(sheet.Parent):toBe(nil)
				Verify.expect(#host.parent:GetDescendants()):toBe(0)
				host.parent:Destroy()
				for _, service in host.services do
					VerifyRoblox.assertInstance(service):Destroy()
				end
				Verify.expect(host.engine.census().live):toBe(0)
			end,
		})

		harness:case("previews required slots and cell inputs across host themes without writing source", {
			id = "compose_design_host::owned host bindings and source preservation",
			run = function(test: Verify.Context)
				local host = workspace(test)
				host.engine.environment.fake("TextService.GetTextBoundsAsync", function(): unknown
					return host.engine.types.Vector2.new(200, 36)
				end)
				local Compose = host.surface.Compose
				local Design = host.surface.design().Design
				local built, released = 0, 0
				local cells: { Facet.Value<string> } = {}
				local readables: { Facet.Value<Facet.DesignLiteral?> } = {}
				local registry: { [string]: Facet.DesignRegistered } = {
					PreviewPanel = {
						contract = {
							inputs = {
								{ id = "content", kind = "value", type = "slot", required = true },
								{ id = "label", kind = "cell", type = "string", required = true, preview = "Default" },
								{ id = "hint", kind = "readable", type = "string", required = true, preview = "Hint" },
							},
							outputs = {},
						},
						call = "Components.PreviewPanel",
						prelude = { "local Components = require(game.ReplicatedStorage.Components)" },
						build = function(controls: unknown, props: { [string]: unknown }, name: string): unknown
							local UI = controls :: Facet.Controls
							local content = props.content :: () -> Instance
							local label = props.label :: Facet.Value<string>
							local hint = props.hint :: Facet.ReadOnlyValue<string>
							label:set(label:peek() .. " cell")
							return UI.VStack(name) {
								UI.Text "Label" { text = label, Size = host.engine.types.UDim2.fromOffset(200, 36) },
								UI.Text "Hint" { text = hint, Size = host.engine.types.UDim2.fromOffset(200, 36) },
								content(),
							}
						end,
					},
				}
				local samples: { Facet.DesignStudioSample } = {}
				for _, state in { "Ready", "Busy", "Empty", "Failed" } do
					table.insert(samples, {
						design = "PreviewPanel",
						name = state,
						props = {},
						bindings = function(
							UI: Facet.Controls,
							stage: Facet.DesignStudioStage
						): { [string]: Facet.DesignResolved }
							built += 1
							Compose.cleanup(function()
								released += 1
							end)
							local label = Compose.cell(state)
							table.insert(cells, label)
							local hint = Compose.cell<<Facet.DesignLiteral?>>(state .. " hint")
							table.insert(readables, hint)
							return {
								label = { value = label },
								hint = { readable = hint },
								content = {
									slot = function(): unknown
										return UI.Text "Slot" { text = state .. "/" .. stage.id }
									end,
								},
							}
						end,
					})
				end
				local neutral = host.surface.themes.neutralPackage()
				local definition = table.clone(neutral)
				definition.style = table.clone(neutral.style)
				definition.style.themes = table.clone(neutral.style.themes)
				for index, palette in neutral.style.themes do
					local variant = table.clone(palette)
					variant.name = if index == 1 then "Base" else "Bright"
					definition.style.themes[index] = variant
				end
				definition.style.defaultTheme = "Base"
				definition.identity = {
					id = "host-preview",
					displayName = "Host preview",
					version = "1",
					schemaVersion = neutral.schema,
				}
				local theme, report = host.surface.themes.define(definition)
				Verify.expect(report.ok):toBe(true)
				local package = assert(theme)
				local options: Facet.DesignStudioOptions = {
					registry = registry,
					samples = samples,
					theme = package,
					stages = Editor.devices.all,
				}
				local source = ""
				local writes = 0
				local editor = host.surface.composeDesign(options).edit(host.parent, "PreviewPanel", {
					read = function(): string
						return source
					end,
					write = function(expected: string, generated: string): boolean
						Verify.expect(expected):toBe(source)
						source = generated
						writes += 1
						return true
					end,
					watch = function(): () -> ()
						return function() end
					end,
				})
				test:defer(editor.dispose)
				local original = source
				Verify.expect(writes):toBe(1)
				local read = editor.execute({ action = "Read" })
				Verify.expect(#read.previewChoices.Theme):toBe(2)
				for _, palette in package.style.themes do
					Verify.expect(editor.execute({ action = "Preview", name = "Theme", choice = palette.name }).ok)
						:toBe(true)
					for _, device in read.devices do
						Verify.expect(editor.execute({ action = "Device", id = device }).ok):toBe(true)
						for _, sample in samples do
							local result = editor.execute({
								action = "Preview",
								name = "Sample",
								choice = sample.design .. "/" .. sample.name,
							})
							Verify.expect(result.ok):toBe(true)
							local root = VerifyRoblox.assertInstance(assert(editor.canvas.current().stage).nodes.n1)
							Verify.expect(assert(root:FindFirstChild("Label")).Text):toBe(sample.name .. " cell")
							Verify.expect(assert(root:FindFirstChild("Hint")).Text):toBe(sample.name .. " hint")
							Verify.expect(assert(root:FindFirstChild("Slot")).Text):toBe(sample.name .. "/" .. device)
							local sheet = assert(
								VerifyRoblox.assertInstance(editor.canvas.current().root)
									:FindFirstChildWhichIsA("StyleSheet", true)
							)
							local color = palette.colors.content
							Verify.expect(sheet:GetAttribute("FacetColor_content"))
								:toBe(host.engine.types.Color3.new(color.r, color.g, color.b))
							Verify.expect(source):toBe(original)
							Verify.expect(writes):toBe(1)
							Verify.expect(editor.session.canUndo:peek()):toBe(false)
						end
					end
				end
				cells[#cells]:set("Live update")
				readables[#readables]:set("Live hint")
				local root = VerifyRoblox.assertInstance(assert(editor.canvas.current().stage).nodes.n1)
				Verify.expect(assert(root:FindFirstChild("Label")).Text):toBe("Live update")
				Verify.expect(assert(root:FindFirstChild("Hint")).Text):toBe("Live hint")
				Verify.expect(source):toBe(original)
				Verify.expect(editor.execute({ action = "Rename", name = "AuthoredPanel" }).ok):toBe(true)
				Verify.expect(writes):toBe(2)
				Verify.expect(Design.parse(source, editor.session.library).root.name):toBe("AuthoredPanel")
				editor.dispose()
				Verify.expect(released):toBe(built)
				local custom = workspace(test)
				local framed = custom.surface
					.composeDesign({
						registry = custom.options.registry,
						samples = custom.options.samples,
						resolution = { X = 960, Y = 540 },
					})
					.edit(custom.parent, "Emblem")
				test:defer(framed.dispose)
				Verify.expect(framed.canvas.current().device.size):toEqual({ X = 960, Y = 540 })
			end,
		})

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
											:toBe(
												host.engine.types.Color3.new(background.r, background.g, background.b)
											)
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
				local theme, report = host.surface.themes.define(definition)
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
				Verify.expect(string.find(tostring(problem), "Unknown workspace theme: Missing", 1, true) ~= nil)
					:toBe(true)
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
	end)
end
