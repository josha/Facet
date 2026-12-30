--!strict

local Visible = require("./audit_visible")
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
local Sweep = {}

function Sweep.failure(node: Instance): string?
	local failure = node:GetAttribute("FacetError")
	if type(failure) == "string" and failure ~= "" and not node:HasTag("facet-layout") then
		return failure
	end
	if node:IsA("TextLabel") then
		local text = (node).Text
		if node.Name == "DestinationError" or string.find(text, "Page failed:", 1, true) then
			return text
		end
	end
	return nil
end

function Sweep.dismissCommand(node: Instance): boolean
	return node:IsA("GuiButton")
		and (
			node.Name == "Close"
			or node.Name == "CloseCommand"
			or node.Name == "Cancel"
			or node.Name == "Done"
			or node.Name == "Collapse"
			or node:GetAttribute("AccessibleLabel") == "Close"
			or node:HasTag("facet-role-cancel")
		)
end

function Sweep.dismissalResult(delivered: boolean, closed: boolean): Bucket?
	return if closed then nil elseif delivered then "faults" else "unsupported"
end

function Sweep.escapeInput(
	input: UserInputService,
	gui: GuiService,
	modifiers: { Enum.ModifierKey },
	reservedKeys: ReservedKeys,
	send: () -> ()
): boolean
	local delivered = false
	local release = reservedKeys.add(input, modifiers, {
		keys = { Escape = true },
		priority = math.huge,
		sink = false,
		gui = gui,
		enabled = function()
			return true
		end,
		press = function()
			delivered = true
		end,
		release = function() end,
	})
	local ok, err = pcall(function(): boolean
		send()
		return true
	end)
	release()
	if not ok then
		error(err)
	end
	return delivered
end

function Sweep.controlInput(
	command: string,
	locate: (string) -> GuiButton?,
	press: (GuiButton) -> boolean,
	config: () -> { [string]: string | boolean }
): Bucket | "passed"
	local sign, flag = string.match(command, "^([%+%-])(.+)$")
	local key, value = string.match(command, "^([^=]+)=(.*)$")
	local name = if sign then `State_{flag}` else `Axis_{key}`
	local node = locate(name)
	if not node or not press(node) then
		return "unsupported"
	end
	if key then
		local optionId = string.gsub(assert(value), "[^%w_%-]", "_")
		local option = locate(optionId)
		if not option then
			return "faults"
		end
		if not press(option) then
			return "unsupported"
		end
	end
	local actual = config()
	local matches = if sign then (actual[`+{flag}`] == true) == (sign == "+") else actual[assert(key)] == value
	return if matches then "passed" else "faults"
end

function Sweep.engineFault(message: string, kind: string): boolean
	return kind == "MessageError" or string.find(message, "unexpectedly tried to set the parent", 1, true) ~= nil
end

function Sweep.sections(page: Instance): { string }
	local sections = {}
	for _, child in page:GetChildren() do
		if
			child:IsA("GuiObject")
			and child.Name ~= "Header"
			and child.Name ~= "Controls"
			and child.Name ~= "Content"
		then
			table.insert(sections, child.Name)
		end
	end
	return sections
end

function Sweep.identity(node: Instance, root: Instance): string
	local parts = {}
	local at: Instance? = node
	while at and at ~= root do
		local parent = at.Parent
		local index = 0
		if parent then
			for _, sibling in parent:GetChildren() do
				if sibling.Name == at.Name then
					index += 1
				end
				if sibling == at then
					break
				end
			end
		end
		table.insert(parts, 1, `{at.Name}[{index}]`)
		at = parent
	end
	return table.concat(parts, ".")
end

function Sweep.scrollStops(scroll: ScrollingFrame): { { x: number, y: number } }
	local x = math.max(0, scroll.AbsoluteCanvasSize.X - scroll.AbsoluteWindowSize.X)
	local y = math.max(0, scroll.AbsoluteCanvasSize.Y - scroll.AbsoluteWindowSize.Y)
	local positions = { { x = 0, y = 0 } }
	if x > 0 or y > 0 then
		table.insert(positions, { x = x / 2, y = y / 2 })
		table.insert(positions, { x = x, y = y })
	end
	return positions
end

function Sweep.targetVisible(node: Instance, includeOutsideWindow: boolean?): boolean
	local painted = if node:IsA("UIDragDetector") then node.Parent else node
	return painted ~= nil and painted:IsA("GuiObject") and Visible(painted, includeOutsideWindow)
end

function Sweep.inventory(
	group: Instance,
	page: Instance,
	visibleOnly: boolean?,
	outsideCollections: boolean?
): { [string]: boolean }
	local inventory = {}
	for _, node in group:GetDescendants() do
		if node:IsA("GuiButton") or node:IsA("TextBox") or node:IsA("UIDragDetector") then
			local inside = false
			if outsideCollections then
				local parent = node.Parent
				while parent and parent ~= group do
					if parent:IsA("ScrollingFrame") and parent:HasTag("facet-collection") then
						inside = true
						break
					end
					parent = parent.Parent
				end
			end
			if not inside and (not visibleOnly or Sweep.targetVisible(node)) then
				inventory[Sweep.identity(node, page)] = true
			end
		end
	end
	return inventory
end

function Sweep.options(data: Page): { string }
	local commands: { string } = {}
	for _, axis in data.axes or {} do
		for _, value in axis.values do
			table.insert(commands, `{axis.key}={tostring(value)}`)
		end
		table.insert(commands, `{axis.key}={tostring(axis.values[1])}`)
	end
	for _, state in data.states or {} do
		if not state.matrixOnly then
			table.insert(commands, `+{state.name}`)
			table.insert(commands, `-{state.name}`)
		end
	end
	return commands
end

function Sweep.snapshot(root: Instance): { string }
	local rows = {}
	for _, node in root:GetDescendants() do
		if node:IsA("GuiObject") then
			local tags = node:GetTags()
			table.sort(tags)
			local text = if node:IsA("TextLabel")
					or node:IsA("TextButton")
					or node:IsA("TextBox")
				then (node).Text
				else ""
			local path = string.sub(node:GetFullName(), #root:GetFullName() + 2)
			table.insert(
				rows,
				`{path}|{node.ClassName}|{node.Visible}|{node.Size}|{node.Position}|{node.AnchorPoint}|{node.BackgroundTransparency}|{text}|{table.concat(
					tags,
					","
				)}`
			)
		end
	end
	table.sort(rows)
	return rows
end

function Sweep.same(a: { string }, b: { string }): boolean
	return #a == #b and table.concat(a, "\n") == table.concat(b, "\n")
end

function Sweep.difference(a: { string }, b: { string }): { string }
	local old, new, changed = {}, {}, {}
	for _, row in a do
		old[row] = true
	end
	for _, row in b do
		new[row] = true
	end
	for _, row in a do
		if not new[row] and #changed < 10 then
			table.insert(changed, `before: {string.sub(row, 1, 500)}`)
		end
	end
	for _, row in b do
		if not old[row] and #changed < 10 then
			table.insert(changed, `after: {string.sub(row, 1, 500)}`)
		end
	end
	return changed
end

function Sweep.detached(selected: Instance?, root: Instance): boolean
	return selected ~= nil and not selected:IsDescendantOf(root)
end

return Sweep
