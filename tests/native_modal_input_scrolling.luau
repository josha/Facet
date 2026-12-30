--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local Compose = require("../src/vendor/compose/src/core")
	local overlay = require("./lib/overlay_world")

	for _, touch in { false, true } do
		verifyHarness:case(
			`an open Dialog blocks {if touch then "touch" else "wheel"} scrolling until it closes`,
			function(check)
				local w = require("./lib/modal_scroll_world")("Dialog")
				check:defer(w.stop)
				local before = w.list.CanvasPosition.Y
				w.open:set(true)
				w.settle()
				w.scroll(touch)
				Verify.expect(w.list.CanvasPosition.Y):toBe(before)
				Verify.expect(w.page.CanvasPosition.Y):toBe(0)
				Verify.expect(w.open:peek()):toBe(true)
				w.open:set(false)
				w.settle()
				w.scroll(touch)
				Verify.expect(w.list.CanvasPosition.Y > before):toBe(true)
				Verify.expect(w.page.CanvasPosition.Y):toBe(0)
			end
		)
	end

	verifyHarness:case("shields block background presses and nested selection stays inside the top modal", function()
		local Facet = require("../src")
		local engines = require("./lib/native_engine")
		local Lute = require("@verify/src/lute")
		local roots: { VerifyRoblox.Instance } = {}
		local engine, bridge = engines.new({
			layout = {
				roots = function()
					return roots
				end,
				viewport = function()
					return { X = 800, Y = 600 }
				end,
			},
		})
		local data: DataModel = engine.new("DataModel")
		local player: PlayerGui = engine.new("PlayerGui")
		local input: UserInputService = engine.new("UserInputService")
		local gui: GuiService = engine.new("GuiService")
		player.Parent, input.Parent, gui.Parent = data, data, data
		table.insert(roots, VerifyRoblox.assertInstance(player))
		local runtime = Facet.Roblox.createRuntime(engine)
		local Host = Facet.host(runtime)
		local UI = Facet.controls(runtime, {
			types = engine.types,
			motionLevel = "none",
			services = {
				UserInputService = input,
				GuiService = gui,
			},
		})
		local outer, inner = Compose.cell(false), Compose.cell(false)
		local presses = 0
		local outside: TextButton? = nil
		local scroller: ScrollingFrame? = nil
		local action: TextButton? = nil
		local childAction: TextButton? = nil
		local D2, E = engine.types.UDim2, engine.types.Enum
		local stop = runtime.mount(function()
			outside = Host.TextButton "Outside" {
				Size = D2.fromOffset(120, 44),
				Position = D2.fromOffset(10, 250),
				Activated = function()
					presses += 1
				end,
			}
			scroller = Host.ScrollingFrame "Background" {
				Size = D2.fromScale(1, 1),
				CanvasSize = D2.fromOffset(0, 1200),
				assert(outside),
			}
			return Host.ScreenGui {
				ScreenInsets = E.ScreenInsets.None,
				ZIndexBehavior = E.ZIndexBehavior.Sibling,
				assert(scroller),
				UI.Dialog {
					title = "Outer",
					isPresented = outer,
					closeButton = false,
					content = function()
						action = Host.TextButton "Action" { Size = D2.fromOffset(120, 44) }
						return assert(action)
					end,
				},
				UI.Dialog {
					title = "Inner",
					isPresented = inner,
					closeButton = false,
					content = function()
						childAction = Host.TextButton "ChildAction" { Size = D2.fromOffset(120, 44) }
						return assert(childAction)
					end,
				},
			}
		end, player)
		local backend = VerifyRoblox.inputHost.simulated(bridge.environment, {
			playerGui = VerifyRoblox.assertInstance(player),
			inputService = VerifyRoblox.assertInstance(input),
			layout = assert(bridge.layout),
			inset = function()
				return { X = 0, Y = 0 }
			end,
			library = VerifyRoblox.reflectionSnapshot.library(Lute.fixture.load()),
			activationWindowSeconds = 0.5,
		})
		local function settle()
			for _ = 1, 3 do
				assert(bridge.layout).step()
				engine.heartbeat:Fire(1 / 60)
			end
		end
		local function press()
			backend.pointer({ x = 40, y = 270, button = "left", down = true })
			backend.pointer({ x = 40, y = 270, button = "left", down = false })
		end
		local function selectedName(): string
			local selected = gui.SelectedObject
			return if selected then selected.Name else "nil"
		end
		settle()
		press()
		Verify.expect(presses):toBe(1)
		engine.environment.poke(VerifyRoblox.assertInstance(input), "PreferredInput", E.PreferredInput.Gamepad)
		gui.SelectedObject = outside
		outer:set(true)
		settle()
		press()
		Verify.expect(presses):toBe(1)
		Verify.expect(assert(scroller).ScrollingEnabled):toBe(true)
		local late: TextButton = engine.new("TextButton")
		late.Size, late.Position, late.Parent = D2.fromOffset(120, 44), D2.fromOffset(10, 250), scroller
		local connection = late.Activated:Connect(function()
			presses += 1
		end)
		settle()
		press()
		Verify.expect(presses):toBe(1)
		for _, open in { inner, outer } do
			if open == inner then
				gui.SelectedObject = action
				inner:set(true)
				settle()
			end
			local target = if open == inner then assert(childAction) else assert(action)
			gui.SelectedObject = target
			for _, code in { "Up", "Down", "Left", "Right" } do
				backend.key({ code = code, down = true })
				backend.key({ code = code, down = false })
				Verify.expect(selectedName()):toBe(target.Name)
			end
			gui.SelectedObject = late
			Verify.expect(gui.SelectedObject == late):toBe(false)
			if open == inner then
				gui.SelectedObject = childAction
				inner:set(false)
				settle()
				Verify.expect(selectedName()):toBe("Action")
			end
		end
		outer:set(false)
		settle()
		Verify.expect(selectedName()):toBe("Outside")
		press()
		Verify.expect(presses):toBe(2)
		connection:Disconnect()
		backend.close()
		stop()
		runtime:dispose()
		bridge.close()
	end)

	verifyHarness:case("moves gamepad focus when the selected modal action becomes disabled", function()
		local open, enabled = Compose.cell(false), Compose.cell(true)
		local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
			return UI.Dialog {
				isPresented = open,
				title = "Pages",
				closeButton = false,
				content = function(): Instance
					return Host.Frame {
						UI.Button "Previous" { label = "Previous" },
						UI.Button "Next" { label = "Next", enabled = enabled },
					}
				end,
			}
		end, { motionLevel = "none" })
		w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
		open:set(true)
		w.gui.SelectedObject = w.get("Next", "TextButton")
		enabled:set(false)
		Verify.expect(if w.gui.SelectedObject then w.gui.SelectedObject.Name else "nil"):toBe("Previous")
		w.stop()
	end)

	verifyHarness:case("a retained Sheet recovers selection after replacing its selected branch", {
		id = "native_modal_input::sheet-content-replacement-selection",
		run = function()
			for _, preferred in { "Gamepad", "KeyboardAndMouse" } do
				local open, detail = Compose.cell(false), Compose.cell(false)
				local w = assert(overlay.new(function(UI: FacetControls, Host: RobloxHost, engine)
					return Host.Frame {
						UI.Button "Opener" { label = "Open" },
						UI.Sheet {
							isPresented = open,
							title = "Equipment",
							placement = "center",
							content = function()
								return Host.Frame {
									Compose.show(detail, function()
										local control = UI.Button "Equip" { label = "Equip" }
										engine.environment.poke(
											VerifyRoblox.assertInstance(control),
											"AbsoluteSize",
											engine.types.Vector2.new(120, 44)
										)
										return control
									end, function()
										return UI.Button "Inspect" { label = "Inspect" }
									end),
								}
							end,
						},
					}
				end, { motionLevel = "none" }))
				w.engine.environment.poke(w.input, "PreferredInput", assert(w.Enum.PreferredInput:FromName(preferred)))
				w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
					return w.Enum.UserInputType.Keyboard
				end)
				w.gui.SelectedObject = w.get("Opener", "TextButton")
				open:set(true)
				w.advance(1 / 60, 3)
				w.size(w.get("Close", "TextButton"), 44, 44)
				local panel, removed = w.get("SheetPanel", "Frame"), w.get("Inspect", "TextButton")
				w.gui.SelectedObject = removed
				detail:set(true)
				w.advance(1 / 60, 3)
				Verify.expect(removed.Parent):toBe(nil)
				Verify.expect(w.get("SheetPanel", "Frame")):toBe(panel)
				Verify.expect(if w.gui.SelectedObject then w.gui.SelectedObject.Name else "nil"):toBe("Equip")
				Verify.expect(assert(w.gui.SelectedObject):IsDescendantOf(panel)):toBe(true)
				Verify.expect(
					Nodes.as(w.gui.SelectedObject, "TextButton").Selectable and w.gui.SelectedObject.Interactable
				)
					:toBe(true)
				open:set(false)
				Verify.expect(if w.gui.SelectedObject then w.gui.SelectedObject.Name else "nil"):toBe("Opener")
				w.stop()
			end
		end,
	})

	verifyHarness:case("a retained Sheet recovers selection when an ancestor is detached", {
		id = "native_modal_input::sheet-content-ancestor-detached",
		run = function()
			local open = Compose.cell(false)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return UI.Sheet {
					isPresented = open,
					title = "Equipment",
					placement = "center",
					content = function()
						return Host.Frame {
							Host.Frame "Branch" { UI.Button "Inspect" { label = "Inspect" } },
							UI.Button "Equip" { label = "Equip" },
						}
					end,
				}
			end, { motionLevel = "none" })
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
			open:set(true)
			w.advance(1 / 60, 3)
			local branch, removed, replacement =
				w.get("Branch", "Frame"), w.get("Inspect", "TextButton"), w.get("Equip", "TextButton")
			w.size(replacement, 120, 44)
			w.gui.SelectedObject = removed
			branch.Parent = nil
			w.advance(1 / 60, 3)
			Verify.expect(removed.Parent):toBe(branch)
			Verify.expect(branch.Parent):toBe(nil)
			Verify.expect(if w.gui.SelectedObject then w.gui.SelectedObject.Name else "nil"):toBe("Equip")
			w.stop()
		end,
	})

	verifyHarness:case("native fallback selection waits for replacement body bounds", {
		id = "native_modal_input::sheet-native-fallback-after-layout",
		run = function()
			local open, detail = Compose.cell(false), Compose.cell(false)
			local fallback = function() end
			local connection: RBXScriptConnection? = nil
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return UI.Sheet {
					isPresented = open,
					title = "Equipment",
					placement = "center",
					content = function()
						return Host.Frame {
							Compose.show(detail, function()
								return UI.Button "Equip" { label = "Equip" }
							end, function()
								local branch = Host.Frame "Branch" { UI.Button "Inspect" { label = "Inspect" } }
								connection = branch:GetPropertyChangedSignal("Parent"):Connect(function()
									if branch.Parent == nil then
										fallback()
									end
								end)
								return branch
							end),
						}
					end,
				}
			end, { motionLevel = "none" })
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
			open:set(true)
			w.advance(1 / 60, 3)
			w.size(w.get("Close", "TextButton"), 44, 44)
			fallback = function()
				w.gui.SelectedObject = w.get("Close", "TextButton")
			end
			w.gui.SelectedObject = w.get("Inspect", "TextButton")
			detail:set(true)
			w.advance(1 / 60, 3)
			Verify.expect(if w.gui.SelectedObject then w.gui.SelectedObject.Name else "nil"):toBe("Close")
			w.size(w.get("Equip", "TextButton"), 120, 44)
			w.advance(1 / 60, 3)
			Verify.expect(if w.gui.SelectedObject then w.gui.SelectedObject.Name else "nil"):toBe("Equip")
			if connection then
				connection:Disconnect()
			end
			w.stop()
		end,
	})

	verifyHarness:case("a retained Sheet recovers through an empty body before replacement content arrives", {
		id = "native_modal_input::sheet-content-replacement-late",
		run = function()
			local open, ready = Compose.cell(false), Compose.cell(true)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return UI.Sheet {
					isPresented = open,
					title = "Equipment",
					placement = "center",
					content = function()
						return Host.Frame {
							Compose.show(ready, function()
								return UI.Button "Equip" { label = "Equip" }
							end),
						}
					end,
				}
			end, { motionLevel = "none" })
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
			open:set(true)
			w.advance(1 / 60, 3)
			w.size(w.get("Close", "TextButton"), 44, 44)
			w.size(w.get("Equip", "TextButton"), 120, 44)
			w.gui.SelectedObject = w.get("Equip", "TextButton")
			ready:set(false)
			w.advance(1 / 60, 3)
			Verify.expect(if w.gui.SelectedObject then w.gui.SelectedObject.Name else "nil"):toBe("Close")
			ready:set(true)
			w.advance(1 / 60, 3)
			Verify.expect(if w.gui.SelectedObject then w.gui.SelectedObject.Name else "nil"):toBe("Close")
			w.size(w.get("Equip", "TextButton"), 120, 44)
			w.advance(1 / 60, 3)
			Verify.expect(if w.gui.SelectedObject then w.gui.SelectedObject.Name else "nil"):toBe("Equip")
			w.stop()
		end,
	})

	verifyHarness:case("replacing parent Sheet content preserves nested focus and repairs its return", {
		id = "native_modal_input::sheet-content-replacement-nested",
		run = function()
			local open, child, detail = Compose.cell(false), Compose.cell(false), Compose.cell(false)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost, engine)
				return Host.Frame {
					UI.Button "Opener" { label = "Open" },
					UI.Sheet {
						isPresented = open,
						title = "Equipment",
						placement = "center",
						content = function()
							return Host.Frame {
								Compose.show(detail, function()
									local control = UI.Button "Equip" { label = "Equip" }
									engine.environment.poke(
										VerifyRoblox.assertInstance(control),
										"AbsoluteSize",
										engine.types.Vector2.new(120, 44)
									)
									return control
								end, function()
									return UI.Button "Inspect" { label = "Inspect" }
								end),
								UI.Sheet {
									isPresented = child,
									title = "Details",
									content = function()
										return UI.Button "ChildAction" { label = "Continue" }
									end,
								},
							}
						end,
					},
				}
			end, { motionLevel = "none" })
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
			w.gui.SelectedObject = w.get("Opener", "TextButton")
			open:set(true)
			w.advance(1 / 60, 3)
			w.gui.SelectedObject = w.get("Inspect", "TextButton")
			child:set(true)
			w.advance(1 / 60, 3)
			Verify.expect(if w.gui.SelectedObject then w.gui.SelectedObject.Name else "nil"):toBe("ChildAction")
			detail:set(true)
			w.advance(1 / 60, 3)
			Verify.expect(if w.gui.SelectedObject then w.gui.SelectedObject.Name else "nil"):toBe("ChildAction")
			child:set(false)
			w.advance(1 / 60, 3)
			Verify.expect(if w.gui.SelectedObject then w.gui.SelectedObject.Name else "nil"):toBe("Equip")
			open:set(false)
			Verify.expect(if w.gui.SelectedObject then w.gui.SelectedObject.Name else "nil"):toBe("Opener")
			w.stop()
		end,
	})
end
