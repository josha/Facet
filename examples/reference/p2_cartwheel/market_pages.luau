--!strict
type StringPickerOption = typeof(require("@repo/tools/typecheck/aliases").StringPickerOption)
type FrameProps = typeof(require("@repo/tools/typecheck/aliases").FrameProps)
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Use = <T>(ReadOnlyValue<T>) -> T
type ExampleContext = typeof(require("@repo/examples/types").Context)
type Draft = { name: string, base: string, essence: string, garnish: string }
type TopRow = { id: string, name: string, bottles: number }
local data = require("./content/data")
local strings = require("./content/strings")
local clockService = require("./services/clock")
local orderService = require("./services/order_service")
local statsService = require("./services/stats_service")
local ambientService = require("./services/ambient_service")
local entitlementService = require("./services/entitlement_service")
local identityService = require("./services/identity_service")
local commandsService = require("./services/commands")
local referenceView = require("../view")

return function(ctx: ExampleContext, connect: ((number) -> ()) -> (), chartColor: () -> Color3)
	local Compose, UI, Host = ctx.Compose, ctx.UI, ctx.Host
	local D2 = ctx.types.UDim2
	local view = referenceView(ctx)
	local S = strings.new("en")
	local clock = clockService.new(Compose, { start = 0 })
	local orders = orderService.new({ Compose = Compose, clock = clock, seed = 1 })
	local stats = statsService.new({ Compose = Compose, seed = 1 })
	local ambient = ambientService.new({ seed = 1 })
	local entitlement = entitlementService.new({ Compose = Compose })
	local identity = identityService.new({ Compose = Compose })
	local notice = Compose.cell("")
	local commands = commandsService.new({
		Compose = Compose,
		clock = clock,
		strings = {
			t = function(key: string): string
				return S.t(key)
			end,
		},
		toast = function(_: string, message: string)
			notice:set(message)
		end,
	})
	local section, query, timeframe = Compose.cell("dashboard"), Compose.cell(""), Compose.cell("today")
	local selectedBrew, detailOpen = Compose.cell(0), Compose.cell(false)
	local selectedPlaza = Compose.cell(data.plazas[1].id)
	local ledgerTimeframe = Compose.cell("twoWeeks")
	local draftName, selectedPotion = Compose.cell("New potion"), Compose.cell("scratch")
	local drafts: { [string]: Draft } = {}
	local base, essence, garnish = Compose.cell(data.bases[1].id), Compose.cell(""), Compose.cell("")
	local guild, watchword, signupOpen, celebration =
		Compose.cell(""), Compose.cell(""), Compose.cell(false), Compose.cell(false)
	local function advance(dt: number)
		clock.advance(dt)
	end

	connect(advance)
	Compose.cleanup(clock.dispose)
	Compose.cleanup(commands.dispose)
	orders.onCompleted(function(brew: orderService.Brew)
		stats.recordCompletion(brew)
		celebration:set(true)
		notice:set(`Brew #{brew.id} collected · {brew.bottles} bottles`)
	end)
	local function brewCommand(id: number, verb: string)
		local previous = orders.snapshotOf(id)
		return commands.submit({
			id = verb .. ":" .. id,
			decide = function()
				if verb == "start" then
					return orders.canStart(previous.status)
				end
				return orders.canFinish(previous.status)
			end,
			confirm = function()
				if verb == "start" then
					orders.applyStart(id)
				else
					orders.applyFinish(id)
					orders.notifyCompleted(id)
				end
			end,
		})
	end
	local function purchase(product: string)
		return commands.submit({
			id = "buy:" .. product,
			decide = function()
				return entitlement.decide(product)
			end,
			confirm = function()
				entitlement.grant(product)
			end,
		})
	end
	local function signup()
		commands.submit({
			id = "signup",
			decide = function()
				return identity.decide(guild:peek())
			end,
			confirm = function()
				identity.signIn(guild:peek())
				signupOpen:set(false)
				notice:set("Welcome, " .. guild:peek())
			end,
		})
	end
	local function openBrew(id: number)
		selectedBrew:set(id)
		detailOpen:set(true)
	end
	local rows = Compose.formula(function(use: Use): { orderService.Brew }
		local result: { orderService.Brew }, q = {}, string.lower(use(query))
		for _, brew in use(orders.brews) do
			if string.find(string.lower(orders.searchText(brew)), q, 1, true) then
				table.insert(result, brew)
			end
		end
		return result
	end)
	local function brewRow(current: ReadOnlyValue<orderService.Brew>): GuiObject
		local brew = current:peek()
		return view.column(tostring(brew.id), {
			view.action("Open", function(use: Use)
				local row = use(current)
				return `Brew #{row.id} · {row.bottles} bottles · {row.status}`
			end, function()
				openBrew(brew.id)
			end),
			view.action("Advance", function(use: Use)
				return if use(current).status == "ready" then "Collect brew" else "Start brewing"
			end, function()
				brewCommand(brew.id, if orders.statusOf(brew.id) == "ready" then "finish" else "start")
			end, function(use: Use)
				local status = use(current).status
				return status == "new" and use(commands.status("start:" .. brew.id)) ~= "pending"
					or status == "ready" and use(commands.status("finish:" .. brew.id)) ~= "pending"
			end),
		})
	end
	local function brewsPage(): Instance
		return Host.Frame "Brews" {
			Size = D2.fromScale(1, 1),
			BackgroundTransparency = 1,
			UI.TextInput "Search" {
				value = query,
				placeholder = "Search brews",
				Size = D2.new(1, -32, 0, 44),
				Position = D2.fromOffset(16, 8),
			},
			UI.VirtualList "BrewList" {
				from = rows,
				key = function(item: orderService.Brew): number
					return item.id
				end,
				itemSize = 108,
				gap = 8,
				Position = D2.fromOffset(16, 60),
				Size = D2.new(1, -32, 1, -76),
				render = brewRow,
			},
		}
	end
	local function chart(title: string, series: { number }): Frame
		local largest = 1
		for _, count in series do
			largest = math.max(largest, count)
		end
		local p: FrameProps = { Name = title, BackgroundTransparency = 1, Size = D2.new(1, 0, 0, 140) }
		for index, count in series do
			p[#p + 1] = Host.Frame {
				Name = tostring(index),
				Size = D2.new(1 / #series, -2, count / largest, 0),
				Position = D2.new((index - 1) / #series, 0, 1 - count / largest, 0),
				BackgroundColor3 = chartColor(),
				BorderSizePixel = 0,
			}
		end
		return Host.Frame(p)
	end
	local timeframes: { StringPickerOption } = {
		{ value = "today", label = "Today" },
		{ value = "week", label = "Week" },
		{ value = "month", label = "Month" },
		{ value = "year", label = "Year" },
	}
	local ledgerTimeframes: { StringPickerOption } = {
		{ value = "twoWeeks", label = "Two weeks" },
		{ value = "month", label = "Month · Full Ledger" },
		{ value = "year", label = "Year · Full Ledger" },
	}
	local function dashboard(): Instance
		return view.page("Dashboard", {
			view.text("Cartwheel", 30),
			view.text("Brew potions, serve the waiting cart, and choose your next market pitch."),
			view.text(function(use: Use)
				use(orders.brews)
				use(stats.version)
				return `{orders.count()} brews · {stats.collectedBottles()} bottles collected`
			end),
			view.action("Brews", "Open brew queue", function()
				section:set("brews")
			end),
			view.text("Recommended pitch: " .. ambient.recommendedPlaza().name),
			UI.Picker "Timeframe" {
				selected = timeframe,
				options = timeframes,
			},
			view.text("Top five", 24),
			view.column("TopFive", {
				view.watch(function(use: Use): { TopRow }
					use(stats.version)
					local result: { TopRow } = {}
					for _, row in stats.topFive(use(timeframe)) do
						table.insert(result, { id = row.potion.id, name = row.potion.name, bottles = row.bottles })
					end
					return result
				end, function(current: ReadOnlyValue<TopRow>): GuiObject
					return view.text(function(use: Use): string
						local row = use(current)
						return row.name .. " · " .. row.bottles .. " bottles"
					end)
				end, function(row: TopRow): string
					return row.id
				end),
			}),
		})
	end
	local function selectPotion(id: string)
		drafts[selectedPotion:peek()] =
			{ name = draftName:peek(), base = base:peek(), essence = essence:peek(), garnish = garnish:peek() }
		local potion = data.potionById(id)
		local record: Draft = drafts[id]
			or {
				name = if potion then potion.name else "New potion",
				base = if potion then potion.base else data.bases[1].id,
				essence = if potion then potion.essence or "" else "",
				garnish = if potion then potion.garnish or "" else "",
			}
		ctx.runtime:batch(function()
			selectedPotion:set(id)
			draftName:set(record.name)
			base:set(record.base)
			essence:set(record.essence)
			garnish:set(record.garnish)
		end)
	end
	local function ingredientOptions(items: { data.Ingredient }, optional: boolean): { StringPickerOption }
		local options: { StringPickerOption } = if optional then { { value = "", label = "None" } } else {}
		for _, item in items do
			table.insert(options, { value = item.id, label = item.name })
		end
		return options
	end
	local function plazaOptions(): { StringPickerOption }
		local options: { StringPickerOption } = {}
		for _, plaza in data.plazas do
			table.insert(options, { value = plaza.id, label = plaza.name })
		end
		return options
	end
	local function workbench(): Instance
		return view.page("Workbench", {
			view.text("Workbench", 28),
			UI.TextInput "PotionName" { value = draftName, placeholder = "Potion name" },
			view.action("NewPotion", "New potion", function()
				selectPotion("scratch")
			end),
			UI.Picker "Base" { selected = base, options = ingredientOptions(data.bases, false) },
			UI.Picker "Essence" { selected = essence, options = ingredientOptions(data.essences, true) },
			UI.Picker "Garnish" { selected = garnish, options = ingredientOptions(data.garnishes, true) },
			view.text(function(use: Use): string
				local values = data.attributesOf(use(base), use(essence), use(garnish))
				local parts: { string } = {}
				for index, name in data.ATTRIBUTES do
					table.insert(parts, name .. " " .. tostring(values[index]))
				end
				return table.concat(parts, " · ")
			end),
			view.text("Potion gallery", 24),
			view.column("Potions", {
				view.list(data.potions, function(current: ReadOnlyValue<data.Potion>): GuiObject
					local potion = current:peek()
					return view.column(potion.id, {
						Host.ImageLabel "Potion" {
							Image = potion.mark.image,
							BackgroundTransparency = 1,
							Size = D2.fromOffset(48, 48),
						},
						view.action("Mix", potion.name, function()
							selectPotion(potion.id)
						end),
					})
				end, function(potion: data.Potion): string
					return potion.id
				end),
			}),
		})
	end
	local function ledger(): Instance
		return view.page("Ledger", {
			view.text("Ledger", 28),
			UI.Picker "LedgerTimeframe" {
				selected = ledgerTimeframe,
				options = ledgerTimeframes,
			},
			Compose.show(function(use: Use)
				return use(ledgerTimeframe) ~= "twoWeeks" and not use(entitlement.fullLedger)
			end, function()
				return view.column("Unlock", {
					view.text("Unlock the Full Ledger to inspect all trading history."),
					view.action("Buy", `Unlock Full Ledger · {data.fullLedgerCredits} Credits`, function()
						purchase("ledger")
					end, function(use: Use)
						return use(commands.status("buy:ledger")) ~= "pending"
					end),
				})
			end, function()
				return view.column("Trading", {
					Compose.keyed({
						from = function(use: Use): { string }
							return { use(ledgerTimeframe) }
						end,
						key = function(id: string): string
							return id
						end,
						render = function(current: ReadOnlyValue<string>): GuiObject
							local period = current:peek()
							local rows: { Child } = {}
							for _, plaza in data.plazas do
								table.insert(
									rows,
									view.column(plaza.id, {
										view.text(plaza.name, 22),
										chart(plaza.name, stats.series(plaza.id, period)),
									})
								)
							end
							return view.column("Markets", rows)
						end,
					}),
				})
			end),
		})
	end
	local function chatter(): Instance
		return view.page("Chatter", {
			view.text("Chatter", 28),
			view.action("Subscribe", "Join Chatter+ · 9 Credits monthly", function()
				purchase("chatter")
			end, function(use: Use)
				return not use(entitlement.chatterPlus) and use(commands.status("buy:chatter")) ~= "pending"
			end),
			view.column("Posts", {
				view.watch(function(use: Use): { data.Post }
					local result: { data.Post } = table.clone(data.chatterPosts)
					if use(entitlement.chatterPlus) then
						for _, post in data.chatterBonusPosts do
							table.insert(result, post)
						end
					end
					return result
				end, function(current: ReadOnlyValue<data.Post>): GuiObject
					local post = current:peek()
					local tags: { string } = {}
					for _, index in post.tags do
						table.insert(tags, data.chatterTags[index])
					end
					return view.column(post.id, {
						view.text(post.who, 22),
						view.text(
							assert(data.potionById(post.potion)).name .. " · " .. tostring(post.minutes) .. " min ago"
						),
						view.text(table.concat(tags, " · ")),
					})
				end, function(post: data.Post): string
					return post.id
				end),
			}),
		})
	end

	return {
		Compose = Compose,
		UI = UI,
		Host = Host,
		D2 = D2,
		view = view,
		clock = clock,
		orders = orders,
		stats = stats,
		ambient = ambient,
		entitlement = entitlement,
		identity = identity,
		notice = notice,
		commands = commands,
		section = section,
		selectedBrew = selectedBrew,
		detailOpen = detailOpen,
		selectedPlaza = selectedPlaza,
		ledgerTimeframe = ledgerTimeframe,
		draftName = draftName,
		selectedPotion = selectedPotion,
		base = base,
		essence = essence,
		garnish = garnish,
		guild = guild,
		watchword = watchword,
		signupOpen = signupOpen,
		celebration = celebration,
		advance = advance,
		brewCommand = brewCommand,
		purchase = purchase,
		signup = signup,
		openBrew = openBrew,
		brewsPage = brewsPage,
		chart = chart,
		dashboard = dashboard,
		selectPotion = selectPotion,
		plazaOptions = plazaOptions,
		workbench = workbench,
		ledger = ledger,
		chatter = chatter,
	}
end
