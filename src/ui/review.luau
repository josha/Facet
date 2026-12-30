--!strict
local ambient = require("./ambient")
local createCollect = require("./review_collect")
local Rules = require("./review_rules")

export type ReviewReport = Rules.ReviewReport
export type ReviewSnapshot = Rules.ReviewSnapshot
export type ReviewElement = Rules.ReviewElement
export type ReviewFinding = Rules.ReviewFinding
export type ReviewOptions = createCollect.ReviewOptions

type Object = { [string]: unknown }

local function read(object: unknown, key: string): unknown
	if object == nil then
		return nil
	end
	local ok, value = pcall(function(): unknown
		return (object :: Object)[key]
	end)
	return if ok then value else nil
end

local function call(object: unknown, method: string, ...: unknown): (boolean, unknown)
	local callback = read(object, method)
	if type(callback) ~= "function" then
		return false, nil
	end
	local fn = callback :: (...unknown) -> unknown
	local ok, value = pcall(fn, object, ...)
	if not ok then
		return false, nil
	end
	return true, value
end

local function isA(object: unknown, class: string): boolean
	local ok, answer = call(object, "IsA", class)
	return ok and answer == true
end

local function styled(object: unknown, key: string): unknown
	local ok, value = call(object, "GetStyled", key)
	return if ok and value ~= nil then value else read(object, key)
end

local function number(value: unknown, fallback: number): number
	if type(value) == "number" and value == value and math.abs(value) ~= math.huge then
		return value
	end
	return fallback
end

local function color(value: unknown): Rules.ReviewColor
	return { r = number(read(value, "R"), 0), g = number(read(value, "G"), 0), b = number(read(value, "B"), 0) }
end

local function vector(value: unknown): (number, number)
	return number(read(value, "X"), 0), number(read(value, "Y"), 0)
end

local function nodesOf(object: unknown, method: string): { unknown }
	local ok, list = call(object, method)
	return if ok and type(list) == "table" then list :: { unknown } else {}
end

local function text(value: unknown): string?
	return if type(value) == "string" then value else nil
end

local function visibleStroke(child: unknown): (number, string?)
	local found, stroke = call(child, "FindFirstChildWhichIsA", "UIStroke")
	local function strokeValue(key: string): unknown
		if found and stroke ~= nil then
			return read(stroke, key)
		end
		local ok, value = call(child, "GetStyled", key, "::UIStroke")
		return if ok then value else nil
	end
	local thickness = number(strokeValue("Thickness"), 0)
	if
		thickness > 0
		and strokeValue("Enabled") ~= false
		and number(strokeValue("Transparency"), 0) < 0.9
		and text(read(strokeValue("ApplyStrokeMode"), "Name")) ~= "Contextual"
	then
		return thickness, text(read(strokeValue("BorderStrokePosition"), "Name"))
	end
	return 0, nil
end

local function outsetOf(child: unknown): Rules.ReviewOutset?
	local thickness, position = visibleStroke(child)
	local edge = if position == "Inner" then 0 elseif position == "Center" then thickness / 2 else thickness
	local x, y = 0, 0
	local has, shadow = call(child, "FindFirstChildWhichIsA", "UIShadow")
	if has and shadow ~= nil and read(shadow, "Enabled") ~= false and number(read(shadow, "Transparency"), 1) < 0.9 then
		local offset = read(shadow, "Offset")
		x = number(read(read(offset, "X"), "Offset"), 0)
		y = number(read(read(offset, "Y"), "Offset"), 0)
	end
	local outset: Rules.ReviewOutset = {
		left = math.max(edge, -x),
		top = math.max(edge, -y),
		right = math.max(edge, x),
		bottom = math.max(edge, y),
	}
	if outset.left <= 0 and outset.top <= 0 and outset.right <= 0 and outset.bottom <= 0 then
		return nil
	end
	return outset
end

local function tagEnding(object: unknown, prefix: string): string?
	local ok, tags = call(object, "GetTags")
	if not ok or type(tags) ~= "table" then
		return nil
	end
	for _, tag in tags do
		if type(tag) == "string" and string.sub(tag, 1, #prefix) == prefix then
			return string.sub(tag, #prefix + 1)
		end
	end
	return nil
end

local function tagged(object: unknown, tag: string): boolean
	local ok, answer = call(object, "HasTag", tag)
	return ok and answer == true
end

local function attribute(object: unknown, name: string): unknown
	local ok, value = call(object, "GetAttribute", name)
	return if ok then value else nil
end

local function fullName(object: unknown, fallback: string): string
	local ok, path = call(object, "GetFullName")
	return if ok and type(path) == "string" then path else fallback
end

local function service(game: unknown, name: string): unknown
	local ok, found = call(game, "GetService", name)
	return if ok then found else nil
end

local function playerGui(): unknown
	local player = read(service(ambient(), "Players"), "LocalPlayer")
	local ok, gui = call(player, "FindFirstChildOfClass", "PlayerGui")
	return if ok then gui else nil
end

local collect, paintRect = createCollect({
	read = read,
	call = call,
	isA = isA,
	styled = styled,
	number = number,
	color = color,
	vector = vector,
	nodesOf = nodesOf,
	text = text,
	visibleStroke = visibleStroke,
	outsetOf = outsetOf,
	tagEnding = tagEnding,
	tagged = tagged,
	attribute = attribute,
	fullName = fullName,
	service = service,
	playerGui = playerGui,
})

local NO_RECT: Rules.ReviewRect = { x = 0, y = 0, width = 0, height = 0 }

local function recentErrors(): { string }
	local found, history = call(service(ambient(), "LogService"), "GetLogHistory")
	local messages: { string } = {}
	if not found or type(history) ~= "table" then
		return messages
	end
	local seen: { [string]: boolean } = {}
	local entries = history :: { unknown }
	for index = #entries, math.max(1, #entries - 300), -1 do
		local entry = entries[index]
		local message = text(read(entry, "message"))
		if message ~= nil and string.find(tostring(read(entry, "messageType")), "Error", 1, true) ~= nil then
			local line = string.sub((string.gsub(message, "%s+", " ")), 1, 300)
			if not seen[line] then
				seen[line] = true
				table.insert(messages, line)
				if #messages == 3 then
					break
				end
			end
		end
	end
	return messages
end

local function runtimeFindings(snapshot: ReviewSnapshot): { ReviewFinding }
	local findings: { ReviewFinding } = {}
	local function add(rule: string, severity: Rules.ReviewSeverity, path: string, detail: string)
		table.insert(findings, { rule = rule, severity = severity, path = path, detail = detail, rect = NO_RECT })
	end
	local shown = false
	for _, element in snapshot.elements do
		if element.visible and element.text ~= nil and element.text.content ~= "" then
			shown = true
			break
		end
	end
	if not shown then
		add(
			"empty-screen",
			"high",
			"PlayerGui",
			"No text is visible. If a mounted screen should show content, a build error stopped it; "
				.. "read the runtime errors below and the console before adjusting layout."
		)
	end
	for _, item in nodesOf(playerGui(), "GetDescendants") do
		local reason = attribute(item, "FacetError")
		if type(reason) == "string" and reason ~= "" then
			add(
				"build-failed",
				"high",
				fullName(item, "?"),
				"This control failed to build: " .. string.sub((string.gsub(reason, "%s+", " ")), 1, 300)
			)
		end
		if isA(item, "ViewportFrame") and read(item, "Visible") ~= false then
			local tint = 0
			for _, key in { "Ambient", "LightColor" } do
				local value = read(item, key)
				local r, g, b = number(read(value, "R"), 1), number(read(value, "G"), 1), number(read(value, "B"), 1)
				local high, low = math.max(r, g, b), math.min(r, g, b)
				tint = math.max(tint, if high > 0 then (high - low) / high else 0)
			end
			if tint > 0.2 then
				add(
					"tinted-preview-light",
					"medium",
					fullName(item, "ViewportFrame"),
					"A preview's Ambient or LightColor is tinted, so it shows its subject in shifted colors. "
						.. "Keep both near white where the player judges or chooses colors."
				)
			end
		end
	end
	for _, message in recentErrors() do
		add("runtime-error", "high", "LogService", "Recent client error: " .. message)
	end
	return findings
end

local function screen(options: ReviewOptions?): ReviewReport
	local snapshot = collect(options)
	local report = Rules.analyze(snapshot)
	local extra = runtimeFindings(snapshot)
	if #extra == 0 then
		return report
	end
	local lines: { string } = {}
	for index, finding in extra do
		table.insert(report.findings, index, finding)
		table.insert(lines, ("[%s] %s: %s"):format(finding.severity, finding.rule, finding.detail))
	end
	report.text = table.concat(lines, "\n") .. "\n" .. report.text
	return report
end

export type ScreenTarget = { set: (unknown, boolean) -> () } | { open: () -> (), close: (() -> ())? }
export type ScreensOptions = { root: Instance?, settle: number? }

local function mountedSheets(): { [string]: ScreenTarget }
	local found: { [string]: ScreenTarget } = {}
	for _, item in nodesOf(playerGui(), "GetDescendants") do
		if attribute(item, "FacetSheet") == true then
			local name = text(read(item, "Name")) or "Sheet"
			while found[name] ~= nil do
				name ..= "+"
			end
			local node = item :: Instance
			local target: { open: () -> (), close: (() -> ())? } = {
				open = function(): ()
					node:SetAttribute("FacetPresent", nil)
					node:SetAttribute("FacetPresent", true)
				end,
				close = function(): ()
					node:SetAttribute("FacetPresent", false)
				end,
			}
			found[name] = target
		end
	end
	return found
end

local function screens(given: { [string]: ScreenTarget }?, options: ScreensOptions?): string
	local wait = assert(task and task.wait, "Facet review.screens runs in Play, where task.wait is available")
	local targets = given or mountedSheets()
	if next(targets) == nil then
		return "No screens: pass { Name = presentedCell }, or mount Sheets so review.screens can find them."
	end
	local settle = if options and options.settle then options.settle else 0.25
	local reviewOptions: ReviewOptions? = if options then { root = options.root } else nil
	local names: { string } = {}
	for name in targets do
		table.insert(names, name)
	end
	table.sort(names)
	local out: { string } = {}
	local reported: { [string]: boolean } = {}
	for _, name in names do
		local target = (targets[name] :: unknown) :: {
			set: ((unknown, boolean) -> ())?,
			open: (() -> ())?,
			close: (() -> ())?,
		}
		local function toggle(open: boolean)
			if target.set then
				target.set(target, open)
			elseif open then
				assert(target.open, "a screen target needs a writable cell or an open function")()
			elseif target.close then
				target.close()
			end
		end
		local opened, failure = pcall(toggle, true)
		wait(settle)
		local lines = { ("== %s"):format(name) }
		if not opened then
			table.insert(lines, "[high] open-failed: " .. tostring(failure))
		end
		local reviewed, report = pcall(screen, reviewOptions)
		if reviewed then
			local shown = 0
			for _, finding in report.findings do
				local key = finding.rule .. finding.detail
				if reported[key] then
					continue
				end
				if finding.severity ~= "low" and shown < 5 then
					reported[key] = true
					shown += 1
					local detail = string.sub((string.gsub(finding.detail, "%s+", " ")), 1, 200)
					table.insert(lines, ("[%s] %s: %s"):format(finding.severity, finding.rule, detail))
				end
			end
			if shown == 0 then
				table.insert(lines, "no high or medium findings")
			end
		else
			table.insert(lines, "[high] review-failed: " .. tostring(report))
		end
		pcall(toggle, false)
		wait(settle / 2)
		table.insert(out, table.concat(lines, "\n"))
	end
	return table.concat(out, "\n")
end

return table.freeze({
	analyze = Rules.analyze,
	collect = collect,
	paintRect = paintRect,
	screen = screen,
	screens = screens,
	fixes = Rules.fixes,
})
