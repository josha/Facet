--!strict
local Common = require("./common")
local Strokes = require("./icons_strokes")
local Set = require("./icons_set")
type Image = Strokes.Image

local Image = Strokes.Image
local Resample = Strokes.Resample
local SIZE = Strokes.SIZE
local DIRECTORY = Strokes.DIRECTORY
local ICONS = Set.ICONS

local function contactSheet(built: { [string]: Image }): Image
	local rungs = { 16, 20, 24, 48 }
	local pad = 12
	local tallest = 48
	local cellHeight = tallest + pad
	local names: { string } = {}
	for name in built do
		table.insert(names, name)
	end
	table.sort(names)
	local width = pad
	for _, rung in rungs do
		width += rung + pad
	end
	local sheet = Image.new(width, cellHeight * #names + pad, 4, { 96, 100, 108, 255 })
	for row, name in names do
		local x = pad
		local y = (row - 1) * cellHeight + pad
		for _, rung in rungs do
			Image.alphaComposite(
				sheet,
				Resample.resize(built[name], rung, rung, "lanczos"),
				x,
				y + (tallest - rung) // 2
			)
			x += rung + pad
		end
	end
	return sheet
end

local Icons = {}

Icons.name = "icons"
Icons.summary = "Facet standard icon set"

function Icons.generate(): { Common.Output }
	local outputs: { Common.Output } = {}
	local built: { [string]: Image } = {}
	for _, icon in ICONS do
		local image = Resample.resize(icon.draw(), SIZE, SIZE, "lanczos")
		built[icon.name] = image
		table.insert(outputs, { path = `{DIRECTORY}/{icon.name}.png`, image = image })
	end
	table.insert(outputs, { path = `{DIRECTORY}/source/preview/contact-sheet.png`, image = contactSheet(built) })
	return outputs
end

return Icons :: Common.Target
