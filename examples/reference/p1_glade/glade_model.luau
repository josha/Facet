--!strict
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Value<T> = typeof(require("@repo/examples/types").Value<<T>>())
type Use = <T>(ReadOnlyValue<T>) -> T
type ExampleContext = typeof(require("@repo/examples/types").Context)
local seed = require("./content/seed")
local strings = require("./content/strings")
local supplyService = require("./services/supply")
local commerceService = require("./services/commerce")
local visitsService = require("./services/visits")
local referenceView = require("../view")

return function(ctx: ExampleContext, connect: ((number) -> ()) -> ())
	local Compose, Host, UI, runtime = ctx.Compose, ctx.Host, ctx.UI, ctx.runtime
	local D2, V2, C3, E = ctx.types.UDim2, ctx.types.Vector2, ctx.types.Color3, ctx.types.Enum
	local view = referenceView(ctx)
	local owner = assert(Compose.currentOwner())
	local now, locale = Compose.cell(0), Compose.cell("en")
	local function rooted<T>(body: () -> T): T
		return Compose.withOwner(owner, body)
	end
	local supply = supplyService.new({ Compose = Compose, now = now, rooted = rooted })
	local commerce = commerceService.new({ Compose = Compose, now = now })
	local visits =
		visitsService.new({ Compose = Compose, now = now, rooted = rooted, charmTier = commerce.charmTier() })
	local section, search = Compose.cell("glades"), Compose.cell("")
	local selected, detailOpen, shopOpen, wispOpen =
		Compose.cell("mossholm"), Compose.cell(false), Compose.cell(false), Compose.cell(false)
	local noWisp: string? = nil
	local wisp: Value<string?> = Compose.cell(noWisp)
	local notice, complete = Compose.cell(""), Compose.cell(false)
	local keeperName, keeperContact = Compose.cell(seed.KEEPER.displayName), Compose.cell(seed.KEEPER.contact)
	local draftName, draftContact = Compose.cell(seed.KEEPER.displayName), Compose.cell(seed.KEEPER.contact)
	local editOpen, resetOpen = Compose.cell(false), Compose.cell(false)
	local reducedMotion = Compose.cell(false)
	local guiService = ctx.guiService
	if guiService then
		reducedMotion:set(guiService.ReducedMotionEnabled)
		local preference = guiService:GetPropertyChangedSignal("ReducedMotionEnabled"):Connect(function()
			reducedMotion:set(guiService.ReducedMotionEnabled)
		end)
		Compose.cleanup(function()
			preference:Disconnect()
		end)
	end
	local favorites = {}
	for _, glade in seed.GLADES do
		favorites[glade.id] = Compose.cell(glade.favourite)
	end
	local function L(key: string, subs: { [string]: string }?): string
		return strings.get(locale:peek(), key, subs)
	end
	local function text(key: string, subs: { [string]: string }?): (Use) -> string
		return function(use: Use): string
			return strings.get(use(locale), key, subs)
		end
	end
	local function advance(dt)
		now:update(function(value)
			return value + math.max(0, dt)
		end)
		commerce.update(now:peek())
	end

	connect(advance)
	local ready = Compose.formula(function(use: Use)
		return use(supply.state(seed.TASK.glade, "dew")) == "full"
			and use(supply.nectarOf(seed.TASK.glade)) == seed.TASK_NECTAR
			and use(supply.state(seed.TASK.glade, "nectar")) == "full"
	end)
	Compose.watch(function(use: Use)
		if use(ready) and not complete:peek() then
			complete:set(true)
			local visitor = visits.current(seed.TASK.glade):peek()
			if visitor and visitor.wisp == seed.TASK.wisp then
				visits.markPresented(visitor.id)
			end
			notice:set(L("task.toast", { wisp = L("wisp." .. seed.TASK.wisp), glade = L("glade." .. seed.TASK.glade) }))
		end
	end)
	local function reset()
		runtime:batch(function()
			supply.reset()
			commerce.reset()
			visits.reset()
			now:set(0)
			complete:set(false)
			keeperName:set(seed.KEEPER.displayName)
			keeperContact:set(seed.KEEPER.contact)
			for _, item in seed.GLADES do
				favorites[item.id]:set(item.favourite)
			end
			search:set("")
			notice:set("")
			detailOpen:set(false)
			shopOpen:set(false)
			section:set("glades")
		end)
	end
	local function saveKeeper()
		keeperName:set(draftName:peek())
		keeperContact:set(draftContact:peek())
		editOpen:set(false)
	end
	local function refill(id)
		supply.refill(id, "dew")
		notice:set(L("toast.refill", { glade = L("glade." .. id) }))
	end
	local function choose(id, nectarId)
		local nectar = seed.NECTAR_BY_ID[nectarId]
		if not nectar then
			return false
		end
		if nectar.premium then
			local held = commerce.satchelOf(nectarId)
			if held:peek() <= 0 then
				shopOpen:set(true)
				return false
			end
			held:update(function(count: number)
				return count - 1
			end)
		end
		supply.assign(id, nectarId)
		return true
	end
	local function open(id: string)
		selected:set(id)
		detailOpen:set(true)
	end
	local filtered = Compose.formula(function(use: Use): { seed.Glade }
		local query, which = string.lower(use(search)), use(section)
		local result: { seed.Glade } = {}
		for _, glade in seed.GLADES do
			local favorite = use(favorites[glade.id])
			if
				(which ~= "favorites" or favorite)
				and string.find(string.lower(strings.get(use(locale), "glade." .. glade.id)), query, 1, true)
			then
				table.insert(result, glade)
			end
		end
		return result
	end)

	return {
		Compose = Compose,
		Host = Host,
		UI = UI,
		D2 = D2,
		V2 = V2,
		C3 = C3,
		view = view,
		now = now,
		locale = locale,
		supply = supply,
		commerce = commerce,
		visits = visits,
		section = section,
		search = search,
		selected = selected,
		detailOpen = detailOpen,
		shopOpen = shopOpen,
		wispOpen = wispOpen,
		wisp = wisp,
		notice = notice,
		complete = complete,
		keeperName = keeperName,
		keeperContact = keeperContact,
		draftName = draftName,
		draftContact = draftContact,
		editOpen = editOpen,
		resetOpen = resetOpen,
		reducedMotion = reducedMotion,
		favorites = favorites,
		L = L,
		text = text,
		advance = advance,
		ready = ready,
		reset = reset,
		saveKeeper = saveKeeper,
		refill = refill,
		choose = choose,
		open = open,
		filtered = filtered,
	}
end
