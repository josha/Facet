--!strict

local Audit = require("./lab_audit")
type ReservedKeys = typeof(require("@repo/src/ui/reserved_keys"))
type VerifyCore = typeof(require("@verify/src/core"))
type InputHostModule = typeof(require("@verify/src/roblox").inputHost)
type InputBackend = typeof(require("@verify/src/roblox").inputHost.native())
type Bucket = "faults" | "unsupported" | "disabled"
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
local checks = require("./sweep_checks")
local Sweep = {
	failure = checks.failure,
	dismissCommand = checks.dismissCommand,
	dismissalResult = checks.dismissalResult,
	escapeInput = checks.escapeInput,
	controlInput = checks.controlInput,
	engineFault = checks.engineFault,
	sections = checks.sections,
	identity = checks.identity,
	scrollStops = checks.scrollStops,
	targetVisible = checks.targetVisible,
	inventory = checks.inventory,
	options = checks.options,
	snapshot = checks.snapshot,
	same = checks.same,
	difference = checks.difference,
	detached = checks.detached,
}

function Sweep.run(lab: Lab, playerGui: PlayerGui, ids: { string }, supplied: Dependencies?)
	local session = require("./sweep_session")(lab, playerGui, ids, supplied)
	local deps = session.deps
	local input = session.input
	local screenCenter = session.screenCenter
	local wait = session.wait
	local gui = session.gui
	local frames = session.frames

	local virtual = session.virtual
	local observations = session.observations
	local logged = session.logged
	local audited = session.audited
	local harness = session.harness
	local present = session.present
	local shown = session.shown
	local pageFor = session.pageFor
	local settledSnapshot = session.settledSnapshot
	local reveal = session.reveal
	local pointer = session.pointer
	local key = session.key
	local press = session.press
	local outsidePress = session.outsidePress
	local surfaces = session.surfaces
	local observe = session.observe
	for _, id in ids do
		harness:case(id, {
			id = `lab-sweep::{id}`,
			run = function(context)
				local row, note, attempt, inspect = observe(id)
				local function tidy(mode: string, trigger: GuiObject?)
					local panels = surfaces()
					for _, panel in panels do
						local before = panel:GetFullName()
						local acted = false
						if mode == "close" then
							for _, n in panel:GetDescendants() do
								if n:IsA("GuiButton") and present(n) and Sweep.dismissCommand(n) then
									acted = attempt(before, function()
										return press(n)
									end) == true
									break
								end
							end
						elseif mode == "outside" then
							local root = playerGui:FindFirstChild("Facet_Lab")
							local frame = root and root:FindFirstChild("PreviewRoot", true)
							if frame and frame:IsA("GuiObject") then
								local inset = gui:GetGuiInset()
								local p = frame.AbsolutePosition + Vector2.new(2, frame.AbsoluteSize.Y - 2) + inset
								local a, b = panel.AbsolutePosition + inset, panel.AbsoluteSize
								if p.X < a.X or p.X > a.X + b.X or p.Y < a.Y or p.Y > a.Y + b.Y then
									acted = attempt(before, function()
										return outsidePress({ x = p.X, y = p.Y })
									end) == true
								end
							end
						else
							acted = attempt("Escape", function()
								return key("Escape")
							end) == true
						end
						wait(0.3)
						table.insert(
							row.dismissals,
							{ path = before, mode = mode, sent = acted, closed = not shown(panel) }
						)
						local outcome = Sweep.dismissalResult(acted, not shown(panel))
						if outcome then
							note(outcome, `surface remained open after {mode}: {before}`)
						end
						if shown(panel) then
							if not acted then
								note("unsupported", `{mode}: no available dismissal for {before}`)
							end
							if mode ~= "close" then
								tidy("close", nil)
							end
							if shown(panel) then
								local other = if id == "Button" then "Text" else "Button"
								lab.open(other)
								wait(0.02)
								lab.open(id)
								local deadline = os.clock() + 2
								repeat
									wait(0.05)
								until pageFor(id) ~= nil or os.clock() > deadline
							end
						end
					end
					if #surfaces() == 0 then
						local deadline = os.clock() + 2
						while os.clock() < deadline do
							local pending = false
							for _, n in playerGui:GetDescendants() do
								pending = pending or (n.Name == "DismissOutside" and n:IsA("GuiObject") and shown(n))
							end
							if not pending then
								break
							end
							frames.PreRender:Wait()
						end
						for _, n in playerGui:GetDescendants() do
							if n.Name == "DismissOutside" and n:IsA("GuiObject") and shown(n) then
								note("faults", `{mode}: orphan scrim {n:GetFullName()}`)
							end
						end
					end
				end
				local function reset(): boolean
					local page = pageFor(id)
					local controls = page and page:FindFirstChild("Controls")
					local n = controls and controls:FindFirstChild("Reset", true)
					if n == nil or not n:IsA("GuiObject") then
						return false
					end
					local deadline = os.clock() + 2
					local last = n.AbsolutePosition
					while os.clock() < deadline do
						wait(0.05)
						local now = n.AbsolutePosition
						if present(n) and now == last and n.GuiState ~= Enum.GuiState.NonInteractable then
							break
						end
						last = now
					end
					local activated = press(n)
					frames.PreRender:Wait()
					if pageFor(id) == page then
						local center = n.AbsolutePosition + n.AbsoluteSize / 2
						local top = playerGui:GetGuiObjectsAtPosition(center.X, center.Y)[1]
						note(
							"unsupported",
							`Reset press: activated={activated} present={present(n)} top={if top
								then top:GetFullName()
								else "nil"}`
						)
						return false
					end
					return true
				end
				lab.open(id)
				wait(0.25)
				attempt("initial Reset", reset)
				local first = pageFor(id)
				if not first then
					note("faults", "page did not mount")
					inspect("open")
					if deps.progress then
						deps.progress(row, true)
					end
					context:expect(#row.faults):toBe(0)
					return
				end
				local baseline = settledSnapshot(id)
				local initial = Audit(audited, playerGui, { id }, { current = true })
				if initial ~= "audit: clean" then
					note("faults", initial)
				end
				local data = lab.pages[id].data
				for _, command in Sweep.options(data) do
					local outcome: (Bucket | "passed")? = nil
					attempt(command, function()
						outcome = Sweep.controlInput(command, function(name: string): GuiButton?
							local page = pageFor(id)
							local controls = page and page:FindFirstChild("Controls")
							local node = controls and controls:FindFirstChild(name, true)
							if node then
								if node:IsA("GuiButton") then
									return node
								end
								for _, child in node:GetDescendants() do
									if child:IsA("GuiButton") and child:HasTag("facet-disclosure") then
										return child
									end
								end
							end
							for _, panel in surfaces() do
								local item = panel:FindFirstChild(name, true)
								if item and item:IsA("GuiButton") and present(item) then
									return item
								end
							end
							return nil
						end, function(node: GuiButton): boolean
							local delivered = press(node)
							wait(0.3)
							return delivered
						end, function()
							return lab.report().config
						end)
					end)
					if outcome == "passed" then
						row.options += 1
					elseif outcome then
						note(outcome, `Controls input did not apply: {command}`)
					end
					wait(0.05)
					local page = pageFor(id)
					local playground = page and page:FindFirstChild("Playground")
					if playground and playground:IsA("GuiObject") then
						reveal(playground)
					end
					inspect(command)
				end
				attempt("Controls Reset", reset)
				wait(0.1)
				local virtualCollection = id == "VirtualGrid" or id == "VirtualList"
				local function visit(
					section: string,
					visibleOnly: boolean,
					region: Instance?,
					outsideCollections: boolean?
				)
					local completed = {}
					local start = assert(pageFor(id))
					local group = region or start:FindFirstChild(section)
					local inventory = if group
						then Sweep.inventory(group, start, visibleOnly, outsideCollections)
						else {}
					while true do
						local page = pageFor(id)
						local group: Instance? = if region and region.Parent
							then region
							elseif page then page:FindFirstChild(section)
							else nil
						if not group then
							break
						end
						local target: (GuiButton | TextBox | UIDragDetector)? = nil
						local identity = ""
						for _, node in group:GetDescendants() do
							if node:IsA("GuiButton") or node:IsA("TextBox") or node:IsA("UIDragDetector") then
								local path = Sweep.identity(node, assert(page))
								if
									inventory[path]
									and not completed[path]
									and Sweep.targetVisible(node, not visibleOnly)
								then
									target, identity = node, path
									break
								end
							end
						end
						if not target then
							break
						end
						completed[identity] = true
						if target:IsA("UIDragDetector") then
							local n = target.Parent
							if n and n:IsA("GuiObject") then
								attempt(identity, function()
									reveal(n)
									local point = screenCenter(n)
									local touchInset = session.touchInset()
									if touchInset then
										local center = n.AbsolutePosition + n.AbsoluteSize / 2 + touchInset
										point = { x = center.X, y = center.Y }
									end
									local starts = 0
									local connection = target.DragStart:Connect(function()
										starts += 1
									end)
									pointer(point, true)
									for step = 1, 5 do
										virtual:SendMousePosition(
											Vector2.new(point.x + step * math.min(8, n.AbsoluteSize.X / 12), point.y)
										)
										wait(0.03)
									end
									pointer({ x = point.x + math.min(40, n.AbsoluteSize.X / 2), y = point.y }, false)
									connection:Disconnect()
									if starts > 0 then
										row.drags += 1
									else
										note("unsupported", `drag did not start: {identity}`)
									end
								end)
							end
						elseif target:IsA("TextBox") then
							attempt(identity, function()
								if not press(target) then
									note("unsupported", `field did not focus: {identity}`)
									return
								end
								input.text("4")
								key("Return")
								row.fields += 1
							end)
						else
							if target.Interactable and target.Active then
								for _, mode in { "close", "outside", "escape" } do
									if target.Parent == nil then
										break
									end
									local hit = attempt(identity, function()
										return press(target)
									end)
									if hit then
										row.pointer += 1
									else
										note("unsupported", `press did not activate: {identity}`)
									end
									local opened = #surfaces() > 0
									tidy(mode, target)
									if not opened then
										break
									end
								end
								if target.Parent and target.Selectable then
									attempt(`keyboard {identity}`, function()
										reveal(target)
										gui.SelectedObject = target
										frames.PreRender:Wait()
										if gui.SelectedObject ~= target then
											note("unsupported", `selection refused: {identity}`)
											return
										end
										local hits = 0
										local connection = target.Activated:Connect(function()
											hits += 1
										end)
										local ok, err = pcall(function()
											key("Return")
											wait(0.08)
										end)
										connection:Disconnect()
										if not ok then
											error(err)
										end
										if hits > 0 then
											row.keyboard += 1
										else
											note("unsupported", `Return did not activate: {identity}`)
										end
									end)
									tidy("outside", nil)
								end
							else
								note("disabled", identity)
							end
						end
						inspect(identity, target)
					end
				end
				for _, section in Sweep.sections(assert(pageFor(id))) do
					if not virtualCollection then
						visit(section, false, nil)
					else
						visit(section, false, nil, true)
						local page = pageFor(id)
						local group = page and page:FindFirstChild(section)
						local collections: { ScrollingFrame } = {}
						for _, node in if group then group:GetDescendants() else {} do
							if node:IsA("ScrollingFrame") and node:HasTag("facet-collection") then
								table.insert(collections, node)
							end
						end
						if #collections == 0 then
							visit(section, false, nil)
						end
						for _, scroll in collections do
							if not scroll.Parent then
								continue
							end
							reveal(scroll)
							local original = scroll.CanvasPosition
							for index = 1, 3 do
								local position = Sweep.scrollStops(scroll)[index]
								if not position then
									break
								end
								if not scroll.Parent then
									break
								end
								scroll.CanvasPosition = Vector2.new(position.x, position.y)
								wait(0.1)
								visit(section, true, scroll)
								inspect(`{section} window {index}`, scroll)
							end
							if scroll.Parent then
								scroll.CanvasPosition = original
							end
						end
					end
				end
				tidy("outside", nil)
				local delivered = attempt("final Reset", reset) == true
				wait(0.35)
				local final = pageFor(id)
				local restored = settledSnapshot(id)
				row.reset = final ~= nil
					and final:FindFirstChild("Playground") ~= nil
					and Sweep.same(baseline, restored)
				if not delivered then
					note("unsupported", "final Reset was not delivered")
				elseif not row.reset then
					row.resetDifferences = Sweep.difference(baseline, restored)
					note("faults", "Reset structural snapshot differs")
				end
				inspect("Reset")
				if deps.progress then
					deps.progress(row, true)
				end
				context:expect(#row.faults):toBe(0)
				if #row.unsupported > 0 then
					context:skip(`native sweep incomplete: {#row.unsupported} unsupported interactions`)
				end
			end,
		})
	end
	local ok, report = pcall(function()
		return harness:run({ executor = "roblox-client", environment = { tool = "FacetLab/sweep" } })
	end)
	logged:Disconnect()
	input.close()
	if not ok then
		error(report)
	end
	return { pages = observations, report = report }
end

return Sweep
