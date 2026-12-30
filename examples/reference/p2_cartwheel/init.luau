--!strict
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)
type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
type AlertAction = typeof(require("@repo/tools/typecheck/aliases").AlertAction)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Use = <T>(ReadOnlyValue<T>) -> T
type ExampleContext = typeof(require("@repo/examples/types").Context)
local data = require("@self/content/data")

local Cartwheel = { title = "Cartwheel" }
function Cartwheel.build(ctx: ExampleContext)
	local parts = require("@self/market_pages")(ctx, function(advance)
		local heartbeat: RBXScriptSignal? = ctx.heartbeat
			or (if game then game:GetService("RunService").Heartbeat else nil)
		if heartbeat then
			local beat = heartbeat:Connect(advance)
			ctx.Compose.cleanup(function()
				beat:Disconnect()
			end)
		end
	end, function()
		return ctx.types.Color3.fromRGB(108, 146, 124)
	end)
	local Compose = parts.Compose
	local UI = parts.UI
	local Host = parts.Host
	local D2 = parts.D2
	local view = parts.view
	local clock = parts.clock
	local orders = parts.orders
	local stats = parts.stats
	local ambient = parts.ambient
	local entitlement = parts.entitlement
	local identity = parts.identity
	local notice = parts.notice
	local commands = parts.commands
	local section = parts.section
	local selectedBrew = parts.selectedBrew
	local detailOpen = parts.detailOpen
	local selectedPlaza = parts.selectedPlaza
	local ledgerTimeframe = parts.ledgerTimeframe
	local draftName = parts.draftName
	local selectedPotion = parts.selectedPotion
	local base = parts.base
	local essence = parts.essence
	local garnish = parts.garnish
	local guild = parts.guild
	local watchword = parts.watchword
	local signupOpen = parts.signupOpen
	local celebration = parts.celebration
	local advance = parts.advance
	local brewCommand = parts.brewCommand
	local purchase = parts.purchase
	local signup = parts.signup
	local openBrew = parts.openBrew
	local brewsPage = parts.brewsPage
	local chart = parts.chart
	local dashboard = parts.dashboard
	local selectPotion = parts.selectPotion
	local plazaOptions = parts.plazaOptions
	local workbench = parts.workbench
	local ledger = parts.ledger
	local chatter = parts.chatter
	local function marketStage(plaza: data.Plaza): GuiObject
		local V3, CF = ctx.types.Vector3, ctx.types.CFrame
		return UI.Stage "MarketScene" {
			Size = D2.new(1, 0, 0, 220),
			camera = CF.lookAt(V3.new(6, 4, 9), V3.new(0, 1, 0)),
			content = function(sceneRuntime, world): (() -> ())?
				return (
					sceneRuntime.mount(function()
						return Host.Model(plaza.name)({
							Host.Part "Ground" {
								Anchored = true,
								Size = V3.new(16, 0.3, 12),
								CFrame = CF.new(0, -0.2, 0),
								Color = ctx.types.Color3.fromRGB(87, 103, 83),
							},
							Host.Part "Cart" {
								Anchored = true,
								Size = V3.new(4, 1.5, 2),
								CFrame = CF.new(0, 1, 0),
								Color = ctx.types.Color3.fromRGB(118, 79, 49),
								Material = ctx.types.Enum.Material.Wood,
							},
							Host.Part "Canopy" {
								Anchored = true,
								Size = V3.new(5, 0.2, 3),
								CFrame = CF.new(0, 3, 0),
								Color = ctx.types.Color3.fromRGB(168, 94, 69),
							},
							Host.Part "LeftPost" {
								Anchored = true,
								Size = V3.new(0.2, 3, 0.2),
								CFrame = CF.new(-1.8, 1.5, 0.7),
								Color = ctx.types.Color3.fromRGB(118, 79, 49),
							},
							Host.Part "RightPost" {
								Anchored = true,
								Size = V3.new(0.2, 3, 0.2),
								CFrame = CF.new(1.8, 1.5, 0.7),
								Color = ctx.types.Color3.fromRGB(118, 79, 49),
							},
							Compose.keyed({
								from = function(): { number }
									return { 1, 2, 3, 4, 5 }
								end,
								key = function(value: number): number
									return value
								end,
								render = function(current: ReadOnlyValue<number>): Instance
									local index = current:peek()
									return Host.Part {
										Name = "Potion" .. index,
										Anchored = true,
										Shape = ctx.types.Enum.PartType.Cylinder,
										Size = V3.new(0.6, 0.3, 0.3),
										CFrame = CF.new(-1.5 + index * 0.5, 2, 0) * CF.Angles(0, 0, math.pi / 2),
										Color = ctx.types.Color3.fromHSV(index / 7, 0.5, 0.8),
										Material = ctx.types.Enum.Material.Glass,
									}
								end,
							}),
						})
					end, world)
				)
			end,
		}
	end
	local function plazas(): Instance
		return view.page("Plazas", {
			view.text("Plazas", 28),
			UI.Picker "Market" { selected = selectedPlaza, options = plazaOptions() },
			view.column("Conditions", {
				Compose.keyed({
					from = function(use: Use): { string }
						return { use(selectedPlaza) }
					end,
					key = function(id: string): string
						return id
					end,
					render = function(current: ReadOnlyValue<string>): GuiObject
						local id = current:peek()
						local plaza = assert(data.plazaById(id))
						local weather = ambient.forPlaza(id)
						return view.column(id, {
							view.text(plaza.name, 24),
							view.text(plaza.pitch),
							marketStage(plaza),
							view.text(
								if weather.damp then "Damp spell during trading hours" else "Clear trading hours"
							),
							view.text(`Cloud cover {weather.cloud}%`),
							chart("Daylight", weather.samples),
						})
					end,
				}),
			}),
		})
	end
	local destinations: { Tab } = {
		{ id = "dashboard", label = "Dashboard", content = dashboard },
		{ id = "brews", label = "Brews", content = brewsPage },
		{ id = "workbench", label = "Workbench", content = workbench },
		{ id = "ledger", label = "Ledger", content = ledger },
		{ id = "chatter", label = "Chatter", content = chatter },
		{ id = "plazas", label = "Plazas", content = plazas },
	}
	local celebrationActions: { AlertAction } = {
		{ id = "done", label = "Keep brewing" },
	}
	local function screen(): Instance
		return Host.Frame "Cartwheel" {
			Size = D2.fromScale(1, 1),
			BackgroundTransparency = 1,
			UI.TabView "Destinations" {
				selection = section,
				style = "sidebarAdaptable",
				Size = D2.new(1, 0, 1, -112),
				tabs = destinations,
			},
			UI.Button "Guild" {
				label = function(use: Use)
					return if use(identity.signedIn)
						then "Sign out of " .. use(identity.guildName)
						else "Join the guild"
				end,
				Position = D2.new(0, 16, 1, -106),
				onActivate = function()
					if identity.signedIn:peek() then
						identity.signOut()
					else
						signupOpen:set(true)
					end
				end,
			},
			UI.Text {
				text = notice,
				TextWrapped = true,
				Position = D2.new(0, 16, 1, -60),
				Size = D2.new(1, -32, 0, 56),
				AutomaticSize = ctx.types.Enum.AutomaticSize.None,
			},
			UI.Sheet "BrewDetail" {
				title = "Brew",
				isPresented = detailOpen,
				detent = Compose.cell("large"),
				content = function(): Instance
					local brew = assert(orders.byId(selectedBrew:peek()))
					local parts: { Child } = { view.text(`Brew #{brew.id}`, 28) }
					for _, item in brew.items do
						table.insert(
							parts,
							view.text(assert(data.potionById(item.potion)).name .. " × " .. item.bottles)
						)
					end
					table.insert(
						parts,
						view.text(function(use: Use): string
							use(clock.nowSignal)
							use(orders.brews)
							local remaining = orders.remaining(brew.id)
							return "Status: "
								.. (orders.statusOf(brew.id) or "")
								.. (if remaining then ` · {math.ceil(remaining)} s` else "")
						end)
					)
					table.insert(
						parts,
						view.action("Start", "Start brewing", function()
							brewCommand(brew.id, "start")
						end, function(use: Use)
							use(orders.brews)
							return orders.statusOf(brew.id) == "new"
								and use(commands.status("start:" .. brew.id)) ~= "pending"
						end)
					)
					table.insert(
						parts,
						view.action("Collect", "Collect brew", function()
							brewCommand(brew.id, "finish")
						end, function(use: Use)
							use(orders.brews)
							return orders.statusOf(brew.id) == "ready"
								and use(commands.status("finish:" .. brew.id)) ~= "pending"
						end)
					)
					return view.page("Brew", parts)
				end,
			},
			UI.Sheet "Signup" {
				title = "Join the guild",
				isPresented = signupOpen,
				detent = Compose.cell("medium"),
				content = function(): Instance
					return view.column("Form", {
						UI.TextInput "GuildName" {
							value = guild,
							placeholder = "Guild name",
							maxLength = 24,
							validate = identity.normalize,
						},
						UI.TextInput "Watchword" {
							value = watchword,
							placeholder = "Watchword",
							maxLength = 32,
						},
						view.text(commands.reason("signup")),
						view.action("Submit", "Join", signup, function(use: Use)
							return use(guild) ~= ""
								and use(watchword) ~= ""
								and use(commands.status("signup")) ~= "pending"
						end),
					})
				end,
			},
			UI.Alert "Celebration" {
				isPresented = celebration,
				title = "Brew collected!",
				message = notice,
				actions = celebrationActions,
			},
		}
	end
	return {
		screen = screen,
		model = {
			clock = clock,
			orders = orders,
			stats = stats,
			commands = commands,
			entitlement = entitlement,
			identity = identity,
			section = section,
			ledgerTimeframe = ledgerTimeframe,
			draftName = draftName,
			selectedPotion = selectedPotion,
			base = base,
			essence = essence,
			garnish = garnish,
		},
		steps = {
			advance = advance,
			openBrew = openBrew,
			start = function(id: number)
				return brewCommand(id, "start")
			end,
			collect = function(id: number)
				return brewCommand(id, "finish")
			end,
			purchase = purchase,
			selectPotion = selectPotion,
			signup = function(name: string, password: string)
				guild:set(name)
				watchword:set(password)
				return signup()
			end,
		},
		report = function()
			return {
				orders = orders.dump(),
				stats = stats.dump(),
				entitlement = entitlement.dump(),
				identity = identity.dump(),
				commands = commands.dump(),
			}
		end,
	}
end
return Cartwheel
