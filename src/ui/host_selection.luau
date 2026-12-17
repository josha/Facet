--!strict
local firstFrame = require("./first_frame")
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")

type CoreSelection = { SelectedCoreObject: GuiObject? }

local HOLD_SECONDS = 2
local SLIDE_SECONDS = 0.75

return function(
	ctx: Shared.Context,
	watch: (GuiService) -> ComposeTypes.ReadOnlyValue<GuiObject?>
): Shared.HostSelection
	local gui = ctx.config.guiService
	local granted: boolean? = nil

	local function core(): CoreSelection?
		if gui == nil or granted == false then
			return nil
		end
		local host = (gui :: unknown) :: CoreSelection
		if granted == nil then
			granted = pcall(function(): GuiObject?
				return host.SelectedCoreObject
			end)
		end
		return if granted then host else nil
	end

	local function coreHeld(host: CoreSelection): GuiObject?
		local ok, held = pcall(function(): GuiObject?
			return host.SelectedCoreObject
		end)
		return if ok then held else nil
	end

	local function writeCore(host: CoreSelection, target: GuiObject?): boolean
		local ok = pcall(function()
			host.SelectedCoreObject = target
		end)
		if not ok then
			granted = false
		end
		return ok
	end

	local function underCoreGui(target: Instance): boolean
		return target:FindFirstAncestorOfClass("CoreGui") ~= nil
	end

	local function get(): GuiObject?
		local service = gui
		if service == nil then
			return nil
		end
		local host = core()
		local held = if host then coreHeld(host) else nil
		return held or service.SelectedObject
	end

	local function overlaps(position: Vector2, size: Vector2, areaPosition: Vector2, areaSize: Vector2): boolean
		return position.X < areaPosition.X + areaSize.X
			and position.Y < areaPosition.Y + areaSize.Y
			and position.X + size.X > areaPosition.X
			and position.Y + size.Y > areaPosition.Y
	end

	local function hidden(target: GuiObject): boolean
		local node: GuiObject? = target
		while node ~= nil do
			if not node.Visible then
				return true
			end
			node = node:FindFirstAncestorWhichIsA("GuiObject")
		end
		local layer = target:FindFirstAncestorWhichIsA("LayerCollector")
		return layer == nil or not layer.Enabled
	end

	local function inactive(target: GuiObject): boolean
		local node: GuiObject? = target
		while node ~= nil do
			if not node.Interactable then
				return true
			end
			node = node:FindFirstAncestorWhichIsA("GuiObject")
		end
		return false
	end

	local function away(target: GuiObject): boolean
		local subject: GuiObject = target:FindFirstAncestorWhichIsA("ScrollingFrame") or target
		local layer = subject:FindFirstAncestorWhichIsA("LayerCollector")
		local position, size = subject.AbsolutePosition, subject.AbsoluteSize
		if layer == nil or size.X <= 0 or size.Y <= 0 then
			return false
		end
		local area = layer.AbsoluteSize
		if area.X > 0 and area.Y > 0 and not overlaps(position, size, layer.AbsolutePosition, area) then
			return true
		end
		local clip = subject:FindFirstAncestorWhichIsA("GuiObject")
		while clip ~= nil do
			local bounds = clip.AbsoluteSize
			if clip.ClipsDescendants and not clip:IsA("ScrollingFrame") and bounds.X > 0 and bounds.Y > 0 then
				if not overlaps(position, size, clip.AbsolutePosition, bounds) then
					return true
				end
			end
			clip = clip:FindFirstAncestorWhichIsA("GuiObject")
		end
		return false
	end

	local pending: GuiObject? = nil
	local stopPending: (() -> ())? = nil

	local function release()
		pending = nil
		local stop = stopPending
		stopPending = nil
		if stop then
			stop()
		end
	end

	local function write(service: GuiService, target: GuiObject?)
		local host = core()
		if host then
			if target ~= nil and underCoreGui(target) then
				if writeCore(host, target) then
					return
				end
			elseif coreHeld(host) ~= nil and writeCore(host, nil) and target == nil then
				return
			end
		end
		service.SelectedObject = target
	end

	local function set(target: GuiObject?)
		local service = gui
		if service == nil or (target ~= nil and target == pending) then
			return
		end
		release()
		local holding = target ~= nil and firstFrame.holding(target)
		if target ~= nil and hidden(target) and not holding then
			return
		end
		local frames = ctx.runtime and ctx.runtime.host.frames
		if target == nil or frames == nil or not (holding or inactive(target)) then
			write(service, target)
			return
		end
		pending = target
		local held, sliding = 0, 0
		stopPending = frames.onFrame(function(dt: number)
			if pending ~= target then
				return
			end
			held += dt
			local waiting = hidden(target) or inactive(target)
			if not waiting then
				sliding += dt
				waiting = sliding < SLIDE_SECONDS and away(target)
			end
			if waiting and held < HOLD_SECONDS then
				return
			end
			release()
			if not hidden(target) then
				write(service, target)
			end
		end)
	end

	local function changed(listener: () -> ()): () -> ()
		local service = gui
		if service == nil then
			return function() end
		end
		local observation = assert(ctx.runtime.host.observation)
		local stops: { () -> () } = { observation.observeProperty(service, "SelectedObject", listener) }
		if core() then
			local ok, stop = pcall(observation.observeProperty, service, "SelectedCoreObject", listener)
			if ok then
				table.insert(stops, stop)
			end
		end
		return function()
			for _, stop in stops do
				stop()
			end
			table.clear(stops)
		end
	end

	local function observe(): ComposeTypes.ReadOnlyValue<GuiObject?>
		local service = gui
		if service == nil then
			return ctx.Compose.cell<<GuiObject?>>(nil)
		end
		return watch(service)
	end

	local seam: Shared.HostSelection = { get = get, set = set, changed = changed, observe = observe, hidden = hidden }
	return seam
end
