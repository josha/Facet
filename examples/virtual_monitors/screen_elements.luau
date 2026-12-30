--!strict
type FacetModule = typeof(require("@repo/tools/typecheck/aliases").FacetModule)
type Runtime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type RobloxTypes = typeof(require("@repo/tools/typecheck/aliases").RobloxTypes)
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)
type TextProps = typeof(require("@repo/tools/typecheck/aliases").TextProps)
type ButtonProps = typeof(require("@repo/tools/typecheck/aliases").ButtonProps)
type StageProps = typeof(require("@repo/tools/typecheck/aliases").StageProps)
type EnvironmentPreview = typeof(require("@repo/tools/typecheck/aliases").ControlOptions.environment)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Value<T> = typeof(require("@repo/examples/types").Value<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
local modelModule = require("./model")
type Toast = modelModule.Toast
type Actions = modelModule.Actions
type StageContent = modelModule.StageContent
type TextValue = modelModule.TextValue
type TextRole = modelModule.TextRole
type TextExtras = modelModule.TextExtras

return function(
	Facet: FacetModule,
	runtime: Runtime,
	actions: Actions,
	screens: { read CANVAS: { w: number, h: number }, read SHORT_HEIGHT: number }
)
	local Compose, Host, civil = Facet.Compose, Facet.host(runtime), Facet.civilDate
	local model = actions.model
	local types: RobloxTypes = actions.types
		or {
			UDim = UDim,
			UDim2 = UDim2,
			Vector2 = Vector2,
			Vector3 = Vector3,
			Color3 = Color3,
			CFrame = CFrame,
			RaycastParams = RaycastParams,
			Rect = Rect,
			Enum = Enum,
			Font = Font,
			NumberRange = NumberRange,
			BrickColor = BrickColor,
			TweenInfo = TweenInfo,
			Path2DControlPoint = Path2DControlPoint,
			NumberSequence = NumberSequence,
			NumberSequenceKeypoint = NumberSequenceKeypoint,
			ColorSequence = ColorSequence,
			ColorSequenceKeypoint = ColorSequenceKeypoint,
			FloatCurveKey = FloatCurveKey,
		}
	local D, D2, V2, C3, CF, E = types.UDim, types.UDim2, types.Vector2, types.Color3, types.CFrame, types.Enum
	local environment: EnvironmentPreview = if actions.spatial then { viewingDistance = "near" } else nil
	local UI = Facet.controls(runtime, {
		types = types,
		services = actions.services,
		theme = actions.theme,
		motionLevel = actions.motionLevel,
		pressHaptic = actions.pressHaptic,
		environment = environment,
	})
	local observation = assert(runtime.host.observation, "Virtual Monitors needs property observation")
	local services = actions.services
	local inputService = (services and services.UserInputService)
		or (if game ~= nil then game:GetService("UserInputService") else nil)
	local touchEnabled = Compose.cell(inputService ~= nil and inputService.TouchEnabled == true)
	if inputService then
		Compose.cleanup(observation.observeProperty(inputService, "TouchEnabled", function()
			touchEnabled:set(inputService.TouchEnabled == true)
		end))
	end
	local clock = actions.clock or civil.systemClock()
	local noCard: GuiObject? = nil
	local selectedCard: Value<GuiObject?> = Compose.cell(noCard)
	local function rounded(radius: number?): UICorner
		return Host.UICorner { CornerRadius = D.new(0, radius or 12) }
	end
	local function words(name: string, value: TextValue, role: TextRole?, extras: TextExtras?): GuiObject
		local spec: TextProps = {
			Name = name,
			text = value,
			textRole = role or "body",
			TextWrapped = true,
			TextYAlignment = E.TextYAlignment.Top,
			Size = D2.new(1, 0, 0, 0),
			AutomaticSize = E.AutomaticSize.Y,
		}
		if extras then
			for key, item in extras do
				spec[if type(key) == "number" then #spec + 1 else key] = item
			end
		end
		return UI.Text(spec)
	end
	local function quiet(name: string, value: TextValue, role: TextRole?, extras: TextExtras?): GuiObject
		local spec: TextExtras = extras or {}
		if spec.role == nil then
			spec.role = "secondary"
		end
		return words(name, value, role or "caption", spec)
	end
	local function button(name: string, label: TextValue, activate: () -> (), extras: ButtonProps?): TextButton
		local spec: ButtonProps = {
			Name = name,
			label = label,
			onActivate = function()
				activate()
			end,
			Size = D2.fromOffset(0, 36),
		}
		if extras then
			for key, item in extras do
				spec[if type(key) == "number" then #spec + 1 else key] = item
			end
		end
		return UI.Button(spec)
	end
	local function measure(node: GuiObject, value: Value<Vector2>): GuiObject
		Compose.cleanup(observation.observeProperty(node, "AbsoluteSize", function()
			local size = observation.readProperty(node, "AbsoluteSize")
			if typeof(size) == "Vector2" and size.X > 0 and size.Y > 0 then
				value:set(size)
			end
		end))
		return node
	end
	local function observeSize(node: GuiObject): Value<Vector2>
		local value = Compose.cell(V2.new(screens.CANVAS.w, screens.CANVAS.h))
		measure(node, value)
		return value
	end
	local function collection(
		source: Value<number?>,
		build: (canvas: ((Use) -> Vector2)?) -> ScrollingFrame
	): ScrollingFrame
		local canvas = if source:peek() ~= nil
			then function(use: Use): Vector2
				use(model.mode)
				return V2.new(0, source:peek() or 0)
			end
			else nil
		local node = build(canvas)
		Compose.cleanup(observation.observeProperty(node, "CanvasPosition", function()
			if
				actions.spatial == nil
				or (actions.spatial and model.mode:peek() == "Spatial")
				or (not actions.spatial and model.mode:peek() == "Screen")
			then
				local position = observation.readProperty(node, "CanvasPosition")
				if typeof(position) == "Vector2" then
					source:set(position.Y)
				end
			end
		end))
		return node
	end
	local function stage(name: string, contentBuilder: StageContent?, extras: StageProps?): Child
		local spec: StageProps = {
			Name = name,
			Size = D2.fromScale(1, 1),
			BorderSizePixel = 0,
			camera = CF.lookAt(types.Vector3.new(-10, 8, -13), types.Vector3.new(0, 1, 0)),
			fieldOfView = 43,
			Ambient = C3.fromRGB(166, 173, 191),
			LightColor = C3.fromRGB(255, 235, 204),
			LightDirection = types.Vector3.new(-1, -1, -0.5),
			content = contentBuilder,
			rounded(),
		}
		if extras then
			for key, item in extras do
				spec[if type(key) == "number" then #spec + 1 else key] = item
			end
		end
		return Compose.boundary(function()
			return UI.Stage(spec)
		end, function()
			return UI.Text {
				Name = name .. "Unavailable",
				text = "Preview unavailable",
				textRole = "label",
				role = "secondary",
				Size = spec.Size,
				Position = spec.Position,
				AutomaticSize = E.AutomaticSize.None,
			}
		end)
	end
	local function panelShadow(): Frame
		return Facet.themes.skin(runtime, actions.theme, "monitorPanel", { types = types })
	end
	local function toastFor(app: string): Child
		local source: ReadOnlyValue<Toast?> = model.toasts[app]
		return Compose.keyed({
			from = function(use: Use): { Toast }
				local toast = use(source)
				return if toast then { toast } else {}
			end,
			key = function(toast: Toast): number
				return toast.serial
			end,
			render = function(current: ReadOnlyValue<Toast>): GuiObject
				local toast = current:peek()
				local undo = toast.undo
				local presented = Compose.formula(function(use: Use)
					local live = use(source)
					return live ~= nil and live.serial == toast.serial
				end)
				return UI.Toast(app .. "Toast")({
					isPresented = presented,
					onPresentedChange = function(value)
						if not value then
							model.dismissToast(app, toast.serial)
						end
					end,
					message = toast.message,
					duration = 5,
					action = if undo
						then {
							label = "Undo",
							onActivate = function()
								if undo then
									undo()
								end
								model.dismissToast(app, toast.serial)
							end,
						}
						else nil,
				})
			end,
		})
	end

	return {
		Compose = Compose,
		Host = Host,
		civil = civil,
		model = model,
		types = types,
		D = D,
		D2 = D2,
		V2 = V2,
		C3 = C3,
		CF = CF,
		E = E,
		UI = UI,
		touchEnabled = touchEnabled,
		clock = clock,
		selectedCard = selectedCard,
		rounded = rounded,
		words = words,
		quiet = quiet,
		button = button,
		measure = measure,
		observeSize = observeSize,
		collection = collection,
		stage = stage,
		panelShadow = panelShadow,
		toastFor = toastFor,
	}
end
