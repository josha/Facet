--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local Kits = require("./layout_kit_types")

return function(ctx: Shared.Context): Kits.Topbar
	local config, Compose, runtime = ctx.config, ctx.Compose, ctx.runtime
	local insetListeners: { [() -> ()]: boolean } = {}
	local insetY: number? = nil
	local insetPoll: RBXScriptConnection? = nil
	local function readInset(gui: GuiService): number
		local ok, inset = pcall(gui.GetGuiInset, gui)
		return if ok and typeof(inset) == "Vector2" then inset.Y else 0
	end
	local function watchInset(gui: GuiService, listener: () -> ()): number
		if insetY == nil then
			insetY = readInset(gui)
		end
		insetListeners[listener] = true
		local frames = config.services and config.services.RunService
		if frames and insetPoll == nil then
			insetPoll = frames.Heartbeat:Connect(function()
				local now = readInset(gui)
				if now ~= insetY then
					insetY = now
					for notify in insetListeners do
						notify()
					end
				end
			end)
		end
		Compose.cleanup(function()
			if insetListeners[listener] then
				insetListeners[listener] = nil
				local poll = insetPoll
				if next(insetListeners) == nil and poll then
					insetPoll = nil
					insetY = nil
					poll:Disconnect()
				end
			end
		end)
		return insetY or 0
	end
	local function screenTop(layer: GuiBase2d): ComposeTypes.ReadOnlyValue<number>
		local gui = config.guiService
		local down = Compose.cell(0)
		if gui == nil or not layer:IsA("ScreenGui") then
			return down
		end
		local origin = ctx.observe.AbsolutePosition(layer)
		local function measure()
			down:set(math.max(0, origin:peek().Y + readInset(gui)))
		end
		watchInset(gui, measure)
		Compose.watch(function(use: ComposeTypes.Use)
			use(origin)
			measure()
		end)
		return down
	end
	local function underTopbar(frame: GuiObject, under: ComposeTypes.Value<number>)
		local gui = config.guiService
		if gui == nil then
			return
		end
		local topbar, position, parent =
			ctx.observe.TopbarInset(gui), ctx.observe.AbsolutePosition(frame), ctx.observe.Parent(frame)
		local bottom: number?, top, onScreen = nil, 0, false
		local function measure()
			local value = if bottom == nil or not onScreen then 0 else math.max(0, bottom - readInset(gui) - top)
			if under:peek() ~= value then
				under:set(value)
			end
		end
		local function locate()
			onScreen = frame:FindFirstAncestorWhichIsA("ScreenGui") ~= nil
			measure()
		end
		watchInset(gui, measure)
		Compose.watch(function(use: ComposeTypes.Use)
			use(parent)
			local band = use(topbar)
			bottom = if typeof(band) == "Rect" then band.Max.Y else nil
			top = use(position).Y
			locate()
		end)
		runtime.connect(frame, "AncestryChanged", locate)
	end
	return { screenTop = screenTop, underTopbar = underTopbar }
end
