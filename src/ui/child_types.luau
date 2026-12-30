--!strict
local Compose = require("../vendor/compose/src/core")

type Userdata = typeof((function(value: unknown)
	return if type(value) == "userdata" then value else error("a host node must be a table or userdata")
end)(nil))
export type Node = {} | Userdata
type Release = () -> ()
type Renderer = {
	createNode: (kind: string) -> Node,
	setProperty: (node: Node, key: string, value: unknown) -> (),
	clearProperty: (node: Node, key: string) -> (),
	setAttribute: ((node: Node, name: string, value: unknown) -> (boolean, string?))?,
	insertChild: (parent: Node, child: Node, position: number?) -> (),
	moveChild: ((parent: Node, child: Node, position: number) -> ())?,
	removeChild: (parent: Node, child: Node) -> (),
	destroyNode: (node: Node) -> (),
}
type Events = {
	connectEvent: <Args...>(node: Node, event: string, handler: (Args...) -> ()) -> Release,
	attachEvent: (<Args...>(node: Node, event: string, handler: (Args...) -> ()) -> unknown)?,
	detachEvent: ((connection: unknown) -> ())?,
	classifyKey: ((node: Node, key: string) -> "property" | "event")?,
}
type Observation = {
	readProperty: (node: Node, key: string) -> unknown,
	observeProperty: (node: Node, key: string, listener: () -> ()) -> Release,
	readStyledProperty: ((node: Node, key: string) -> unknown)?,
	observeStyledProperty: ((node: Node, key: string, listener: () -> ()) -> Release)?,
}
type Host = {
	name: string,
	render: Renderer,
	events: Events?,
	observation: Observation?,
	frames: {
		onFrame: (listener: (delta: number) -> ()) -> Release,
		now: () -> number,
		onPhase: ((phase: string, listener: (delta: number) -> (), priority: number?) -> Release)?,
	}?,
	reducedMotion: (Compose.ReadOnlyValue<boolean> | Compose.Body<boolean>)?,
	naming: { setName: (node: Node, label: string) -> () }?,
	describeNode: ((node: Node) -> string)?,
	typeNameOf: ((value: unknown) -> string)?,
}
export type MountPoint = {
	parent: Node,
	insert: (node: Node, at: number?) -> (),
	moveTo: (node: Node, at: number) -> (),
	ordersChildren: boolean,
	remove: (node: Node) -> (),
	count: () -> number,
	host: Host,
}
export type Child = Node | (MountPoint) -> ()

return {}
