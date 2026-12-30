--!strict
local Facet = require("../../src")
local Types = require("./types")
local S = require("./support")

return {
	id = "radial-50-cycles",
	iterations = 100,
	what = "Open a four-command radial menu, select Wave and close it, 50 times. Both lanes draw four Path2D ring sectors, a centre close button, a selection preview, a scrim, gamepad and keyboard input contexts and the theme radial fade, and hide the launcher while the menu is open.",
	prepare = function(world: Types.World, lane: Types.Lane): Types.Scene
		local UI = world.UI
		local open = S.model(world, lane, false)
		local actions = { "Wave", "Dance", "Point", "Cheer" }
		local items: { Facet.RadialItem<string> } = {}
		local selected = ""
		for _, label in actions do
			local item: Facet.RadialAction<string> = {
				id = label,
				label = label,
				onSelect = function()
					selected = label
				end,
			}
			table.insert(items, item)
		end
		local parent: S.Node? = nil
		local launcher: S.Node? = nil
		local stop = S.mount(world, lane, function()
			local spec: Facet.RadialMenuSpec<string> =
				{ label = "Emotes", isPresented = assert(open), items = items, preset = "donut" }
			local RadialMenu: typeof(require("@repo/tools/typecheck/aliases").RadialMenuBuilder) = UI.RadialMenu
			return RadialMenu<<string>>(spec, "Emotes")
		end, function(screen)
			parent = screen
			launcher = S.button(world, screen, "Launcher", "Emotes", function() end)
		end)
		local Enum, D2, V2 = world.types.Enum, world.types.UDim2, world.types.Vector2
		local inner, outer, gap = 72, 152, 2
		local radius = (inner + outer) / 2
		local function arc(angle: number): { unknown }
			local trim = math.deg(math.asin(gap / 2 / radius))
			local from, to = math.rad(angle - 45 + trim), math.rad(angle + 45 - trim)
			local handle = 4 / 3 * math.tan((to - from) / 4) * radius
			local points: { unknown } = {}
			for _, at in { from, to } do
				local x, y = outer + math.sin(at) * radius, outer - math.cos(at) * radius
				local dx, dy = math.cos(at) * handle, math.sin(at) * handle
				table.insert(
					points,
					world.types.Path2DControlPoint.new(
						D2.fromOffset(x, y),
						D2.fromOffset(-dx, -dy),
						D2.fromOffset(dx, dy)
					)
				)
			end
			return points
		end
		local function openRing()
			local closing = false
			local candidate: number? = nil
			local buttons: { S.Node } = {}
			local wedges: { S.Node } = {}
			local contexts: { S.Node } = {}
			local restore = function() end
			local root: S.Node
			local function close()
				if closing then
					return
				end
				closing = true
				root.Interactable = false
				for _, context in contexts do
					context.Enabled = false
				end
				restore()
				assert(launcher).Visible = true
				S.animate(world, root, S.motion.radial.exit, S.motion.present, { GroupTransparency = 1 }, function()
					root:Destroy()
				end)
			end
			root = S.layer(world, "RadialModal", close)
			local ring = S.create(world, "Frame", "RadialPanel", root, {
				BackgroundTransparency = 1,
				Size = D2.fromOffset(2 * outer, 2 * outer),
			})
			ring.AnchorPoint = V2.new(0.5, 0.5)
			ring.Position = D2.fromScale(0.5, 0.5)
			ring.ZIndex = 101
			S.trap(world, ring)
			local plate = S.create(world, "Frame", "SelectionPlate", root, { BorderSizePixel = 0 })
			plate.Visible = false
			S.tag(plate, "facet-tooltip")
			local preview = S.text(world, root, "SelectionPreview", "", nil, "caption")
			preview.Visible = false
			local function highlight(index: number?)
				local previous = candidate
				if previous then
					buttons[previous]:RemoveTag("facet-selected")
					wedges[previous]:RemoveTag("facet-radial-candidate")
				end
				candidate = index
				if index then
					S.tag(buttons[index], "facet-selected")
					S.tag(wedges[index], "facet-radial-candidate")
					preview.Text = actions[index]
				end
				preview.Visible = index ~= nil
				plate.Visible = index ~= nil
			end
			local function choose(index: number)
				if closing then
					return
				end
				selected = actions[index]
				close()
			end
			for index, label in actions do
				local angle = (index - 1) * 90
				local sector = S.create(world, "Frame", "Sector-" .. label, ring, {
					BackgroundTransparency = 1,
					Size = D2.fromScale(1, 1),
				})
				local wedge = S.create(world, "Path2D", "Sector", sector)
				wedge.Thickness = outer - inner
				wedge.Closed = false
				wedge.ZIndex = 102
				S.tag(wedge, "facet-radial-sector")
				local path = (wedge :: unknown) :: S.Path
				path:SetControlPoints(arc(angle))
				local button = S.button(world, sector, label, label, function()
					choose(index)
				end)
				S.tag(button, "facet-radial-item", "facet-radial-label", "facet-appearance-utility")
				button.AnchorPoint = V2.new(0.5, 0.5)
				button.Position = D2.fromOffset(
					outer + math.sin(math.rad(angle)) * radius,
					outer - math.cos(math.rad(angle)) * radius
				)
				button.ZIndex = 105
				button.MouseEnter:Connect(function(...: unknown)
					highlight(index)
				end)
				button.MouseLeave:Connect(function(...: unknown)
					highlight(nil)
				end)
				button.SelectionGained:Connect(function(...: unknown)
					highlight(index)
				end)
				buttons[index], wedges[index] = button, wedge
			end
			local center = S.button(world, root, "Center", "", close)
			S.tag(center, "facet-button-glyph", "facet-appearance-utility")
			center.AnchorPoint = V2.new(0.5, 0.5)
			center.Position = D2.fromScale(0.5, 0.5)
			center.ZIndex = 106
			S.create(world, "UICorner", "UICorner", center)
			local icon = S.create(world, "ImageLabel", "LeadingIcon", center, {
				BackgroundTransparency = 1,
				Size = D2.fromOffset(20, 20),
			})
			S.tag(icon, "facet-icon")
			local function toward(index: number): () -> ()
				return function()
					highlight(index)
				end
			end
			table.insert(
				contexts,
				S.inputs(world, root, "FacetModalBack", 2000, {
					{ name = "ModalBack", keys = { Enum.KeyCode.Escape, Enum.KeyCode.ButtonB }, pressed = close },
				})
			)
			table.insert(
				contexts,
				S.inputs(world, root, "FacetRadial", 2000, {
					{
						name = "RadialAim",
						keys = { Enum.KeyCode.Thumbstick1 },
						aim = function(value: unknown)
							if typeof(value) ~= "Vector2" or value.Magnitude < 0.5 then
								return
							end
							highlight(math.floor((math.deg(math.atan2(value.X, value.Y)) + 45) % 360 / 90) + 1)
						end,
					},
					{
						name = "RadialCommit",
						keys = { Enum.KeyCode.ButtonA, Enum.KeyCode.Return },
						pressed = function()
							if candidate then
								choose(candidate)
							end
						end,
					},
					{ name = "Radial-up", keys = { Enum.KeyCode.DPadUp, Enum.KeyCode.Up }, pressed = toward(1) },
					{
						name = "Radial-right",
						keys = { Enum.KeyCode.DPadRight, Enum.KeyCode.Right },
						pressed = toward(2),
					},
					{ name = "Radial-down", keys = { Enum.KeyCode.DPadDown, Enum.KeyCode.Down }, pressed = toward(3) },
					{ name = "Radial-left", keys = { Enum.KeyCode.DPadLeft, Enum.KeyCode.Left }, pressed = toward(4) },
				})
			)
			assert(launcher).Visible = false
			root.Parent = assert(parent)
			restore = S.focus(world, buttons[1])
			S.animate(world, root, S.motion.radial.enter, S.motion.present, { GroupTransparency = 0 })
		end
		return {
			step = function(index: number)
				if index % 2 == 1 then
					if lane == "facet" then
						assert(open):set(true)
					else
						openRing()
					end
				else
					local target: TextButton? = nil
					for _, node in world.target:GetDescendants() do
						if node:IsA("TextButton") and node.Text == "Wave" then
							target = node
							break
						end
					end
					assert(target, "Wave target missing")
					world.engine.environment.fire(target, "Activated")
					if lane == "facet" then
						assert(open):set(false)
					end
				end
				world.frame(1)
			end,
			snapshot = function()
				return `{selected}\nitems={S.tagged(world, "facet-radial-item")} sectors={S.tagged(
					world,
					"facet-radial-sector"
				)} sinks={S.sinks(world)} launcher={S.find(world, "Launcher").Visible} wave={S.tagsOf(world, "Wave")}`
			end,
			stop = stop,
		}
	end,
}
