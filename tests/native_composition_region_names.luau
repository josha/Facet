--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local Facet = require("../src")
	local Compose = require("./native_composition_fixtures").Compose
	local compositionEnv = require("./native_composition_fixtures").compositionEnv
	local sized = require("./native_composition_fixtures").sized
	type Topbar = boolean | typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
	local mount = require("./native_composition_fixtures").mount
	type RowOptions = {
		captions: boolean,
		padding: Facet.Padding?,
		mayDrop: boolean?,
		reveal: boolean?,
		form: typeof(require("@repo/tools/typecheck/aliases").NumberCell)?,
		shown: typeof(require("@repo/tools/typecheck/aliases").BooleanCell)?,
		studio: boolean?,
	}
	local actionRow = require("./native_composition_fixtures").actionRow
	local scenario = Cases.bdd(it, "native_composition::Composition::")
	local console = require("./native_composition_layout_fixtures").console

	scenario("names the regions that would not fit a phone on a larger screen", function()
		local root, engine, stop = actionRow({ captions = false })
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 1920, 1080)
		expect(root:GetAttribute("FacetUnfit")):toBeNil()
		sized(engine, Nodes.as(root:FindFirstChild("Circles", true), "Frame"), 330, 44)
		sized(engine, Nodes.as(root:FindFirstChild("Race", true), "TextButton"), 200, 44)
		local details = Nodes.as(root:FindFirstChild("FacetUnfitDetails"), "StringValue")
		assert(details and details:IsA("StringValue"))
		local unfit = details.Value
		expect(root:GetAttribute("FacetUnfit")):toBe(true)
		expect(string.find(unfit, "358 by 812: Actions, Go", 1, true) ~= nil):toBe(true)
		expect((string.find(unfit, "812 by 358", 1, true))):toBeNil()
		sized(engine, Nodes.as(root:FindFirstChild("Circles", true), "Frame"), 156, 44)
		sized(engine, Nodes.as(root:FindFirstChild("Race", true), "TextButton"), 80, 44)
		expect(root:GetAttribute("FacetUnfit")):toBeNil()
		expect(details.Value):toBe("")
		local region = assert(root:FindFirstChild("Actions", true))
		region.Name = string.rep("LongRegionName", 8)
		sized(engine, Nodes.as(root:FindFirstChild("Circles", true), "Frame"), 330, 44)
		expect(#details.Value > 50):toBe(true)
		expect(string.find(details.Value, region.Name, 1, true) ~= nil):toBe(true)
		expect(root:GetAttribute("FacetUnfit")):toBe(true)
		for _, value in root:GetAttributes() do
			if type(value) == "string" then
				expect(#value <= 50):toBe(true)
			end
		end
		stop()
	end)

	scenario("names a region whose fullest form is wider than a phone", function()
		local root, engine, stop = actionRow({ captions = false, mayDrop = true })
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 1920, 1080)
		expect(root:GetAttribute("FacetUnfit")):toBeNil()
		sized(engine, Nodes.as(root:FindFirstChild("Circles", true), "Frame"), 400, 44)
		local details = Nodes.as(root:FindFirstChild("FacetUnfitDetails"), "StringValue")
		assert(details and details:IsA("StringValue"))
		expect(root:GetAttribute("FacetUnfit")):toBe(true)
		expect(string.find(details.Value, "358 by 812: Actions", 1, true) ~= nil):toBe(true)
		expect(string.find(details.Value, " now: ", 1, true)):toBeNil()
		stop()
	end)

	scenario("leaves a region out of layout and fit warnings while its author hides it", function()
		local shown = Compose.cell(true)
		local root, engine, stop = actionRow({ captions = false, shown = shown })
		local region = assert(root:FindFirstChild("Actions", true))
		assert(region:IsA("Frame"))
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 1920, 1080)
		sized(engine, Nodes.as(root:FindFirstChild("Circles", true), "Frame"), 400, 44)
		local details = Nodes.as(root:FindFirstChild("FacetUnfitDetails"), "StringValue")
		assert(details and details:IsA("StringValue"))
		expect(root:GetAttribute("FacetUnfit")):toBe(true)
		expect(string.find(details.Value, "Actions", 1, true) ~= nil):toBe(true)
		shown:set(false)
		expect(region.Visible):toBe(false)
		expect(root:GetAttribute("FacetUnfit")):toBeNil()
		expect(details.Value):toBe("")
		shown:set(true)
		expect(region.Visible):toBe(true)
		expect(root:GetAttribute("FacetUnfit")):toBe(true)
		stop()
	end)

	scenario("hides a region that gives way even while its author shows it", function()
		local form = Compose.cell(1)
		local root, engine, stop = actionRow({
			captions = false,
			mayDrop = true,
			reveal = false,
			form = form,
			shown = Compose.cell(true),
		})
		local region = assert(root:FindFirstChild("Actions", true))
		assert(region:IsA("Frame"))
		expect(region.Visible):toBe(true)
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 240, 700)
		expect(form:peek()):toBe(0)
		expect(region.Visible):toBe(false)
		stop()
	end)

	scenario("names the regions that do not fit the size it has now", function()
		local root, engine, stop = actionRow({ captions = false })
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 1920, 1080)
		expect(root:GetAttribute("FacetUnfit")):toBeNil()
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 100, 700)
		local details = Nodes.as(root:FindFirstChild("FacetUnfitDetails"), "StringValue")
		assert(details and details:IsA("StringValue"))
		expect(root:GetAttribute("FacetUnfit")):toBe(true)
		expect(string.find(details.Value, "100 by 700 now: ", 1, true) ~= nil):toBe(true)
		expect(string.find(details.Value, "Actions", 1, true) ~= nil):toBe(true)
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 1920, 1080)
		expect(root:GetAttribute("FacetUnfit")):toBeNil()
		expect(details.Value):toBe("")
		stop()
	end)

	scenario("says which region hides with no mark, how large it is and what it is short of", function()
		local function hiddenAt(options: RowOptions, width: number, tall: number?): string
			local root, engine, stop = actionRow(options)
			local zones = Nodes.as(root:FindFirstChild("Zones"), "Frame")
			sized(engine, zones, 240, 600)
			if tall then
				sized(engine, Nodes.as(root:FindFirstChild("Circles", true), "Frame"), 156, tall)
			end
			sized(engine, zones, width, 600)
			local value = Nodes.as(root:FindFirstChild("FacetHiddenDetails"), "StringValue").Value
			expect(root:GetAttribute("FacetUnfit")):toBeNil()
			stop()
			return value
		end
		local silent: RowOptions = { captions = false, mayDrop = true, reveal = false, studio = true }
		expect(hiddenAt(silent, 240)):toBe("240 by 600 now: Actions (156 by 44: is 4 px too close to Go)")
		expect(hiddenAt(silent, 244)):toBe("")
		expect(hiddenAt(silent, 240, 2)):toBe("")
		expect(hiddenAt(silent, 240, 4)):toBe("240 by 600 now: Actions (156 by 4: is 4 px too close to Go)")
		expect(hiddenAt({ captions = false, mayDrop = true, studio = true }, 240)):toBe("")
		expect(hiddenAt({ captions = false, mayDrop = true, reveal = false }, 240)):toBe("")
	end)

	scenario("finds an overlap on a small phone held sideways from a larger screen in Studio", function()
		local function unfit(studio: boolean): string
			local root, engine, stop = actionRow({ captions = false, studio = studio })
			sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 1920, 1080)
			sized(engine, Nodes.as(root:FindFirstChild("Circles", true), "Frame"), 156, 300)
			local value = Nodes.as(root:FindFirstChild("FacetUnfitDetails"), "StringValue").Value
			stop()
			return value
		end
		expect(string.find(unfit(true), "448 by 298: Actions (Actions goes", 1, true) ~= nil):toBe(true)
		expect((string.find(unfit(false), "448 by 298", 1, true))):toBeNil()
	end)

	scenario("warns for a real overlap and not when only the gap is short", function()
		local env = compositionEnv()
		local warnings: { string } = {}
		env.warn = function(message: string)
			table.insert(warnings, message)
		end
		local ok, err = pcall(function()
			local root, engine, stop = actionRow({ captions = false, reveal = false })
			local zones = Nodes.as(root:FindFirstChild("Zones"), "Frame")
			local details = Nodes.as(root:FindFirstChild("FacetUnfitDetails"), "StringValue")
			sized(engine, zones, 240, 600)
			engine.heartbeat:Fire(2.5)
			expect(#warnings):toBe(0)
			expect(root:GetAttribute("FacetUnfit")):toBe(true)
			expect(root:GetAttribute("FacetUnfitGapOnly")):toBe(true)
			expect(details.Value):toBe("240 by 600 now: Actions, Go (Actions is 4 px too close to Go)")
			sized(engine, zones, 200, 600)
			engine.heartbeat:Fire(2.5)
			expect(#warnings):toBe(1)
			expect(string.find(warnings[1], "it overlaps Actions by 36 px", 1, true) ~= nil):toBe(true)
			expect(root:GetAttribute("FacetUnfitGapOnly")):toBeNil()
			stop()
		end)
		env.warn = nil
		if not ok then
			error(err, 0)
		end
	end)

	scenario("keeps every zone inside the TV safe area when it is the screen root", function()
		local root, engine, _, _, stop = mount({ environment = { viewingDistance = "ten-foot" } })
		local T = engine.types
		local inset = assert(root:FindFirstChildWhichIsA("UIPadding"))
		expect(math.abs(inset.PaddingLeft.Scale - 90 / 1920) < 1e-6):toBe(true)
		expect(math.abs(inset.PaddingRight.Scale - 90 / 1920) < 1e-6):toBe(true)
		expect(math.abs(inset.PaddingBottom.Scale - 60 / 1080) < 1e-6):toBe(true)
		expect(math.abs(inset.PaddingTop.Scale - 60 / 1080) < 1e-6):toBe(true)
		local holder = engine.new("Frame")
		holder.Parent = root.Parent
		root.Parent = holder
		expect(inset.PaddingLeft):toBe(T.UDim.new(0, inset.PaddingLeft.Offset))
		local bare = inset.PaddingLeft.Offset
		local layer = assert(root:FindFirstAncestorWhichIsA("ScreenGui"))
		local nodes: { Instance } = { layer, holder, root }
		for _, node in nodes do
			engine.environment.poke(node, "AbsolutePosition", T.Vector2.new(0, -58))
			sized(engine, node, 1920, 1080)
		end
		expect(inset.PaddingLeft.Scale):toBe(0)
		expect(inset.PaddingLeft.Offset):toBe(bare + 90)
		expect(inset.PaddingTop.Offset >= 60):toBe(true)
		stop()
		local near, _, _, _, stopNear = mount()
		expect(assert(near:FindFirstChildWhichIsA("UIPadding")).PaddingLeft.Scale):toBe(0)
		stopNear()
	end)

	scenario("rides the free strip of the top bar in a TopbarSafeInsets ScreenGui, or leads the top zone", function()
		local ride = Compose.cell(true)
		local root, engine, forms, gui, stop = mount(nil, ride)
		local T = engine.types
		local region = Nodes.as(root:FindFirstChild("Strip", true), "Frame")
		expect(assert(region.Parent).Name):toBe("Landed")
		expect(assert(assert(region.Parent).Parent).Name):toBe("Top")
		expect(Nodes.as(region.Parent, "Frame").LayoutOrder):toBe(0)
		engine.environment.poke(gui, "TopbarInset", T.Rect.new(164, 0, 844, 58))
		expect(assert(region.Parent).Name):toBe("Middle")
		local strip = assert(region:FindFirstAncestorWhichIsA("ScreenGui"))
		expect(strip.Name):toBe("CompositionTopbar")
		expect(strip.ScreenInsets):toBe(T.Enum.ScreenInsets.TopbarSafeInsets)
		expect(root:GetAttribute("FacetGameplayGuard")):toBe(false)
		expect(strip:GetAttribute("FacetGameplayGuard")):toBe(false)
		expect(strip.Parent):toBe(assert(root:FindFirstAncestorWhichIsA("ScreenGui")).Parent)
		expect(Nodes.as(strip:FindFirstChild("Topbar"), "Frame").Size):toBe(T.UDim2.fromScale(1, 1))
		local row = assert(Nodes.as(strip:FindFirstChild("Topbar"), "Frame"):FindFirstChildWhichIsA("UIPadding"))
		expect(row.PaddingTop):toBe(T.UDim.new(0, 12))
		expect(row.PaddingBottom):toBe(T.UDim.new(0, 2))
		expect(row.PaddingLeft):toBe(T.UDim.new(0, 8))
		expect(row.PaddingRight):toBe(T.UDim.new(0, 8))
		sized(engine, strip, 680, 58)
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 844, 330)
		expect(forms.peek().Strip):toBe(1)
		sized(engine, strip, 0, 0)
		expect(assert(region.Parent).Name):toBe("Middle")
		expect(forms.peek().Strip):toBe(1)
		sized(engine, strip, 680, 58)
		local host = assert(root:FindFirstAncestorWhichIsA("ScreenGui"))
		local theme, other = engine.new("StyleSheet"), engine.new("StyleSheet")
		local link = engine.new("StyleLink")
		link.StyleSheet = theme
		link.Parent = host
		local copied = assert(strip:FindFirstChildWhichIsA("StyleLink"))
		expect(copied.StyleSheet):toBe(theme)
		link.StyleSheet = other
		expect(copied.StyleSheet):toBe(other)
		link.Parent = nil
		expect(copied.StyleSheet):toBe(other)
		link.StyleSheet = theme
		link.Parent = host
		expect(copied.StyleSheet):toBe(theme)
		ride:set(false)
		expect(assert(region.Parent).Name):toBe("Landed")
		expect(strip.Parent):toBe(nil)
		stop()
		expect(strip.Parent):toBe(nil)
	end)

	scenario("scales the top bar strip with a Roblox top bar shorter than 58", function()
		local root, engine, forms, gui, stop = mount(nil, true)
		local T = engine.types
		local region = Nodes.as(root:FindFirstChild("Strip", true), "Frame")
		engine.environment.poke(gui, "TopbarInset", T.Rect.new(143.5, 0, 389, 50.75))
		expect(assert(region.Parent).Name):toBe("Middle")
		local strip = assert(region:FindFirstAncestorWhichIsA("ScreenGui"))
		local topbar = Nodes.as(strip:FindFirstChild("Topbar"), "Frame")
		expect(assert(topbar:FindFirstChildWhichIsA("UIScale")).Scale):toBe(0.875)
		expect(topbar.Size):toBe(T.UDim2.fromScale(1 / 0.875, 1 / 0.875))
		local row = assert(topbar:FindFirstChildWhichIsA("UIPadding"))
		expect(row.PaddingTop):toBe(T.UDim.new(0, 12))
		expect(row.PaddingBottom):toBe(T.UDim.new(0, 2))
		expect(row.PaddingLeft):toBe(T.UDim.new(0, 8))
		expect(row.PaddingRight):toBe(T.UDim.new(0, 8 / 0.875))
		sized(engine, strip, 245.5, 50.75)
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 390, 700)
		expect(forms.peek().Strip):toBe(1)
		engine.environment.poke(gui, "TopbarInset", T.Rect.new(164, 0, 844, 58))
		expect(assert(topbar:FindFirstChildWhichIsA("UIScale")).Scale):toBe(1)
		expect(topbar.Size):toBe(T.UDim2.fromScale(1, 1))
		stop()
	end)

	scenario("keeps ten-foot top bar regions at their own size in the larger console top bar", function()
		local root, engine, forms, gui, stop = mount({ tenFootInterface = true }, true)
		local T = engine.types
		local region = Nodes.as(root:FindFirstChild("Strip", true), "Frame")
		sized(engine, Nodes.as(root:FindFirstChild("Objective", true), "Frame"), 130, 66)
		engine.environment.poke(gui, "TopbarInset", T.Rect.new(0, 0, 1920, 87))
		local strip = assert(region:FindFirstAncestorWhichIsA("ScreenGui"))
		local topbar = Nodes.as(strip:FindFirstChild("Topbar"), "Frame")
		expect(assert(topbar:FindFirstChildWhichIsA("UIScale")).Scale):toBe(1)
		expect(topbar.Size):toBe(T.UDim2.fromScale(1, 1))
		local row = assert(topbar:FindFirstChildWhichIsA("UIPadding"))
		expect(row.PaddingTop):toBe(T.UDim.new(0, 18))
		expect(row.PaddingBottom):toBe(T.UDim.new(0, 3))
		sized(engine, strip, 1920, 87)
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 1920, 993)
		expect(assert(region.Parent).Name):toBe("Middle")
		expect(forms.peek().Strip):toBe(1)
		stop()
	end)

	scenario("counts the Roblox top bar as part of the console top margin", function()
		local w = console(nil, 66)
		local padding = assert(w.root:FindFirstChildWhichIsA("UIPadding"))
		expect(padding.PaddingTop):toBe(w.T.UDim.new(0, 29))
		w.engine.environment.poke(w.gui, "TopbarInset", w.T.Rect.new(24, 0, 1920, 58))
		expect(padding.PaddingTop):toBe(w.T.UDim.new(0, 2))
		expect(padding.PaddingBottom):toBe(w.T.UDim.new(60 / 1080, 0))
		w.runtime:dispose()
	end)

	scenario("follows a live change of the viewing distance in its top margin", function()
		local distance = Compose.cell<<("automatic" | "near" | "ten-foot")?>>("near")
		local root, engine, _, gui, stop = mount({ environment = { viewingDistance = distance } })
		local T = engine.types
		local layer = assert(root:FindFirstAncestorWhichIsA("ScreenGui"))
		engine.environment.poke(layer, "AbsolutePosition", T.Vector2.zero)
		sized(engine, layer, 1920, 1022)
		sized(engine, root, 1920, 1022)
		engine.environment.poke(gui, "TopbarInset", T.Rect.new(24, 0, 1920, 58))
		local padding = assert(root:FindFirstChildWhichIsA("UIPadding"))
		expect(padding.PaddingTop):toBe(T.UDim.new(0, 0))
		distance:set("ten-foot")
		expect(padding.PaddingTop):toBe(T.UDim.new(0, 2))
		distance:set("near")
		expect(padding.PaddingTop):toBe(T.UDim.new(0, 0))
		stop()
	end)

	scenario("keeps the ends of the top bar strip inside the console side margins", function()
		local w = console(nil, 66)
		local row = assert(Nodes.as(w.strip:FindFirstChild("Topbar"), "Frame"):FindFirstChildWhichIsA("UIPadding"))
		expect(row.PaddingLeft):toBe(w.T.UDim.new(0, 66))
		expect(row.PaddingRight):toBe(w.T.UDim.new(0, 90))
		w.engine.environment.poke(w.gui, "TopbarInset", w.T.Rect.new(246, 0, 1920, 87))
		expect(row.PaddingLeft):toBe(w.T.UDim.new(0, 12))
		w.runtime:dispose()
	end)

	scenario("keeps a control the theme rounded up in the scaled top bar", function()
		local lines = 1080 * 1.15
		local root, engine, _, gui, stop = mount({
			tenFootInterface = true,
			theme = Facet.themes.forResolution(Facet.themes.neutralPackage(), lines, lines),
		}, true)
		local region = Nodes.as(root:FindFirstChild("Strip", true), "Frame")
		sized(engine, root:FindFirstChild("Objective", true), 76, 76)
		engine.environment.poke(gui, "TopbarInset", engine.types.Rect.new(0, 0, 1920, 87))
		sized(engine, region:FindFirstAncestorWhichIsA("ScreenGui"), 1920, 87)
		sized(engine, root:FindFirstChild("Zones"), 1920, 993)
		expect(assert(region.Parent).Name):toBe("Middle")
		sized(engine, region:FindFirstChild("Objective", true), 76, 77)
		expect(assert(region.Parent).Name):toBe("Landed")
		stop()
	end)

	scenario("warns once in Studio when a region at an end of the top bar does not fit it", function()
		local env = compositionEnv()
		local warnings: { string } = {}
		env.warn = function(message: string)
			table.insert(warnings, message)
		end
		local ok, err = pcall(function()
			for _, height in { 66, 80 } do
				local w = console(true, height)
				expect(assert(w.gear.Parent).Name):toBe(if height == 66 then "Leading" else "LandedLeading")
				w.engine.heartbeat:Fire(2.5)
				w.engine.heartbeat:Fire(2.5)
				w.runtime:dispose()
			end
			expect(#warnings):toBe(1)
			expect(
				string.find(
					warnings[1],
					"Region 'Gear' (66 by 80 at its last form) does not fit the free part of the Roblox top bar",
					1,
					true
				) ~= nil
			):toBe(true)
		end)
		env.warn = nil
		if not ok then
			error(err, 0)
		end
	end)

	scenario("lands its top bar regions in the top zone when the strip cannot hold their smallest forms", function()
		local root, engine, forms, gui, stop = mount(nil, true)
		local T = engine.types
		local region = Nodes.as(root:FindFirstChild("Strip", true), "Frame")
		engine.environment.poke(gui, "TopbarInset", T.Rect.new(250, 0, 350, 58))
		local strip = assert(region:FindFirstAncestorWhichIsA("ScreenGui"))
		expect(strip.Name):toBe("CompositionTopbar")
		sized(engine, strip, 100, 58)
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 844, 330)
		expect(assert(region.Parent).Name):toBe("Landed")
		expect(assert(assert(region.Parent).Parent).Name):toBe("Top")
		expect(strip.Parent):toBe(assert(root:FindFirstAncestorWhichIsA("ScreenGui")).Parent)
		expect(forms.peek().Strip):toBe(1)
		sized(engine, strip, 680, 58)
		expect(assert(region.Parent).Name):toBe("Middle")
		stop()
	end)
end
