--!strict
local Verify = require("@verify/src/core")
local Audit = require("@verify/src/roblox/ui-audit")
local RaceSpace = require("../../tools/play/host/space")
local Play = require("../../tools/play/host/play")
local ScopedMcp = require("../../tools/facet/lib/scoped_studio_mcp")
local Json = require("../../tools/facet/lib/json")

return function(harness: Verify.Harness)
	harness:case("missing universal device cases are a harness error instead of a zero score", function(t)
		local empty = Verify.createHarness({ now = os.clock })
		empty:case("workspace/builds", { id = "workspace/builds", run = function() end })
		local report = empty:run({ executor = "regression" })
		local ok, problem = pcall(function(): boolean
			Play.validateResults({
				["desktop/universal/hub"] = true,
				["phone-portrait/universal/hub"] = true,
			}, report)
			return true
		end)
		t:expect(ok):toBe(false)
		t:expect(string.find(tostring(problem), "harness error: no recorded result", 1, true) ~= nil):toBe(true)
		local failed = Verify.createHarness({ now = os.clock })
		failed:case("desktop/universal/hub", {
			id = "desktop/universal/hub",
			run = function()
				error("small text")
			end,
		})
		local acceptedFailure =
			pcall(Play.validateResults, { ["desktop/universal/hub"] = true }, failed:run({ executor = "regression" }))
		t:expect(acceptedFailure):toBe(true)
		local transport = Verify.createHarness({ now = os.clock })
		transport:case("desktop/universal/hub", {
			id = "desktop/universal/hub",
			run = function()
				error("harness error: Studio Client call failed: session_lost")
			end,
		})
		local acceptedTransport = pcall(
			Play.validateResults,
			{ ["desktop/universal/hub"] = true },
			transport:run({ executor = "regression" })
		)
		t:expect(acceptedTransport):toBe(false)
	end)

	harness:case("opaque modal branches hide HUD text without hiding actual text overlaps", function(t)
		local value = Audit.decode({
			schemaVersion = 1,
			screen = { width = 390, height = 844, scale = 1, input = { "touch" } },
			roots = {
				{
					index = 1,
					class = "ScreenGui",
					path = "Gui",
					enabled = true,
					world = false,
					zIndexBehavior = "Sibling",
					rect = { x = 0, y = 0, width = 390, height = 844 },
				},
			},
			elements = {
				{
					index = 1,
					root = 1,
					class = "Frame",
					path = "Gui.HUD",
					rect = { x = 0, y = 0, width = 390, height = 844 },
					visible = true,
					zIndex = 1,
					order = 1,
					background = { color = { r = 0, g = 0, b = 0 }, transparency = 1 },
				},
				{
					index = 2,
					parent = 1,
					root = 1,
					class = "TextLabel",
					path = "Gui.HUD.Balance",
					rect = { x = 112, y = 232, width = 191, height = 18 },
					visible = true,
					zIndex = 1,
					order = 2,
					background = { color = { r = 0, g = 0, b = 0 }, transparency = 1 },
					text = {
						content = "Balance",
						size = 18,
						bounds = { width = 191, height = 18 },
						color = { r = 1, g = 1, b = 1 },
						transparency = 0,
					},
				},
				{
					index = 3,
					root = 1,
					class = "Frame",
					path = "Gui.Modal",
					rect = { x = 0, y = 0, width = 390, height = 844 },
					visible = true,
					zIndex = 100,
					order = 3,
					background = { color = { r = 0, g = 0, b = 0 }, transparency = 1 },
				},
				{
					index = 4,
					parent = 3,
					root = 1,
					class = "Frame",
					path = "Gui.Modal.Panel",
					rect = { x = 0, y = 123, width = 390, height = 668 },
					visible = true,
					zIndex = 1,
					order = 4,
					background = { color = { r = 0, g = 0, b = 0 }, transparency = 0 },
				},
				{
					index = 5,
					parent = 4,
					root = 1,
					class = "TextLabel",
					path = "Gui.Modal.Panel.Category",
					rect = { x = 24, y = 229, width = 115, height = 18 },
					visible = true,
					zIndex = 1,
					order = 5,
					background = { color = { r = 0, g = 0, b = 0 }, transparency = 1 },
					text = {
						content = "Part category",
						size = 18,
						bounds = { width = 115, height = 18 },
						color = { r = 1, g = 1, b = 1 },
						transparency = 0,
					},
				},
			},
		})
		local modal, panel = value.elements[3], value.elements[4]
		t:expect(RaceSpace.textClear(value)):toBe(true)
		panel.background.transparency = 0.5
		t:expect(RaceSpace.textClear(value)):toBe(false)
		panel.background.transparency = 0
		modal.zIndex = 0
		t:expect(RaceSpace.textClear(value)):toBe(false)
		modal.zIndex = 100
		panel.rect.width = 120
		t:expect(RaceSpace.textClear(value)):toBe(false)
		panel.rect.width = 390
		local collision = table.clone(value.elements[5])
		collision.index, collision.path, collision.order = 6, "Gui.Modal.Panel.Collision", 6
		table.insert(value.elements, collision)
		t:expect(RaceSpace.textClear(value)):toBe(false)
	end)

	harness:case("race safety geometry accepts edge HUDs and rejects center paint and thumbstick actions", function(t)
		local dump: Audit.Dump = {
			schemaVersion = 1,
			screen = {
				width = 390,
				height = 844,
				scale = 1,
				guiInset = { left = 0, top = 0, right = 0, bottom = 0 },
				input = { "touch" },
			},
			roots = {},
			elements = {},
			instances = 1,
			truncated = false,
		}
		local element: Audit.Element = {
			index = 1,
			root = 1,
			class = "TextLabel",
			path = "HUD",
			rect = { x = 140, y = 10, width = 100, height = 40 },
			rotation = 0,
			visible = true,
			zIndex = 1,
			order = 1,
			interactive = false,
			selectable = false,
			active = false,
			interactable = true,
			next = {},
			selectionGroup = false,
			stops = {},
			background = { color = { r = 0, g = 0, b = 0 }, transparency = 0 },
		}
		dump.elements[1] = element
		local actualJump: RaceSpace.TouchRect = { x = 140, y = 10, width = 100, height = 40 }
		element.interactive = true
		t:expect(RaceSpace.touchControlsClear(dump, { actualJump })):toBe(false)
		actualJump.x = 300
		t:expect(RaceSpace.touchControlsClear(dump, { actualJump })):toBe(true)
		local native: RaceSpace.TouchRect = {
			x = element.rect.x,
			y = element.rect.y,
			width = element.rect.width,
			height = element.rect.height,
			path = element.path,
		}
		t:expect(RaceSpace.touchControlsClear(dump, { native })):toBe(true)
		native.path = "PlayerGui.ContextActionGui.OtherButton"
		t:expect(RaceSpace.touchControlsClear(dump, { native })):toBe(false)
		element.interactive = false
		t:expect(RaceSpace.centerClear(dump)):toBe(true)
		element.rect.y = 410
		t:expect(RaceSpace.centerClear(dump)):toBe(false)
		element.rect = { x = 20, y = 650, width = 100, height = 44 }
		local measuredThumb: RaceSpace.TouchRect = { x = 0, y = 620, width = 150, height = 224 }
		t:expect(RaceSpace.touchControlsClear(dump, { measuredThumb })):toBe(true)
		element.interactive = true
		t:expect(RaceSpace.touchControlsClear(dump, { measuredThumb })):toBe(false)
		element.interactive = false
		element.active = true
		t:expect(RaceSpace.touchControlsClear(dump, { measuredThumb })):toBe(false)
		element.scrollClip = { x = 200, y = 650, width = 100, height = 44 }
		t:expect(RaceSpace.touchControlsClear(dump, { measuredThumb })):toBe(true)
		element.scrollClip = nil
		element.visible = false
		t:expect(RaceSpace.touchControlsClear(dump, { measuredThumb })):toBe(true)
		element.visible = true
		element.rect = { x = 16, y = 48, width = 160, height = 44 }
		element.text = {
			content = "Coins\nGems",
			size = 18,
			bounds = { width = 80, height = 44 },
			scaled = false,
			wrapped = true,
			bold = false,
			color = { r = 1, g = 1, b = 1 },
			transparency = 0,
		}
		local roster = table.clone(element)
		roster.index = 2
		roster.root = 2
		roster.path = "AnotherScreen.Roster"
		roster.rect = { x = 16, y = 20, width = 160, height = 24 }
		dump.elements[2] = roster
		t:expect(RaceSpace.textClear(dump)):toBeTrueWith("stacked HUD readouts clear each other across screens")
		roster.rect.y = 60
		t:expect(not RaceSpace.textClear(dump)):toBeTrueWith("the old roster position intersects the wallet")
		roster.rect.y = 91
		t:expect(RaceSpace.textClear(dump)):toBeTrueWith("one pixel of edge rounding is allowed")
		roster.rect.y = 90
		t:expect(not RaceSpace.textClear(dump)):toBeTrueWith("two pixels of text overlap is rejected")
		roster.rect = { x = 16, y = 48, width = 160, height = 44 }
		t:expect(not RaceSpace.textClear(dump)):toBeTrueWith("fully coincident text is an overlap")
		roster.visible = false
		t:expect(RaceSpace.textClear(dump)):toBe(true)
		roster.visible = true
		roster.scrollClip = { x = 16, y = 0, width = 160, height = 44 }
		t:expect(RaceSpace.textClear(dump)):toBeTrueWith("clipped text does not collide")
		roster.scrollClip = nil
		local invisibleText = table.clone(assert(element.text))
		invisibleText.transparency = 1
		roster.text = invisibleText
		t:expect(RaceSpace.textClear(dump)):toBe(true)
		local aligned = table.clone(assert(element.text))
		aligned.xAlignment, aligned.yAlignment = "Left", "Center"
		aligned.bounds = { width = 40, height = 18 }
		element.text = aligned
		local rosterText = table.clone(aligned)
		roster.text = rosterText
		rosterText.xAlignment = "Right"
		t:expect(RaceSpace.textClear(dump)):toBeTrueWith("overlapping label boxes can contain separate rendered text")
		rosterText.xAlignment = "Left"
		t:expect(RaceSpace.textClear(dump)):toBe(false)
		dump.roots = {
			{
				index = 1,
				class = "ScreenGui",
				path = "Hub",
				enabled = true,
				displayOrder = 0,
				world = false,
				rect = element.rect,
			},
			{
				index = 2,
				class = "ScreenGui",
				path = "Modal",
				enabled = true,
				displayOrder = 2,
				world = false,
				rect = element.rect,
			},
		}
		roster.background = { color = { r = 0, g = 0, b = 0 }, transparency = 0 }
		t:expect(RaceSpace.textClear(dump)):toBeTrueWith("opaque modal paint covers text on lower screen layers")
		roster.background.transparency = 1
		t:expect(RaceSpace.textClear(dump)):toBe(false)
		dump.roots = {}
		for _, size in { { 1920, 1080, 0 }, { 390, 844, 0 }, { 844, 390, 59 }, { 1180, 820, 0 }, { 1920, 1080, 0 } } do
			dump.screen.width, dump.screen.height = size[1], size[2]
			dump.screen.guiInset.top = 58
			dump.screen.safeArea = { x = size[3], y = 0, width = size[1] - size[3], height = size[2] - 20 }
			dump.elements = { element }
			element.rect = { x = size[3] + 16, y = 74, width = 100, height = 44 }
			t:expect(RaceSpace.safeContent(dump))
				:toBeTrueWith("safe HUD content clears the core UI and the device cutout")
			element.rect.y = 56
			t:expect(RaceSpace.safeContent(dump)):toBe(false)
			element.rect.y = 57
			t:expect(RaceSpace.safeContent(dump)):toBeTrueWith("safe content allows one pixel of rounding")
			if size[3] > 0 then
				element.rect.x = 0
				t:expect(RaceSpace.safeContent(dump)):toBe(false)
			end
			element.rect = { x = size[3] + 16, y = 74, width = 100, height = 44 }
			local action = table.clone(element)
			action.text = nil
			action.interactive = true
			action.selectable = false
			action.rect = { x = size[3] + 16, y = 0, width = 44, height = 44 }
			dump.elements = { action }
			t:expect(not RaceSpace.safeContent(dump)):toBeTrueWith("unlabelled actions also clear the core UI")
			dump.screen.topbarSafeArea = { x = size[3] + 164, y = 0, width = size[1] - size[3] - 164, height = 58 }
			t:expect(not RaceSpace.safeContent(dump)):toBeTrueWith("an action over the core buttons stays unsafe")
			action.rect = { x = size[1] - 60, y = 7, width = 44, height = 44 }
			t:expect(RaceSpace.safeContent(dump)):toBeTrueWith("an action inside the free top-bar strip is safe")
			action.rect = { x = size[1] - 60, y = 7, width = 44, height = 70 }
			t:expect(not RaceSpace.safeContent(dump)):toBeTrueWith("an action across the top-bar edge is unsafe")
			dump.screen.topbarSafeArea = nil
			dump.elements = { element }
			element.interactive = true
			element.selectable = true
			(assert(element.text)).content = "Close"
			local scrim = table.clone(element)
			scrim.index = 2
			scrim.text = nil
			scrim.interactive = false
			scrim.selectable = false
			scrim.background = { color = { r = 0.02, g = 0.03, b = 0.05 }, transparency = 0.35 }
			scrim.rect = { x = 0, y = 0, width = size[1], height = size[2] }
			dump.elements[2] = scrim
			t:expect(RaceSpace.scrimCovers(dump)):toBeTrueWith("the strong full-screen scrim covers the viewport")
			scrim.rect = { x = size[3], y = 58, width = size[1] - size[3], height = size[2] - 58 }
			t:expect(not RaceSpace.scrimCovers(dump))
				:toBeTrueWith("the weak safe-area scrim leaves the top bar undimmed")
			dump.selected = 1
			t:expect(RaceSpace.selectionValid(dump)):toBe(true)
			element.visible = false
			t:expect(RaceSpace.selectionValid(dump)):toBe(false)
			element.visible = true
			dump.selected = nil
		end
	end)

	harness:case("scoped Studio MCP enforces single-pass Edit-only mode when configured", function(t)
		local calls: { string } = {}
		local scope = ScopedMcp.create({ id = "studio-1", name = "Test" }, {
			call = function(name: string, _arguments: { [string]: unknown }): unknown
				table.insert(calls, name)
				return { content = { { type = "text", text = "ok" } } }
			end,
		}, function(value: unknown): string
			return Json.encode(value)
		end, { singlePass = true })
		local listed = scope.dispatch("tools/list", {})
		local tools = Json.asArray(Json.field(listed, "tools")) or {}
		local names: { [string]: boolean } = {}
		for _, tool in tools do
			local name = Json.stringField(tool, "name")
			if name then
				names[name] = true
			end
		end
		t:expect(names.list_roblox_studios):toBe(true)
		t:expect(names.execute_luau):toBe(true)
		t:expect(names.get_console_output):toBe(true)
		t:expect(names.start_stop_play):toBeNil()
		t:expect(names.screen_capture):toBeNil()
		t:expect(names.input):toBeNil()
		scope.dispatch("tools/call", {
			name = "execute_luau",
			arguments = { studio_id = "studio-1", code = "return 1", datamodel_type = "Edit" },
		})
		t:expect(#calls):toBe(1)
		t:expect(function()
			scope.dispatch("tools/call", {
				name = "execute_luau",
				arguments = { studio_id = "studio-1", code = "return 1", datamodel_type = "Client" },
			})
		end):toThrow("single-pass")
		t:expect(function()
			scope.dispatch("tools/call", {
				name = "start_stop_play",
				arguments = { studio_id = "studio-1", is_start = true },
			})
		end):toThrow("single-pass")
		t:expect(function()
			scope.dispatch("tools/call", {
				name = "screen_capture",
				arguments = { studio_id = "studio-1" },
			})
		end):toThrow("single-pass")
		scope.close()
	end)
end
