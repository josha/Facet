--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local FixtureRoblox = require("@verify/src/roblox")
local Nodes = require("./lib/nodes")
local VerifyRoblox = require("@verify/src/roblox")
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local FixtureComposeTypes = require("../src/vendor/compose/src/core")
local FixtureNavigationTypes = require("../src/ui/navigation_types")
local FixtureContentTypes = require("../src/ui/content_types")
local FixtureContentProps = require("../src/ui/content_props")
local Facet = require("../src")
local worlds = require("./lib/content_world")
local Compose: ComposeModule = Facet.Compose
local UDim2 = require("./lib/native_engine").types.UDim2
local function cardSpec(log: { string }): FixtureContentProps.CardSpec
	local command: FixtureNavigationTypes.MenuCommand = {
		id = "hide",
		label = "Not interested",
		onSelect = function()
			table.insert(log, "hide")
		end,
	}
	local spec: FixtureContentProps.CardSpec = {
		image = "rbxassetid://1",
		title = "Nebula Racers",
		caption = "Friends playing",
		onActivate = function()
			table.insert(log, "body")
		end,
		primaryAction = {
			label = "Play",
			onActivate = function()
				table.insert(log, "primary")
			end,
		},
		menu = {
			items = {
				command,
			},
		},
	}
	return spec
end
local function mount(
	spec: FixtureContentProps.CardSpec,
	options: ControlOptions?,
	touch: boolean?
): (worlds.World, Frame, FixtureContentTypes.CardControls)
	local controls: FixtureContentTypes.CardControls = {}
	spec.controls = controls
	local world = worlds.new(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame {
			Name = "Row",
			UI.Card "C"(spec),
			UI.Button { Name = "Next", label = "Next" },
		}
	end, options or { motionLevel = "none" })
	if touch then
		world.engine.environment.poke(world.input, "TouchEnabled", true)
	end
	return world, world.get("C", "Frame"), controls
end
local function attr(root: Frame, name: string)
	return root:GetAttribute("Facet" .. name)
end
local function plate(world: worlds.World)
	return world.get("Reveal", "Frame")
end
local function primary(world: worlds.World)
	return world.get("Primary", "TextButton")
end
local function more(world: worlds.World)
	return world.get("More", "TextButton")
end
local function hover(root: Frame, inside: boolean)
	Nodes.fire(if inside then root.MouseEnter else root.MouseLeave)
end
local function settle(world: worlds.World, seconds: number)
	for _ = 1, math.ceil(seconds * 60) do
		world.engine.heartbeat:Fire(1 / 60)
	end
end
local function lift(root: Frame): string
	local scale = Nodes.as(root:FindFirstChild("Lift"), "UIScale").Scale
	local shadow = Nodes.as(root:FindFirstChild("LiftShadow", true), "UIShadow")
	return `scale {math.floor(scale * 1000 + 0.5) / 1000} shadow {shadow ~= nil and shadow.Enabled == true}`
end
type CardRecord = { id: string, title: string }
local function gridWorld(count: number, twoGrids: boolean?, reduced: boolean?)
	local log: { string } = {}
	local controlsByGrid: { [string]: { [string]: FixtureContentTypes.CardControls } } = { A = {}, B = {} }
	local cardsByGrid: { [string]: { [string]: Frame } } = { A = {}, B = {} }
	local sources: { [string]: FixtureComposeTypes.Value<{ CardRecord }> } = {
		A = Compose.cell((function()
			local out: { CardRecord } = {}
			for index = 1, count do
				out[index] = { id = `i{index}`, title = `Game {index}` }
			end
			return out
		end)()),
		B = Compose.cell({ { id = "i1", title = "Other 1" }, { id = "i2", title = "Other 2" } }),
	}
	local world = worlds.new(function(UI: FacetControls, Host: RobloxHost)
		local function grid(name: string)
			local controls, cards = controlsByGrid[name], cardsByGrid[name]
			local spec: Facet.KeyedCollectionSpec<CardRecord, string> = {
				Name = name,
				from = sources[name],
				key = "id",
				columns = 3,
				itemSize = 280,
				gap = 16,
				onActivate = function(_item: CardRecord, key: string)
					local entry = controls[key]
					if entry then
						assert(entry.enterActions)()
					end
				end,
				render = function(
					current: FixtureComposeTypes.ReadOnlyValue<CardRecord>,
					_placement: FixtureComposeTypes.ReadOnlyValue<FixtureComposeTypes.Placement>,
					key: FixtureComposeTypes.ReadOnlyValue<string>
				): GuiObject
					local entry: FixtureContentTypes.CardControls = {}
					local command: FixtureNavigationTypes.MenuCommand = {
						id = "hide",
						label = "Not interested",
						onSelect = function()
							table.insert(log, `hide:{key:peek()}`)
						end,
					}
					local card: Frame = UI.Card {
						Name = "Card",
						image = "rbxassetid://1",
						title = function(use: FixtureComposeTypes.Use)
							return use(current).title
						end,
						controls = entry,
						browseTarget = function()
							local node = cards[key:peek()]
							local content = if node then node.Parent else nil
							local hit = if content then content:FindFirstChild("RowHit") else nil
							return if hit and hit:IsA("GuiObject") then hit else nil
						end,
						primaryAction = {
							label = "Play",
							onActivate = function()
								table.insert(log, `play:{key:peek()}`)
							end,
						},
						menu = {
							items = {
								command,
							},
						},
					}
					local held: string? = nil
					local function forget()
						if held ~= nil and cards[held] == card then
							cards[held], controls[held] = nil, nil
						end
					end
					Compose.watch(function(use: FixtureComposeTypes.Use)
						forget()
						local now = use(key)
						held = now
						cards[now], controls[now] = card, entry
					end)
					Compose.cleanup(forget)
					return card
				end,
			}
			return UI.VirtualGrid(spec)
		end
		local children: { Facet.Child } = { grid("A") }
		if twoGrids then
			table.insert(children, grid("B"))
		end
		return Host.Frame { Name = "Page", table.unpack(children) }
	end, { motionLevel = if reduced ~= false then "none" else "normal" })
	for _, name in (if twoGrids then { "A", "B" } else { "A" }) do
		local node = world.get(name, "ScrollingFrame")
		world.engine.environment.poke(node, "AbsoluteWindowSize", world.V2(900, 600))
	end
	return {
		world = world,
		log = log,
		sources = sources,
		controls = controlsByGrid,
		cards = cardsByGrid,
		hit = function(key: string, name: string?)
			local card = cardsByGrid[name or "A"][key]
			return card and card.Parent and card.Parent:FindFirstChild("RowHit")
		end,
		card = function(key: string, name: string?)
			return cardsByGrid[name or "A"][key]
		end,
	}
end
local function geometryWorld(reveal: "automatic" | "always"): (worlds.World, FixtureContentTypes.CardControls)
	local roots: { VerifyRoblox.Instance } = {}
	local controls: FixtureContentTypes.CardControls = {}
	local world = worlds.new(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame {
			Size = UDim2.fromOffset(320, 800),
			UI.Card "Plain" {
				title = "Course",
				caption = "Friends playing",
				onActivate = function() end,
			},
			UI.Card "Actions" {
				title = "Course",
				caption = "Friends playing",
				onActivate = function() end,
				reveal = reveal,
				controls = controls,
				primaryAction = { label = "Play", onActivate = function() end },
			},
		}
	end, { motionLevel = "none" }, {
		layout = {
			roots = function()
				return roots
			end,
			viewport = function()
				return { X = 800, Y = 600 }
			end,
		},
	})
	table.insert(roots, FixtureRoblox.assertInstance(world.screen))
	assert(world.layout).step()
	return world, controls
end

return {
	Compose = Compose,
	cardSpec = cardSpec,
	mount = mount,
	attr = attr,
	plate = plate,
	primary = primary,
	more = more,
	hover = hover,
	settle = settle,
	lift = lift,
	gridWorld = gridWorld,
	geometryWorld = geometryWorld,
}
