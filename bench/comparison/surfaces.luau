--!strict

local Facet = require("../../src")
local Types = require("./types")
local S = require("./support")
local nodes = require("../../tests/lib/nodes")
type FrameProps = typeof(require("@repo/tools/typecheck/aliases").FrameNativeProps)

local workloads: { Types.Workload } = {}

local function labels(world: Types.World, prefix: string): string
	local rows: { string } = {}
	for _, node in world.target:GetDescendants() do
		if node:IsA("TextLabel") and type(node.Text) == "string" and string.sub(node.Text, 1, #prefix) == prefix then
			table.insert(rows, node.Text)
		end
	end
	table.sort(rows)
	return table.concat(rows, "\n")
end

table.insert(workloads, {
	id = "dialog-50-cycles",
	iterations = 100,
	what = "Open a confirmation dialog, then activate Confirm and close it, 50 times. Both lanes add a scrim, an outside dismiss target, a selection trap, Back and Return input contexts and the theme dialog fade.",
	prepare = function(world: Types.World, lane: Types.Lane): Types.Scene
		local UI = world.UI
		local open = S.model(world, lane, false)
		local confirmed = 0
		local panel: S.Node? = nil
		local parent: S.Node? = nil
		local stop = S.mount(world, lane, function()
			local actions: { Facet.DialogAction } = {
				{
					id = "Confirm",
					label = "Confirm",
					role = "default",
					onActivate = function()
						confirmed += 1
					end,
				},
			}
			local spec: Facet.DialogSpec = {
				isPresented = assert(open),
				onPresentedChange = function(value)
					assert(open):set(value)
				end,
				title = "Buy kart?",
				content = function()
					return UI.Text "Terms" { text = "Purchase costs 100 coins." }
				end,
				actions = actions,
			}
			return UI.Dialog "ConfirmDialog"(spec)
		end, function(screen)
			parent = screen
		end)
		return {
			step = function(index: number)
				if index % 2 == 1 then
					if lane == "facet" then
						assert(open):set(true)
					else
						local Enum = world.types.Enum
						local contexts: { S.Node } = {}
						local restore = function() end
						local closing = false
						local function close()
							local shown = panel
							if shown == nil or closing then
								return
							end
							closing = true
							shown.Interactable = false
							for _, context in contexts do
								context.Enabled = false
							end
							restore()
							S.animate(
								world,
								shown,
								S.motion.dialog.exit,
								S.motion.present,
								{ GroupTransparency = 1 },
								function()
									shown:Destroy()
									panel = nil
								end
							)
						end
						local layer = S.layer(world, "DialogModal", close, "facet-scrim")
						panel = layer
						local body = S.stack(world, layer, "Panel")
						S.tag(body, "facet-dialog", "facet-panel")
						S.trap(world, body)
						body.ZIndex = 101
						local padding = S.create(world, "UIPadding", "UIPadding", body)
						for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
							padding[side] = world.types.UDim.new(0, 16)
						end
						S.create(world, "UICorner", "UICorner", body)
						S.text(world, body, "Title", "Buy kart?", nil, "heading")
						local scroll = S.create(world, "ScrollingFrame", "Content", body, {
							AutomaticCanvasSize = Enum.AutomaticSize.Y,
							Size = world.types.UDim2.fromOffset(320, 120),
						})
						S.text(world, scroll, "Terms", "Purchase costs 100 coins.")
						local row = S.stack(world, body, "Actions", true)
						local function confirm()
							if closing then
								return
							end
							confirmed += 1
							close()
						end
						local default = S.button(world, row, "Confirm", "Confirm", confirm)
						S.tag(default, "facet-accent")
						table.insert(
							contexts,
							S.inputs(world, layer, "FacetModalBack", 2000, {
								{
									name = "ModalBack",
									keys = { Enum.KeyCode.Escape, Enum.KeyCode.ButtonB },
									pressed = close,
								},
							})
						)
						table.insert(
							contexts,
							S.inputs(world, layer, "FacetShortcut", 1999, {
								{ name = "Shortcut", keys = { Enum.KeyCode.Return }, pressed = confirm },
							})
						)
						layer.Parent = assert(parent)
						restore = S.focus(world, default)
						S.animate(world, layer, S.motion.dialog.enter, S.motion.present, { GroupTransparency = 0 })
					end
				else
					S.fire(world, "Confirm", "Activated")
				end
				world.frame(1)
			end,
			snapshot = function()
				return `{confirmed}:{labels(world, "Purchase costs")}\ndialog={S.tagged(world, "facet-dialog")} scrim={S.tagged(
					world,
					"facet-scrim"
				)} sinks={S.sinks(world)} confirm={S.tagsOf(world, "Confirm")} heading={S.tagged(
					world,
					"facet-type-heading"
				)}`
			end,
			stop = stop,
		}
	end,
})

table.insert(workloads, {
	id = "toast-stream-100",
	iterations = 200,
	what = "Show 100 one-shot result toasts. Each toast stays for four seconds and then closes. Both lanes put the toast in a panel row in a stack and use the theme toast enter and exit motion.",
	prepare = function(world: Types.World, lane: Types.Lane): Types.Scene
		local UI, Compose = world.UI, world.Compose
		local initial: { number } = {}
		local messages = S.model(world, lane, initial)
		local panel: S.Node? = nil
		local parent: S.Node? = nil
		local remaining = 0
		local connection = world.engine.heartbeat:Connect(function(dt: number)
			local shown = panel
			if lane == "plain" and shown then
				remaining -= dt
				if remaining <= 0 then
					panel = nil
					local row = assert(shown:FindFirstChild("ToastRow")) :: S.Node
					S.animate(world, row, S.motion.toast.exit, S.motion.present, {
						GroupTransparency = 1,
						Position = world.types.UDim2.fromOffset(0, -16),
					}, function()
						shown:Destroy()
					end)
				end
			end
		end)
		local stop = S.mount(world, lane, function()
			local Host = world.Host
			local props: FrameProps = {
				Name = "Toasts",
				Compose.keyed {
					from = assert(messages),
					key = function(id: number)
						return id
					end,
					render = function(current: Facet.ReadOnlyValue<number>)
						return UI.Toast {
							message = function(use: Facet.Use)
								return `Reward {use(current)}`
							end,
						}
					end,
				},
			}
			return Host.Frame(props)
		end, function(screen)
			local stack = S.stack(world, screen, "ToastStack")
			local padding = S.create(world, "UIPadding", "UIPadding", stack)
			padding.PaddingTop = world.types.UDim.new(0, 16)
			parent = stack
		end)
		return {
			step = function(index: number)
				if index % 2 == 1 then
					local id = math.ceil(index / 2)
					if lane == "facet" then
						assert(messages):set({ id })
					else
						local slot = S.create(world, "Frame", "ToastSlot", nil, {
							BackgroundTransparency = 1,
							Size = world.types.UDim2.fromScale(1, 0),
							AutomaticSize = world.types.Enum.AutomaticSize.Y,
						})
						local row = S.create(world, "CanvasGroup", "ToastRow", slot, {
							Size = world.types.UDim2.fromScale(1, 0),
							AutomaticSize = world.types.Enum.AutomaticSize.Y,
						})
						S.tag(row, "facet-snackbar", "facet-panel", "facet-floating")
						row.GroupTransparency = 1
						row.Position = world.types.UDim2.fromOffset(0, -16)
						local padding = S.create(world, "UIPadding", "UIPadding", row)
						padding.PaddingLeft, padding.PaddingRight =
							world.types.UDim.new(0, 12), world.types.UDim.new(0, 12)
						padding.PaddingTop, padding.PaddingBottom =
							world.types.UDim.new(0, 8), world.types.UDim.new(0, 8)
						S.create(world, "UICorner", "UICorner", row)
						S.text(world, row, "Message", `Reward {id}`, nil, "")
						slot.Parent = assert(parent)
						panel = slot
						remaining = 4
						S.animate(world, row, S.motion.toast.enter, S.motion.present, {
							GroupTransparency = 0,
							Position = world.types.UDim2.fromOffset(0, 0),
						})
					end
					world.frame()
				else
					world.frame(5)
					world.frame(1)
				end
			end,
			snapshot = function()
				return `{labels(world, "Reward ")}\nsnackbar={S.tagged(world, "facet-snackbar")}`
			end,
			stop = function()
				connection:Disconnect()
				stop()
			end,
		}
	end,
})

table.insert(workloads, {
	id = "tabs-5-100-switches",
	iterations = 100,
	what = "Switch 100 times among five peer pages and keep each visited page and its content. Both lanes mark the current tab, show its selection indicator and add shoulder-button input contexts.",
	prepare = function(world: Types.World, lane: Types.Lane): Types.Scene
		local UI = world.UI
		local selection = S.model(world, lane, "1")
		local current = "1"
		local pages: { [string]: S.Node } = {}
		local tabs: { Facet.Tab } = {}
		for i = 1, 5 do
			table.insert(tabs, {
				id = tostring(i),
				label = `Tab {i}`,
				content = function()
					return UI.Text("Page" .. i)({ text = `Page {i} content` })
				end,
			})
		end
		local stop = S.mount(world, lane, function()
			return UI.TabView "Tabs" {
				selection = assert(selection),
				tabs = tabs,
				placement = "topBar",
				transition = false,
			}
		end, function(screen)
			local Enum = world.types.Enum
			local root = S.stack(world, screen, "Tabs")
			local bar = S.stack(world, root, "TabBar", true)
			local content = S.create(world, "Frame", "Content", root, {
				BackgroundTransparency = 1,
				Size = world.types.UDim2.fromScale(1, 1),
			})
			local buttons: { [string]: S.Node } = {}
			local marks: { [string]: S.Node } = {}
			local function select(id: string)
				local previous = pages[current]
				if previous then
					previous.Visible = false
					buttons[current]:RemoveTag("facet-tab-current")
					marks[current].Visible = false
				end
				current = id
				local page = pages[id]
				if page == nil then
					local made = S.create(world, "Frame", id, nil, {
						BackgroundTransparency = 1,
						Size = world.types.UDim2.fromScale(1, 1),
					})
					made.SelectionGroup = true
					S.text(world, made, "Page" .. id, `Page {id} content`)
					made.Parent = content
					pages[id] = made
					page = made
				end
				assert(page).Visible = true
				buttons[id]:AddTag("facet-tab-current")
				marks[id].Visible = true
			end
			for i = 1, 5 do
				local id = tostring(i)
				local button = S.button(world, bar, "Tab" .. i, `Tab {i}`, function()
					select(id)
				end)
				S.tag(button, "facet-tab-item")
				local mark = S.create(world, "Frame", "SelectionIndicator", button, { BorderSizePixel = 0 })
				mark.Visible = false
				S.tag(mark, "facet-selection-indicator")
				buttons[id], marks[id] = button, mark
			end
			local function shift(by: number)
				select(tostring((assert(tonumber(current)) - 1 + by) % 5 + 1))
			end
			local bumpers = {
				S.inputs(world, screen, "FacetPreviousTab", 50, {
					{
						name = "PreviousTab",
						keys = { Enum.KeyCode.ButtonL1 },
						pressed = function()
							shift(-1)
						end,
					},
				}),
				S.inputs(world, screen, "FacetNextTab", 50, {
					{
						name = "NextTab",
						keys = { Enum.KeyCode.ButtonR1 },
						pressed = function()
							shift(1)
						end,
					},
				}),
			}
			local gui = if world.guiService then nodes.double(world.guiService) else nil
			local function sync()
				local selected: S.Node? = if gui then gui.SelectedObject :: S.Node? else nil
				local inside = selected ~= nil and selected:IsDescendantOf(bar)
				for _, context in bumpers do
					context.Enabled = inside
				end
			end
			if gui then
				gui:GetPropertyChangedSignal("SelectedObject"):Connect(sync)
			end
			sync()
			select("1")
		end)
		return {
			step = function(index: number)
				local id = tostring(index % 5 + 1)
				if lane == "facet" then
					assert(selection):set(id)
				else
					S.fire(world, "Tab" .. id, "Activated")
				end
				world.frame()
			end,
			snapshot = function()
				local id = if lane == "facet" then assert(selection):peek() else current
				local marked: { string } = {}
				for _, node in world.target:GetDescendants() do
					if node:HasTag("facet-tab-current") then
						table.insert(marked, tostring(nodes.double(node).Text))
					end
				end
				return `{S.find(world, "Page" .. id).Text}:{labels(world, "Page ")}\ncurrent={table.concat(marked, ",")} indicators={S.tagged(
					world,
					"facet-selection-indicator"
				)} sinks={S.sinks(world)}`
			end,
			stop = stop,
		}
	end,
})

table.insert(workloads, require("./radial_surface"))

table.insert(workloads, {
	id = "navigation-5-20-cycles",
	iterations = 200,
	what = "Push five child pages and pop them, 20 times; root has no Back action and covered pages remain retained.",
	prepare = function(world: Types.World, lane: Types.Lane): Types.Scene
		local UI, Compose = world.UI, world.Compose
		local initial: { Facet.NavigationEntry<number> } = {}
		local path = S.model(world, lane, initial)
		local depth = 0
		local pages: { S.Node } = {}
		local parent: S.Node? = nil
		local function plainPush(level: number)
			if #pages > 0 then
				pages[#pages].Visible = false
			end
			local page = S.stack(world, assert(parent), "Level" .. level)
			local bar = S.stack(world, page, "NavigationBar", true)
			if level > 0 then
				local back = S.button(world, bar, "Back" .. level, "", function() end)
				local row = S.stack(world, back, "Content", true)
				S.create(world, "ImageLabel", "LeadingIcon", row, { Size = world.types.UDim2.fromOffset(20, 20) })
				S.text(world, row, "Title", "Back")
			end
			S.text(world, bar, "Title", `Level {level}`)
			local destination = S.stack(world, page, "Destination")
			S.text(world, destination, "PageText" .. level, `Destination {level}`)
			table.insert(pages, page)
		end
		local destinations: { [string]: Facet.NavigationDestination<number> } = {
			level = {
				title = "Details",
				content = function(entry)
					assert(entry and entry.value)
					return UI.Text("PageText" .. entry.value)({ text = `Destination {entry.value}` })
				end,
			},
		}
		local stop = S.mount(world, lane, function()
			return UI.NavigationStack "Navigation" {
				path = assert(path),
				root = {
					title = "Home",
					content = function()
						return UI.Text "PageText0" { text = "Destination 0" }
					end,
				},
				destinations = destinations,
				transition = false,
			}
		end, function(screen)
			parent = S.stack(world, screen, "Navigation")
			plainPush(0)
		end)
		return {
			step = function(index: number)
				local phase = (index - 1) % 10
				depth += if phase < 5 then 1 else -1
				if lane == "facet" then
					local nextPath = table.clone(assert(path):peek())
					if phase < 5 then
						table.insert(nextPath, { id = "level", value = depth })
					else
						table.remove(nextPath)
					end
					assert(path):set(nextPath)
				elseif phase < 5 then
					plainPush(depth)
				else
					assert(table.remove(pages)):Destroy()
					pages[#pages].Visible = true
				end
				world.frame()
			end,
			snapshot = function()
				return tostring(S.find(world, "PageText" .. depth).Text) .. ":" .. labels(world, "Destination ")
			end,
			stop = stop,
		}
	end,
})

return workloads
