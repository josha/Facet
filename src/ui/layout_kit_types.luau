--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")

export type Place = (GuiObject, number) -> ()
export type Room = { top: number, right: number, bottom: number, left: number }
export type TouchArea = { left: number, right: number, reach: number }

export type PlainProps = {
	read BackgroundTransparency: unknown?,
	read BackgroundColor3: unknown?,
	read BorderSizePixel: unknown?,
}

local function plain<N>(node: N & Instance, properties: PlainProps?, surfaced: boolean?): N & Instance
	if properties == nil or properties.BackgroundTransparency == nil then
		node:AddTag("facet-layout")
		if surfaced ~= true and (properties == nil or properties.BackgroundColor3 == nil) and node:IsA("GuiObject") then
			node.BackgroundTransparency = 1
			if properties == nil or properties.BorderSizePixel == nil then
				node.BorderSizePixel = 0
			end
		end
	end
	return node
end

export type Kit = {
	spacing: (Shared.Input<Shared.Space>?, ComposeTypes.Use?, boolean?) -> number,
	insets: (Shared.Input<Shared.Padding>?, ComposeTypes.ReadOnlyValue<Room>?, boolean?) -> UIPadding?,
	shadowRoom: (GuiObject, ComposeTypes.Value<Room>, boolean?) -> (),
	extent: (Shared.Box, Shared.Extent, Shared.Extent) -> (Shared.Input<UDim2>, Shared.Input<Enum.AutomaticSize>),
	reactiveChild: (Shared.Input<Instance?>) -> ComposeTypes.Directive,
	trimAutomatic: (Shared.Input<Enum.AutomaticSize>, unknown, Shared.Box) -> Shared.Input<Enum.AutomaticSize>,
	lengthScale: (ComposeTypes.Use?) -> number,
	literal: (unknown) -> boolean,
	list: (Shared.Flow, Shared.Input<boolean>, boolean?, Shared.Input<UDim>?) -> UIListLayout,
	underTopbar: (GuiObject, ComposeTypes.Value<number>) -> (),
	screenTop: (GuiBase2d) -> ComposeTypes.ReadOnlyValue<number>,
	touchClearance: (GuiObject, ComposeTypes.Value<number>, ComposeTypes.Value<{ TouchArea }>?) -> (),
	ordered: (Shared.ChildList, Place?) -> { ComposeTypes.Child },
	assemble: <P>(P, unknown?, { Instance? }, Shared.ChildList, Place?) -> P,
	plain: typeof(plain),
	stack: (
		Shared.ChildList,
		Shared.FrameNativeProps?,
		Shared.Flow,
		Shared.Input<boolean>,
		Shared.Extent?,
		Shared.Extent?,
		boolean?
	) -> Frame,
	liftTarget: (GuiObject) -> GuiObject,
	intrinsic: (GuiObject, boolean, number) -> number,
	rigid: (GuiObject, number) -> number,
	natural: (GuiObject, number, (TextLabel | TextButton | TextBox) -> number) -> number,
	hold: (GuiObject) -> (number, boolean) -> boolean,
	lifter: (GuiObject, "x" | "y", "self"?) -> (number) -> boolean,
	follow: (GuiObject, "x" | "y", (ComposeTypes.Use?) -> number) -> () -> boolean,
	match: (Frame, boolean, (ComposeTypes.Use?) -> boolean) -> (),
	frameless: () -> boolean,
	nextFrame: (() -> ()) -> () -> (),
}

export type Topbar = {
	screenTop: (GuiBase2d) -> ComposeTypes.ReadOnlyValue<number>,
	underTopbar: (GuiObject, ComposeTypes.Value<number>) -> (),
}

return { plain = plain }
