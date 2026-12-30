--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local FixtureCollectionProps = require("../src/ui/collection_props")
	local Compose = require("./native_collections_row_action_fixtures").Compose
	local stage = require("./native_collections_row_action_fixtures").stage
	local find = require("./native_collections_row_action_fixtures").find
	local cellRow = require("./native_collections_row_action_fixtures").cellRow
	local scenario = Cases.bdd(it, "native_collections::Table narrow column policy::")

	scenario("restores measured text widths after an empty filter and rejects changed text", function()
		local wide = { id = "wide", name = "A long name" }
		local rows = Compose.cell({ wide })
		local w = stage(function(UI)
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: string, name: string }, string> = {
				from = rows,
				key = "id",
				columns = {
					{ id = "name", minWidth = 90 },
					{ id = "artist", minWidth = 72, priority = "always" },
				},
			}
			return UI.Table(tableSpec)
		end)
		local body = Nodes.as(w.node:FindFirstChild("Body"), "ScrollingFrame")
		w.engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			w.engine.types.Vector2.new(400, 240)
		)
		local function label()
			return Nodes.as(
				Nodes.as(
					cellRow(Nodes.as(Nodes.as(body:FindFirstChild("Items"), "Frame"):FindFirstChild("wide"), "Frame")),
					"Frame"
				):FindFirstChild("name"),
				"Frame"
			):FindFirstChild("Undisclosed", true)
		end
		w.engine.environment.poke(
			VerifyRoblox.assertInstance(label()),
			"TextBounds",
			w.engine.types.Vector2.new(200, 16)
		)
		local header =
			Nodes.as(Nodes.as(w.node:FindFirstChild("Header"), "ScrollingFrame"):FindFirstChild("name"), "Frame")
		local width = header.Size.X.Offset
		rows:set({})
		expect(header.Size.X.Offset < width):toBe(true)
		rows:set({ wide })
		expect(header.Size.X.Offset):toBe(width)
		w.engine.environment.poke(VerifyRoblox.assertInstance(label()), "TextBounds", w.engine.types.Vector2.zero)
		expect(header.Size.X.Offset):toBe(width)
		rows:set({ { id = "wide", name = "Different" } })
		expect(header.Size.X.Offset < width):toBe(true)
		rows:set({ wide })
		expect(header.Size.X.Offset):toBe(width)
		Nodes.as(w.node:FindFirstChild("CellTextInsets"), "TextLabel").TextSize = 24
		expect(header.Size.X.Offset < width):toBe(true)
		w.stop()
	end)

	scenario("releases removed text measurements and keeps the remaining widest row", function()
		local wide = { id = "wide", name = "A long name" }
		local twin = { id = "twin", name = "Another long name" }
		local short = { id = "short", name = "Short" }
		local rows = Compose.cell({ wide, twin, short })
		local w = stage(function(UI)
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: string, name: string }, string> = {
				from = rows,
				key = "id",
				columns = {
					{ id = "name", minWidth = 90 },
					{ id = "artist", minWidth = 72, priority = "always" },
				},
			}
			return UI.Table(tableSpec)
		end)
		local body = Nodes.as(w.node:FindFirstChild("Body"), "ScrollingFrame")
		w.engine.environment.poke(
			VerifyRoblox.assertInstance(body),
			"AbsoluteWindowSize",
			w.engine.types.Vector2.new(400, 240)
		)
		for _, key in { "wide", "twin", "short" } do
			local row = Nodes.as(Nodes.as(body:FindFirstChild("Items"), "Frame"):FindFirstChild(key), "Frame")
			w.engine.environment.poke(
				VerifyRoblox.assertInstance(
					Nodes.as(Nodes.as(cellRow(row), "Frame"):FindFirstChild("name"), "Frame")
						:FindFirstChild("Undisclosed", true)
				),
				"TextBounds",
				w.engine.types.Vector2.new(if key == "short" then 100 else 200, 16)
			)
		end
		local header =
			Nodes.as(Nodes.as(w.node:FindFirstChild("Header"), "ScrollingFrame"):FindFirstChild("name"), "Frame")
		local widest = header.Size.X.Offset
		rows:set({ twin, short })
		expect(header.Size.X.Offset):toBe(widest)
		rows:set({ short })
		expect(header.Size.X.Offset < widest):toBe(true)
		w.stop()
	end)

	scenario("crossfades Edit Done and Delete with theme timing while layout changes together", function()
		local now = 0
		local theme = Compose.cell<<Facet.ReadOnlyThemePackage?>>(nil)
		local w = Nodes.invoke(stage, function(UI: Facet.Controls)
			local tableSpec: FixtureCollectionProps.KeyedTableSpec<{ id: string, name: string }, string> = {
				from = { { id = "1", name = "One" } },
				key = "id",

				deletable = true,
				onDelete = function() end,
				columns = { { id = "name" } },
			}
			return UI.Table(tableSpec)
		end, { motionLevel = "normal", theme = theme }, function()
			return now
		end)
		w.engine.environment.poke(
			VerifyRoblox.assertInstance(w.input),
			"PreferredInput",
			w.engine.types.Enum.PreferredInput.Touch
		)
		local edit, done, fade =
			Nodes.as(find(w.node, "EditCaption"), "TextLabel"),
			Nodes.as(find(w.node, "DoneCaption"), "TextLabel"),
			Nodes.as(find(w.node, "DeleteFade"), "Frame")
		expect(edit.TextTransparency):toBe(0)
		expect(done.TextTransparency):toBe(1)
		for _, mode in { true, false } do
			Nodes.fire(Nodes.as(find(w.node, "Edit"), "TextButton").Activated)
			now += 1 / 30
			w.engine.heartbeat:Fire(1 / 30)
			expect(edit.TextTransparency > 0 and edit.TextTransparency < 1):toBe(true)
			expect(edit.TextTransparency + done.TextTransparency):toBe(1)
			expect(Nodes.as(fade:FindFirstChild("FadePaint"), "UIGradient").Transparency.Keypoints[1].Value):toBeCloseTo(
				done.TextTransparency,
				5
			)
			for _ = 1, 30 do
				now += 1 / 30
				w.engine.heartbeat:Fire(1 / 30)
			end
			expect(done.TextTransparency):toBe(if mode then 0 else 1)
		end
		local package = assert((require("../examples/themes/glossy_touch").build(Facet.themes)))
		theme:set(package)
		local label = Nodes.as(Nodes.as(find(w.node, "Edit"), "TextButton"):FindFirstChild("Label", true), "TextLabel")
		expect(label.TextTransparency):toBe(1)
		w.stop()
	end)
end
