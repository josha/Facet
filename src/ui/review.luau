--!strict
local ambient = require("./ambient")
local Paint = require("./paint_bounds")
local Rules = require("./review_rules")

export type ReviewReport = Rules.ReviewReport
export type ReviewSnapshot = Rules.ReviewSnapshot
export type ReviewElement = Rules.ReviewElement
export type ReviewFinding = Rules.ReviewFinding
export type ReviewOptions = { root: Instance? }

type Object = { [string]: unknown }

local ROLE_PREFIX = "facet-type-"
local ENGINE_GUIS: { [string]: boolean } = { TouchGui = true, Freecam = true, BubbleChat = true, Chat = true }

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

type PaintJob = {
	element: ReviewElement,
	node: unknown,
	rect: Rules.ReviewRect,
	quarter: number,
	mode: string,
	slice: Paint.Slice,
}
type PaintCrop = { key: string, offset: unknown, extent: unknown, width: number, height: number }
type PaintSource = { content: unknown, crops: { PaintCrop } }

local PAINT_READERS = 8
local measured: { [string]: Paint.Box | false } = {}

local function declaredPaint(node: unknown): Paint.Box?
	local rect, size = attribute(node, "FacetPaintRect"), attribute(node, "FacetSourceSize")
	if rect == nil or size == nil then
		return nil
	end
	local x0, y0 = vector(read(rect, "Min"))
	local x1, y1 = vector(read(rect, "Max"))
	local width, height = vector(size)
	if width <= 0 or height <= 0 then
		return nil
	end
	return { x0 = x0, y0 = y0, x1 = x1, y1 = y1, width = width, height = height }
end

local function paintCrop(node: unknown): PaintCrop?
	local image = text(read(node, "Image"))
	if image == nil or image == "" then
		return nil
	end
	local offset, extent = read(node, "ImageRectOffset"), read(node, "ImageRectSize")
	local x, y = vector(offset)
	local width, height = vector(extent)
	if (width <= 0 or height <= 0) and (x ~= 0 or y ~= 0) then
		return nil
	end
	return {
		key = ("%s|%g,%g,%g,%g"):format(image, x, y, width, height),
		offset = offset,
		extent = extent,
		width = width,
		height = height,
	}
end

local function readPaint(assets: unknown, source: PaintSource)
	local loaded, image = call(assets, "CreateEditableImageAsync", source.content)
	if loaded and image ~= nil then
		local size = read(image, "Size")
		local fullWidth, fullHeight = vector(size)
		for _, crop in source.crops do
			local whole = crop.width <= 0 or crop.height <= 0
			local width = if whole then fullWidth else crop.width
			local height = if whole then fullHeight else crop.height
			local got, pixels = call(image, "ReadPixelsBuffer", crop.offset, if whole then size else crop.extent)
			if got and type(pixels) == "buffer" and width > 0 and buffer.len(pixels) >= width * height * 4 then
				measured[crop.key] = Paint.measure(pixels, width, height)
			end
		end
		call(image, "Destroy")
	end
	for _, crop in source.crops do
		if measured[crop.key] == nil then
			measured[crop.key] = false
		end
	end
end

local function measurePaint(game: unknown, jobs: { PaintJob }): { [PaintJob]: string }
	local keys: { [PaintJob]: string } = {}
	local sources: { [string]: PaintSource } = {}
	local order: { PaintSource } = {}
	for _, job in jobs do
		local crop = paintCrop(job.node)
		if crop == nil then
			continue
		end
		keys[job] = crop.key
		if measured[crop.key] ~= nil then
			continue
		end
		local image = text(read(job.node, "Image")) or ""
		local source = sources[image]
		if source == nil then
			source = { content = read(job.node, "ImageContent"), crops = {} }
			sources[image] = source
			table.insert(order, source)
		end
		local queued = false
		for _, other in source.crops do
			queued = queued or other.key == crop.key
		end
		if not queued then
			table.insert(source.crops, crop)
		end
	end
	if #order == 0 then
		return keys
	end
	local known, inStudio = call(service(game, "RunService"), "IsStudio")
	local assets = service(game, "AssetService")
	if not known or inStudio ~= true or assets == nil or not coroutine.isyieldable() then
		return keys
	end
	local scheduler = if task then task else nil
	if scheduler == nil then
		for _, source in order do
			readPaint(assets, source)
		end
		return keys
	end
	local nextSource, working = 1, 0
	local function work()
		while nextSource <= #order do
			local source = order[nextSource]
			nextSource += 1
			pcall(readPaint, assets, source)
		end
		working -= 1
	end
	for _ = 1, math.min(PAINT_READERS, #order) do
		working += 1
		scheduler.spawn(work)
	end
	while working > 0 do
		scheduler.wait()
	end
	return keys
end

local function paint(game: unknown, jobs: { PaintJob })
	local undeclared: { PaintJob } = {}
	local boxes: { [PaintJob]: Paint.Box } = {}
	for _, job in jobs do
		local box = declaredPaint(job.node)
		if box ~= nil then
			boxes[job] = box
		else
			table.insert(undeclared, job)
		end
	end
	for job, key in measurePaint(game, undeclared) do
		local box = measured[key]
		if box then
			boxes[job] = box
		end
	end
	for job, box in boxes do
		job.element.paint = Paint.place(job.rect, box, job.mode, job.slice, job.quarter)
	end
end

local function roots(root: Instance?): { unknown }
	if root ~= nil then
		return { root }
	end
	local gui = playerGui()
	assert(gui ~= nil, "Facet review: there is no PlayerGui here. Run it on the client, or pass a root.")
	return { gui }
end

local function paintRect(image: string): Paint.Box?
	local game = ambient()
	local known, inStudio = call(service(game, "RunService"), "IsStudio")
	local assets = service(game, "AssetService")
	local made, content, origin = pcall(function(): (unknown, unknown)
		return Content.fromUri(image), Vector2.zero
	end)
	if not known or inStudio ~= true or assets == nil or not made then
		return nil
	end
	local loaded, editable = call(assets, "CreateEditableImageAsync", content)
	if not loaded or editable == nil then
		return nil
	end
	local size = read(editable, "Size")
	local width, height = vector(size)
	local got, pixels = call(editable, "ReadPixelsBuffer", origin, size)
	call(editable, "Destroy")
	if not got or type(pixels) ~= "buffer" or width <= 0 or buffer.len(pixels) < width * height * 4 then
		return nil
	end
	return Paint.measure(pixels, width, height)
end

local function collect(options: ReviewOptions?): ReviewSnapshot
	local given: ReviewOptions = options or {}
	local game: unknown = nil
	if given.root ~= nil then
		local found, model = call(given.root, "FindFirstAncestorWhichIsA", "DataModel")
		game = if found then model else nil
	else
		game = ambient()
	end
	local width, height = vector(read(read(service(game, "Workspace"), "CurrentCamera"), "ViewportSize"))
	local elements: { ReviewElement } = {}
	local indexOf: { [unknown]: number } = {}
	local paintJobs: { PaintJob } = {}
	local visit: (unknown, number?, boolean, number) -> ()
	local function visitChild(child: unknown, parent: number?, shown: boolean, scale: number)
		local nextParent, nextShown, nextScale = parent, shown, scale
		if isA(child, "LayerCollector") then
			local name = text(read(child, "Name"))
			if not isA(child, "ScreenGui") or (name ~= nil and ENGINE_GUIS[name]) then
				return
			end
			nextShown = shown and read(child, "Enabled") ~= false
		elseif isA(child, "GuiObject") then
			local found, uiScale = call(child, "FindFirstChildOfClass", "UIScale")
			if found and uiScale ~= nil then
				nextScale = scale * number(read(uiScale, "Scale"), 1)
			end
			local x, y = vector(read(child, "AbsolutePosition"))
			local w, h = vector(read(child, "AbsoluteSize"))
			local visible = shown and read(child, "Visible") ~= false
			local rotation = number(read(child, "AbsoluteRotation"), 0)
			local spin = rotation % 180
			local turn = math.min(spin, 180 - spin)
			local unturned: Rules.ReviewRect = { x = x, y = y, width = w, height = h }
			local lettered = isA(child, "TextLabel") or isA(child, "TextButton") or isA(child, "TextBox")
			local turned = turn > 89 and not lettered and math.abs(number(read(child, "Rotation"), 0) % 180 - spin) < 1
			if turned then
				x, y, w, h, turn = x + (w - h) / 2, y + (h - w) / 2, h, w, 0
			end
			local glyph = tagged(child, "facet-icon-glyph")
			local element: ReviewElement = {
				index = #elements + 1,
				parent = parent,
				class = text(read(child, "ClassName")) or "GuiObject",
				path = fullName(child, "?"),
				rect = { x = x, y = y, width = w, height = h },
				visible = visible,
				interactive = isA(child, "GuiButton") or isA(child, "TextBox"),
				outset = if isA(child, "GuiButton") then outsetOf(child) else nil,
				outlined = if isA(child, "Frame")
						and math.clamp(number(styled(child, "BackgroundTransparency"), 1), 0, 1) >= 0.4
					then visibleStroke(child) > 0 or nil
					else nil,
				sink = if isA(child, "GuiButton") then nil else read(child, "Active") == true,
				layer = (function(): string?
					local found, gui = call(child, "FindFirstAncestorWhichIsA", "LayerCollector")
					local named, path = call(if found then gui else nil, "GetFullName")
					return if named and type(path) == "string" then path else nil
				end)(),
				z = number(read(child, "ZIndex"), 1),
				turn = if turn > 0.5 then turn else nil,
				fan = (function(): boolean
					local found, layout = call(child, "FindFirstChildWhichIsA", "UIListLayout")
					if not found or layout == nil then
						return false
					end
					local padding = read(layout, "Padding")
					return number(read(padding, "Offset"), 0) < 0 or number(read(padding, "Scale"), 0) < 0
				end)(),
				clips = read(child, "ClipsDescendants") == true
					or isA(child, "ScrollingFrame")
					or isA(child, "CanvasGroup"),
				fill = color(styled(child, "BackgroundColor3")),
				fillTransparency = math.clamp(number(styled(child, "BackgroundTransparency"), 1), 0, 1),
				image = isA(child, "ViewportFrame")
					or (glyph and (text(read(child, "Text")) or "") ~= "" and number(
						styled(child, "TextTransparency"),
						0
					) < 0.9)
					or (
						(isA(child, "ImageLabel") or isA(child, "ImageButton"))
						and (text(read(child, "Image")) or "") ~= ""
						and number(styled(child, "ImageTransparency"), 0) < 0.9
					),
			}
			local pictured = (isA(child, "ImageLabel") or isA(child, "ImageButton")) and element.image
			if pictured then
				if tagged(read(child, "Parent"), "facet-art-ground") then
					element.ground = true
				end
				local owner = if tagged(child, "facet-skin-art") then read(child, "Parent") else nil
				for _ = 1, 6 do
					if owner == nil then
						break
					end
					if tagged(owner, "facet-skinned") then
						element.parent = indexOf[owner] or element.parent
						break
					end
					owner = read(owner, "Parent")
				end
			end
			local quarter = math.floor(rotation / 90 + 0.5)
			local inherited = (rotation - number(read(child, "Rotation"), 0)) % 360
			local upright = quarter % 2 == 0 and math.abs(rotation - quarter * 90) <= 10
			if
				pictured
				and visible
				and w > 0
				and h > 0
				and (upright or turned)
				and (inherited < 1 or inherited > 359)
			then
				local center = read(child, "SliceCenter")
				local sliceX0, sliceY0 = vector(read(center, "Min"))
				local sliceX1, sliceY1 = vector(read(center, "Max"))
				table.insert(paintJobs, {
					element = element,
					node = child,
					rect = unturned,
					quarter = quarter,
					mode = text(read(read(child, "ScaleType"), "Name")) or "Stretch",
					slice = {
						x0 = sliceX0,
						y0 = sliceY0,
						x1 = sliceX1,
						y1 = sliceY1,
						scale = number(read(child, "SliceScale"), 1),
					},
				})
			end
			if attribute(child, "FacetUnfit") == true then
				local found, details = call(child, "FindFirstChild", "FacetUnfitDetails")
				local message = if found then text(read(details, "Value")) else nil
				element.unfit = message or "composition does not fit"
				element.gapOnly = attribute(child, "FacetUnfitGapOnly") == true
			end
			local holds, hidden = call(child, "FindFirstChild", "FacetHiddenDetails")
			local missing = if holds and hidden ~= nil then text(read(hidden, "Value")) else nil
			if missing ~= nil and missing ~= "" then
				element.hidden = missing
			end
			if attribute(child, "FacetTopStacked") == true then
				element.stacked = true
			end
			if type(attribute(child, "FacetForm")) == "number" then
				element.region = true
			end
			local reveal = attribute(child, "FacetReveal")
			if type(reveal) == "string" and reveal ~= "" then
				element.reveal = reveal
			end
			if not glyph and lettered then
				local face = styled(child, "FontFace")
				local weight = number(read(read(face, "Weight"), "Value"), 400)
				local size = number(styled(child, "TextSize"), 14)
				if styled(child, "TextScaled") == true then
					local _, boundsHeight = vector(read(child, "TextBounds"))
					size = if boundsHeight > 0 then boundsHeight / nextScale else size
				end
				local inkWidth, inkHeight = vector(read(child, "TextBounds"))
				local alignX = text(read(read(child, "TextXAlignment"), "Name"))
				local alignY = text(read(read(child, "TextYAlignment"), "Name"))
				local ink: Rules.ReviewRect? = nil
				if inkWidth > 0 and inkHeight > 0 then
					ink = {
						x = if alignX == "Left"
							then x
							elseif alignX == "Right" then x + w - inkWidth
							else x + (w - inkWidth) / 2,
						y = if alignY == "Top"
							then y
							elseif alignY == "Bottom" then y + h - inkHeight
							else y + (h - inkHeight) / 2,
						width = inkWidth,
						height = inkHeight,
					}
				end
				element.text = {
					ink = ink,
					native = not isA(child, "TextBox") and tagEnding(child, "facet-") == nil,
					cut = not isA(child, "TextBox") and read(child, "TextFits") == false and text(
						read(styled(child, "TextTruncate"), "Name")
					) ~= "None" and not tagged(child, "facet-text-disclosed"),
					content = text(read(child, "Text")) or "",
					size = math.floor(size * nextScale + 0.5),
					bold = weight >= 600,
					font = text(read(face, "Family")),
					role = tagEnding(child, ROLE_PREFIX),
					color = color(styled(child, "TextColor3")),
					transparency = math.clamp(number(styled(child, "TextTransparency"), 0), 0, 1),
				}
			end
			table.insert(elements, element)
			indexOf[child] = element.index
			nextParent, nextShown = element.index, visible
			if tagged(child, "facet-art-ground") then
				local found, folder = call(child, "FindFirstAncestorWhichIsA", "Folder")
				nextParent = (if found then indexOf[read(folder, "Parent")] else nil) or nextParent
			end
		end
		visit(child, nextParent, nextShown, nextScale)
	end
	visit = function(object: unknown, parent: number?, shown: boolean, scale: number)
		for _, child in nodesOf(object, "GetChildren") do
			visitChild(child, parent, shown, scale)
		end
	end
	for _, root in roots(given.root) do
		if isA(root, "GuiObject") or isA(root, "LayerCollector") then
			visitChild(root, nil, true, 1)
		else
			visit(root, nil, true, 1)
		end
	end
	paint(game, paintJobs)
	local guiService = service(game, "GuiService")
	local hasGlass, glass = call(guiService, "GetInsetArea", read(read(Enum, "ScreenInsets"), "None"))
	local dx, dy = 0, 0
	local low, high = read(glass, "Min"), read(glass, "Max")
	if hasGlass and low ~= nil and high ~= nil then
		local x0, y0 = vector(low)
		local x1, y1 = vector(high)
		if x1 > x0 and y1 > y0 then
			dx, dy = -x0, -y0
			width, height = x1 - x0, y1 - y0
		end
	else
		local hasInset, inset = call(guiService, "GetGuiInset")
		dx, dy = vector(if hasInset then inset else nil)
	end
	if dx ~= 0 or dy ~= 0 then
		local moved: { [Rules.ReviewRect]: boolean } = {}
		local function shift(rect: Rules.ReviewRect?)
			if rect ~= nil and not moved[rect] then
				moved[rect] = true
				rect.x += dx
				rect.y += dy
			end
		end
		for _, element in elements do
			shift(element.rect)
			shift(element.paint)
			shift(if element.text then element.text.ink else nil)
		end
	end
	if width <= 0 or height <= 0 then
		for _, element in elements do
			width = math.max(width, element.rect.x + element.rect.width)
			height = math.max(height, element.rect.y + element.rect.height)
		end
	end
	local touch = read(service(game, "UserInputService"), "TouchEnabled") == true
	return { width = width, height = height, elements = elements, touch = touch }
end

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
