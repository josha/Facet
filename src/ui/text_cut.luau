--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")

local ELLIPSIS = "\u{2026}"

local function middle(label: TextLabel, text: string, width: number): string
	local function fits(candidate: string): boolean
		label.Text = candidate
		return label.TextBounds.X <= width
	end
	if text == "" or width <= 0 or fits(text) then
		return text
	end
	local offsets: { number } = {}
	for position, _ in utf8.codes(text) do
		table.insert(offsets, position)
	end
	local total = #offsets
	local function form(keep: number): string
		if keep <= 0 then
			return ELLIPSIS
		end
		local head = math.ceil(keep / 2)
		local tail = keep - head
		local headEnd = if offsets[head + 1] ~= nil then offsets[head + 1] - 1 else #text
		return string.sub(text, 1, headEnd)
			.. ELLIPSIS
			.. (if tail > 0 then string.sub(text, offsets[total - tail + 1]) else "")
	end
	local low, high, best = 0, total - 1, 0
	while low <= high do
		local keep = (low + high) // 2
		if fits(form(keep)) then
			best = keep
			low = keep + 1
		else
			high = keep - 1
		end
	end
	return form(best)
end

return function(ctx: Types.Context, label: TextLabel, words: (ComposeTypes.Use) -> string)
	local Compose, runtime, D = ctx.Compose, ctx.runtime, ctx.types.UDim
	local measured = ctx.layoutSize(label)
	local insets = Compose.cell({ left = D.new(0, 0), right = D.new(0, 0) })
	local sideConnections: { RBXScriptConnection } = {}
	local function paddingChanged()
		for _, connection in sideConnections do
			connection:Disconnect()
		end
		table.clear(sideConnections)
		local inset = label:FindFirstChildWhichIsA("UIPadding")
		local function refresh()
			insets:set(
				if inset
					then { left = inset.PaddingLeft, right = inset.PaddingRight }
					else { left = D.new(0, 0), right = D.new(0, 0) }
			)
		end
		if inset then
			table.insert(sideConnections, inset:GetPropertyChangedSignal("PaddingLeft"):Connect(refresh))
			table.insert(sideConnections, inset:GetPropertyChangedSignal("PaddingRight"):Connect(refresh))
		end
		refresh()
	end
	runtime.connect(label, "ChildAdded", paddingChanged)
	runtime.connect(label, "ChildRemoved", paddingChanged)
	Compose.cleanup(function()
		for _, connection in sideConnections do
			connection:Disconnect()
		end
	end)
	paddingChanged()
	local width = Compose.formula(function(use: ComposeTypes.Use): number
		local box = use(measured).X
		local inset = use(insets)
		return math.max(
			0,
			box - inset.left.Scale * box - inset.left.Offset - inset.right.Scale * box - inset.right.Offset
		)
	end)
	local textSize = ctx.observe.TextSize(label)
	local face = ctx.observe.FontFace(label)
	local styledSize = ctx.observeStyled.TextSize(label)
	local styledFace = ctx.observeStyled.FontFace(label)
	Compose.watch(function(use: ComposeTypes.Use)
		local value = words(use)
		use(textSize)
		use(face)
		use(styledSize)
		use(styledFace)
		label.Text = middle(label, value, use(width))
	end)
end
