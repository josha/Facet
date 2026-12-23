--!strict
type TableBuilder = typeof(require("@repo/tools/typecheck/aliases").TableBuilder)
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type Step = typeof(require("@repo/tools/typecheck/aliases").Step)
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type ScreenGuiConstructor = typeof(require("@repo/tools/typecheck/aliases").ScreenGuiConstructor)
	local cells = require("./lib/cells")

	local Facet = require("../src")
	local engines = require("./lib/native_engine")
	local Roblox = require("./lib/native_engine").types
	local Vector2, UDim2 = Roblox.Vector2, Roblox.UDim2
	local Compose: ComposeModule = Facet.Compose
	local themes = Facet.themes
	local expect = Verify.expect

	local find = Nodes.find

	type WorldOptions = {
		read theme: Facet.Input<Facet.ReadOnlyThemePackage>?,
		read environment: typeof(require("@repo/tools/typecheck/aliases").ControlOptions.environment),
	}

	local function world(build: (Facet.Controls, Facet.Host, engines.Engine) -> Facet.Child, options: WorldOptions?)
		local o: WorldOptions = options or {}
		local engine = engines.new({
			measureText = function(node: engines.TextNode)
				local text = node.Text or ""
				return Vector2.new(#text * 11, if #text > 0 then 20 else 0)
			end,
		})
		local gui = engine.new("GuiService")
		local input = engine.new("UserInputService")
		engine.environment.fakeOn(input, "GetFocusedTextBox", function()
			return nil
		end)
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local UI = Facet.controls(runtime, {
			types = engine.types,
			services = { GuiService = gui, UserInputService = input },
			theme = o.theme,
			environment = o.environment,
		})
		local stop, screen = Nodes.mount(runtime, function()
			return Facet.host(runtime).ScreenGui({
				build(UI, Facet.host(runtime), engine),
			})
		end, engine.new("Folder"), "ScreenGui")
		return {
			engine = engine,
			runtime = runtime,
			screen = screen,
			UI = UI,
			step = function(count: number?)
				for _ = 1, count or 1 do
					engine.heartbeat:Fire(1 / 60)
				end
			end,
			stop = function()
				stop()
				runtime:dispose()
			end,
		}
	end

	type World = typeof(world(nil :: never))

	verifyHarness:suite("Card ring", function()
		verifyHarness:case(
			"a selected card keeps the live shared focus look and asks it to reach the whole card, or the artwork",
			{
				id = "native_ported_behaviours::Card ring::a selected card keeps the live shared focus look and asks it to reach the whole card, or the artwork",
				run = function()
					for _, target in { "card", "media" } do
						local w = world(function(UI)
							return UI.Card "C" {
								image = "rbxassetid://1",
								title = "Track",
								onActivate = function() end,
								primaryAction = { label = "Play", onActivate = function() end },
								ringTarget = if target == "media" then "media" else nil,
								Size = UDim2.fromOffset(160, 0),
							}
						end)
						w.step(5)
						local body = Nodes.as(find(w.screen, "Body"), "TextButton")
						expect((find(w.screen, "CardRingPaint"))):toBe(nil)
						w.engine.environment.poke(assert(find(w.screen, "C")), "AbsoluteSize", Vector2.new(160, 200))
						w.engine.environment.poke(body, "AbsoluteSize", Vector2.new(160, 150))
						w.engine.environment.poke(
							assert(find(w.screen, "Artwork")),
							"AbsoluteSize",
							Vector2.new(160, 90)
						)
						w.step()
						Nodes.fire(body.SelectionGained)
						expect(body.SelectionImageObject):toBe(nil)
						local height = body:GetAttribute("FacetFocusHeight")
						expect(math.abs(assert(tonumber(height)) - (if target == "card" then 200 else 90) / 150) < 1e-5):toBe(
							true
						)
						w.stop()
					end
					expect(function()
						local w = world(function(UI)
							return UI.Card({ image = "rbxassetid://1", title = "T", ringTarget = "shadow" } :: never)
						end)
						w.stop()
					end):toThrow()
				end,
			}
		)
	end)

	type Row = { [string]: unknown }

	verifyHarness:suite("Table editable cells", function()
		verifyHarness:case("each editor proposes through onCellChange, a no-op commit proposes nothing, rows re-seed", {
			id = "native_ported_behaviours::Table editable cells::each editor proposes through onCellChange, a no-op commit proposes nothing, rows re-seed",
			run = function()
				local seed: { Row } = {
					{ id = "a", name = "Ada", laps = 3, ready = false, tier = "gold" },
					{ id = "b", name = "Bo", laps = 5, ready = true, tier = "silver" },
				}
				local rows = Compose.cell(seed)
				local proposals: { string } = {}
				local w = world(function(UI)
					local spec: Facet.KeyedTableSpec<Row, string> = {
						Name = "T",
						from = rows,
						key = "id",
						scrolls = false,
						columns = {
							{ id = "name", label = "Name", editor = "text" },
							{ id = "laps", label = "Laps", editor = "number", min = 0, max = 99 },
							{ id = "ready", label = "Ready", editor = "toggle" },
							{
								id = "tier",
								label = "Tier",
								editor = "menu",
								options = { { value = "gold", label = "Gold" }, { value = "silver", label = "Silver" } },
							},
						},
						onCellChange = function(key, column, value)
							table.insert(proposals, `{key}.{column}={tostring(value)}`)
							local nextRows = table.clone(rows:peek())
							for index, row in nextRows do
								if row.id == key then
									local copy = table.clone(row)
									copy[column] = value
									nextRows[index] = copy
								end
							end
							rows:set(nextRows)
						end,
					}
					local build: TableBuilder = UI.Table
					return build<<Row, string>>(spec)
				end)
				w.step(3)
				local function editor(column: string): Instance
					local found: Instance? = nil
					local function walk(node: Instance)
						if
							found == nil
							and node.Name == "CellEditor"
							and node.Parent
							and node.Parent.Name == "Inset"
							and Nodes.as(Nodes.as(Nodes.as(node, "Frame").Parent, "Frame").Parent, "Frame").Name
								== column
						then
							for _, edit in require("../src/ui/activation").edits(node) do
								edit.onActivate()
							end
							found = node:FindFirstChild("Editor", true)
						end
						for _, child in node:GetChildren() do
							walk(child)
						end
					end
					walk(w.screen)
					return assert(found)
				end
				local name = editor("name")
				local box = Nodes.as(
					if name:IsA("TextBox") then name else name:FindFirstChildWhichIsA("TextBox", true),
					"TextBox"
				)
				expect(box.Text):toBe("Ada")
				box:CaptureFocus()
				box:ReleaseFocus(true)
				expect(#proposals):toBe(0)
				expect(editor("name")):toBe(name)
				box:CaptureFocus()
				box.Text = "Ava"
				box:ReleaseFocus(true)
				expect(proposals[1]):toBe("a.name=Ava")
				expect(box.Text):toBe("Ava")
				local laps = editor("laps")
				local lapsBox = Nodes.as(
					if laps:IsA("TextBox") then laps else laps:FindFirstChildWhichIsA("TextBox", true),
					"TextBox"
				)
				lapsBox:CaptureFocus()
				lapsBox.Text = "120"
				lapsBox:ReleaseFocus(true)
				expect(proposals[#proposals]):toBe("a.laps=99")
				local ready = editor("ready")
				Nodes.fire(Nodes.as(ready, "TextButton").Activated)
				expect(proposals[#proposals]):toBe("a.ready=true")
				local tier = editor("tier")
				local trigger = find(tier, "Trigger") or tier
				expect((Nodes.as(trigger, "TextButton"):HasTag("facet-appearance-utility"))):toBe(true)
				local cell = assert(assert(tier.Parent).Parent)
				expect(Nodes.as(cell.Parent, "Frame").ClipsDescendants):toBe(true)
				Nodes.fire(Nodes.as(trigger, "TextButton").Activated)
				w.step(10)
				local option = Nodes.as(find(w.screen, "silver"), "TextButton")
				expect(option ~= nil):toBe(true)
				Nodes.fire(option.Activated)
				w.step(10)
				expect(proposals[#proposals]):toBe("a.tier=silver")
				rows:set({ { id = "a", name = "Zed", laps = 1, ready = false, tier = "silver" } })
				w.step()
				expect(box.Text):toBe("Zed")
				expect(function()
					return w.UI.Table({
						from = rows,
						key = "id",
						columns = { { id = "x", editor = "text" } },
					} :: never)
				end):toThrow()
				expect(function()
					return w.UI.Table({
						from = rows,
						key = "id",
						onCellChange = print,
						columns = { { id = "x", editor = "menu" } },
					} :: never)
				end):toThrow()
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("Table edit mode", function()
		local function editableTable(input: string, editing: Facet.Input<boolean>?): (World, { string })
			local seed: { Row } = { { id = "a", ready = false } }
			local rows = Compose.cell(seed)
			local proposals: { string } = {}
			local w = world(function(UI)
				local spec: Facet.KeyedTableSpec<Row, string> = {
					Name = "T",
					from = rows,
					key = "id",
					scrolls = false,
					reorderable = true,
					onReorder = function() end,
					editing = editing,
					columns = {
						{ id = "id" },
						{ id = "ready", editor = "toggle" },
					},
					onCellChange = function(key, column, value)
						table.insert(proposals, `{key}.{column}={tostring(value)}`)
					end,
				}
				local build: TableBuilder = UI.Table
				return build<<Row, string>>(spec)
			end, { environment = { preferredInput = input } })
			w.step(3)
			return w, proposals
		end
		local function editorOf(w: World)
			for _, node in w.screen:GetDescendants() do
				if
					node.Name == "CellEditor"
					and node.Parent
					and node.Parent.Name == "Inset"
					and Nodes.as(Nodes.as(Nodes.as(node, "Frame").Parent, "Frame").Parent, "Frame").Name == "ready"
				then
					return node:FindFirstChild("Editor")
				end
			end
			return nil
		end
		verifyHarness:case("touch and gamepad fields stay editable independently of collection Edit and Done", {
			id = "native_ported_behaviours::Table edit mode::touch and gamepad fields stay editable independently of collection Edit and Done",
			run = function()
				for _, input in { "Touch", "Gamepad" } do
					local w, proposals = editableTable(input)
					local button = Nodes.as(find(w.screen, "Edit"), "TextButton")
					expect(button ~= nil):toBe(true)
					expect(button.Text):toBe("Edit")
					Nodes.fire(Nodes.as(editorOf(w), "TextButton").Activated)
					expect(#proposals):toBe(1)
					Nodes.fire(button.Activated)
					w.step()
					expect(button.Text):toBe("Done")
					Nodes.fire(Nodes.as(editorOf(w), "TextButton").Activated)
					expect(proposals[1]):toBe("a.ready=true")
					Nodes.fire(button.Activated)
					w.step()
					expect(button.Text):toBe("Edit")
					Nodes.fire(Nodes.as(editorOf(w), "TextButton").Activated)
					expect(#proposals):toBe(3)
					w.stop()
				end
			end,
		})
		verifyHarness:case(
			"a pointer edits cells in place and gets no Edit toggle; a caller's editing cell owns the mode",
			{
				id = "native_ported_behaviours::Table edit mode::a pointer edits cells in place and gets no Edit toggle; a caller's editing cell owns the mode",
				run = function()
					local w, proposals = editableTable("KeyboardAndMouse")
					Nodes.fire(Nodes.as(editorOf(w), "TextButton").Activated)
					expect(proposals[1]):toBe("a.ready=true")
					expect((find(w.screen, "Edit"))):toBe(nil)
					w.stop()
					local owned = editableTable("Touch", Compose.cell(false))
					expect((find(owned.screen, "Edit"))):toBe(nil)
					owned.stop()
				end,
			}
		)
	end)

	verifyHarness:suite("bounded text buttons", function()
		verifyHarness:case(
			"a long Button label wraps in a supplied phone cell width and keeps its natural width without one",
			{
				id = "native_ported_behaviours::bounded text buttons::a long Button label wraps in a supplied phone cell width and keeps its natural width without one",
				run = function()
					local w = world(function(UI, Host)
						local label = "Allow friends to join my race from the lobby and choose their next race"
						return Host.Frame {
							Size = UDim2.fromOffset(180, 400),
							UI.Button "BoundedLong" { label = label, Size = UDim2.fromScale(1, 0) },
							UI.Button "NaturalLong" { label = label },
						}
					end)
					local bounded, natural =
						Nodes.as(find(w.screen, "BoundedLong"), "TextButton"),
						Nodes.as(find(w.screen, "NaturalLong"), "TextButton")
					expect(bounded.Size.X.Scale):toBe(1)
					expect(bounded.AutomaticSize.Name):toBe("Y")
					expect(bounded.TextWrapped):toBe(true)
					expect(natural.AutomaticSize.Name):toBe("XY")
					expect(natural.TextTruncate.Name):toBe("None")
					w.stop()
				end,
			}
		)
		verifyHarness:case("a Button with a subtitle keeps its authored width and wraps both captions inside it", {
			id = "native_ported_behaviours::bounded text buttons::a Button with a subtitle keeps its authored width and wraps both captions inside it",
			run = function()
				local w = world(function(UI, Host)
					return Host.Frame {
						Size = UDim2.fromOffset(401, 400),
						UI.Button "Card" {
							label = "Boost Board",
							subtitle = "HELP · 2 energy",
							controlSize = "large",
							Size = UDim2.fromOffset(117, 0),
						},
						UI.Button "Loose" { label = "Boost Board", subtitle = "HELP · 2 energy" },
					}
				end)
				local card, loose =
					Nodes.as(find(w.screen, "Card"), "TextButton"), Nodes.as(find(w.screen, "Loose"), "TextButton")
				expect(card.Size.X.Offset):toBe(117)
				expect(card.AutomaticSize.Name):toBe("Y")
				local captions = Nodes.as(find(card, "Captions"), "Frame")
				expect(captions.AutomaticSize.Name):toBe("Y")
				expect(assert(captions:FindFirstChildWhichIsA("UIFlexItem")).FlexMode.Name):toBe("Fill")
				for _, name in { "Title", "Description" } do
					local caption = Nodes.as(find(captions, name), "TextLabel")
					expect(caption.TextWrapped):toBe(true)
					expect(caption.Size.X.Scale):toBe(1)
					expect(caption.AutomaticSize.Name):toBe("Y")
				end
				expect(Nodes.as(find(card, "Content"), "Frame").Size.X.Scale):toBe(1)
				expect(loose.AutomaticSize.Name):toBe("XY")
				expect(Nodes.as(find(assert(find(loose, "Captions")), "Description"), "TextLabel").TextWrapped):toBe(
					false
				)
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("StepIndicator room", function()
		verifyHarness:case("the underline sits below the copy, and a long description counts toward the fit", {
			id = "native_ported_behaviours::StepIndicator room::the underline sits below the copy, and a long description counts toward the fit",
			run = function()
				local w = world(function(UI)
					local steps: { Step } = {
						{ id = "a", label = "Cart" },
						{ id = "b", label = "Ship", description = "Address and speed of delivery for the order" },
					}
					return UI.StepIndicator "Steps" {
						steps = steps,
						current = "a",
						sizing = "fill",
					}
				end)
				local root = Nodes.as(find(w.screen, "Steps"), "Frame")
				local row = Nodes.as(find(root, "Row"), "Frame")
				expect(assert(row:FindFirstChildWhichIsA("UIPadding")).PaddingBottom.Offset >= 2):toBe(true)
				w.engine.environment.poke(root, "AbsoluteSize", Vector2.new(300, 80))
				w.step()
				expect((root:GetAttribute("FacetForm"))):toBe("summary")
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("the focus ring", function()
		verifyHarness:case(
			"an app gives its PlayerGui one theme ring for engine selection, shown only for keys and pads",
			{
				id = "native_ported_behaviours::the focus ring::an app gives its PlayerGui one theme ring for engine selection, shown only for keys and pads",
				run = function()
					local engine = engines.new()
					local E = engine.types.Enum
					local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
					local input = engine.new("UserInputService")
					engine.environment.fakeOn(input, "GetFocusedTextBox", function()
						return nil
					end)
					local gui = engine.new("GuiService")
					local playerGui = engine.new("PlayerGui")
					local app = Facet.app({
						runtime = runtime,
						types = engine.types,
						parent = playerGui,
						services = { UserInputService = input, GuiService = gui },
					})
					local stop = app.mount(function()
						return app.UI.Button { label = "Go" }
					end)
					local ring = playerGui.SelectionImageObject
					expect(ring ~= nil):toBe(true)
					expect(ring.Parent):toBeNil()
					local stroke = assert(ring:FindFirstChildWhichIsA("UIStroke"))
					expect(stroke.BorderStrokePosition):toBe(E.BorderStrokePosition.Inner)
					expect(ring:FindFirstChildWhichIsA("UICorner") ~= nil):toBe(true)
					Nodes.fire(input.LastInputTypeChanged, E.UserInputType.MouseButton1)
					expect(stroke.Transparency):toBe(1)
					Nodes.fire(input.LastInputTypeChanged, E.UserInputType.Keyboard)
					expect(stroke.Transparency):toBe(0)
					Nodes.fire(input.LastInputTypeChanged, E.UserInputType.Touch)
					expect(stroke.Transparency):toBe(1)
					Nodes.fire(input.LastInputTypeChanged, E.UserInputType.Gamepad1)
					expect(stroke.Transparency):toBe(0)
					stop()
					expect(playerGui.SelectionImageObject):toBeNil()
					app.dispose()
					runtime:dispose()
				end,
			}
		)
	end)

	verifyHarness:suite("controls by name", function()
		verifyHarness:case("an app prewarms named control families and cancels with the app", {
			id = "native_ported_behaviours::controls by name::an app prewarms named control families and cancels with the app",
			run = function()
				local engine = engines.new()
				local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
				local playerGui = engine.new("PlayerGui")
				local app = Facet.app({ runtime = runtime, types = engine.types, parent = playerGui })
				local cancel = app.prewarm({ "VirtualList", "Picker", "NoSuchControl" })
				expect(type(cancel)):toBe("function")
				cancel()
				cancel()
				local built: Instance? = nil
				local stop = app.mount(function()
					local node = app.construct("Button", { Name = "Play", label = "Play" })
					built = node
					return node
				end)
				expect(built ~= nil):toBe(true)
				stop()
				app.prewarm({ "Sheet" })
				app.dispose()
				expect(pcall(app.prewarm, { "Sheet" })):toBe(false)
			end,
		})
		verifyHarness:case("an app lists its control names and constructs a control by name", {
			id = "native_ported_behaviours::controls by name::an app lists its control names and constructs a control by name",
			run = function()
				local engine = engines.new()
				local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
				local playerGui = engine.new("PlayerGui")
				local app = Facet.app({ runtime = runtime, types = engine.types, parent = playerGui })
				local names = app.controlNames()
				expect(table.find(names, "Button") ~= nil):toBe(true)
				expect(table.find(names, "environment") ~= nil):toBe(true)
				local sorted = table.clone(names)
				table.sort(sorted)
				expect(table.concat(names, ",")):toBe(table.concat(sorted, ","))
				local built: Instance? = nil
				local refused: unknown = nil
				local unlisted: unknown = nil
				local stop = app.mount(function()
					local _, failure = pcall(app.construct, "Button", { label = "Play", bogus = true })
					refused = failure
					local _, layoutFailure = pcall(app.construct, "ZStack", { surface = "panel" })
					unlisted = layoutFailure
					local node = app.construct("Button", { Name = "Play", label = "Play" })
					built = node
					return node
				end)
				local node = assert(built)
				expect(node.Name):toBe("Play")
				expect(node.ClassName):toBe("TextButton")
				local ok, failure = pcall(app.construct, "environment", {})
				expect(ok):toBe(false)
				expect(string.find(tostring(failure), "there is no control named 'environment'", 1, true) ~= nil):toBe(
					true
				)
				ok, failure = pcall(app.construct, "Missing", {})
				expect(ok):toBe(false)
				expect(string.find(tostring(failure), "there is no control named 'Missing'", 1, true) ~= nil):toBe(true)
				expect(string.find(tostring(refused), "unknown option 'bogus'", 1, true) ~= nil):toBe(true)
				local listed =
					"Facet UI.ZStack: unknown option 'surface'. Its options include accessibleLabel, alignH, alignV, corners, ground, height, padding, width."
				expect(string.find(tostring(unlisted), listed, 1, true) ~= nil):toBe(true)
				expect(string.find(tostring(unlisted), "A plate belongs to a VStack", 1, true) ~= nil):toBe(true)
				stop()
				app.dispose()
				runtime:dispose()
			end,
		})
	end)
end
