--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local activation = require("./activation")
local State = require("./collection_state")

export type Mark = {
	hit: TextButton?,
	logical: GuiObject,
	selected: ComposeTypes.Value<boolean>?,
	isSelected: boolean?,
	onlySelected: boolean,
}
export type Parking = { parent: Instance?, destroyed: RBXScriptConnection? }
export type Glide<K> = {
	offset: number,
	previous: ComposeTypes.Placement,
	key: K,
	stop: (() -> ())?,
}
export type Row<V, K> = {
	node: Frame,
	lease: ComposeTypes.PoolLease<State.PooledRow>,
	item: ComposeTypes.ReadOnlyValue<V>,
	placement: ComposeTypes.ReadOnlyValue<ComposeTypes.Placement>,
	edits: { activation.EditAction },
	index: number,
	main: number,
	cross: number,
	size: number,
	crossSize: number,
	stop: (() -> ())?,
	content: GuiObject?,
	held: K?,
	marked: Mark?,
	paint: State.Preparing?,
	glide: Glide<K>?,
	retired: boolean?,
	parking: Parking?,
	previousParent: Instance?,
	restore: RBXScriptConnection?,
	arrive: ((K) -> ())?,
	entrance: ComposeTypes.Value<number>?,
	reserved: ComposeTypes.ReadOnlyValue<Vector2>?,
	position: ((ComposeTypes.Placement) -> ())?,
}
export type Keyed<K> = { keys: { K }, index: { [K]: number } }
export type Lifecycle<V, K> = {
	watchParent: (Row<V, K>) -> (),
	follow: (Row<V, K>, K) -> (),
	retire: (Row<V, K>) -> (),
}

return nil
