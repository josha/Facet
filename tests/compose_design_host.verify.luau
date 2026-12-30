--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")

return function(harness: Verify.Harness)
	harness:suite("host Compose Design workspace", function()
		local Facet = require("../src")
		local Editor = require("../src/vendor/compose/design-editor")
		local workspace = require("./compose_design_host_fixtures").workspace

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
					local package, report = Nodes.invoke(host.surface.themes.define, definition)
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
					local UI = Nodes.fixtures().controls(controls)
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
							local UI = Nodes.fixtures().controls(controls)
							local content = Nodes.method(props, "content")
							local label = Nodes.fixtures().textCell(props.label)
							local hint = props.hint
							label:set(label:peek() .. " cell")
							return UI.VStack(name) {
								UI.Text "Label" { text = label, Size = host.engine.types.UDim2.fromOffset(200, 36) },
								Nodes.named(
									UI.Text "Hint",
									{ text = hint, Size = host.engine.types.UDim2.fromOffset(200, 36) }
								),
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
		require("./compose_design_host_registered_designs")(harness)
	end)
end
