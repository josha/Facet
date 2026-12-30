--!strict
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")
local nativeApp = require("../bench/native_app")

type Row = { id: string }

return function(harness: Verify.Harness)
	local function mount(context: Verify.Context, count: number, mode: "all" | "windowed")
		local state = nativeApp()
		local Compose, V2, environment = state.Compose, state.types.Vector2, state.engine.environment
		local initial: { Row } = {}
		for index = 1, count do
			table.insert(initial, { id = tostring(index) })
		end
		local built: { [string]: number } = {}
		local root: ScrollingFrame
		local layer = state.engine.new("ScreenGui")
		layer.Parent = state.target
		local function poke(node: Instance, property: string, value: unknown)
			environment.poke(VerifyRoblox.assertInstance(node), property, value)
		end
		local stop = state.runtime.mount(function()
			local list = state.UI.VirtualList {
				from = Compose.cell(initial),
				key = "id",
				mode = mode,
				itemSize = 40,
				measure = true,
				overscan = 0,
				render = function(current: Facet.ReadOnlyValue<Row>): GuiObject
					local id = current:peek().id
					built[id] = (built[id] or 0) + 1
					local card = state.Host.Frame "Card" { state.Host.TextLabel "Caption" { Text = id } }
					poke(card, "AbsoluteSize", V2.new(200, 60))
					return card
				end,
			}
			assert(list:IsA("ScrollingFrame"))
			root = list
			return list
		end, layer)
		context:defer(function()
			stop()
			state.dispose()
			Verify.expect(state.engine.census().connections):toBe(0)
		end)
		local function window(extent: number)
			poke(root, "AbsoluteSize", V2.new(200, extent))
			poke(root, "AbsoluteWindowSize", V2.new(200, extent))
		end
		local function content(name: string): Instance
			return assert(assert(assert(root:FindFirstChild("Items")):FindFirstChild(name)):FindFirstChild("Content"))
		end
		local function paint(name: string)
			local nodes = content(name):GetDescendants()
			table.insert(nodes, content(name))
			for _, node in nodes do
				if node:IsA("GuiObject") then
					poke(node, "AbsoluteSize", V2.new(200, 60))
					if node:IsA("TextLabel") then
						poke(node, "TextBounds", V2.new(60, 20))
					end
				end
			end
		end
		local function frames(amount: number)
			for _ = 1, amount do
				state.frame()
			end
		end
		return {
			root = root,
			layer = layer,
			built = built,
			window = window,
			content = content,
			paint = paint,
			frames = frames,
		}
	end

	harness:case("a measured row that knows its size while it is built is built one time and shown", function(context)
		local world = mount(context, 3, "all")
		world.window(400)
		for index = 1, 3 do
			world.paint(tostring(index))
		end
		world.frames(8)
		Verify.expect(world.built):toEqual({ ["1"] = 1, ["2"] = 1, ["3"] = 1 })
		for index = 1, 3 do
			Verify.expect(world.content(tostring(index)):GetAttribute("FacetCollectionReady")):toBe(true)
		end
	end)

	harness:case("a row that left the window before it was painted does not keep the others hidden", function(context)
		local world = mount(context, 8, "windowed")
		world.window(160)
		world.frames(2)
		Verify.expect(world.built["4"]):toBe(1)
		local items = assert(world.root:FindFirstChild("Items"))
		local shown: { string } = {}
		for _, node in items:GetChildren() do
			if node:IsA("Frame") then
				table.insert(shown, node.Name)
			end
		end
		table.sort(shown)
		Verify.expect(shown):toEqual({ "1", "2", "3" })
		for _, name in shown do
			world.paint(name)
		end
		world.frames(8)
		for _, name in shown do
			Verify.expect(world.content(name):GetAttribute("FacetCollectionReady")):toBe(true)
		end
	end)

	harness:case("a list that leaves its layer keeps its rows while its size is meaningless", function(context)
		local world = mount(context, 3, "windowed")
		world.window(400)
		world.frames(2)
		local built = table.clone(world.built)
		local items = world.root:FindFirstChild("Items")
		world.root.Parent = nil
		world.window(0)
		world.window(40)
		Verify.expect(world.root:FindFirstChild("Items")):toBe(items)
		Verify.expect(world.built):toEqual(built)
		world.root.Parent = world.layer
	end)
end
