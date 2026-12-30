--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local device = Kit.device
local centre = Kit.centre
local selectedName = Kit.selectedName
local Stacks = require(game:GetService("ReplicatedStorage").FacetLive.parts.in24_stacks)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type ImageModeCell = typeof(require("@repo/tools/typecheck/aliases").ImageModeCell)
type ScreenGuiConstructor = typeof(require("@repo/tools/typecheck/aliases").ScreenGuiConstructor)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type Use = Stacks.Use

local onPhone = Stacks.onPhone
local pagesProbe = Stacks.pagesProbe
local cases: { Case } = {}

local function add(id: string, contracts: { string }, run: (LiveTest) -> ())
	table.insert(cases, { id = id, contracts = contracts, run = run, keepGallery = false })
end

local function fill(node: GuiObject): string
	return `{node:GetStyled("BackgroundColor3")}|{node:GetStyled("BackgroundTransparency")}`
end

local function descendantCount(): number
	return #(Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui):GetDescendants()
end

add("page-view-affordances", {}, function(t)
	local io = device(t)
	local value = pagesProbe(t)
	local indicators = t.find(value.stage, "Indicators")
	t.check("the dots mount", indicators ~= nil)
	if indicators then
		local dots: { GuiObject } = {}
		for _, node in indicators:GetDescendants() do
			if node:IsA("GuiButton") and t.visible(node) then
				table.insert(dots, node)
			end
		end
		t.check("three dot targets", #dots == 3, #dots)
		for _, dot in dots do
			t.check(
				`dot {dot.Name} meets the 44 px target floor`,
				dot.AbsoluteSize.X >= 43.5 and dot.AbsoluteSize.Y >= 43.5,
				dot.AbsoluteSize
			)
		end
		table.sort(dots, function(a: GuiObject, b: GuiObject)
			return a.AbsolutePosition.X < b.AbsolutePosition.X
		end)
		if #dots == 3 then
			io.click(centre(dots[3]))
			t.settle(60)
			t.check(
				"a click on the third dot shows page three",
				value.selection:peek() == "three",
				value.selection:peek()
			)
			GuiService.SelectedObject = dots[1]
			t.settle(3)
			t.check("a dot takes the engine selection", GuiService.SelectedObject == dots[1], selectedName())
			io.key(Enum.KeyCode.Return)
			t.settle(60)
			t.check("Return on the first dot shows page one", value.selection:peek() == "one", value.selection:peek())
			GuiService.SelectedObject = nil
		end
	end
	local nextButton = t.maybe(t.find(value.stage, "Next"), "TextButton")
	if nextButton then
		io.move(Vector2.new(5, 5))
		t.settle(6)
		local rest = fill(nextButton)
		io.move(centre(nextButton))
		io.move(centre(nextButton) + Vector2.new(2, 0))
		t.settle(10)
		t.check("Next hovers under the mouse", nextButton.GuiState == Enum.GuiState.Hover, nextButton.GuiState)
		t.check("and paints its hover fill", fill(nextButton) ~= rest, { rest, fill(nextButton) })
		io.click(centre(nextButton))
		t.settle(60)
		t.check("a click on Next pages forward", value.selection:peek() == "two", value.selection:peek())
	else
		t.check("the Next control mounts", false)
	end
end)

add(
	"touch-page-view-dots",
	{},
	onPhone(function(t: LiveTest)
		local io = device(t)
		local value = pagesProbe(t)
		local indicators = t.find(value.stage, "Indicators")
		local dots: { GuiObject } = {}
		for _, node in (indicators and indicators:GetDescendants() or {}) do
			if node:IsA("GuiButton") and t.visible(node) then
				table.insert(dots, node)
			end
		end
		table.sort(dots, function(a: GuiObject, b: GuiObject)
			return a.AbsolutePosition.X < b.AbsolutePosition.X
		end)
		t.check("three dots on the phone", #dots == 3, #dots)
		if #dots == 3 then
			for _, dot in dots do
				t.check(
					`dot {dot.Name} meets 44 px on touch`,
					dot.AbsoluteSize.X >= 43.5 and dot.AbsoluteSize.Y >= 43.5,
					dot.AbsoluteSize
				)
			end
			io.click(centre(dots[2]))
			t.settle(60)
			t.check(
				"a touch tap on the second dot shows page two",
				value.selection:peek() == "two",
				value.selection:peek()
			)
		end
	end)
)

add("component-setup-error-and-throwing-cleanup", {}, function(t)
	local Facet = t.Facet
	local Compose: ComposeModule = Facet.Compose
	local target = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local baseline = descendantCount()
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime()
	local Host = (runtime.constructors :: unknown) :: RobloxHost
	local released = {}
	local ok, problem = pcall(function()
		return runtime.mount(function()
			Compose.cleanup(function()
				table.insert(released, "partial")
			end)
			local gui = Host.ScreenGui "Partial" {
				Host.Frame "Built" { Size = UDim2.fromOffset(10, 10) },
			}
			error("setup failed on purpose", 0)
			return gui
		end, target)
	end)
	t.settle(4)
	t.note("setup error", tostring(problem))
	t.check("the setup error surfaces to the caller", not ok, problem)
	t.check("the partial component's cleanup ran", table.find(released, "partial") ~= nil, released)
	t.check(
		"no partial instance stays in PlayerGui",
		target:FindFirstChild("Partial") == nil and target:FindFirstChild("Built", true) == nil
	)
	local order = {}
	local stop = runtime.mount(function()
		Compose.cleanup(function()
			table.insert(order, "first")
		end)
		Compose.cleanup(function()
			error("cleanup failed on purpose", 0)
		end)
		Compose.cleanup(function()
			table.insert(order, "third")
		end)
		return Host.ScreenGui "Owner" { Host.Frame "Child" { Size = UDim2.fromOffset(10, 10) } }
	end, target)
	t.settle(2)
	t.check("the component mounts", target:FindFirstChild("Owner") ~= nil)
	local stopped, why = pcall(function()
		stop()
	end)
	t.settle(2)
	t.note("stop with a throwing cleanup", { ok = stopped, error = tostring(why), order = order })
	t.check(
		"every other cleanup still runs",
		table.find(order, "first") ~= nil and table.find(order, "third") ~= nil,
		order
	)
	t.check("the owner's instances are released", target:FindFirstChild("Owner") == nil)
	runtime:dispose()
	t.settle(2)
	t.check(
		"nothing the components built remains",
		target:FindFirstChild("Owner") == nil
			and target:FindFirstChild("Child", true) == nil
			and target:FindFirstChild("Built", true) == nil
	)
	t.note("PlayerGui descendants before and after", { baseline, descendantCount() })
end)

add("compose-delivery-order", {}, function(t)
	local Compose: ComposeModule = t.Facet.Compose
	local owner = Compose.createOwner()
	local source = Compose.cell(0)
	local seen: { number } = {}
	Compose.withOwner(owner, function()
		local first = Compose.formula(function(use: Use)
			return use(source)
		end)
		local second = Compose.formula(function(use: Use)
			return use(source)
		end)
		local primed = { false, false }
		Compose.watch(function(use: Use)
			use(second)
			if primed[2] then
				table.insert(seen, 2)
			end
			primed[2] = true
		end)
		Compose.watch(function(use: Use)
			use(first)
			if primed[1] then
				table.insert(seen, 1)
			end
			primed[1] = true
		end)
	end)
	source:set(1)
	t.settle(2)
	source:set(2)
	t.settle(2)
	t.note("delivery", seen)
	t.check(
		"observers of separately created formulas are delivered in registration order, every change",
		table.concat(seen, ",") == "2,1,2,1",
		seen
	)
	Compose.owner.dispose(owner)
end)

local IMAGE = "rbxassetid://92798715826227"

add("image-tile-slice-resample", {}, function(t)
	local modes: ImageModeCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		modes = (function(value: "fill" | "fit" | "stretch" | "slice" | "tile" | "crop"): ImageModeCell
			return Compose.cell(value)
		end)("fit")
		return UI.HStack "Row" {
			UI.Image "Tile" {
				image = IMAGE,
				scaleMode = "tile" :: "tile",
				tileSize = { width = 16, height = 16 },
				Size = UDim2.fromOffset(64, 64),
			},
			UI.Image "Slice" {
				image = IMAGE,
				scaleMode = "slice" :: "slice",
				sliceCenter = { x0 = 4, y0 = 4, x1 = 12, y1 = 12 },
				sliceScale = 2,
				Size = UDim2.fromOffset(64, 64),
			},
			UI.Image "Pixel" {
				image = IMAGE,
				resample = "pixelated" :: "pixelated",
				Size = UDim2.fromOffset(64, 64),
			},
			UI.Image "Bound" { image = IMAGE, scaleMode = modes, Size = UDim2.fromOffset(64, 64) },
		}
	end, { frames = 20 })
	local tile, slice, pixel, bound =
		t.find(stage, "Tile"), t.find(stage, "Slice"), t.find(stage, "Pixel"), t.find(stage, "Bound")
	t.check("four images mount", tile and slice and pixel and bound and true or false)
	if not (tile and slice and pixel and bound) then
		return
	end
	t.check("tile sets ScaleType Tile", tile:GetStyled("ScaleType") == Enum.ScaleType.Tile, tile:GetStyled("ScaleType"))
	t.check(
		"tileSize reaches TileSize",
		tile:GetStyled("TileSize") == UDim2.fromOffset(16, 16),
		tile:GetStyled("TileSize")
	)
	t.check(
		"slice sets ScaleType Slice",
		slice:GetStyled("ScaleType") == Enum.ScaleType.Slice,
		slice:GetStyled("ScaleType")
	)
	t.check(
		"sliceCenter reaches SliceCenter",
		slice:GetStyled("SliceCenter") == Rect.new(4, 4, 12, 12),
		slice:GetStyled("SliceCenter")
	)
	t.check("sliceScale reaches SliceScale", slice:GetStyled("SliceScale") == 2, slice:GetStyled("SliceScale"))
	t.check(
		"pixelated sets ResampleMode Pixelated",
		pixel:GetStyled("ResampleMode") == Enum.ResamplerMode.Pixelated,
		pixel:GetStyled("ResampleMode")
	)
	local expected = {
		fit = Enum.ScaleType.Fit,
		fill = Enum.ScaleType.Crop,
		crop = Enum.ScaleType.Crop,
		stretch = Enum.ScaleType.Stretch,
	}
	for _, mode in { "fit", "fill", "crop", "stretch", "fit" } :: { "crop" | "fill" | "fit" | "stretch" } do
		modes:set(mode :: "crop" | "fill" | "fit" | "stretch" | "slice" | "tile")
		t.settle(3)
		t.check(
			`a bound scaleMode {mode} sets ScaleType {expected[mode].Name}`,
			bound:GetStyled("ScaleType") == expected[mode],
			bound:GetStyled("ScaleType")
		)
	end
	local Facet = t.Facet
	local refused = {}
	local invalidSpecs: { [string]: unknown } = {
		tileWithoutSize = { image = IMAGE, scaleMode = "tile" :: "tile" },
		sizeWithoutTile = { image = IMAGE, tileSize = { width = 8, height = 8 } },
		sliceWithoutCenter = { image = IMAGE, scaleMode = "slice" :: "slice" },
		centerWithoutSlice = { image = IMAGE, sliceCenter = { x0 = 1, y0 = 1, x1 = 2, y1 = 2 } },
		fractionalTile = { image = IMAGE, scaleMode = "tile" :: "tile", tileSize = { width = 1.5, height = 8 } },
		circleSlice = {
			image = IMAGE,
			scaleMode = "slice" :: "slice",
			sliceCenter = { x0 = 1, y0 = 1, x1 = 2, y1 = 2 },
			shape = "circle" :: "circle",
		},
		unknownMode = { image = IMAGE, scaleMode = "zoom" :: "zoom" },
	}
	for name, spec in invalidSpecs do
		local ok = pcall(function()
			local runtime: ComposeRuntime = Facet.Roblox.createRuntime()
			local stop = runtime.mount(function()
				local UI = Facet.controls(runtime, {})
				return ((runtime.constructors.ScreenGui :: unknown) :: ScreenGuiConstructor)(
					{ UI.Image(spec :: never) },
					"Refusal"
				)
			end, Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui)
			stop()
			runtime:dispose()
		end)
		refused[name] = not ok
		t.check(`{name} is refused`, not ok)
	end
	local leftover = (Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui):FindFirstChild("Refusal")
	t.check("no refused image leaves a ScreenGui behind", leftover == nil)
	if leftover then
		leftover:Destroy()
	end
end)

add("image-scale-mode-renders", {}, function(t)
	local stage = t.mount(function(UI: FacetControls)
		return UI.HStack "Row" {
			UI.Image "Fit" { image = IMAGE, scaleMode = "fit" :: "fit", Size = UDim2.fromOffset(120, 40) },
			UI.Image "Crop" { image = IMAGE, scaleMode = "crop" :: "crop", Size = UDim2.fromOffset(120, 40) },
			UI.Image(
				{ image = IMAGE, scaleMode = "stretch" :: "stretch", Size = UDim2.fromOffset(120, 40) },
				"Stretch"
			),
		}
	end, { frames = 30 })
	for _, name in { "Fit", "Crop", "Stretch" } do
		local node = t.maybe(t.find(stage, name), "ImageLabel")
		t.check(
			`{name} mounts with its own box`,
			node ~= nil and node.AbsoluteSize == Vector2.new(120, 40),
			node and node.AbsoluteSize
		)
		if node then
			t.note(`{name} loaded`, { loaded = node.IsLoaded, scale = node:GetStyled("ScaleType") })
		end
	end
end)

return { cases = cases }
