--!strict
local ambient = require("./ambient")
local Paint = require("./paint_bounds")
local Types = require("./review_types")

type ReviewElement = Types.ReviewElement
type ReviewSnapshot = Types.ReviewSnapshot
export type ReviewOptions = { root: Instance? }
export type Reader = {
	read: (object: unknown, key: string) -> unknown,
	call: (object: unknown, method: string, ...unknown) -> (boolean, unknown),
	isA: (object: unknown, class: string) -> boolean,
	styled: (object: unknown, key: string) -> unknown,
	number: (value: unknown, fallback: number) -> number,
	color: (value: unknown) -> Types.ReviewColor,
	vector: (value: unknown) -> (number, number),
	nodesOf: (object: unknown, method: string) -> { unknown },
	text: (value: unknown) -> string?,
	visibleStroke: (child: unknown) -> (number, string?),
	outsetOf: (child: unknown) -> Types.ReviewOutset?,
	tagEnding: (object: unknown, prefix: string) -> string?,
	tagged: (object: unknown, tag: string) -> boolean,
	attribute: (object: unknown, name: string) -> unknown,
	fullName: (object: unknown, fallback: string) -> string,
	service: (game: unknown, name: string) -> unknown,
	playerGui: () -> unknown,
}

local ROLE_PREFIX = "facet-type-"
local ENGINE_GUIS: { [string]: boolean } = { TouchGui = true, Freecam = true, BubbleChat = true, Chat = true }

type PaintJob = {
	element: ReviewElement,
	node: unknown,
	rect: Types.ReviewRect,
	quarter: number,
	mode: string,
	slice: Paint.Slice,
}
type PaintCrop = { key: string, offset: unknown, extent: unknown, width: number, height: number }
type PaintSource = { content: unknown, crops: { PaintCrop } }

local PAINT_READERS = 8
local measured: { [string]: Paint.Box | false } = {}

return function(reader: Reader)
	local read, call, isA, styled, number, color =
		reader.read, reader.call, reader.isA, reader.styled, reader.number, reader.color
	local vector, nodesOf, text, visibleStroke, outsetOf, tagEnding =
		reader.vector, reader.nodesOf, reader.text, reader.visibleStroke, reader.outsetOf, reader.tagEnding
	local tagged, attribute, fullName, service, playerGui =
		reader.tagged, reader.attribute, reader.fullName, reader.service, reader.playerGui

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
				local unturned: Types.ReviewRect = { x = x, y = y, width = w, height = h }
				local lettered = isA(child, "TextLabel") or isA(child, "TextButton") or isA(child, "TextBox")
				local turned = turn > 89
					and not lettered
					and math.abs(number(read(child, "Rotation"), 0) % 180 - spin) < 1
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
					local ink: Types.ReviewRect? = nil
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
			local moved: { [Types.ReviewRect]: boolean } = {}
			local function shift(rect: Types.ReviewRect?)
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

	return collect, paintRect
end
