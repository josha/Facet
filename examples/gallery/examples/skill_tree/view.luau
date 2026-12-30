--!strict
type Context = typeof(require("@repo/examples/types").Context)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)
type Attributes = typeof(require("@repo/tools/typecheck/aliases").Attributes)
local model = require("./model")
type Node = model.Node
local art = require("./art")

return function(ctx: Context)
	local parts = require("./progression")(ctx)
	local UI = parts.UI
	local Host = parts.Host
	local C = parts.C
	local runtime = parts.runtime
	local D2 = parts.D2
	local V2 = parts.V2
	local theme = parts.theme
	local text = parts.text
	local color = parts.color
	local state = parts.state
	local height = parts.height
	local short = parts.short
	local zoom = parts.zoom
	local focus = parts.focus
	local camera = parts.camera
	local notice = parts.notice
	local last = parts.last
	local flash = parts.flash
	local nodes = parts.nodes
	local viewport = parts.viewport
	local reduced = parts.reduced
	local env = parts.env
	local sequence = parts.sequence
	local select = parts.select
	local reveal = parts.reveal
	local buy = parts.buy
	local label = parts.label
	local visible = parts.visible
	local boardSize = parts.boardSize
	local function tile(current: ReadOnlyValue<Node>): GuiObject
		local node = current:peek()
		local status = C.formula(function(use: Use)
			return model.status(use(state), node)
		end)
		local selected = C.formula(function(use: Use)
			return use(state).selected == node.id
		end)
		local hovering = C.cell(false)
		local target = C.cell(0)
		local enter = runtime.tween(function(use: Use)
			return use(target)
		end, {
			seconds = function()
				return assert(theme:peek().metrics.motion.durations).travel
			end,
			ease = C.easing.outCubic,
			reducedMotion = reduced,
		})
		local emphasis = runtime.tween(function(use: Use)
			return if use(hovering) or use(selected) then 1 else 0
		end, {
			seconds = function()
				return theme:peek().metrics.motion.fast
			end,
			reducedMotion = reduced,
		})
		local function ink(use: Use): Color3
			return if use(status) == "locked"
				then color("content", use):Lerp(color("surfaceStrong", use), 0.35)
				else color("accent", use)
		end
		local body = Host.Frame "Gem" {
			Size = D2.fromOffset(180, 156),
			Position = D2.fromScale(0.5, 0.5),
			AnchorPoint = V2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			C.show(selected, function()
				return art.outline(ctx, function(use: Use)
					return color("accent", use):Lerp(color("contentStrong", use), 0.7)
				end)
			end),
			Host.UIScale {
				Scale = function(use: Use)
					return (0.3 + 0.7 * use(enter)) * (1 + 0.045 * use(emphasis))
				end,
			},
			art.hex(ctx, "Edge", 180, function(use: Use)
				local strength = if use(selected) then 1 elseif use(status) == "locked" then 0.13 else 0.8
				local edge = color("surfaceStrong", use):Lerp(ink(use), strength)
				return if use(last) == node.id and not use(reduced)
					then edge:Lerp(color("contentStrong", use), use(flash) * 0.7)
					else edge
			end, 3),
			art.hex(ctx, "Bevel", 174, function(use: Use)
				return color("surface", use):Lerp(ink(use), 0.18)
			end, 4),
			art.hex(ctx, "Face", 164, function(use: Use)
				return color("surfaceStrong", use):Lerp(ink(use), if use(status) == "owned" then 0.75 else 0.12)
			end, 5),
			Host.Frame "Emblem" {
				ZIndex = 8,
				Size = D2.fromOffset(48, 48),
				Position = D2.fromScale(0.5, 0.27),
				AnchorPoint = V2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				C.show(function(use: Use)
					return use(status) == "locked"
				end, function()
					return art.icon(ctx, "lock", ink, 30)
				end),
				C.show(function(use: Use)
					return use(status) ~= "locked"
				end, function()
					return art.icon(ctx, node.icon, function(use: Use)
						return if use(status) == "owned" then color("onAccent", use) else color("contentStrong", use)
					end, 36)
				end),
			},
			UI.Text "SkillName" {
				TextColor3 = function(use: Use)
					return color(if use(status) == "owned" then "onAccent" else "content", use)
				end,
				text = text(node.id .. "Name"),
				textRole = "control",
				textAlign = "center",
				wrap = false,
				truncate = "end",
				AutoLocalize = false,
				Size = D2.fromOffset(120, 24),
				Position = D2.new(0.5, 0, 0, 70),
				AnchorPoint = V2.new(0.5, 0),
				ZIndex = 8,
			},
			UI.Text "SkillStatus" {
				TextColor3 = function(use: Use)
					return color(if use(status) == "owned" then "onAccent" else "content", use)
				end,
				text = function(use: Use)
					return if use(status) == "owned"
						then text("owned")
						elseif use(status) == "locked" then text("locked")
						else text(if use(selected) then "unlock" else "cost", { cost = tostring(node.cost) })
				end,
				textRole = "caption",
				textAlign = "center",
				wrap = false,
				truncate = "end",
				AutoLocalize = false,
				Size = D2.fromOffset(92, 20),
				Position = D2.new(0.5, 0, 0, 106),
				AnchorPoint = V2.new(0.5, 0),
				ZIndex = 8,
			},
		}
		local selectionImage = Host.Frame "HexFocus" {
			Size = D2.fromScale(0.3, 0.025),
			Position = D2.fromScale(0.35, 1.025),
			AnchorPoint = V2.new(0.5, 0.5),
			BackgroundColor3 = function(use: Use)
				return color(if use(status) == "owned" then "onAccent" else "contentStrong", use)
			end,
			BorderSizePixel = 0,
		}
		local button = UI.Button("Skill_" .. node.id)({
			Attributes = { FacetOwnsTaps = true },
			name = text("inspect", { name = text(node.id .. "Name") }),
			SelectionImageObject = C.static(selectionImage),
			label = "",
			appearance = "utility",
			BackgroundTransparency = 1,
			Size = D2.fromOffset(136, 120),
			AnchorPoint = V2.new(0.5, 0.5),
			Position = D2.fromScale(0.5, 0.5),
			ZIndex = 10,
			pop = false,
			AutoLocalize = false,
			onActivate = function()
				if state:peek().selected == node.id then
					buy()
				else
					select(node.id)
				end
			end,
			MouseEnter = function()
				hovering:set(true)
			end,
			MouseLeave = function()
				hovering:set(false)
			end,
			SelectionGained = function()
				hovering:set(true)
				select(node.id)
				reveal(node.id)
			end,
			SelectionLost = function()
				hovering:set(false)
			end,
		})
		nodes[node.id] = button
		C.cleanup(function()
			nodes[node.id] = nil
		end)
		local parent = if node.parent then model.byId[node.parent] else node
		local root = Host.Frame("Node_" .. node.id)({
			Size = D2.fromOffset(180, 156),
			AnchorPoint = V2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Position = function(use: Use)
				local p = use(enter)
				return D2.fromOffset(parent.x + (node.x - parent.x) * p, parent.y + (node.y - parent.y) * p)
			end,
			body,
			button,
		})
		target:set(1)
		return root
	end
	local function board(): GuiObject
		local children: { Child } = {}
		for _, node in model.nodes do
			if node.parent then
				local parent = model.byId[node.parent]
				local dx, dy = node.x - parent.x, node.y - parent.y
				table.insert(
					children,
					Host.Frame("Link_" .. node.id)({
						Size = D2.fromOffset(math.sqrt(dx * dx + dy * dy), 2),
						AnchorPoint = V2.new(0.5, 0.5),
						Position = D2.fromOffset((node.x + parent.x) / 2, (node.y + parent.y) / 2),
						Rotation = math.deg(math.atan2(dy, dx)),
						BorderSizePixel = 0,
						ZIndex = 1,
						Visible = function(use: Use)
							return model.visible(use(state), node)
						end,
						BackgroundColor3 = function(use: Use)
							return color("surfaceStrong", use):Lerp(
								color("accent", use),
								if use(state).owned[node.id] then 0.8 else 0.22
							)
						end,
					})
				)
			end
		end
		table.insert(
			children,
			C.keyed {
				from = visible,
				key = function(node: Node)
					return node.id
				end,
				render = tile,
			}
		)
		return Host.Frame(
			{ Size = D2.fromScale(1, 1), BackgroundTransparency = 1, table.unpack(children) },
			"SkillTreeCanvas"
		)
	end
	local function screen(): Instance
		viewport.map = UI.ZoomView "SkillMap" {
			contentSize = boardSize(),
			content = board,
			zoom = zoom,
			focus = focus,
			controls = camera,
			minZoom = 0.65,
			maxZoom = 1.5,
			Size = D2.fromScale(1, 1),
			BackgroundTransparency = 1,
		}
		local root = UI.VStack "Ascent" {
			width = "fill",
			height = "fill",
			padding = "m",
			gap = "s",
			UI.VStack "MapPanel" {
				UI.fill(),
				width = "fill",
				height = "fill",
				surface = "panel",
				gap = "xs",
				padding = "xs",
				UI.HStack "MapTools" {
					width = "fill",
					wrap = true,
					gap = "xs",
					align = "center",
					UI.Button "FitTree" {
						label = text("fit"),
						AutoLocalize = false,
						onActivate = function()
							if camera.fit then
								camera.fit()
							end
						end,
					},
					UI.Button "ZoomOut" {
						shape = "circle",
						label = text("minus"),
						name = text("farther"),
						AutoLocalize = false,
						onActivate = function()
							if camera.zoomAt then
								camera.zoomAt(math.max(0.65, zoom:peek() * 0.85))
							end
						end,
					},
					UI.Button "ZoomIn" {
						shape = "circle",
						label = text("plus"),
						name = text("closer"),
						AutoLocalize = false,
						onActivate = function()
							if camera.zoomAt then
								camera.zoomAt(math.min(1.5, zoom:peek() * 1.18))
							end
						end,
					},
					UI.Spacer {},
					UI.Text "SkillPoints" {
						text = function(use: Use)
							return text("points", { count = tostring(use(state).points) })
						end,
						textRole = "strong",
						AutoLocalize = false,
					},
					UI.Button "ResetTree" {
						label = text("restartSymbol"),
						name = text("reset"),
						appearance = "utility",
						AutoLocalize = false,
						onActivate = function()
							sequence.cancel()
							flash:set(0)
							state:set(model.initial())
							notice:set(text("ready"))
							focus:set(V2.new(600, 580))
						end,
					},
				},
				UI.VStack "MapBounds" { width = "fill", height = "fill", UI.fill(), viewport.map },
				label(
					"MapHint",
					function(use: Use)
						local input = use(env.effectiveInput)
						return text(
							if input == "Gamepad" then "gamepad" elseif input == "Touch" then "touch" else "pointer"
						)
					end,
					"caption",
					true,
					function(use: Use)
						return not use(short)
					end
				),
			},
			UI.VStack "UpgradeDetails" {
				width = "fill",
				gap = "xs",
				label("UpgradeBenefit", function(use: Use)
					local id = use(state).selected
					return text("detail", { name = text(id .. "Name"), benefit = text(id .. "Benefit") })
				end, "body"),
				label("UpgradeNotice", function(use: Use)
					if use(notice) ~= text("ready") then
						return use(notice)
					end
					local current = use(state)
					local node = model.byId[current.selected]
					local status = model.status(current, node)
					if status == "locked" then
						return text("requires", { name = text(assert(node.parent) .. "Name") })
					end
					if status == "owned" then
						return text("ready")
					end
					return text(
						if use(env.effectiveInput) == "Gamepad" then "confirmGamepad" else "confirmTile",
						{ cost = tostring(node.cost) }
					)
				end, "caption", true),
			},
		}
		local function measure()
			local scale = if ctx.previewScale then ctx.previewScale:peek() else 1
			height:set(root.AbsoluteSize.Y / math.max(0.01, scale))
		end
		measure()
		local mapView = assert(viewport.map)
		runtime.connect(mapView, "Changed", function(property: string)
			if property == "AbsoluteWindowSize" then
				reveal(state:peek().selected)
			end
		end)
		runtime.connect(root, "Changed", function(property: string)
			if property == "AbsoluteSize" then
				measure()
			end
		end)
		local overview = assert(root:FindFirstChild("FitTree", true))
		assert(overview:IsA("GuiObject"))
		C.watch(function(use: Use)
			local shown = use(visible)
			overview.NextSelectionDown = nodes[use(state).selected] or mapView
			for _, from in shown do
				local button = nodes[from.id]
				if not button then
					continue
				end
				for _, direction in { "Left", "Right", "Up", "Down" } do
					local nearest: TextButton? = nil
					local best = math.huge
					for _, to in shown do
						local dx, dy = to.x - from.x, to.y - from.y
						local along = if direction == "Left"
							then -dx
							elseif direction == "Right" then dx
							elseif direction == "Up" then -dy
							else dy
						local across = if direction == "Left" or direction == "Right"
							then math.abs(dy)
							else math.abs(dx)
						local score = along + across * 1.5
						if along > 0 and across <= along * 2 and score < best then
							nearest = nodes[to.id]
							best = score
						end
					end
					if direction == "Left" then
						button.NextSelectionLeft = nearest or overview
					elseif direction == "Right" then
						button.NextSelectionRight = nearest or overview
					elseif direction == "Up" then
						button.NextSelectionUp = nearest or overview
					else
						button.NextSelectionDown = nearest or overview
					end
				end
			end
		end)
		return root
	end
	return {
		screen = screen,
		select = function(value: unknown): boolean
			if type(value) ~= "string" or not select(value) then
				return false
			end
			reveal(value)
			return true
		end,
		report = function()
			local current = state:peek()
			local owned = {}
			for id in current.owned do
				table.insert(owned, id)
			end
			table.sort(owned)
			return {
				points = current.points,
				selected = current.selected,
				owned = owned,
				visible = #visible:peek(),
				zoom = zoom:peek(),
				notice = notice:peek(),
			}
		end,
	}
end
