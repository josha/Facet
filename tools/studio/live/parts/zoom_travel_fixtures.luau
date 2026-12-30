--!strict
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
type NumberCollectionSpec = typeof(require("@repo/tools/typecheck/aliases").NumberCollectionSpec)
type Controls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type Host = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type DraggableSpec = typeof(require("@repo/tools/typecheck/aliases").DraggableSpec)
type DestinationCell = typeof(require("@repo/tools/typecheck/aliases").ZoomDestinationCell)

export type Live = {
	mount: ((Controls, Host, ComposeModule) -> Instance, { frames: number, motionLevel: "normal"? }?) -> GuiObject,
	find: (Instance, string) -> GuiObject?,
	check: (string, boolean, unknown?) -> (),
	note: (string, unknown) -> (),
}
type Sample = { scale: number, pan: Vector2, held: boolean, contact: Vector2?, pointer: Vector2?, error: number? }
export type ZoomState = {
	view: ScrollingFrame,
	tile: TextButton,
	samples: { Sample },
	additions: number,
	removals: number,
	scale: number,
	pan: Vector2,
	captured: boolean?,
	contactError: number?,
}
export type TravelState = {
	source: Frame,
	target: Frame,
	content: GuiObject,
	destination: DestinationCell,
	samples: { Vector2 },
	sampleTimes: { number },
	additions: number,
	removals: number,
}

local function zoomSetup(t: Live, captureCamera: boolean?, entryTargets: boolean?): ZoomState
	local state: ZoomState
	local stage = t.mount(function(UI: Controls, Host: Host, C: ComposeModule): Instance
		local zoom = C.cell(1)
		local camera: {
			fit: (() -> boolean)?,
			zoomTo: (({ x: number, y: number, w: number, h: number }) -> boolean)?,
			zoomAt: ((number, Vector2?) -> boolean)?,
		} =
			{}
		local tile: TextButton
		local view = UI.ZoomView {
			Name = "LiveZoom",
			controls = camera,
			Size = UDim2.fromOffset(360, 320),
			contentSize = Vector2.new(900, 900),
			zoom = zoom,
			content = function(): GuiObject
				tile = UI.Button {
					Name = "CapturedTile",
					label = "A",
					Size = UDim2.fromOffset(60, 60),
					Position = UDim2.fromOffset(420, 420),
				}
				UI.draggable(tile, {
					payload = "A",
					touchPickup = "immediate" :: "immediate",
					statusLabels = false,
					onStart = function()
						if captureCamera then
							assert(camera.zoomAt)(2)
						end
					end,
					onEnd = function()
						if captureCamera then
							assert(camera.fit)()
						end
					end,
				})
				return Host.Frame {
					Name = "StableBoard",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Color3.fromRGB(45, 70, 90),
					tile,
					UI.Text { text = "BOARD", Position = UDim2.fromOffset(20, 20), Size = UDim2.fromOffset(120, 60) },
					if entryTargets
						then UI.Button {
							Name = "CornerTile",
							label = "Corner",
							Position = UDim2.fromOffset(0, 0),
							Size = UDim2.fromOffset(60, 60),
						}
						else nil,
				}
			end,
		}
		state = { view = view, tile = tile, samples = {}, additions = 0, removals = 0, scale = 1, pan = Vector2.zero }
		local added = view.DescendantAdded:Connect(function()
			state.additions += 1
		end)
		local removed = view.DescendantRemoving:Connect(function()
			state.removals += 1
		end)
		local sample = RunService.PreRender:Connect(function()
			table.insert(state.samples, {
				scale = view:GetAttribute("FacetZoom") :: number,
				pan = view.CanvasPosition,
				held = tile:GetAttribute("FacetDragHeld") == true,
			})
		end)
		C.cleanup(function()
			added:Disconnect()
			removed:Disconnect()
			sample:Disconnect()
		end)
		return view
	end, { frames = 12, motionLevel = "normal" })
	state.view = assert(t.find(stage, "LiveZoom")) :: ScrollingFrame
	state.additions, state.removals = 0, 0
	state.scale, state.pan = state.view:GetAttribute("FacetZoom") :: number, state.view.CanvasPosition
	GuiService.SelectedObject = state.view
	return state
end

local function collectionCameraSetup(t: Live): ZoomState
	local state: ZoomState
	t.mount(function(UI: Controls, Host: Host, C: ComposeModule): Instance
		local camera: {
			zoomTo: (({ x: number, y: number, w: number, h: number }) -> boolean)?,
			fit: (() -> boolean)?,
			zoomAt: ((number, Vector2?) -> boolean)?,
		} =
			{}
		local view = UI.ZoomView {
			Name = "CollectionCamera",
			Size = UDim2.fromOffset(360, 320),
			contentSize = Vector2.new(900, 900),
			controls = camera,
			content = function(): GuiObject
				return Host.Frame { BackgroundColor3 = Color3.fromRGB(45, 70, 90) }
			end,
		}
		local tile: TextButton
		local rackSpec: NumberCollectionSpec = {
			Name = "ExternalCameraRack",
			from = { 1 },
			key = function(id: number): number
				return id
			end,
			columns = 1,
			itemSize = 60,
			mode = "all" :: "all",
			Position = UDim2.fromOffset(0, 340),
			Size = UDim2.fromOffset(360, 80),
			drag = function(_items: { number }, _keys: { number }): DraggableSpec
				return {
					payload = "collection tile",
					touchPickup = "immediate",
					statusLabels = false,
					onStart = function()
						state.captured = true
						t.check(
							"external collection receives pickup camera",
							assert(camera.zoomAt)(2, view.AbsolutePosition + view.AbsoluteWindowSize / 2)
						)
						t.check("second capture request is rejected", not assert(camera.fit)())
					end,
					onEnd = function()
						state.captured = false
						t.check("release permits fit", assert(camera.fit)())
					end,
				}
			end,
			render = function(): GuiObject
				tile = UI.Button { Name = "CollectionTile", label = "A", Size = UDim2.fromScale(1, 1) }
				return tile
			end,
		}
		local rack = UI.VirtualGrid(rackSpec)
		state = { view = view, tile = tile, samples = {}, additions = 0, removals = 0, scale = 1, pan = Vector2.zero }
		local sample = RunService.PreRender:Connect(function()
			local layer = view:FindFirstAncestorWhichIsA("ScreenGui")
			local ghost = if layer then layer:FindFirstChild("DragGhost", true) else nil
			local pointer: Vector2?
			local contact: Vector2?
			local error: number?
			if state.captured and ghost and ghost:IsA("GuiObject") then
				local currentPointer = game:GetService("UserInputService"):GetMouseLocation() - GuiService:GetGuiInset()
				local currentContact = ghost.AbsolutePosition + ghost.AbsoluteSize * ghost.AnchorPoint
				local currentError = (currentContact - currentPointer).Magnitude
				pointer, contact, error = currentPointer, currentContact, currentError
				state.contactError = math.max(state.contactError or 0, currentError)
			end
			table.insert(state.samples, {
				scale = view:GetAttribute("FacetZoom") :: number,
				pan = view.CanvasPosition,
				held = state.captured == true,
				contact = contact,
				pointer = pointer,
				error = error,
			})
		end)
		C.cleanup(function()
			sample:Disconnect()
		end)
		return Host.Frame { Size = UDim2.fromScale(1, 1), view, rack }
	end, { frames = 12, motionLevel = "normal" })
	return state
end

local function afterZoom(t: Live, state: ZoomState)
	local next = state.view:GetAttribute("FacetZoom") :: number
	t.check("zoom changed", math.abs(next - state.scale) > 0.01, next)
	t.check(
		"zoom keeps content instances",
		state.additions == 0 and state.removals == 0,
		{ state.additions, state.removals }
	)
	state.scale, state.pan = next, state.view.CanvasPosition
	t.note("render samples", state.samples)
	table.clear(state.samples)
end

local function afterPan(t: Live, state: ZoomState)
	t.check("pan changed", (state.view.CanvasPosition - state.pan).Magnitude > 1, state.view.CanvasPosition)
	state.pan = state.view.CanvasPosition
end

local function afterCapture(t: Live, state: ZoomState)
	local held: Sample? = nil
	local count = 0
	for _, sample in state.samples do
		if sample.held then
			count += 1
			if held then
				t.check("captured scale stays fixed", sample.scale == held.scale, sample)
				t.check("captured pan stays fixed", (sample.pan - held.pan).Magnitude < 0.01, sample)
			end
			held = sample
		end
	end
	t.check("captured frames observed", count >= 3, count)
	t.note("captured render samples", state.samples)
	table.clear(state.samples)
end

local function travelSetup(t: Live): TravelState
	local state: TravelState
	t.mount(function(UI: Controls, Host: Host, C: ComposeModule): Instance
		local source = Host.Frame {
			Name = "TravelSource",
			Size = UDim2.fromOffset(60, 60),
			Position = UDim2.fromOffset(20, 80),
			ClipsDescendants = true,
			Host.UIPadding { PaddingLeft = UDim.new(0, 12), PaddingTop = UDim.new(0, 1) },
			Host.UIStroke { Thickness = 3 },
			UI.Button { Name = "SlotButton", label = "slot", Size = UDim2.fromScale(1, 1) },
		}
		local target = Host.Frame {
			Name = "TravelTarget",
			Size = UDim2.fromOffset(60, 60),
			Position = UDim2.fromOffset(300, 260),
			ClipsDescendants = true,
		}
		Host.Frame {
			Name = "LandingContentBox",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Parent = C.static(source),
		}
		Host.Frame {
			Name = "LandingContentBox",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Parent = C.static(target),
		}
		local destination = C.cell(source :: GuiObject)
		local content: GuiObject
		local travel = UI.Travel {
			destination = destination,
			path = "arc" :: "arc",
			content = function(): GuiObject
				content = UI.Text {
					Name = "LiveTravellingTile",
					text = "A",
					Size = UDim2.fromScale(1, 1),
					AutomaticSize = Enum.AutomaticSize.None,
				}
				return content
			end,
		}
		state = {
			source = source,
			target = target,
			content = content,
			destination = destination,
			samples = {},
			additions = 0,
			removals = 0,
			sampleTimes = {},
		}
		local sample = RunService.PreRender:Connect(function()
			if content then
				state.content = content
				table.insert(state.samples, content.AbsolutePosition)
				table.insert(state.sampleTimes, os.clock())
			end
		end)
		C.cleanup(function()
			sample:Disconnect()
		end)
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			source,
			target,
			travel,
			UI.Button {
				Name = "Send",
				label = "Send",
				onActivate = function()
					destination:set(target)
				end,
			},
			UI.Button {
				Name = "Return",
				label = "Return",
				Position = UDim2.fromOffset(100, 0),
				onActivate = function()
					destination:set(source)
				end,
			},
		}
	end, { frames = 12, motionLevel = "normal" })
	table.clear(state.samples)
	table.clear(state.sampleTimes)
	return state
end

return {
	afterCapture = afterCapture,
	afterPan = afterPan,
	afterZoom = afterZoom,
	collectionCameraSetup = collectionCameraSetup,
	travelSetup = travelSetup,
	zoomSetup = zoomSetup,
}
