--!strict
local FacetTypes = require("../../src")

type FacetModule = FacetTypes.Facet
type FacetControls = FacetTypes.Controls
type ReadOnlyValue<T> = FacetTypes.ReadOnlyValue<T>
type Value<T> = FacetTypes.Value<T>
type Use = <T>(ReadOnlyValue<T>) -> T
export type Controls = {
	show: ((text: string, x: number, y: number) -> ())?,
}
type Model = {
	runtime: FacetTypes.Runtime,
	controls: Controls,
	position: (x: number, y: number) -> UDim2,
	capacity: number?,
	life: number?,
	rise: number?,
}
type Slot = {
	text: Value<string>,
	x: Value<number>,
	y: Value<number>,
	progress: Value<number>,
	active: Value<boolean>,
	age: number,
}

return function(Facet: FacetModule, UI: FacetControls, model: Model): Instance
	local Compose = Facet.Compose
	local capacity = model.capacity or 12
	assert(capacity >= 1 and capacity % 1 == 0, "floating text capacity must be a positive whole number")
	local life = model.life or 0.9
	assert(life > 0 and life < math.huge, "floating text life must be a positive number of seconds")
	local rise = model.rise or 48
	local still = UI.environment().reducedMotion
	local slots: { Slot } = {}
	local labels: { Instance } = {}
	for index = 1, capacity do
		local slot: Slot = {
			text = Compose.cell(""),
			x = Compose.cell(0),
			y = Compose.cell(0),
			progress = Compose.cell(0),
			active = Compose.cell(false),
			age = 0,
		}
		slots[index] = slot
		labels[index] = UI.Text("Float" .. index) {
			text = slot.text,
			textRole = "numeral",
			Visible = slot.active,
			Position = function(use: Use): UDim2
				local lift = if use(still) then 0 else use(slot.progress) * rise
				return model.position(use(slot.x), use(slot.y) - lift)
			end,
			TextTransparency = function(use: Use): number
				local progress = use(slot.progress)
				return if use(still) or progress < 0.5 then 0 else (progress - 0.5) * 2
			end,
		}
	end
	local showing = Compose.cell(0)
	Compose.cleanup(model.runtime.onFrame(function(delta: number)
		if showing:peek() == 0 then
			return
		end
		for _, slot in slots do
			if slot.active:peek() then
				slot.age += delta
				if slot.age >= life then
					slot.active:set(false)
					showing:set(showing:peek() - 1)
				else
					slot.progress:set(slot.age / life)
				end
			end
		end
	end))
	local root = UI.ZStack "FloatingText" {
		UI.fill(),
		Visible = function(use: Use): boolean
			return use(showing) > 0
		end,
		table.unpack(labels),
	}
	local toLocal = UI.viewportPoint(root)
	local nextSlot = 1
	local function show(text: string, x: number, y: number)
		local slot = slots[nextSlot]
		nextSlot = nextSlot % capacity + 1
		if not slot.active:peek() then
			showing:set(showing:peek() + 1)
		end
		local localX, localY = toLocal(x, y)
		slot.age = 0
		slot.text:set(text)
		slot.x:set(localX)
		slot.y:set(localY)
		slot.progress:set(0)
		slot.active:set(true)
	end
	model.controls.show = show
	Compose.cleanup(function()
		if model.controls.show == show then
			model.controls.show = nil
		end
	end)
	return root
end
