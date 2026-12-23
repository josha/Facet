--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")

local END_LIMIT = 1
local ANALOG: { [string]: true } = { Unknown = true, Thumbstick1 = true, Thumbstick2 = true }
local NO_STOPS: { () -> () } = {}
table.freeze(NO_STOPS)
local DEFAULT_FRAME = 1 / 60

type Listeners = {
	began: (event: InputObject) -> (),
	ended: (event: InputObject) -> (),
	beat: (delta: number?) -> (),
	draw: (delta: number) -> (),
}

type Lease = {
	touches: number,
	suspensions: number,
	owners: number,
	before: boolean,
	watch: RBXScriptConnection?,
	suspended: ComposeTypes.Value<boolean>,
	holding: ComposeTypes.Value<boolean>,
	owned: ComposeTypes.Value<boolean>,
	down: { [unknown]: true },
	ending: boolean,
	endingFor: number,
	inputPhase: boolean,
	phased: boolean,
	timed: boolean,
	tracking: { () -> () }?,
	listeners: Listeners?,
	kinds: { [Enum.UserInputType]: boolean }?,
	restores: { () -> () },
}

local leases: { [GuiService]: Lease } = setmetatable({}, { __mode = "ks" })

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
			down = {},
			ending = false,
			endingFor = 0,
			inputPhase = false,
			phased = false,
			timed = false,
			restores = {},
		}
		leases[gui] = created
		return created
	end
	return lease
end

local function kindsOf(lease: Lease, E: typeof(Enum)): { [Enum.UserInputType]: boolean }
	local built: { [Enum.UserInputType]: boolean } = {}
	for _, item in E.UserInputType:GetEnumItems() do
		local name = item.Name
		if string.sub(name, 1, 11) == "MouseButton" then
			built[item] = false
		elseif name == "Keyboard" or string.sub(name, 1, 7) == "Gamepad" then
			built[item] = true
		end
	end
	lease.kinds = built
	return built
end

local function pressOf(lease: Lease, E: typeof(Enum), event: InputObject): unknown?
	local kind: Enum.UserInputType? = event.UserInputType
	if kind == nil then
		return nil
	end
	if kind == E.UserInputType.Touch then
		return event
	end
	local kinds = lease.kinds or kindsOf(lease, E)
	local keyed = kinds[kind]
	if keyed == nil then
		return nil
	elseif not keyed then
		return kind
	end
	local code: Enum.KeyCode? = event.KeyCode
	if code == nil or ANALOG[code.Name] then
		return nil
	end
	return kind.Value * 65536 + code.Value
end

local function finish(lease: Lease)
	lease.ending = false
	lease.endingFor = 0
	lease.inputPhase = false
	lease.timed = false
	table.clear(lease.down)
	local stops = lease.tracking
	lease.tracking = nil
	if stops then
		for _, stop in stops do
			stop()
		end
	end
	lease.owned:set(false)
	local restores = lease.restores
	if #restores > 0 then
		lease.restores = {}
		local listenerCalls = require("./listener_calls")
		listenerCalls.report(listenerCalls.each(restores, nil))
	end
end

local function listeners(ctx: Types.Context, lease: Lease): Listeners
	local known = lease.listeners
	if known then
		return known
	end
	local E = ctx.types.Enum
	local made: Listeners = {
		began = function(event: InputObject)
			local press = pressOf(lease, E, event)
			if press ~= nil then
				lease.down[press] = true
			end
		end,
		ended = function(event: InputObject)
			local press = pressOf(lease, E, event)
			if press ~= nil then
				lease.down[press] = nil
			end
		end,
		beat = function(delta: number?)
			if lease.ending then
				lease.endingFor += if type(delta) == "number" then delta else DEFAULT_FRAME
				if next(lease.down) == nil or lease.endingFor >= END_LIMIT then
					finish(lease)
					return
				end
			end
			lease.inputPhase = lease.phased
		end,
		draw = function(_delta: number)
			lease.inputPhase = false
		end,
	}
	lease.listeners = made
	return made
end

local function track(ctx: Types.Context, lease: Lease)
	if lease.tracking ~= nil then
		return
	end
	local frames = ctx.config.services.RunService
	if frames == nil or ctx.config.userInputService == nil then
		lease.tracking = NO_STOPS
		return
	end
	local handlers = listeners(ctx, lease)
	local outsidePress = require("./outside_press")
	local render = frames.PreRender
	lease.phased = render ~= nil
	local beat = frames.Heartbeat:Connect(handlers.beat)
	local draw = if render then render:Connect(handlers.draw) else nil
	local stopBegan = outsidePress.began(ctx, handlers.began)
	local stopEnded = outsidePress.ended(ctx, handlers.ended)
	lease.tracking = {
		stopBegan,
		stopEnded,
		function()
			beat:Disconnect()
			if draw then
				draw:Disconnect()
			end
		end,
	}
	lease.timed = true
end

local function own(ctx: Types.Context, gui: GuiService?): (closing: InputObject?) -> ()
	if gui == nil then
		return function() end
	end
	local lease = leaseFor(ctx, gui)
	lease.owners += 1
	lease.ending = false
	lease.endingFor = 0
	track(ctx, lease)
	lease.owned:set(true)
	local E = ctx.types.Enum
	local released = false
	return function(closing: InputObject?)
		if released then
			return
		end
		released = true
		if closing ~= nil and lease.timed and closing.UserInputState ~= E.UserInputState.End then
			local press = pressOf(lease, E, closing)
			if press ~= nil then
				lease.down[press] = true
			end
		end
		lease.owners -= 1
		if lease.owners > 0 then
			return
		end
		if lease.timed and (lease.inputPhase or next(lease.down) ~= nil) then
			lease.ending = true
			lease.endingFor = 0
			return
		end
		finish(lease)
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

local function afterOwned(ctx: Types.Context, restore: () -> ())
	local gui = ctx.config.guiService
	local lease = if gui then leaseFor(ctx, gui) else nil
	if lease == nil or not lease.owned:peek() then
		restore()
		return
	end
	table.insert(lease.restores, restore)
end

return { hold = hold, own = own, suspended = suspended, held = held, owned = owned, afterOwned = afterOwned }
