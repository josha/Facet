--!strict

export type Options = { chain: number?, nice: number?, stored: boolean? }

local CRC_TABLE = buffer.create(1024)
for value = 0, 255 do
	local crc = value
	for _ = 1, 8 do
		if bit32.band(crc, 1) ~= 0 then
			crc = bit32.bxor(0xEDB88320, bit32.rshift(crc, 1))
		else
			crc = bit32.rshift(crc, 1)
		end
	end
	buffer.writeu32(CRC_TABLE, value * 4, crc)
end

local function crc32(data: buffer, offset: number?, length: number?, previous: number?): number
	local start = offset or 0
	local stop = start + (length or (buffer.len(data) - start)) - 1
	local crc = bit32.bnot(previous or 0)
	for index = start, stop do
		local slot = bit32.band(bit32.bxor(crc, buffer.readu8(data, index)), 0xFF)
		crc = bit32.bxor(buffer.readu32(CRC_TABLE, slot * 4), bit32.rshift(crc, 8))
	end
	return bit32.bnot(crc)
end

local function adler32(data: buffer, offset: number?, length: number?, previous: number?): number
	local start = offset or 0
	local remaining = length or (buffer.len(data) - start)
	local seed = previous or 1
	local a = seed % 65536
	local b = seed // 65536
	local index = start
	while remaining > 0 do
		local chunk = math.min(remaining, 5552)
		for position = index, index + chunk - 1 do
			a += buffer.readu8(data, position)
			b += a
		end
		a %= 65521
		b %= 65521
		index += chunk
		remaining -= chunk
	end
	return b * 65536 + a
end

local LENGTH_BASE = {
	3,
	4,
	5,
	6,
	7,
	8,
	9,
	10,
	11,
	13,
	15,
	17,
	19,
	23,
	27,
	31,
	35,
	43,
	51,
	59,
	67,
	83,
	99,
	115,
	131,
	163,
	195,
	227,
	258,
}
local LENGTH_EXTRA = { 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0 }
local DISTANCE_BASE = {
	1,
	2,
	3,
	4,
	5,
	7,
	9,
	13,
	17,
	25,
	33,
	49,
	65,
	97,
	129,
	193,
	257,
	385,
	513,
	769,
	1025,
	1537,
	2049,
	3073,
	4097,
	6145,
	8193,
	12289,
	16385,
	24577,
}
local DISTANCE_EXTRA =
	{ 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13 }
local CODE_LENGTH_ORDER = { 16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15 }

local LENGTH_CODE = buffer.create(259)
for code = 1, 29 do
	local base = LENGTH_BASE[code]
	local span = if code == 29 then 1 else 2 ^ LENGTH_EXTRA[code]
	for length = base, math.min(258, base + span - 1) do
		buffer.writeu8(LENGTH_CODE, length, code - 1)
	end
end
buffer.writeu8(LENGTH_CODE, 258, 28)

local DISTANCE_CODE = buffer.create(32769)
for code = 1, 30 do
	local base = DISTANCE_BASE[code]
	for distance = base, math.min(32768, base + 2 ^ DISTANCE_EXTRA[code] - 1) do
		buffer.writeu8(DISTANCE_CODE, distance, code - 1)
	end
end

type Table = { entries: buffer, bits: number, mask: number }

local function reverseBits(code: number, length: number): number
	local reversed = 0
	for _ = 1, length do
		reversed = reversed * 2 + bit32.band(code, 1)
		code = bit32.rshift(code, 1)
	end
	return reversed
end

local function buildTable(lengths: { number }, first: number, count: number): Table
	local counts = table.create(16, 0)
	local maxBits = 0
	for index = first, first + count - 1 do
		local length = lengths[index]
		if length > 0 then
			counts[length] += 1
			if length > maxBits then
				maxBits = length
			end
		end
	end
	if maxBits == 0 then
		return { entries = buffer.create(4), bits = 0, mask = 0 }
	end
	local left = 1
	for length = 1, 15 do
		left = left * 2 - counts[length]
		if left < 0 then
			error("deflate: an over-subscribed Huffman code", 0)
		end
	end
	local nextCode = table.create(16, 0)
	local code = 0
	for length = 1, 15 do
		code = (code + (counts[length - 1] or 0)) * 2
		nextCode[length] = code
	end
	local size = 2 ^ maxBits
	local entries = buffer.create(size * 4)
	for symbol = 0, count - 1 do
		local length = lengths[first + symbol]
		if length > 0 then
			local assigned = nextCode[length]
			nextCode[length] = assigned + 1
			local step = 2 ^ length
			local value = symbol * 16 + length
			local slot = reverseBits(assigned, length)
			while slot < size do
				buffer.writeu32(entries, slot * 4, value)
				slot += step
			end
		end
	end
	return { entries = entries, bits = maxBits, mask = size - 1 }
end

local FIXED_LITERAL: Table
local FIXED_DISTANCE: Table
do
	local lengths = table.create(288, 0)
	for symbol = 0, 287 do
		lengths[symbol + 1] = if symbol < 144 then 8 elseif symbol < 256 then 9 elseif symbol < 280 then 7 else 8
	end
	FIXED_LITERAL = buildTable(lengths, 1, 288)
	FIXED_DISTANCE = buildTable(table.create(30, 5), 1, 30)
end

local function inflate(data: buffer, offset: number?, expected: number?): (buffer, number)
	local length = buffer.len(data)
	local position = offset or 0
	local bits = 0
	local count = 0
	local capacity = math.max(expected or 0, 1024)
	local out = buffer.create(capacity)
	local written = 0

	local function fill(width: number)
		while count < width and position < length do
			bits += bit32.lshift(buffer.readu8(data, position), count)
			position += 1
			count += 8
		end
	end

	local function take(width: number): number
		if count < width then
			fill(width)
			if count < width then
				error("deflate: the stream ends early", 0)
			end
		end
		local value = bit32.band(bits, 2 ^ width - 1)
		bits = bit32.rshift(bits, width)
		count -= width
		return value
	end

	local function reserve(extra: number)
		if written + extra > capacity then
			while written + extra > capacity do
				capacity *= 2
			end
			local grown = buffer.create(capacity)
			buffer.copy(grown, 0, out, 0, written)
			out = grown
		end
	end

	local function decode(huffman: Table): number
		local width = huffman.bits
		if width == 0 then
			error("deflate: an empty Huffman code is used", 0)
		end
		if count < width then
			fill(width)
		end
		local entry = buffer.readu32(huffman.entries, bit32.band(bits, huffman.mask) * 4)
		local used = bit32.band(entry, 15)
		if used == 0 then
			error("deflate: an invalid Huffman code", 0)
		elseif used > count then
			error("deflate: the stream ends early", 0)
		end
		bits = bit32.rshift(bits, used)
		count -= used
		return bit32.rshift(entry, 4)
	end

	local final = false
	while not final do
		final = take(1) == 1
		local kind = take(2)
		if kind == 0 then
			position -= count // 8
			bits = 0
			count = 0
			if position + 4 > length then
				error("deflate: the stream ends early", 0)
			end
			local size = buffer.readu16(data, position)
			if bit32.bxor(size, buffer.readu16(data, position + 2)) ~= 0xFFFF then
				error("deflate: a stored block length does not match its complement", 0)
			end
			position += 4
			if position + size > length then
				error("deflate: the stream ends early", 0)
			end
			reserve(size)
			buffer.copy(out, written, data, position, size)
			written += size
			position += size
		elseif kind == 1 or kind == 2 then
			local literalTable = FIXED_LITERAL
			local distanceTable = FIXED_DISTANCE
			if kind == 2 then
				local literalCount = take(5) + 257
				local distanceCount = take(5) + 1
				local codeCount = take(4) + 4
				if literalCount > 286 or distanceCount > 30 then
					error("deflate: too many length or distance symbols", 0)
				end
				local codeLengths = table.create(19, 0)
				for index = 1, codeCount do
					codeLengths[CODE_LENGTH_ORDER[index] + 1] = take(3)
				end
				local codeTable = buildTable(codeLengths, 1, 19)
				local total = literalCount + distanceCount
				local lengths = table.create(total, 0)
				local index = 1
				while index <= total do
					local symbol = decode(codeTable)
					if symbol < 16 then
						lengths[index] = symbol
						index += 1
					else
						local repeatValue = 0
						local repeatCount
						if symbol == 16 then
							if index == 1 then
								error("deflate: a repeat code has no previous length", 0)
							end
							repeatValue = lengths[index - 1]
							repeatCount = 3 + take(2)
						elseif symbol == 17 then
							repeatCount = 3 + take(3)
						else
							repeatCount = 11 + take(7)
						end
						if index + repeatCount - 1 > total then
							error("deflate: the code lengths overrun their count", 0)
						end
						for _ = 1, repeatCount do
							lengths[index] = repeatValue
							index += 1
						end
					end
				end
				if lengths[257] == 0 then
					error("deflate: the literal code has no end-of-block symbol", 0)
				end
				literalTable = buildTable(lengths, 1, literalCount)
				distanceTable = buildTable(lengths, literalCount + 1, distanceCount)
			end
			while true do
				local symbol = decode(literalTable)
				if symbol < 256 then
					if written >= capacity then
						reserve(1)
					end
					buffer.writeu8(out, written, symbol)
					written += 1
				elseif symbol == 256 then
					break
				else
					local code = symbol - 256
					if code > 29 then
						error("deflate: an invalid length symbol", 0)
					end
					local extra = LENGTH_EXTRA[code]
					local size = LENGTH_BASE[code] + (if extra > 0 then take(extra) else 0)
					local distanceSymbol = decode(distanceTable) + 1
					if distanceSymbol > 30 then
						error("deflate: an invalid distance symbol", 0)
					end
					local distanceExtra = DISTANCE_EXTRA[distanceSymbol]
					local distance = DISTANCE_BASE[distanceSymbol]
						+ (if distanceExtra > 0 then take(distanceExtra) else 0)
					if distance > written then
						error("deflate: a distance reaches before the start of the output", 0)
					end
					reserve(size)
					if distance >= size then
						buffer.copy(out, written, out, written - distance, size)
						written += size
					else
						for _ = 1, size do
							buffer.writeu8(out, written, buffer.readu8(out, written - distance))
							written += 1
						end
					end
				end
			end
		else
			error("deflate: an invalid block type", 0)
		end
	end
	local consumed = position - count // 8
	if written == capacity then
		return out, consumed
	end
	local exact = buffer.create(written)
	buffer.copy(exact, 0, out, 0, written)
	return exact, consumed
end

return {
	CODE_LENGTH_ORDER = CODE_LENGTH_ORDER,
	DISTANCE_BASE = DISTANCE_BASE,
	DISTANCE_CODE = DISTANCE_CODE,
	DISTANCE_EXTRA = DISTANCE_EXTRA,
	LENGTH_BASE = LENGTH_BASE,
	LENGTH_CODE = LENGTH_CODE,
	LENGTH_EXTRA = LENGTH_EXTRA,
	adler32 = adler32,
	crc32 = crc32,
	inflate = inflate,
	reverseBits = reverseBits,
}
