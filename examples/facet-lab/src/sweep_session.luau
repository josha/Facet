--!strict

type ReservedKeys = typeof(require("@repo/src/ui/reserved_keys"))
type VerifyCore = typeof(require("@verify/src/core"))
type VerifyRoblox = typeof(require("@verify/src/roblox"))
type InputHostModule = typeof(require("@verify/src/roblox").inputHost)
type InputBackend = typeof(require("@verify/src/roblox").inputHost.native())
local loadCore: (Instance?) -> VerifyCore = require
local loadRoblox: (Instance?) -> VerifyRoblox = require
type Point = { x: number, y: number }
export type Row = {
	id: string,
	options: number,
	pointer: number,
	keyboard: number,
	fields: number,
	drags: number,
	faults: { string },
	unsupported: { string },
	disabled: { string },
	dismissals: { { path: string, mode: string, sent: boolean, closed: boolean } },
	step: string?,
	reset: boolean?,
	resetDifferences: { string }?,
}
export type Page = {
	read axes: { read [number]: { read key: string, read values: { unknown } } }?,
	read states: { read [number]: { read name: string, read matrixOnly: boolean? } }?,
}
export type Lab = {
	read open: (string) -> unknown,
	read report: () -> { read errors: { [string]: string }, read config: { [string]: boolean | string } },
	read pages: { read [string]: { read data: Page } },
}
export type Dependencies = {
	read Verify: VerifyCore?,
	read InputHost: InputHostModule?,
	read input: InputBackend?,
	read wait: ((number?) -> number)?,
	read reservedKeys: ReservedKeys?,
	read progress: ((Row, boolean) -> ())?,
}
local Audit = require("./lab_audit")
local Visible = require("./audit_visible")

type Bucket = "faults" | "unsupported" | "disabled"

local Sweep = require("./sweep_checks")

return function(lab: Lab, playerGui: PlayerGui, ids: { string }, supplied: Dependencies?)
	local deps: Dependencies = supplied or {}
	local modules = game:GetService("ReplicatedStorage"):FindFirstChild("FacetVerify")
	local Verify: VerifyCore = deps.Verify or loadCore(assert(modules):FindFirstChild("core"))
	local InputHost: InputHostModule = deps.InputHost or loadRoblox(assert(modules):FindFirstChild("roblox")).inputHost
	local suppliedInput: InputBackend = deps.input or InputHost.native()
	local input = assert(suppliedInput, "native virtual input is unavailable")
	local screenCenter = (InputHost.screenCenter :: unknown) :: (GuiObject) -> { x: number, y: number }
	local wait: (number?) -> number = deps.wait or task.wait
	local gui = game:GetService("GuiService")
	local frames = game:GetService("RunService")
	local inputService = game:GetService("UserInputService")
	local touchInset: Vector2? = nil
	local virtual = game:GetService("UserInputService"):CreateVirtualInput()
	assert(virtual:IsA("VirtualInput"))
	local observations: { [string]: Row } = {}
	local currentRow: Row? = nil
	local logged = game:GetService("LogService").MessageOut:Connect(function(message, kind)
		local row = currentRow
		if row and Sweep.engineFault(message, kind.Name) then
			local issue = `engine error: {string.sub(message, 1, 300)}`
			if not table.find(row.faults, issue) then
				table.insert(row.faults, issue)
			end
		end
	end)
	local audited = {
		open = lab.open,
		report = function(): { errors: { [string]: string } }
			return { errors = lab.report().errors }
		end,
	}
	local harness = Verify.createHarness({ now = os.clock, source = "FacetLab/sweep" })
	local function present(node: Instance): boolean
		return node.Parent ~= nil and node:IsA("GuiObject") and Visible(node)
	end
	local function shown(node: Instance): boolean
		local at: Instance? = node
		while at do
			if at:IsA("GuiObject") and not (at).Visible then
				return false
			end
			at = at.Parent
		end
		return node.Parent ~= nil
	end
	local function pageFor(id: string): Instance?
		return playerGui:FindFirstChild(`Page_{id}`, true)
	end
	local function liveFor(id: string): Instance?
		local page = pageFor(id)
		local playground = page and page:FindFirstChild("Playground")
		return playground and playground:FindFirstChild("Live")
	end
	local function settledSnapshot(id: string): { string }
		local live = liveFor(id)
		local last = if live then Sweep.snapshot(live) else {}
		local deadline = os.clock() + 3
		while os.clock() < deadline do
			wait(0.2)
			live = liveFor(id)
			if live == nil then
				return {}
			end
			local loading = false
			for _, node in live:GetDescendants() do
				if (node:IsA("ImageLabel") or node:IsA("ImageButton")) and node.Image ~= "" and not node.IsLoaded then
					loading = true
				end
			end
			local current = Sweep.snapshot(live)
			if not loading and Sweep.same(last, current) then
				return current
			end
			last = current
		end
		return last
	end
	local function reveal(node: GuiObject)
		gui.SelectedObject = nil
		for _ = 1, 3 do
			local at = node.Parent
			while at do
				if at:IsA("ScrollingFrame") then
					local scroll = at
					scroll.CanvasPosition = Vector2.new(
						scroll.CanvasPosition.X,
						math.max(0, node.AbsolutePosition.Y - scroll.AbsolutePosition.Y + scroll.CanvasPosition.Y - 80)
					)
				end
				at = at.Parent
			end
			frames.PreRender:Wait()
			if present(node) and node.AbsoluteSize.X > 0 and node.AbsoluteSize.Y > 0 then
				break
			end
		end
	end
	local function pointer(point: Point, down: boolean)
		input.pointer({ x = point.x, y = point.y, button = "left", down = down })
	end
	local function key(code: string): boolean
		local function send()
			input.key({ code = code, down = true })
			wait(0.02)
			input.key({ code = code, down = false })
			wait(0.02)
		end
		if code == "Escape" then
			local module = game:GetService("ReplicatedStorage")
				:WaitForChild("Facet")
				:WaitForChild("ui")
				:WaitForChild("reserved_keys")
			assert(module:IsA("ModuleScript"))
			local loadModule: (ModuleScript) -> ReservedKeys = require
			local reservedKeys: ReservedKeys = deps.reservedKeys or loadModule(module)
			return Sweep.escapeInput(
				inputService,
				gui,
				{ Enum.ModifierKey.Ctrl, Enum.ModifierKey.Alt, Enum.ModifierKey.Meta },
				reservedKeys,
				send
			)
		end
		send()
		return false
	end
	local function press(node: GuiObject): boolean
		reveal(node)
		if not present(node) or node.AbsoluteSize.X < 1 or node.AbsoluteSize.Y < 1 then
			return false
		end
		local hits = 0
		local connection = if node:IsA("GuiButton")
			then (node).Activated:Connect(function()
				hits += 1
			end)
			else nil
		local point = screenCenter(node)
		if touchInset then
			point = {
				x = node.AbsolutePosition.X + node.AbsoluteSize.X / 2 + touchInset.X,
				y = node.AbsolutePosition.Y + node.AbsoluteSize.Y / 2 + touchInset.Y,
			}
		end
		local calibrated = inputService.InputBegan:Connect(function(event)
			if
				event.UserInputType == Enum.UserInputType.Touch
				or event.UserInputType == Enum.UserInputType.MouseButton1
			then
				local inset = Vector2.new(point.x - event.Position.X, point.y - event.Position.Y)
				if inset.Magnitude <= gui:GetGuiInset().Magnitude + 8 then
					touchInset = inset
				end
			end
		end)
		local ok, err = pcall(function()
			pointer(point, true)
			wait(0.03)
			pointer(point, false)
			wait(0.08)
			if hits == 0 and node:IsA("GuiButton") and node.Parent and touchInset then
				local center = node.AbsolutePosition + node.AbsoluteSize / 2 + touchInset
				point = { x = center.X, y = center.Y }
				pointer(point, true)
				wait(0.03)
				pointer(point, false)
				wait(0.08)
			end
		end)
		calibrated:Disconnect()
		if connection then
			connection:Disconnect()
		end
		if not ok then
			error(err)
		end
		return if node:IsA("GuiButton") then hits > 0 else inputService:GetFocusedTextBox() == node
	end
	local function outsidePress(point: { x: number, y: number }): boolean
		local delivered = false
		local connections: { RBXScriptConnection } = {}
		for _, node in playerGui:GetDescendants() do
			if node.Name == "DismissOutside" and node:IsA("GuiButton") and shown(node) then
				table.insert(
					connections,
					node.Activated:Connect(function()
						delivered = true
					end)
				)
			end
		end
		local ok, err = pcall(function()
			pointer(point, true)
			wait(0.03)
			pointer(point, false)
			wait(0.08)
		end)
		for _, connection in connections do
			connection:Disconnect()
		end
		if not ok then
			error(err)
		end
		return delivered
	end

	local function surfaces(): { GuiObject }
		local root = playerGui:FindFirstChild("Facet_Lab")
		local overlays = root and root:FindFirstChild("PreviewOverlays", true)
		local out: { GuiObject } = {}
		for _, node in playerGui:GetDescendants() do
			if
				node:IsA("GuiObject")
				and shown(node)
				and (
					node.Name == "SheetPanel"
					or node.Name == "RadialPanel"
					or node.Name == "AlertPanel"
					or (overlays ~= nil and node:IsDescendantOf(overlays) and node:HasTag("facet-panel"))
					or node:HasTag("facet-dialog")
					or node:HasTag("facet-popover")
					or node:HasTag("facet-menu")
					or node:HasTag("facet-toast")
				)
			then
				table.insert(out, node)
			end
		end
		return out
	end

	local function observe(id: string)
		local row: Row = {
			id = id,
			options = 0,
			pointer = 0,
			keyboard = 0,
			fields = 0,
			drags = 0,
			faults = {},
			unsupported = {},
			disabled = {},
			dismissals = {},
		}
		observations[id] = row
		currentRow = row
		if deps.progress then
			deps.progress(row, false)
		end
		local seen: { [string]: boolean } = {}
		local buckets: { [Bucket]: { string } } =
			{ faults = row.faults, unsupported = row.unsupported, disabled = row.disabled }
		local function note(bucket: Bucket, message: string)
			local identity = `{bucket}:{message}`
			if not seen[identity] then
				seen[identity] = true
				table.insert(buckets[bucket], message)
			end
		end
		local function attempt(label: string, action: () -> ...unknown): unknown
			local ok, answer = pcall(action)
			if not ok then
				note("unsupported", `{label}: {answer}`)
			end
			return if ok then answer else nil
		end
		local function inspect(step: string, changed: Instance?)
			row.step = step
			if deps.progress then
				deps.progress(row, false)
			end
			for where, message in lab.report().errors do
				note("faults", `refused {where}: {message}`)
			end
			local root = playerGui:FindFirstChild("Facet_Lab")
			if root then
				for _, n in root:GetDescendants() do
					local failure = Sweep.failure(n)
					if failure and present(n) then
						note("faults", `destination error: {failure}`)
					end
				end
			end
			if changed and changed:IsA("GuiObject") and changed.Parent and Visible(changed) then
				local size = (changed).AbsoluteSize
				if size.X < 1 or size.Y < 1 then
					note("faults", `visible element has zero size: {changed:GetFullName()}`)
				end
			end
			if Sweep.detached(gui.SelectedObject, playerGui) then
				note("faults", `{step}: selection outside PlayerGui`)
			end
			local scope = changed
			while scope and scope.Parent and scope.Parent ~= pageFor(id) and not string.match(scope.Name, "^C%d+$") do
				scope = scope.Parent
			end
			local page = pageFor(id)
			local audit = Audit(audited, playerGui, { id }, {
				current = true,
				visibleOnly = true,
				node = scope or (page and page:FindFirstChild("Playground")),
			})
			if audit ~= "audit: clean" then
				note("faults", audit)
			end
		end
		return row, note, attempt, inspect
	end

	return {
		deps = deps,
		input = input,
		screenCenter = screenCenter,
		wait = wait,
		gui = gui,
		frames = frames,
		touchInset = function()
			return touchInset
		end,
		virtual = virtual,
		observations = observations,
		logged = logged,
		audited = audited,
		harness = harness,
		present = present,
		shown = shown,
		pageFor = pageFor,
		settledSnapshot = settledSnapshot,
		reveal = reveal,
		pointer = pointer,
		key = key,
		press = press,
		outsidePress = outsidePress,
		surfaces = surfaces,
		observe = observe,
	}
end
