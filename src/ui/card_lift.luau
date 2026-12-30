--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local ContentProps = require("./content_props")

return function(ctx: Types.Context)
	local Host, Compose, read, runtime = ctx.Host, ctx.Compose, ctx.read, ctx.runtime
	local function inLayout(card: Frame?): boolean
		local parent = card and card.Parent
		return parent ~= nil and parent:FindFirstChildWhichIsA("UIGridStyleLayout") ~= nil
	end
	local function scaleOf(
		lifting: ComposeTypes.ReadOnlyValue<boolean>,
		reduced: (ComposeTypes.Use?) -> boolean,
		eager: boolean
	): ComposeTypes.ReadOnlyValue<number>
		local springSource: ComposeTypes.ReadOnlyValue<number>? = nil
		local springOwner = Compose.currentOwner()
		local function ensureSpring(): ComposeTypes.ReadOnlyValue<number>
			local current = springSource
			if current ~= nil then
				return current
			end
			local liftSpring = ctx.motionSpring("snappy")
			local function create(): ComposeTypes.ReadOnlyValue<number>
				local target = Compose.cell(1)
				local spring = runtime.spring(function(use: ComposeTypes.Use): number
					return use(target)
				end, { period = liftSpring.period, damping = liftSpring.damping })
				Compose.watch(function(use: ComposeTypes.Use)
					target:set(if use(lifting) then ctx.metric("motion.materialize.lift", use) else 1)
				end)
				return spring
			end
			local made = if springOwner ~= nil then Compose.withOwner(springOwner, create) else create()
			springSource = made
			return made
		end
		if eager then
			ensureSpring()
		end
		return Compose.formula(function(use: ComposeTypes.Use): number
			if reduced(use) then
				return 1
			end
			local current = springSource
			if current ~= nil then
				return use(current)
			end
			if not use(lifting) then
				return 1
			end
			return use(ensureSpring())
		end)
	end
	local function anchor(card: Frame, spec: ContentProps.CardSpec, scale: ComposeTypes.ReadOnlyValue<number>)
		local baseAnchor: Vector2? = if type(spec.AnchorPoint) ~= "function"
				and not Compose.isValue(spec.AnchorPoint)
			then (read<<Vector2?>>(spec.AnchorPoint) or ctx.types.Vector2.new(0, 0))
			else nil
		if baseAnchor ~= nil then
			local defaultAnchor = baseAnchor
			Compose.watch(function(use: ComposeTypes.Use)
				local factor = math.max(use(scale), 0.001)
				if factor == 1 then
					if card.AnchorPoint ~= defaultAnchor then
						card.AnchorPoint = defaultAnchor
					end
					return
				end
				local growth = (1 - 1 / factor) / 2
				local wanted = if inLayout(card)
					then defaultAnchor
					else defaultAnchor + ctx.types.Vector2.new(growth, growth)
				if card.AnchorPoint ~= wanted then
					card.AnchorPoint = wanted
				end
			end)
		else
			runtime.decorate(card, {
				AnchorPoint = function(use: ComposeTypes.Use): Vector2
					local factor = math.max(use(scale), 0.001)
					local anchor = read<<Vector2?>>(spec.AnchorPoint, use) or ctx.types.Vector2.new(0, 0)
					local growth = (1 - 1 / factor) / 2
					return if inLayout(card) then anchor else anchor + ctx.types.Vector2.new(growth, growth)
				end,
			})
		end
	end
	local function follow(
		browseTarget: () -> GuiObject?,
		selected: ComposeTypes.ReadOnlyValue<GuiObject?>,
		scale: ComposeTypes.ReadOnlyValue<number>
	)
		local attachedTo: Instance? = nil
		local stopScale: (() -> ())? = nil
		Compose.watch(function(use: ComposeTypes.Use)
			use(selected)
			local target = browseTarget()
			if target == attachedTo then
				return
			end
			if stopScale then
				stopScale()
				stopScale = nil
			end
			attachedTo = target
			if target then
				stopScale = runtime.mount(function()
					return Host.UIScale { Name = "CardLift", Scale = scale }
				end, target)
			end
		end)
		Compose.cleanup(function()
			if stopScale then
				stopScale()
			end
		end)
	end
	return { inLayout = inLayout, scale = scaleOf, anchor = anchor, follow = follow }
end
