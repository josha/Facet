--!strict

export type Raster = { width: number, height: number, channels: number, data: buffer }

export type Huffman = { lookup: { [number]: number }, lengths: { [number]: number } }

export type Component = {
	id: number,
	h: number,
	v: number,
	quant: number,
	dc: number,
	ac: number,
	predictor: number,
	blocksWide: number,
	blocksHigh: number,
	plane: buffer,
	stride: number,
}

local ZIGZAG = {
	0,
	1,
	8,
	16,
	9,
	2,
	3,
	10,
	17,
	24,
	32,
	25,
	18,
	11,
	4,
	5,
	12,
	19,
	26,
	33,
	40,
	48,
	41,
	34,
	27,
	20,
	13,
	6,
	7,
	14,
	21,
	28,
	35,
	42,
	49,
	56,
	57,
	50,
	43,
	36,
	29,
	22,
	15,
	23,
	30,
	37,
	44,
	51,
	58,
	59,
	52,
	45,
	38,
	31,
	39,
	46,
	53,
	60,
	61,
	54,
	47,
	55,
	62,
	63,
}

local COSINES = buffer.create(64 * 8)
for x = 0, 7 do
	for u = 0, 7 do
		local scale = if u == 0 then math.sqrt(0.5) else 1
		buffer.writef64(COSINES, (x * 8 + u) * 8, scale * math.cos((2 * x + 1) * u * math.pi / 16) / 2)
	end
end

local function fail(message: string): never
	error("jpeg: " .. message, 0)
end

local function u16(data: buffer, offset: number): number
	return buffer.readu8(data, offset) * 256 + buffer.readu8(data, offset + 1)
end

local function huffman(counts: { number }, symbols: { number }): Huffman
	local lookup: { [number]: number } = {}
	local lengths: { [number]: number } = {}
	local code = 0
	local index = 1
	for length = 1, 16 do
		for _ = 1, counts[length] do
			local key = bit32.bor(bit32.lshift(1, length), code)
			lookup[key] = symbols[index]
			lengths[length] = 1
			index += 1
			code += 1
		end
		code *= 2
	end
	return { lookup = lookup, lengths = lengths }
end

return { COSINES = COSINES, ZIGZAG = ZIGZAG, fail = fail, huffman = huffman, u16 = u16 }
