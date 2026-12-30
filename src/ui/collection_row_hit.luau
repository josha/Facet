--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local EngineTypes = require("./engine_types")
local activation = require("./activation")
local policy = require("./collection_policy")
local reorder = require("./collection_reorder")
local State = require("./collection_state")

type Activate = (InputObject?, number?) -> ()
export type Hits<V, K> = {
	build: (
		rendered: GuiObject,
		current: ComposeTypes.ReadOnlyValue<V>,
		keyCell: ComposeTypes.ReadOnlyValue<K>,
		interactable: ComposeTypes.Input<boolean>
	) -> (TextButton, Activate),
	wire: (node: Instance, key: ComposeTypes.ReadOnlyValue<K>, wired: Instance?) -> (),
}

return function<V, K>(
	ctx: Types.Context,
	view: State.View<V, K>,
	editor: reorder.Editor<V, K>?,
	directSelection: boolean
): Hits<V, K>
	local Compose, Host, runtime, read = ctx.Compose, ctx.Host, ctx.runtime, ctx.read
	local D2, V2, E = ctx.types.UDim2, ctx.types.Vector2, ctx.types.Enum
	local spec, selectionMode, mounted = view.spec, view.selectionMode, view.mounted
	local fill, middle, centre = D2.fromScale(1, 1), D2.fromScale(0.5, 0.5), V2.new(0.5, 0.5)
	local function select(key: K, current: ComposeTypes.ReadOnlyValue<V>, input: InputObject?, clicks: number?): ()
		if policy.disabled(spec.disabled, current:peek()) or activation.consumed(input) then
			return
		end
		if editor and spec.onActivate == nil and read(spec.editing) ~= true and editor.pickUp(key, input) then
			return
		end
		local pointer = input ~= nil and input.UserInputType == E.UserInputType.MouseButton1
		local double = pointer and (clicks or 0) >= 2
		if not double then
			view.selectRow(key, current:peek(), input)
		end
		local choosing = selectionMode ~= "none" and read(spec.editing) == true
		if spec.onActivate and not choosing and (selectionMode == "none" or not pointer or double) then
			spec.onActivate(current:peek(), key, input, clicks)
		end
	end
	local function captureSelection(node: Instance, key: K)
		local scope = view.scope
		if scope == nil then
			return
		end
		view.focusActive:set(true)
		view.focusOwned = true
		view.focusedPath = State.pathWithin(node, mounted[key])
		scope.focus(key)
	end
	local function wireSelection(node: Instance, key: ComposeTypes.ReadOnlyValue<K>, wired: Instance?)
		if
			node ~= wired
			and node:IsA("GuiObject")
			and (node.Selectable or node:IsA("GuiButton") or node:IsA("TextBox"))
		then
			runtime.connect(node, "SelectionGained", function()
				captureSelection(node, key:peek())
			end)
		end
		for _, child in node:GetChildren() do
			wireSelection(child, key, wired)
		end
	end
	local function build(
		rendered: GuiObject,
		current: ComposeTypes.ReadOnlyValue<V>,
		keyCell: ComposeTypes.ReadOnlyValue<K>,
		interactable: ComposeTypes.Input<boolean>
	): (TextButton, Activate)
		local hit: TextButton
		local function activate(input: InputObject?, clicks: number?)
			if not activation.intercepted(hit, input) then
				select(keyCell:peek(), current, input, clicks)
			end
		end
		local hitAttributes: EngineTypes.Attributes = { FacetSelectionRequired = selectionMode ~= "none" }
		local rowLabel = spec.rowLabel
		if rowLabel then
			hitAttributes.label = function(use: ComposeTypes.Use): string
				return rowLabel(use(current), use(keyCell))
			end
		end
		hit = Host.TextButton "RowHit" {
			AnchorPoint = centre,
			Position = middle,
			Size = fill,
			Text = "",
			BackgroundTransparency = 1,
			Selectable = true,
			Interactable = interactable,
			Activated = activate,
			SelectionGained = if directSelection
				then function()
					captureSelection(hit, keyCell:peek())
				end
				else nil,
			Attributes = hitAttributes,
		}
		activation.offer(hit, activate)
		if activation.pressable(rendered) then
			local target = rendered
			local function pressed(value: InputObject)
				activation.press(target, value)
			end
			runtime.connect(hit, "InputBegan", pressed)
			Compose.cleanup(activation.providePress(hit, pressed))
		end
		if editor and ctx.config.inputParent and ctx.config.inputParent:IsA("PluginGui") then
			local activeEditor = editor
			runtime.connect(hit, "MouseButton1Down", function(x: number, y: number)
				activeEditor.mouseDown(V2.new(x, y))
			end)
			runtime.connect(hit, "InputEnded", editor.finish)
		end
		return hit, activate
	end
	return { build = build, wire = wireSelection }
end
