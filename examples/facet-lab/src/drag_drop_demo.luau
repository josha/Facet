--!strict
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type CollectionBuilder = typeof(require("@repo/tools/typecheck/aliases").CollectionBuilder)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type DropInfo = typeof(require("@repo/tools/typecheck/aliases").DropInfo)
type DropTargetSpec = typeof(require("@repo/tools/typecheck/aliases").DropTargetSpec)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type RobloxTypes = typeof(require("@repo/tools/typecheck/aliases").RobloxTypes)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type Value<T> = typeof(require("@repo/src/vendor/compose/src/core").cell<<T>>(nil :: never))
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
type Asset = {
	id: string,
	kind: string,
	assetId: string?,
	value: Color3?,
	label: string?,
	name: string,
	items: { Asset }?,
}

type Demo = {
	read UI: FacetControls,
	read Host: RobloxHost,
	read Compose: ComposeModule,
	read types: RobloxTypes,
	read runtime: ComposeRuntime,
	read worldTarget: Instance?,
	read sceneVisible: BooleanCell?,
	read runService: RunService?,
}
local function asset(value: unknown): Asset
	return value :: Asset
end

type Undone = { target: Part, color: Color3, texture: string? }

return function(ctx: Demo): Frame
	local UI, Host, C = ctx.UI, ctx.Host, ctx.Compose
	local D2, V2, V3, CF, E = ctx.types.UDim2, ctx.types.Vector2, ctx.types.Vector3, ctx.types.CFrame, ctx.types.Enum
	local C3 = ctx.types.Color3
	local env = UI.environment()
	local short = C.formula(function(use: Use)
		return use(env.heightClass) == "short"
	end)
	local function roomy(use: Use): boolean
		return not use(short)
	end
	local function panelPadding(use: Use): "xs" | "m"
		return if use(short) then "xs" else "m"
	end
	local palette: { [string]: Color3 } = {
		Red = C3.fromRGB(245, 92, 97),
		Green = C3.fromRGB(85, 194, 109),
		Blue = C3.fromRGB(76, 159, 245),
		Gray = C3.fromRGB(154, 155, 162),
		None = C3.fromRGB(180, 180, 180),
	}
	local function assets(onStart: (unknown, string) -> (), onEnd: (boolean, string?) -> ())
		local records: { Asset } =
			{ { id = "portrait", kind = "image", assetId = "rbxassetid://75342910516929", name = "Portrait" } }
		for _, name in { "Red", "Green", "Blue" } do
			table.insert(records, { id = name, kind = "color", value = palette[name], label = name, name = name })
		end
		local grid: CollectionBuilder = UI.VirtualGrid
		return grid<<Asset, string>> {
			Name = "AppearanceAssets",
			from = records,
			key = "id",
			itemSize = 112,
			columns = 4,
			gap = 8,
			Size = function(use: Use)
				return D2.new(1, 0, 0, if use(short) then 96 else 120)
			end,
			Host.UISizeConstraint { MaxSize = ctx.types.Vector2.new(480, math.huge) },
			drag = function(items: { Asset })
				return {
					payload = items[1],
					operations = { "copy", "apply" },
					armOnTap = true,
					touchPickup = "immediate",
					onStart = onStart,
					onEnd = onEnd,
				}
			end,
			render = function(current: ReadOnlyValue<Asset>)
				local item = current:peek()
				return UI.VStack {
					Name = "Asset" .. item.id,
					width = "fill",
					padding = "s",
					gap = "s",
					align = "center",
					if item.kind == "image"
						then UI.Image { image = item.assetId, Size = D2.fromOffset(48, 48) }
						else Host.Frame {
							BackgroundColor3 = item.value,
							Size = D2.fromOffset(48, 48),
							Host.UICorner { CornerRadius = ctx.types.UDim.new(0, 8) },
						},
					UI.Text { text = item.name, textRole = "caption" },
				}
			end,
		}
	end

	local notice = C.cell("Choose an asset above, then drag it onto an object below.")
	local noAsset: Asset? = nil
	local picked: Value<Asset?> = C.cell(noAsset)
	local keyboard: Value<boolean> = C.cell(false)
	local texture = C.cell("")
	local noUndo: Undone? = nil
	local undo = C.cell(noUndo)
	local angle = C.cell(0)
	local world = ctx.worldTarget
	local camera = if world and world:IsA("Workspace") then world.CurrentCamera else nil
	local bounds =
		Host.Frame { Name = "WorldDropArea", Size = D2.fromScale(1, 1), BackgroundTransparency = 1, UI.fill() }
	local block: Part? = nil
	local canvas: Part? = nil
	if world then
		local stop = ctx.runtime.mount(function()
			local paint = Host.Part {
				Name = "PaintBlock",
				Anchored = true,
				Size = V3.new(3, 3, 3),
				Position = V3.new(-2.5, 6003, 0),
				Color = palette.Gray,
			}
			local board = Host.Part {
				Name = "ImageCanvas",
				Anchored = true,
				Size = V3.new(4, 4, 0.1),
				Position = V3.new(2.5, 6003, 0),
				Color = palette.None,
				ctx.runtime.constructors.Decal { Face = E.NormalId.Front, Texture = texture },
				ctx.runtime.constructors.Decal { Face = E.NormalId.Back, Texture = texture },
			}
			block, canvas = paint, board
			return Host.Model { Name = "FacetAppearanceWorld", paint, board }
		end, world)
		C.cleanup(stop)
	end
	local sceneVisible = ctx.sceneVisible
	if sceneVisible then
		sceneVisible:set(true)
		C.cleanup(function()
			sceneVisible:set(false)
		end)
	end
	if camera then
		local oldType, oldFrame, oldFov = camera.CameraType, camera.CFrame, camera.FieldOfView
		local function frame()
			local size = bounds.AbsoluteSize
			if size.X <= 0 or size.Y <= 0 then
				return
			end
			camera.CameraType, camera.FieldOfView = E.CameraType.Scriptable, 55
			local rotate = CF.Angles(0, math.rad(angle:peek()), 0)
			camera.CFrame = CF.new(0, 6003, 20) * rotate
			local function slope(point: Vector2): Vector2
				local ray = camera:ScreenPointToRay(point.X, point.Y)
				local direction = camera.CFrame:VectorToObjectSpace(ray.Direction)
				return V2.new(direction.X / -direction.Z, direction.Y / -direction.Z)
			end
			local first, last = slope(bounds.AbsolutePosition), slope(bounds.AbsolutePosition + size)
			local distance = math.max(11 / (last.X - first.X), 6 / (first.Y - last.Y))
			local middle = slope(bounds.AbsolutePosition + size / 2)
			camera.CFrame = CF.new(0, 6003, 0) * rotate * CF.new(-middle.X * distance, -middle.Y * distance, distance)
		end
		local runService = ctx.runService
		if runService then
			runService:BindToRenderStep("FacetAppearanceCamera", E.RenderPriority.Last.Value + 1, frame)
			C.cleanup(function()
				runService:UnbindFromRenderStep("FacetAppearanceCamera")
			end)
		end
		C.cleanup(function()
			camera.CameraType, camera.CFrame, camera.FieldOfView = oldType, oldFrame, oldFov
		end)
	end
	local function targetSpec(target: Part, focus: GuiObject): DropTargetSpec
		return {
			operation = "apply",
			focusTarget = focus,
			accepts = function(value: unknown): (boolean, string?)
				if type(value) ~= "table" then
					return false, "Choose a color or an image"
				end
				local payload = asset(value)
				if payload.kind == "color" then
					return true, nil
				end
				local items: { Asset } = payload.items or {}
				local image = payload.kind == "image"
					or (payload.kind == "files" and #items == 1 and items[1].kind == "Image")
				return image and target == canvas, "Images need the canvas; colors can paint either object"
			end,
			onUpdate = function(_: unknown, info: DropInfo, accepted: boolean, reason: string?)
				notice:set(
					if accepted
						then (if info.mode == "armed"
							then (if env.effectiveInput:peek() == "Touch"
								then "Tap Apply here for the "
								else "Press Enter or A to apply to the ")
							else "Release to apply to the ") .. (if target == block then "block" else "canvas")
						else reason or ""
				)
			end,
			onDrop = function(value: unknown): boolean
				local payload = asset(value)
				undo:set({
					target = target,
					color = target.Color,
					texture = if target == canvas then texture:peek() else nil,
				})
				if payload.kind == "color" then
					target.Color = assert(payload.value)
				else
					texture:set(
						if payload.kind == "image"
							then assert(payload.assetId)
							else (payload.items and payload.items[1].assetId) or "rbxassetid://75342910516929"
					)
				end
				notice:set(
					"Applied "
						.. (payload.label or payload.name or "image")
						.. " to the "
						.. (if target == block then "block" else "canvas")
						.. "."
				)
				return true
			end,
			onReject = function(_: unknown, reason: string?)
				notice:set(reason or "Drop rejected")
			end,
		}
	end
	local function showDestinations(use: Use): boolean
		return use(keyboard) or use(env.effectiveInput) == "Gamepad"
	end
	local function destination(target: Part, name: string, title: string, hint: string): Frame
		local choice = UI.Button {
			Name = name,
			label = function(use: Use)
				return if use(short) then "Apply to " .. string.lower(title) else "Apply here"
			end,
			Visible = showDestinations,
			enabled = function(use: Use)
				return use(picked) ~= nil
			end,
		}
		UI.dropTarget(target, targetSpec(target, choice))
		return UI.VStack {
			width = "fill",
			gap = "xs",
			align = "center",
			BackgroundTransparency = 1,
			UI.fill(),
			UI.Text { text = title, textRole = "title", Visible = roomy },
			UI.Text {
				text = hint,
				Visible = roomy,
				textRole = "caption",
				wrap = true,
				Size = D2.new(1, 0, 0, 0),
				AutomaticSize = E.AutomaticSize.Y,
				textAlign = "center",
			},
			choice,
		}
	end
	return UI.VStack "DragAndDropDemo" {
		BackgroundTransparency = 1,
		UI.fill(),
		width = "fill",
		height = "fill",
		gap = "s",
		padding = function(use: Use)
			return if use(short) then "s" else "m"
		end,
		UI.VStack "WorldTools" {
			padding = panelPadding,
			BackgroundTransparency = 0,
			width = "fill",
			gap = "s",
			ref = function(node)
				node:AddTag("facet-panel")
			end,
			UI.Text {
				text = "Drag and drop demo",
				Visible = roomy,
				textRole = "title",
				wrap = true,
				Size = D2.new(1, 0, 0, 0),
				AutomaticSize = E.AutomaticSize.Y,
			},
			UI.Text {
				Visible = roomy,
				text = function(use: Use)
					if use(env.effectiveInput) == "Touch" then
						return "Drag an asset onto an object, or tap an asset then tap Apply here."
					end
					if showDestinations(use) then
						return "Pick up an asset with Enter or A, then choose Apply here. Escape or B cancels."
					end
					return "Drag an image onto the canvas, or a color onto either object. Objects light up when you can drop."
				end,
				wrap = true,
				Size = D2.new(1, 0, 0, 0),
				AutomaticSize = E.AutomaticSize.Y,
			},
			assets(function(value: unknown, mode: string)
				local payload = asset(value)
				picked:set(payload)
				keyboard:set(mode == "armed")
				notice:set(
					"Holding "
						.. (payload.label or payload.name or "asset")
						.. " · "
						.. (if payload.kind == "image" then "Drop on the canvas" else "Drop on either object")
				)
			end, function(accepted: boolean, reason: string?)
				picked:set(nil)
				keyboard:set(false)
				if not accepted then
					notice:set(
						if reason == "No destination"
							then "Nothing changed. Release over an object to apply the asset."
							else "Nothing changed. " .. (reason or "Drag cancelled.")
					)
				end
			end),
		},
		bounds,
		UI.HStack "WorldDestinations" {
			padding = panelPadding,
			Visible = function(use: Use)
				return roomy(use) or showDestinations(use)
			end,
			ref = function(node)
				node:AddTag("facet-panel")
			end,
			BackgroundTransparency = 0,
			width = "fill",
			gap = "m",
			align = "center",
			if block then destination(block, "ChooseBlock", "Block", "Drop a color here") else nil,
			if canvas then destination(canvas, "ChooseCanvas", "Canvas", "Drop an image or color here") else nil,
		},
		UI.HStack "WorldStatus" {
			padding = panelPadding,
			ref = function(node)
				node:AddTag("facet-panel")
			end,
			BackgroundTransparency = 0,
			width = "fill",
			gap = "s",
			align = "center",
			wrap = roomy,
			UI.ZStack "DropStatusSpace" {
				width = "fill",
				height = "hug",
				UI.fill(),
				UI.Text "StatusLines" {
					text = " \n \n ",
					TextTransparency = 1,
				},
				UI.Text "DropStatus" {
					text = notice,
					wrap = true,
					Size = D2.new(1, 0, 0, 0),
					AutomaticSize = E.AutomaticSize.Y,
				},
			},
			UI.Button "UndoAppearance" {
				label = "Undo",
				enabled = function(use: Use)
					return use(undo) ~= nil
				end,
				onActivate = function()
					local prior = undo:peek()
					if prior and prior.target.Parent then
						prior.target.Color = prior.color
						if prior.texture then
							texture:set(prior.texture)
						end
					end
					undo:set(nil)
					notice:set("Appearance restored.")
				end,
			},
			UI.Button "ResetAppearance" {
				label = "Reset all",
				onActivate = function()
					if block then
						block.Color = palette.Gray
					end
					if canvas then
						texture:set("")
						canvas.Color = palette.None
					end
					undo:set(nil)
					notice:set("Both objects reset. Drag an asset to try again.")
				end,
			},
		},
	}
end
