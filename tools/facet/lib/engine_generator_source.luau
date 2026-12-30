--!strict
local Generator = {}

export type Record = {
	parent: string?,
	keys: { string },
	types: { [string]: string },
}

export type Schema = { [string]: { writable: { string } } }

local function words(text: string): { string }
	local list: { string } = {}
	for word in string.gmatch(text, "[^%s]+") do
		table.insert(list, word)
	end
	return list
end

local function sortedUnique(list: { string }): { string }
	local seen: { [string]: boolean } = {}
	local unique: { string } = {}
	for _, item in list do
		if not seen[item] then
			seen[item] = true
			table.insert(unique, item)
		end
	end
	table.sort(unique)
	return unique
end

Generator.CLASSES = sortedUnique(
	words(
		"BindableFunction ClickDetector DragDetector GetTextBoundsParams HapticEffect Highlight Part PointLight StringValue StyleLink WedgePart Weld Model Sound Camera CanvasGroup Folder Frame GuiObject GuiButton ImageButton ImageLabel InputAction InputBinding InputContext Path2D ScrollingFrame ScreenGui BillboardGui SurfaceGui StyleRule StyleSheet TextBox TextButton TextLabel UIAspectRatioConstraint UICorner UIDragDetector UIFlexItem UIGradient UIGridLayout UIListLayout UIPadding UIPageLayout UIScale UIShadow UISizeConstraint UIStroke UITextSizeConstraint ViewportFrame WorldModel"
	)
)

Generator.DATATYPES = words(
	"UDim UDim2 Vector2 Vector3 Color3 CFrame RaycastParams Enum Font Rect ColorSequence ColorSequenceKeypoint NumberSequence NumberSequenceKeypoint NumberRange Path2DControlPoint FloatCurveKey TweenInfo"
)

Generator.OBSERVED = words(
	"AnchorPoint AbsoluteContentSize BackgroundColor3 BackgroundTransparency BorderColor3 BorderSizePixel CornerRadius AbsolutePosition AbsoluteSize AbsoluteWindowSize CanvasPosition CurrentPage DisplayImage DisplayName Enabled FontFace GamepadEnabled GamepadCursorEnabled GuiState Interactable KeyCode KeyboardEnabled MouseEnabled Parent Position PreferredBinding PreferredInput PreferredTextSize PreferredTransparency PrimaryModifier ReducedMotionEnabled SecondaryModifier SelectedObject Size Text ContentText TextBounds TextFits TextSize TextColor3 TextTransparency TextStrokeColor3 TextStrokeTransparency TextXAlignment TextYAlignment TextWrapped RichText TextScaled TextTruncate LineHeight TouchEnabled Visible OnScreenKeyboardVisible OnScreenKeyboardSize AbsoluteCanvasSize Scale CursorPosition TopbarInset ViewportDisplaySize ViewportSize AutomaticSize PaddingTop PaddingBottom ZIndex"
)

Generator.OBSERVED_CLASSES = words(
	"Camera GamepadService UICorner GuiBase2d GuiObject GuiService UserInputService LayerCollector Instance InputAction InputBinding InputContext TextLabel TextBox TextButton ScrollingFrame UIGridStyleLayout UIPageLayout UIScale UIPadding"
)

local SHARED: { [string]: boolean } = { string = true, boolean = true, number = true }

Generator.SCHEMA = "tools/typecheck/engine_members.json"
Generator.OUTPUT = "src/ui/engine_types.luau"

local function set(list: { string }): { [string]: boolean }
	local result: { [string]: boolean } = {}
	for _, item in list do
		result[item] = true
	end
	return result
end

local function lines(text: string): { string }
	local normalized = string.gsub(text, "\r\n", "\n")
	return string.split(normalized, "\n")
end

local function declaration(line: string): (string?, string?)
	local name, parent = string.match(line, "^declare extern type ([%w_]+) extends ([%w_]+) with$")
	if name ~= nil then
		return name, parent
	end
	return string.match(line, "^declare extern type ([%w_]+) with$"), nil
end

function Generator.records(source: string): { [string]: Record }
	local entries: { [string]: Record } = {}
	local list = lines(source)
	local index = 1
	while index <= #list do
		local name, parent = declaration(list[index])
		if name == nil then
			index += 1
			continue
		end
		local finish = nil
		for candidate = index + 1, #list do
			if list[candidate] == "end" then
				finish = candidate
				break
			end
		end
		if finish == nil then
			break
		end
		local record: Record = { parent = parent, keys = {}, types = {} }
		for position = index + 1, finish - 1 do
			local key, native = string.match(list[position], "^\t([%a_][%w_]*): (.+)$")
			if key ~= nil and native ~= nil then
				if record.types[key] == nil then
					table.insert(record.keys, key)
				end
				record.types[key] = native
			end
		end
		entries[name] = record
		index = finish + 1
	end
	return entries
end

local function mapWords(text: string, transform: (string) -> string): string
	local mapped = string.gsub(text, "[%w_]+", transform)
	return mapped
end

local function enumWord(word: string): string
	if string.sub(word, 1, 4) == "Enum" and word ~= "EnumItem" and string.match(string.sub(word, 5, 5), "^%u$") then
		return "Enum." .. string.sub(word, 5)
	end
	return word
end

local function anyWord(word: string): string
	return if word == "any" then "unknown" else word
end

function Generator.nativeType(value: string): string
	local enums = mapWords(value, enumWord)
	local content = mapWords(enums, function(word: string): string
		return if word == "ContentId" then "string" else word
	end)
	return mapWords(content, anyWord)
end

local function capitalized(native: string): string
	local spaced = string.gsub(native, "%?", " Optional ")
	local parts: { string } = { "Value" }
	for part in string.gmatch(spaced, "[%w]+") do
		table.insert(parts, string.upper(string.sub(part, 1, 1)) .. string.sub(part, 2))
	end
	return table.concat(parts)
end

return {
	CLASSES = Generator.CLASSES,
	DATATYPES = Generator.DATATYPES,
	OBSERVED = Generator.OBSERVED,
	OBSERVED_CLASSES = Generator.OBSERVED_CLASSES,
	OUTPUT = Generator.OUTPUT,
	SCHEMA = Generator.SCHEMA,
	SHARED = SHARED,
	anyWord = anyWord,
	capitalized = capitalized,
	enumWord = enumWord,
	lines = lines,
	mapWords = mapWords,
	nativeType = Generator.nativeType,
	records = Generator.records,
	set = set,
}
