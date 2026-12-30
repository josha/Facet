--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local Compose = require("./native_composition_fixtures").Compose
	local scenario = Cases.bdd(it, "native_composition::Composition::")

	scenario("gathers a zone's dropped regions behind one hit-floor badge beside the zone, outside its flow", function()
		local overlay = require("./lib/overlay_world")
		for _, reveal in { true, false } do
			local feedForm, stayForm = Compose.cell(1), Compose.cell(1)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return UI.Composition "Hud" {
					gap = 8,
					padding = 0,
					topbar = false,
					UI.Region "Stay" {
						zone = "left",
						rank = 1,
						form = stayForm,
						Host.Frame { Name = "StayFull" },
					},
					UI.Region "Feed" {
						zone = "left",
						rank = 2,
						mayDrop = true,
						reveal = if reveal then nil else false,
						form = feedForm,
						Host.Frame { Name = "FeedFull" },
					},
				}
			end)
			local feed = Nodes.as(w.find("FeedFull"), "Frame")
			local home = feed.Parent
			w.size(Nodes.as(w.find("StayFull"), "Frame"), 100, 60)
			w.size(feed, 120, 60)
			local badge = w.find("Reveal")
			if badge then
				w.size(badge, 28, 60)
			end
			local zones = Nodes.as(w.find("Zones"), "Frame")
			w.size(zones, 800, 400)
			local target = Nodes.maybe(w.find("ZoneRevealLeft"), "TextButton")
			expect(target ~= nil):toBe(reveal)
			w.size(zones, 800, 100)
			expect((feedForm:peek())):toBe(0)
			if target then
				local left = Nodes.as(w.find("Left"), "Frame")
				w.size(left, 100, 60)
				expect(target.Visible):toBe(true)
				expect(target.Parent):toBe(zones)
				expect(target.Size.X.Offset >= 44 and target.Size.Y.Offset >= 44):toBe(true)
				expect(target.Position.X.Offset >= 100):toBe(true)
				expect(target.AnchorPoint.X):toBe(0)
				Nodes.fire(target.Activated)
				expect((feed:IsDescendantOf(Nodes.as(w.find("HiddenFeed"), "Frame")))):toBe(true)
				w.size(zones, 800, 400)
				expect((feedForm:peek())):toBe(1)
				expect(feed.Parent):toBe(home)
				expect(target.Visible):toBe(false)
			end
			w.stop()
		end
	end)

	scenario("keeps a filled child of a hugging Region form at its natural size", function()
		local overlay = require("./lib/overlay_world")
		local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
			return UI.Composition "Hud" {
				topbar = false,
				UI.Region "Tools" {
					zone = "topRight",
					rank = 1,
					UI.HStack "Hugging" {
						UI.Button "Open" { label = "Upgrades", UI.fill() },
						UI.Button "Weighted" { label = "Customize", UI.fill(2) },
					},
				},
				UI.Region "Bar" {
					zone = "bottom",
					rank = 1,
					UI.HStack "Bounded" {
						width = 320,
						UI.Button "Wide" { label = "Settings", UI.fill() },
					},
				},
				UI.Region "Capped" {
					zone = "left",
					rank = 1,
					UI.HStack "Limited" {
						maxWidth = 240,
						UI.Button "Held" { label = "Garage", UI.fill() },
					},
				},
			}
		end)
		local function flex(name: string): UIFlexItem
			return assert(Nodes.as(w.find(name), "TextButton"):FindFirstChildWhichIsA("UIFlexItem"))
		end
		expect(flex("Open").FlexMode.Name):toBe("Grow")
		expect(flex("Weighted").FlexMode.Name):toBe("Custom")
		expect(flex("Weighted").GrowRatio):toBe(2)
		expect(flex("Weighted").ShrinkRatio):toBe(0)
		expect(flex("Wide").FlexMode.Name):toBe("Fill")
		expect(flex("Held").FlexMode.Name):toBe("Fill")
		w.stop()
	end)

	scenario("collapses a colliding region that has no smaller form into the zone's overflow control", function()
		local overlay = require("./lib/overlay_world")
		for _, reveal in { true, false } do
			local walletForm, questForm = Compose.cell(1), Compose.cell(1)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return UI.Composition "Hud" {
					gap = 8,
					padding = 0,
					topbar = false,
					UI.Region "Wallet" {
						zone = "topLeft",
						rank = 1,
						form = walletForm,
						Host.Frame { Name = "WalletFull" },
					},
					UI.Region "Quests" {
						zone = "bottomLeft",
						rank = 2,
						reveal = if reveal then nil else false,
						form = questForm,
						Host.Frame { Name = "QuestsFull" },
					},
				}
			end)
			local quests = Nodes.as(w.find("QuestsFull"), "Frame")
			local home = quests.Parent
			w.size(Nodes.as(w.find("WalletFull"), "Frame"), 200, 260)
			w.size(quests, 200, 260)
			local zones = Nodes.as(w.find("Zones"), "Frame")
			w.size(zones, 800, 600)
			expect((walletForm:peek())):toBe(1)
			expect((questForm:peek())):toBe(1)
			w.size(zones, 800, 400)
			expect((walletForm:peek())):toBe(if reveal then 1 else 0)
			expect((questForm:peek())):toBe(if reveal then 0 else 1)
			expect(Nodes.as(w.find("Hud"), "Frame"):GetAttribute("FacetUnfit")):toBe(true)
			local details = assert(string.match(Nodes.as(w.find("FacetUnfitDetails"), "StringValue").Value, "^[^;(]*"))
			expect((string.find(details, if reveal then "Quests" else "Wallet", 1, true)) ~= nil):toBe(true)
			expect((string.find(details, if reveal then "Wallet" else "Quests", 1, true))):toBe(nil)
			local target = Nodes.maybe(w.find("ZoneRevealBottomLeft"), "TextButton")
			expect(target ~= nil):toBe(reveal)
			if target then
				expect(target.Visible):toBe(true)
				Nodes.fire(target.Activated)
				expect((quests:IsDescendantOf(Nodes.as(w.find("HiddenQuests"), "Frame")))):toBe(true)
				w.size(zones, 800, 600)
				expect((questForm:peek())):toBe(1)
				expect(quests.Parent):toBe(home)
				expect(target.Visible):toBe(false)
			end
			w.stop()
		end
	end)

	scenario(
		"keeps a region that is only too large in view and hides only the region that frees a covered zone",
		function()
			local resolver = require("../src/ui/composition_resolve")
			type Declared = resolver.Declared
			local panel: Declared = { zone = "topLeft", rank = 1, mayDrop = false, sizes = { { x = 369, y = 186 } } }
			local tools: Declared = { zone = "topLeft", rank = 2, mayDrop = false, sizes = { { x = 150, y = 164 } } }
			local forms, _, _, overflow, _, colliding = resolver.resolve(353, 671, 8, { panel, tools })
			expect(forms[1]):toBe(1)
			expect(#overflow > 0):toBe(true)
			expect(#colliding):toBe(0)
			local empty: Declared = { zone = "bottomLeft", rank = 9, mayDrop = false, sizes = { { x = 0, y = 0 } } }
			local low: Declared = { zone = "bottomLeft", rank = 3, mayDrop = false, sizes = { { x = 200, y = 400 } } }
			local _, _, _, _, _, hits = resolver.resolve(353, 671, 8, { panel, tools, empty, low })
			expect(hits):toEqual({ 1, 2, 4 })
			local overlay = require("./lib/overlay_world")
			local wideForm, smallForm, otherForm = Compose.cell(1), Compose.cell(1), Compose.cell(1)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return UI.Composition "Hud" {
					gap = 8,
					padding = 0,
					topbar = false,
					UI.Region "Wide" {
						zone = "topLeft",
						rank = 1,
						form = wideForm,
						Host.Frame { Name = "WideFull" },
					},
					UI.Region "Small" {
						zone = "topLeft",
						rank = 9,
						form = smallForm,
						Host.Frame { Name = "SmallFull" },
					},
					UI.Region "Other" {
						zone = "bottomLeft",
						rank = 2,
						form = otherForm,
						Host.Frame { Name = "OtherFull" },
					},
				}
			end)
			w.size(Nodes.as(w.find("WideFull"), "Frame"), 300, 320)
			w.size(Nodes.as(w.find("SmallFull"), "Frame"), 100, 60)
			w.size(Nodes.as(w.find("OtherFull"), "Frame"), 300, 320)
			w.size(Nodes.as(w.find("Zones"), "Frame"), 800, 600)
			expect((wideForm:peek())):toBe(1)
			expect((smallForm:peek())):toBe(1)
			expect((otherForm:peek())):toBe(0)
			w.stop()
		end
	)

	scenario("moves the overflow control of a side zone clear of a wide centre zone", function()
		local overlay = require("./lib/overlay_world")
		local seatForm = Compose.cell(1)
		local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
			return UI.Composition "Hud" {
				gap = 8,
				padding = 0,
				topbar = false,
				UI.Region "Board" {
					zone = "center",
					rank = 1,
					Host.Frame { Name = "BoardFull" },
				},
				UI.Region "Seat" {
					zone = "left",
					rank = 3,
					mayDrop = true,
					label = "Maya",
					form = seatForm,
					Host.Frame { Name = "SeatFull" },
				},
			}
		end)
		local board = Nodes.as(w.find("BoardFull"), "Frame")
		w.size(board, 300, 160)
		w.size(Nodes.as(w.find("SeatFull"), "Frame"), 114, 60)
		w.size(Nodes.as(w.find("Reveal"), "TextLabel"), 44, 44)
		w.size(Nodes.as(w.find("Zones"), "Frame"), 353, 600)
		w.size(Nodes.as(w.find("Center"), "Frame"), 300, 160)
		expect((seatForm:peek())):toBe(0)
		local target = Nodes.as(w.find("ZoneRevealLeft"), "TextButton")
		expect(target.Visible):toBe(true)
		expect(target.AnchorPoint.Y):toBe(1)
		expect(target.Position.Y.Offset):toBe((600 - 160) / 2 - 8)
		w.size(board, 300, 580)
		w.size(Nodes.as(w.find("Center"), "Frame"), 300, 580)
		expect((seatForm:peek())):toBe(0)
		expect(target.AnchorPoint.Y):toBe(0.5)
		w.size(board, 300, 160)
		w.size(Nodes.as(w.find("Center"), "Frame"), 300, 160)
		expect(target.AnchorPoint.Y):toBe(1)
		w.size(Nodes.as(w.find("Center"), "Frame"), 20, 160)
		expect(target.AnchorPoint.Y):toBe(0.5)
		w.stop()
	end)

	scenario("shows a region's label on its marks and names it in the zone's popover", function()
		local overlay = require("./lib/overlay_world")
		for _, named in { true, false } do
			local feedForm = Compose.cell(1)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return UI.Composition "Hud" {
					gap = 8,
					padding = 0,
					topbar = false,
					UI.Region "Stay" {
						zone = "left",
						rank = 1,
						Host.Frame { Name = "StayFull" },
					},
					UI.Region "Feed" {
						zone = "left",
						rank = 2,
						mayDrop = true,
						label = if named then "Feed" else nil,
						form = feedForm,
						Host.Frame { Name = "FeedFull" },
					},
				}
			end)
			local unnamed = if named then nil else "Feed"
			w.size(Nodes.as(w.find("StayFull"), "Frame"), 100, 60)
			w.size(Nodes.as(w.find("FeedFull"), "Frame"), 120, 60)
			local badge = Nodes.as(w.find("Reveal"), "GuiObject")
			w.size(badge, 28, 60)
			expect(badge:GetAttribute("FacetReveal")):toBe(unnamed)
			local lettered = badge:IsA("TextLabel") or badge:FindFirstChildWhichIsA("TextLabel", true) ~= nil
			expect(lettered):toBe(named)
			local zones = Nodes.as(w.find("Zones"), "Frame")
			w.size(zones, 800, 400)
			w.size(zones, 800, 100)
			expect((feedForm:peek())):toBe(0)
			local target = Nodes.as(w.find("ZoneRevealLeft"), "TextButton")
			expect(target:GetAttribute("FacetReveal")):toBe(unnamed)
			expect(Nodes.as(target:FindFirstChild("Badge"), "Frame").Visible):toBe(not named)
			local mark = Nodes.maybe(target:FindFirstChild("MarkFeed"), "Frame")
			expect(mark ~= nil):toBe(named)
			if mark then
				expect(mark.Visible):toBe(true)
				w.size(mark, 72, 20)
				expect(target.Size.X.Offset):toBe(72)
			end
			Nodes.fire(target.Activated)
			expect(Nodes.as(w.find("HiddenFeed"), "Frame"):FindFirstChild("Label") ~= nil):toBe(named)
			w.size(zones, 800, 400)
			expect((feedForm:peek())):toBe(1)
			w.stop()
		end
	end)

	scenario("keeps the zone's hidden popover open while another region in the zone steps a visible form", function()
		local overlay = require("./lib/overlay_world")
		local feedForm, otherForm = Compose.cell(1), Compose.cell(1)
		local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
			return UI.Composition "Hud" {
				gap = 8,
				padding = 0,
				topbar = false,
				UI.Region "Other" {
					zone = "left",
					rank = 1,
					mayDrop = true,
					form = otherForm,
					Host.Frame { Name = "OtherFull" },
					Host.Frame { Name = "OtherChip" },
				},
				UI.Region "Feed" {
					zone = "left",
					rank = 2,
					mayDrop = true,
					form = feedForm,
					Host.Frame { Name = "FeedFull" },
				},
			}
		end)
		w.size(Nodes.as(w.find("OtherFull"), "Frame"), 100, 60)
		w.size(Nodes.as(w.find("OtherChip"), "Frame"), 40, 40)
		w.size(Nodes.as(w.find("FeedFull"), "Frame"), 120, 60)
		for _, badge in
			{
				Nodes.as(w.find("Other"), "Frame"):FindFirstChild("Reveal", true),
				Nodes.as(w.find("Feed"), "Frame"):FindFirstChild("Reveal", true),
			}
		do
			w.size(badge, 28, 28)
		end
		local zones = Nodes.as(w.find("Zones"), "Frame")
		w.size(zones, 800, 400)
		w.size(zones, 800, 90)
		expect(`{otherForm:peek()} {feedForm:peek()}`):toBe("1 0")
		w.size(Nodes.as(w.find("Left"), "Frame"), 100, 60)
		Nodes.fire(Nodes.as(w.find("ZoneRevealLeft"), "TextButton").Activated)
		expect((Nodes.as(w.find("FeedFull"), "Frame"):IsDescendantOf(Nodes.as(w.find("HiddenFeed"), "Frame")))):toBe(
			true
		)
		w.size(zones, 800, 50)
		expect(`{otherForm:peek()} {feedForm:peek()}`):toBe("2 0")
		expect((Nodes.as(w.find("FeedFull"), "Frame"):IsDescendantOf(Nodes.as(w.find("HiddenFeed"), "Frame")))):toBe(
			true
		)
		w.stop()
	end)

	scenario("keeps borrowed region content in its popover until the exit finishes", function()
		local overlay = require("./lib/overlay_world")
		local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
			return UI.Composition "Hud" {
				gap = 8,
				padding = 0,
				topbar = false,
				UI.Region "Tasks" {
					zone = "left",
					rank = 1,
					Host.Frame { Name = "TasksFull" },
					Host.Frame { Name = "TasksChip" },
				},
			}
		end, { motionLevel = "normal" }, { runService = true })
		local full = Nodes.as(w.find("TasksFull"), "Frame")
		local home = full.Parent
		w.size(full, 240, 130)
		w.size(Nodes.as(w.find("TasksChip"), "Frame"), 90, 30)
		w.size(Nodes.as(w.find("Zones"), "Frame"), 200, 100)
		Nodes.fire(Nodes.as(w.find("Expand"), "TextButton").Activated)
		w.advance(1, 60)
		local modal = Nodes.as(w.find("ExpandModal"), "Frame")
		expect((full:IsDescendantOf(modal))):toBe(true)
		Nodes.fire(Nodes.as(w.find("DismissTarget"), "TextButton").Activated)
		expect((full:IsDescendantOf(modal))):toBe(true)
		w.advance(1 / 60)
		expect((full:IsDescendantOf(modal))):toBe(true)
		w.advance(1, 60)
		expect(full.Parent):toBe(home)
		expect((w.find("ExpandModal"))):toBeNil()
		w.stop()
	end)

	scenario("lets a corner zone use the row width that an empty center and the other corner leave", function()
		local resolver = require("../src/ui/composition_resolve")
		type Declared = resolver.Declared
		local wallet: Declared = {
			zone = "topLeft",
			rank = 2,
			mayDrop = false,
			sizes = { { x = 200, y = 90 }, { x = 110, y = 40 } },
		}
		local dock: Declared = { zone = "topRight", rank = 1, mayDrop = false, sizes = { { x = 120, y = 60 } } }
		expect(resolver.resolve(390, 800, 8, { wallet, dock })[1]):toBe(1)
		local banner: Declared = { zone = "top", rank = 3, mayDrop = true, sizes = { { x = 60, y = 30 } } }
		expect(resolver.resolve(390, 800, 8, { wallet, dock, banner })[1]):toBe(2)
		local side: Declared = { zone = "left", rank = 2, mayDrop = true, sizes = { { x = 200, y = 60 } } }
		expect(resolver.resolve(390, 800, 8, { side })[1]):toBe(0)
	end)

	scenario("lets a center-lane zone use the width that the side zones of its row leave free", function()
		local resolver = require("../src/ui/composition_resolve")
		type Declared = resolver.Declared
		local function wide(x: number, y: number)
			return { x = x, y = y }
		end
		local radio: Declared = { zone = "top", rank = 2, mayDrop = true, sizes = { wide(330, 60) } }
		local corner: Declared = { zone = "topLeft", rank = 1, mayDrop = false, sizes = { wide(180, 120) } }
		expect(resolver.resolve(749, 381, 8, { radio, corner })[1]):toBe(1)
		local crowded: Declared = { zone = "topRight", rank = 1, mayDrop = false, sizes = { wide(240, 60) } }
		expect(resolver.resolve(749, 381, 8, { radio, corner, crowded })[1]):toBe(0)
		local below: Declared = { zone = "bottomLeft", rank = 1, mayDrop = false, sizes = { wide(240, 60) } }
		expect(resolver.resolve(749, 381, 8, { radio, corner, below })[1]):toBe(1)
		local side: Declared = { zone = "left", rank = 2, mayDrop = true, sizes = { wide(330, 60) } }
		expect(resolver.resolve(749, 381, 8, { side })[1]):toBe(0)
	end)
end
