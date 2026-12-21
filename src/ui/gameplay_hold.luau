--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")

type Lease = {
	touches: number,
	suspensions: number,
	owners: number,
	before: boolean,
	watch: RBXScriptConnection?,
	suspended: ComposeTypes.Value<boolean>,
	holding: ComposeTypes.Value<boolean>,
	owned: ComposeTypes.Value<boolean>,
}

local leases: { [GuiService]: Lease } = setmetatable({}, { __mode = "k" })

local function leaseFor(ctx: Types.Context, gui: GuiService): Lease
	local lease = leases[gui]
	if lease == nil then
		local created: Lease = {
			touches = 0,
			suspensions = 0,
			owners = 0,
			before = true,
			suspended = ctx.Compose.cell<<boolean>>(false),
			holding = ctx.Compose.cell<<boolean>>(false),
			owned = ctx.Compose.cell<<boolean>>(false),
		}
		leases[gui] = created
		return created
	end
	return lease
end

local function own(ctx: Types.Context, gui: GuiService?): () -> ()
	if gui == nil then
		return function() end
	end
	local lease = leaseFor(ctx, gui)
	lease.owners += 1
	lease.owned:set(true)
	local released = false
	return function()
		if released then
			return
		end
		released = true
		lease.owners -= 1
		if lease.owners == 0 then
			lease.owned:set(false)
		end
	end
end

local function hold(ctx: Types.Context, gui: GuiService?, suspends: boolean): () -> ()
	if gui == nil then
		return function() end
	end
	local lease = leaseFor(ctx, gui)
	local disown = own(ctx, gui)
	if lease.touches == 0 then
		lease.before = gui.TouchControlsEnabled
		lease.watch = gui:GetPropertyChangedSignal("TouchControlsEnabled"):Connect(function()
			if gui.TouchControlsEnabled and lease.touches > 0 then
				lease.before = true
				lease.holding:set(true)
				gui.TouchControlsEnabled = false
			end
		end)
	end
	lease.touches += 1
	lease.holding:set(lease.before ~= false)
	if gui.TouchControlsEnabled ~= false then
		gui.TouchControlsEnabled = false
	end
	if suspends then
		lease.suspensions += 1
		lease.suspended:set(true)
	end
	local released = false
	return function()
		if released then
			return
		end
		released = true
		disown()
		if suspends then
			lease.suspensions -= 1
			if lease.suspensions == 0 then
				lease.suspended:set(false)
			end
		end
		lease.touches -= 1
		if lease.touches == 0 then
			if lease.watch then
				lease.watch:Disconnect()
				lease.watch = nil
			end
			if gui.TouchControlsEnabled ~= lease.before then
				gui.TouchControlsEnabled = lease.before
			end
			lease.holding:set(false)
		end
	end
end

local function suspended(ctx: Types.Context): ComposeTypes.ReadOnlyValue<boolean>
	local gui = ctx.config.guiService
	local source = if gui then leaseFor(ctx, gui).suspended else nil
	return ctx.Compose.formula(function(use: ComposeTypes.Use): boolean
		return if source then use(source) else false
	end)
end

local function held(ctx: Types.Context): ComposeTypes.ReadOnlyValue<boolean>
	local gui = ctx.config.guiService
	local source = if gui then leaseFor(ctx, gui).holding else nil
	return ctx.Compose.formula(function(use: ComposeTypes.Use): boolean
		return if source then use(source) else false
	end)
end

local function owned(ctx: Types.Context): ComposeTypes.ReadOnlyValue<boolean>
	local gui = ctx.config.guiService
	local source = if gui then leaseFor(ctx, gui).owned else nil
	return ctx.Compose.formula(function(use: ComposeTypes.Use): boolean
		return if source then use(source) else false
	end)
end

return { hold = hold, own = own, suspended = suspended, held = held, owned = owned }
