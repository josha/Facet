--!strict
local Shared = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local activation = require("./activation")
local decoration = require("./native_decoration")
local sizeFloor = require("./size_floor")

return function(
	ctx: Shared.Context,
	createConstraint: () -> UISizeConstraint,
	owner: ComposeTypes.Owner,
	node: TextButton,
	constrainedCaption: boolean,
	hasBusy: boolean,
	enabledProperty: Shared.Input<boolean>,
	plateFloor: (ComposeTypes.Use?) -> number,
	reachFloor: (ComposeTypes.Use?) -> number,
	targetWidth: (number, ComposeTypes.Use?) -> number,
	press: (InputObject, number) -> (),
	pressBegan: ((InputObject) -> ())?,
	pressEnded: ((InputObject) -> ())?,
	pressCancelled: (() -> ())?
)
	local runtime, Host, Compose = ctx.runtime, ctx.Host, ctx.Compose
	local D2, V2 = ctx.types.UDim2, ctx.types.Vector2
	Compose.withOwner(owner, function()
		if not constrainedCaption then
			local constraint: UISizeConstraint? = nil
			local extra: sizeFloor.Floor? = nil
			local appliedMin: Vector2? = nil
			Compose.watch(function(use: ComposeTypes.Use)
				local minimum = plateFloor(use)
				if minimum <= 0 then
					if constraint ~= nil then
						constraint:Destroy()
						constraint = nil
						appliedMin = nil
					end
					return
				end
				local floor = extra
				if floor == nil then
					floor = sizeFloor.of(node, Compose.cell)
					extra = floor
				end
				local heldFloor = assert(floor)
				local targetX = math.max(targetWidth(minimum, use), use(heldFloor.x))
				local targetY = math.max(minimum, use(heldFloor.y))
				local current = constraint
				if current == nil then
					local made = createConstraint()
					made.Name = "TargetFloor"
					local nextMin = V2.new(targetX, targetY)
					made.MinSize = nextMin
					made.Parent = node
					constraint = made
					appliedMin = nextMin
				else
					local prev = appliedMin
					if prev == nil or prev.X ~= targetX or prev.Y ~= targetY then
						local nextMin = V2.new(targetX, targetY)
						current.MinSize = nextMin
						appliedMin = nextMin
					end
				end
			end)
			Compose.cleanup(function()
				if constraint ~= nil then
					constraint:Destroy()
					constraint = nil
				end
			end)
		end
		local function reached(input: InputObject, clicks: number)
			local layer = node:FindFirstAncestorWhichIsA("LayerCollector")
			local host = if layer then layer:FindFirstAncestorWhichIsA("BasePlayerGui") else nil
			if host and input then
				local point = input.Position
				for _, hit in host:GetGuiObjectsAtPosition(point.X, point.Y) do
					if node:IsDescendantOf(hit) then
						break
					elseif
						hit ~= node
						and not hit:IsDescendantOf(node)
						and activation.marked(hit)
						and activation.trigger(hit, input, clicks)
					then
						return
					end
				end
			end
			press(input, clicks)
		end
		local function hitTarget(
			plate: ComposeTypes.ReadOnlyValue<Vector2>,
			margin: ComposeTypes.ReadOnlyValue<Vector2>
		): GuiObject
			local function strip(name: string, side: Vector2): TextButton
				local band = side.X == 0
				local props: Shared.TextButtonProps = {
					Text = "",
					BackgroundTransparency = 1,
					AutoButtonColor = false,
					Selectable = false,
					Interactable = enabledProperty,
					AnchorPoint = V2.new(0.5 - side.X / 2, 0.5 - side.Y / 2),
					Position = function(use: ComposeTypes.Use): UDim2
						local size = use(plate)
						return D2.fromOffset(side.X * size.X / 2, side.Y * size.Y / 2)
					end,
					Size = function(use: ComposeTypes.Use): UDim2
						local size, gap = use(plate), use(margin)
						return if band then D2.fromOffset(size.X + 2 * gap.X, gap.Y) else D2.fromOffset(gap.X, size.Y)
					end,
					Visible = function(use: ComposeTypes.Use): boolean
						local gap = use(margin)
						return (if band then gap.Y else gap.X) > 0
					end,
					Activated = reached,
				}
				local made = Host.TextButton(name)(props)
				if pressBegan and pressEnded and pressCancelled then
					runtime.connect(made, "InputBegan", pressBegan)
					runtime.connect(made, "InputEnded", pressEnded)
					runtime.connect(made, "MouseLeave", pressCancelled)
				end
				return made
			end
			local area = Host.Frame "HitTarget" {
				Position = D2.fromScale(0.5, 0.5),
				Size = D2.fromOffset(0, 0),
				BackgroundTransparency = 1,
				Host.UISizeConstraint { MaxSize = V2.zero },
				strip("HitTop", V2.new(0, -1)),
				strip("HitBottom", V2.new(0, 1)),
				strip("HitLeading", V2.new(-1, 0)),
				strip("HitTrailing", V2.new(1, 0)),
			}
			return if hasBusy then decoration(Compose, runtime, ctx.types, node, area) else area
		end
		runtime.mountFragment(function()
			return {
				Compose.show(function(use: ComposeTypes.Use): boolean
					return reachFloor(use) > 0
				end, function()
					local moved = Compose.cell(0)
					runtime.connect(node, "AncestryChanged", function()
						moved:set(moved:peek() + 1)
					end)
					local holder = Compose.formula(function(use: ComposeTypes.Use): GuiBase2d?
						use(moved)
						local parent = node.Parent
						if
							parent
							and parent:IsA("GuiBase2d")
							and (parent:IsA("LayerCollector") or parent:FindFirstAncestorWhichIsA("LayerCollector"))
						then
							return parent
						end
						return nil
					end)
					local unit = Compose.cell(1)
					Compose.watch(function(use: ComposeTypes.Use)
						local parent = use(holder)
						if parent then
							local measured = ctx.layoutUnit(parent)
							Compose.watch(function(inner: ComposeTypes.Use)
								unit:set(inner(measured))
							end)
						end
					end)
					local plate = ctx.layoutSize(node, unit)
					local margin = Compose.formula(function(use: ComposeTypes.Use): Vector2
						local size, floor = use(plate), reachFloor(use)
						return V2.new(
							math.max(0, (targetWidth(floor, use) - size.X) / 2),
							math.max(0, (floor - size.Y) / 2)
						)
					end)
					return Compose.show(function(use: ComposeTypes.Use): boolean
						local gap = use(margin)
						return gap.X > 0 or gap.Y > 0
					end, function()
						return hitTarget(plate, margin)
					end)
				end),
			}
		end, node)
	end)
end
