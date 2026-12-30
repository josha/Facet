--!strict
--!native
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")

type Metrics = {
	face: Font,
	size: number,
	rich: boolean,
	key: string,
}
export type Style = Metrics & {
	wrapped: boolean,
	truncate: Enum.TextTruncate,
	lineHeight: number,
}

local pending: { [Instance]: number } = setmetatable({}, { __mode = "ks" })

local function hold(node: Instance): () -> ()
	pending[node] = (pending[node] or 0) + 1
	local active = true
	return function()
		if active then
			active = false
			local remaining = (pending[node] or 1) - 1
			if remaining > 0 then
				pending[node] = remaining
			else
				pending[node] = nil
			end
		end
	end
end

local shared: {
	[Instance]: ComposeTypes.AcquireSharedResource<ComposeTypes.ReadOnlyValue<Vector2>>,
} = setmetatable(
	{},
	{ __mode = "ks" }
)
local GENERATION = 4096
local recent: { [string]: { [string]: Vector2 } } = {}
local older: { [string]: { [string]: Vector2 } } = {}
local recentCount = 0

type Requests = { [string]: { GetTextBoundsParams } }
type RequestPool = { available: Requests, owner: ComposeTypes.Owner, alive: boolean }
local requests: { [ComposeTypes.Owner]: ComposeTypes.AcquireSharedResource<RequestPool> } = setmetatable(
	{},
	{ __mode = "ks" }
)
local POOL_CAP = 4
local widths: { [GetTextBoundsParams]: number } = setmetatable({}, { __mode = "k" })

type Prepare = (string, boolean, Font, number, number, string?) -> (GetTextBoundsParams, () -> ())

local function shapeOf(face: Font, size: number, markup: boolean): string
	return `{face.Family}|{face.Weight.Name}|{face.Style.Name}|{size}|{markup}`
end

local function prepare(ctx: Types.Context): Prepare
	local acquire = requests[ctx.lifetime]
	if acquire == nil then
		acquire = ctx.Compose.createSharedResource(function(): (RequestPool, (() -> ())?)
			local poolOwner = ctx.Compose.createOwner()
			local pool: RequestPool = { available = {}, owner = poolOwner, alive = true }
			ctx.Compose.cleanup(function()
				pool.alive = false
				for _, list in pool.available do
					for _, item in list do
						item:Destroy()
					end
				end
				table.clear(pool.available)
				ctx.Compose.owner.dispose(poolOwner)
				requests[ctx.lifetime] = nil
			end)
			return pool, nil
		end)
		requests[ctx.lifetime] = acquire
	end
	local pool = assert(acquire)()
	local available = pool.available
	return function(
		words: string,
		markup: boolean,
		face: Font,
		size: number,
		width: number,
		known: string?
	): (GetTextBoundsParams, () -> ())
		local shape = known or shapeOf(face, size, markup)
		local list = available[shape]
		local request: GetTextBoundsParams? = nil
		if list ~= nil then
			local count = #list
			if count > 0 then
				request = list[count]
				list[count] = nil
			end
		end
		if request == nil then
			request = ctx.Compose.withOwner(pool.owner, function(): GetTextBoundsParams
				return ctx.Host.GetTextBoundsParams {
					Text = words,
					RichText = if markup then true else nil,
					Font = face,
					Size = size,
					Width = if width ~= 0 then width else nil,
				}
			end)
		else
			request.Text = words
			if widths[request] ~= width then
				request.Width = width
			end
		end
		local held = assert(request)
		widths[held] = width
		local released = false
		return held,
			function()
				if released then
					return
				end
				released = true
				if pool.alive then
					local bucket = available[shape]
					if bucket == nil then
						available[shape] = { held }
						return
					elseif #bucket < POOL_CAP then
						table.insert(bucket, held)
						return
					end
				end
				held:Destroy()
			end
	end
end

local function remember(geometry: string, words: string, value: Vector2)
	if recentCount >= GENERATION then
		older, recent, recentCount = recent, {}, 0
	end
	local bucket = recent[geometry]
	if bucket == nil then
		bucket = {}
		recent[geometry] = bucket
	end
	bucket[words] = value
	recentCount += 1
end

local function recall(geometry: string, words: string): Vector2?
	local bucket = recent[geometry]
	local value = if bucket then bucket[words] else nil
	if value == nil then
		local stale = older[geometry]
		value = if stale then stale[words] else nil
		if value then
			remember(geometry, words, value)
		end
	end
	return value
end

local function forget(geometry: string, words: string)
	local rBucket = recent[geometry]
	if rBucket then
		rBucket[words] = nil
	end
	local oBucket = older[geometry]
	if oBucket then
		oBucket[words] = nil
	end
end

local function inline(
	ctx: Types.Context,
	label: TextLabel | TextButton | TextBox,
	stable: boolean?,
	styling: () -> Metrics,
	wake: () -> ()
): (words: string, again: boolean?) -> Vector2
	local Compose = ctx.Compose
	local service = assert(ctx.config.services.TextService)
	local prepare = prepare(ctx)
	local unknown = ctx.types.Vector2.new(math.huge, 0)
	local current = unknown
	local serial, alive = 0, true
	local lastWords: string?, lastGeometry = nil, ""
	local metrics, widest, tallest, heldLength = "", 0, 0, -1
	local geometry = ""
	local measurement = ""
	local thread: thread? = nil
	local release: (() -> ())? = nil
	local releaseRequest: (() -> ())? = nil
	local function cancel()
		if release then
			release()
			release = nil
		end
		if thread and coroutine.status(thread) == "suspended" and task then
			local cancelled = pcall(task.cancel, thread)
			if cancelled and releaseRequest then
				releaseRequest()
			end
		end
		thread = nil
		releaseRequest = nil
	end
	Compose.cleanup(function()
		alive = false
		cancel()
	end)
	local function publish(words: string, value: Vector2)
		if stable then
			local length = utf8.len(words) or #words
			if geometry ~= metrics or length ~= heldLength then
				metrics, widest, tallest, heldLength = geometry, 0, 0, length
			end
			widest, tallest = math.max(widest, value.X), math.max(tallest, value.Y)
			if value.X ~= widest or value.Y ~= tallest then
				value = if current.X == widest and current.Y == tallest
					then current
					else ctx.types.Vector2.new(widest, tallest)
			end
		end
		current = value
	end
	return function(words: string, again: boolean?): Vector2
		local style = styling()
		geometry = style.key
		if not again and words == lastWords and geometry == lastGeometry then
			return current
		end
		if
			not again
			and stable
			and release
			and geometry == lastGeometry
			and lastWords
			and (utf8.len(words) or #words) == (utf8.len(lastWords) or #lastWords)
		then
			return current
		end
		if geometry ~= lastGeometry then
			measurement = shapeOf(style.face, style.size, style.rich)
		end
		lastWords, lastGeometry = words, geometry
		serial += 1
		local ticket = serial
		if release ~= nil or thread ~= nil then
			cancel()
		end
		if again then
			forget(measurement, words)
		end
		local known = recall(measurement, words)
		if known then
			if stable then
				publish(words, known)
				return current
			end
			current = known
			return known
		end
		if task and task.spawn then
			local completed = hold(label)
			release = completed
			local request, recycle = prepare(words, style.rich, style.face, style.size, 0, measurement)
			releaseRequest = recycle
			local shape = measurement
			local settled = false
			local function measure()
				local ok, value = pcall(service.GetTextBoundsAsync, service, request)
				recycle()
				if ok then
					remember(shape, words, value)
				end
				if alive and ticket == serial then
					releaseRequest = nil
					if ok then
						publish(words, value)
					end
					completed()
					release = nil
					if settled then
						wake()
					end
				end
			end
			thread = task.spawn(measure)
			settled = true
		else
			local request, recycle = prepare(words, style.rich, style.face, style.size, 0, measurement)
			local ok, value = pcall(service.GetTextBoundsAsync, service, request)
			recycle()
			if ok then
				remember(measurement, words, value)
				if alive and ticket == serial then
					publish(words, value)
				end
			end
		end
		return current
	end
end

local function createNatural(
	ctx: Types.Context,
	label: TextLabel | TextButton | TextBox
): ComposeTypes.ReadOnlyValue<Vector2>
	local Compose = ctx.Compose
	local bounds = Compose.cell(ctx.types.Vector2.new(math.huge, 0))
	local text = ctx.observe.Text(label)
	local rich = ctx.observe.RichText(label)
	local font = ctx.observeStyled.FontFace(label)
	local points = ctx.observeStyled.TextSize(label)
	local words = ""
	local style: Metrics? = nil
	local lastRich: boolean?, lastFace: Font?, lastSize: number? = nil, nil, nil
	local read: (string, boolean?) -> Vector2
	read = inline(ctx, label, false, function(): Metrics
		return assert(style)
	end, function()
		bounds:set(read(words))
	end)
	Compose.watch(function(use: ComposeTypes.Use)
		local markup, face, size = use(rich), use(font), use(points)
		words = use(text)
		if style == nil or markup ~= lastRich or face ~= lastFace or size ~= lastSize then
			lastRich, lastFace, lastSize = markup, face, size
			style = {
				face = face,
				size = size,
				rich = markup,
				key = `{face.Family}|{face.Weight.Name}|{face.Style.Name}|{size}|{markup}`,
			}
		end
		bounds:set(read(words))
	end)
	return bounds
end

return {
	hold = hold,
	prepare = prepare,
	inline = inline,
	pending = function(node: Instance): boolean
		return pending[node] ~= nil
	end,
	natural = function(
		ctx: Types.Context,
		label: TextLabel | TextButton | TextBox,
		fallback: (() -> ComposeTypes.ReadOnlyValue<Vector2>)?
	): ComposeTypes.ReadOnlyValue<Vector2>
		if ctx.config.services.TextService == nil then
			return if fallback then fallback() else ctx.Compose.cell(ctx.types.Vector2.new(math.huge, 0))
		end
		local acquire: ComposeTypes.AcquireSharedResource<ComposeTypes.ReadOnlyValue<Vector2>>? = shared[label]
		if not acquire then
			acquire = ctx.Compose.createSharedResource(function(): (ComposeTypes.ReadOnlyValue<Vector2>, (() -> ())?)
				ctx.Compose.cleanup(function()
					shared[label] = nil
				end)
				return createNatural(ctx, label), nil
			end)
			shared[label] = acquire
		end
		return assert(acquire)()
	end,
}
