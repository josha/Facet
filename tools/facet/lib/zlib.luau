--!strict
local Inflate = require("./zlib_inflate")
local Blocks = require("./zlib_blocks")
type Block = Blocks.Block
export type Options = Inflate.Options

local crc32 = Inflate.crc32
local adler32 = Inflate.adler32
local inflate = Inflate.inflate
local writerNew = Blocks.writerNew
local alignByte = Blocks.alignByte
local flushBlock = Blocks.flushBlock
local WINDOW = Blocks.WINDOW
local HASH_SIZE = Blocks.HASH_SIZE
local MAX_MATCH = Blocks.MAX_MATCH
local MIN_MATCH = Blocks.MIN_MATCH
local BLOCK_SYMBOLS = Blocks.BLOCK_SYMBOLS

local function deflateRaw(input: buffer, options: Options?): buffer
	local size = buffer.len(input)
	local chainLimit = if options and options.chain then options.chain else 256
	local niceLength = if options and options.nice then options.nice else 258
	local writer = writerNew(size // 2 + 64)
	local head = buffer.create(HASH_SIZE * 4)
	buffer.fill(head, 0, 0xFF)
	local previous = buffer.create(WINDOW * 4)
	local block: Block = {
		symbols = buffer.create(BLOCK_SYMBOLS * 2),
		distances = buffer.create(BLOCK_SYMBOLS * 2),
		count = 0,
		start = 0,
		stop = 0,
	}

	local function hashAt(position: number): number
		return bit32.band(
			bit32.bxor(
				bit32.lshift(buffer.readu8(input, position), 10),
				bit32.lshift(buffer.readu8(input, position + 1), 5),
				buffer.readu8(input, position + 2)
			),
			HASH_SIZE - 1
		)
	end

	local function insert(position: number)
		if position + MIN_MATCH <= size then
			local hash = hashAt(position)
			buffer.writei32(previous, (position % WINDOW) * 4, buffer.readi32(head, hash * 4))
			buffer.writei32(head, hash * 4, position)
		end
	end

	local function findMatch(position: number): (number, number)
		if position + MIN_MATCH > size then
			return 0, 0
		end
		local candidate = buffer.readi32(head, hashAt(position) * 4)
		local bestLength = MIN_MATCH - 1
		local bestDistance = 0
		local limit = math.min(MAX_MATCH, size - position)
		local chain = chainLimit
		while candidate >= 0 and position - candidate <= WINDOW and chain > 0 do
			if
				buffer.readu8(input, candidate + bestLength) == buffer.readu8(input, position + bestLength)
				and buffer.readu8(input, candidate) == buffer.readu8(input, position)
			then
				local length = 0
				while
					length < limit
					and buffer.readu8(input, candidate + length) == buffer.readu8(input, position + length)
				do
					length += 1
				end
				if length > bestLength then
					bestLength = length
					bestDistance = position - candidate
					if length >= niceLength or length >= limit then
						break
					end
				end
			end
			local older = buffer.readi32(previous, (candidate % WINDOW) * 4)
			if older >= candidate then
				break
			end
			candidate = older
			chain -= 1
		end
		if bestLength >= MIN_MATCH then
			return bestLength, bestDistance
		end
		return 0, 0
	end

	local function emit(symbol: number, distance: number, stop: number)
		buffer.writeu16(block.symbols, block.count * 2, symbol)
		buffer.writeu16(block.distances, block.count * 2, distance)
		block.count += 1
		block.stop = stop
		if block.count >= BLOCK_SYMBOLS then
			flushBlock(writer, block, input, false)
			block.count = 0
			block.start = stop
		end
	end

	local position = 0
	local cachedLength = -1
	local cachedDistance = 0
	while position < size do
		local length, distance
		if cachedLength >= 0 then
			length, distance = cachedLength, cachedDistance
			cachedLength = -1
		else
			length, distance = findMatch(position)
		end
		insert(position)
		if length >= MIN_MATCH and length < niceLength and position + 1 < size then
			local nextLength, nextDistance = findMatch(position + 1)
			if nextLength > length then
				cachedLength, cachedDistance = nextLength, nextDistance
				emit(buffer.readu8(input, position), 0, position + 1)
				position += 1
				continue
			end
		end
		if length >= MIN_MATCH then
			emit(256 + length, distance, position + length)
			for offset = 1, length - 1 do
				insert(position + offset)
			end
			position += length
		else
			emit(buffer.readu8(input, position), 0, position + 1)
			position += 1
		end
	end
	block.stop = size
	flushBlock(writer, block, input, true)
	alignByte(writer)
	local result = buffer.create(writer.size)
	buffer.copy(result, 0, writer.out, 0, writer.size)
	return result
end

local function store(input: buffer): buffer
	local size = buffer.len(input)
	local blocks = math.max(1, math.ceil(size / 65535))
	local out = buffer.create(size + blocks * 5)
	local cursor = 0
	local offset = 0
	for block = 1, blocks do
		local piece = math.min(65535, size - offset)
		buffer.writeu8(out, cursor, if block == blocks then 1 else 0)
		buffer.writeu16(out, cursor + 1, piece)
		buffer.writeu16(out, cursor + 3, bit32.bxor(piece, 0xFFFF))
		buffer.copy(out, cursor + 5, input, offset, piece)
		cursor += 5 + piece
		offset += piece
	end
	return out
end

local function deflate(input: buffer, options: Options?): buffer
	if options ~= nil and options.stored == true then
		return store(input)
	end
	return deflateRaw(input, options)
end

local function compress(input: buffer, options: Options?): buffer
	local raw = deflate(input, options)
	local size = buffer.len(raw)
	local result = buffer.create(size + 6)
	buffer.writeu8(result, 0, 0x78)
	buffer.writeu8(result, 1, if options ~= nil and options.stored == true then 0x01 else 0xDA)
	buffer.copy(result, 2, raw, 0, size)
	local adler = adler32(input)
	buffer.writeu8(result, size + 2, bit32.rshift(adler, 24))
	buffer.writeu8(result, size + 3, bit32.band(bit32.rshift(adler, 16), 0xFF))
	buffer.writeu8(result, size + 4, bit32.band(bit32.rshift(adler, 8), 0xFF))
	buffer.writeu8(result, size + 5, bit32.band(adler, 0xFF))
	return result
end

local function decompress(input: buffer, expected: number?): buffer
	local length = buffer.len(input)
	if length < 2 then
		error("zlib: the stream ends early", 0)
	end
	local method = buffer.readu8(input, 0)
	local flags = buffer.readu8(input, 1)
	if bit32.band(method, 0x0F) ~= 8 or (method * 256 + flags) % 31 ~= 0 then
		error("zlib: incorrect header check", 0)
	end
	if bit32.band(flags, 0x20) ~= 0 then
		error("zlib: a preset dictionary is not supported", 0)
	end
	local out, consumed = inflate(input, 2, expected or length * 4)
	if consumed + 4 > length then
		error("zlib: the Adler-32 trailer ends early", 0)
	end
	local recorded = buffer.readu8(input, consumed) * 16777216
		+ buffer.readu8(input, consumed + 1) * 65536
		+ buffer.readu8(input, consumed + 2) * 256
		+ buffer.readu8(input, consumed + 3)
	if recorded ~= adler32(out) then
		error("zlib: the Adler-32 checksum does not match", 0)
	end
	return out
end

local GZIP_HEADER = "\x1f\x8b\x08\x00\x00\x00\x00\x00\x00\xff"
local GZIP_HEADER_CRC = 2
local GZIP_EXTRA = 4
local GZIP_NAME = 8
local GZIP_COMMENT = 16

local function gzip(input: buffer, options: Options?): buffer
	local raw = deflate(input, options)
	local size = buffer.len(raw)
	local result = buffer.create(size + 18)
	buffer.writestring(result, 0, GZIP_HEADER)
	buffer.copy(result, 10, raw, 0, size)
	buffer.writeu32(result, size + 10, crc32(input))
	buffer.writeu32(result, size + 14, buffer.len(input) % 0x100000000)
	return result
end

local function skipText(input: buffer, position: number): number
	local length = buffer.len(input)
	while position < length and buffer.readu8(input, position) ~= 0 do
		position += 1
	end
	if position >= length then
		error("gzip: the header ends early", 0)
	end
	return position + 1
end

local function gunzip(input: buffer): buffer
	local length = buffer.len(input)
	local parts: { buffer } = {}
	local total = 0
	local offset = 0
	while offset < length do
		if #parts > 0 and buffer.readu8(input, offset) == 0 then
			offset += 1
			continue
		end
		if offset + 2 > length or buffer.readu8(input, offset) ~= 0x1F or buffer.readu8(input, offset + 1) ~= 0x8B then
			error(("gzip: no gzip magic at byte %d"):format(offset), 0)
		end
		if offset + 10 > length then
			error("gzip: the header ends early", 0)
		end
		if buffer.readu8(input, offset + 2) ~= 8 then
			error("gzip: the compression method is not deflate", 0)
		end
		local flags = buffer.readu8(input, offset + 3)
		if bit32.band(flags, 0xE0) ~= 0 then
			error("gzip: reserved header flags are set", 0)
		end
		local position = offset + 10
		if bit32.band(flags, GZIP_EXTRA) ~= 0 then
			if position + 2 > length then
				error("gzip: the header ends early", 0)
			end
			position += 2 + buffer.readu16(input, position)
		end
		if bit32.band(flags, GZIP_NAME) ~= 0 then
			position = skipText(input, position)
		end
		if bit32.band(flags, GZIP_COMMENT) ~= 0 then
			position = skipText(input, position)
		end
		if bit32.band(flags, GZIP_HEADER_CRC) ~= 0 then
			if position + 2 > length then
				error("gzip: the header ends early", 0)
			end
			if bit32.band(crc32(input, offset, position - offset), 0xFFFF) ~= buffer.readu16(input, position) then
				error("gzip: the header CRC does not match", 0)
			end
			position += 2
		end
		if position > length then
			error("gzip: the header ends early", 0)
		end
		local hint = if #parts == 0 then math.min(buffer.readu32(input, length - 4), length * 8, 0x10000000) else 0
		local output, after = inflate(input, position, hint)
		if after + 8 > length then
			error("gzip: the trailer ends early", 0)
		end
		if crc32(output) ~= buffer.readu32(input, after) then
			error("gzip: the CRC-32 does not match", 0)
		end
		if buffer.len(output) % 0x100000000 ~= buffer.readu32(input, after + 4) then
			error("gzip: the recorded length does not match", 0)
		end
		table.insert(parts, output)
		total += buffer.len(output)
		offset = after + 8
	end
	if #parts == 0 then
		error("gzip: no gzip member", 0)
	end
	if #parts == 1 then
		return parts[1]
	end
	local joined = buffer.create(total)
	local cursor = 0
	for _, part in parts do
		buffer.copy(joined, cursor, part, 0, buffer.len(part))
		cursor += buffer.len(part)
	end
	return joined
end

return table.freeze({
	crc32 = crc32,
	adler32 = adler32,
	inflate = inflate,
	deflate = deflate,
	compress = compress,
	decompress = decompress,
	gzip = gzip,
	gunzip = gunzip,
})
