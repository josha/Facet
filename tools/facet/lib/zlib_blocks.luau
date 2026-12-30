--!strict
local Inflate = require("./zlib_inflate")

local LENGTH_BASE = Inflate.LENGTH_BASE
local LENGTH_EXTRA = Inflate.LENGTH_EXTRA
local DISTANCE_BASE = Inflate.DISTANCE_BASE
local DISTANCE_EXTRA = Inflate.DISTANCE_EXTRA
local CODE_LENGTH_ORDER = Inflate.CODE_LENGTH_ORDER
local LENGTH_CODE = Inflate.LENGTH_CODE
local DISTANCE_CODE = Inflate.DISTANCE_CODE
local reverseBits = Inflate.reverseBits

type Writer = {
	out: buffer,
	size: number,
	bits: number,
	count: number,
}

local function writerNew(capacity: number): Writer
	return { out = buffer.create(math.max(capacity, 64)), size = 0, bits = 0, count = 0 }
end

local function ensure(writer: Writer, extra: number)
	local capacity = buffer.len(writer.out)
	if writer.size + extra > capacity then
		while writer.size + extra > capacity do
			capacity *= 2
		end
		local grown = buffer.create(capacity)
		buffer.copy(grown, 0, writer.out, 0, writer.size)
		writer.out = grown
	end
end

local function putBits(writer: Writer, value: number, width: number)
	writer.bits += value * 2 ^ writer.count
	writer.count += width
	if writer.count >= 8 then
		ensure(writer, 4)
		local out = writer.out
		while writer.count >= 8 do
			buffer.writeu8(out, writer.size, writer.bits % 256)
			writer.size += 1
			writer.bits = writer.bits // 256
			writer.count -= 8
		end
	end
end

local function alignByte(writer: Writer)
	if writer.count > 0 then
		putBits(writer, 0, 8 - writer.count)
	end
end

local function huffmanLengths(frequencies: { number }, limit: number): { number }
	local symbolCount = #frequencies
	local lengths = table.create(symbolCount, 0)
	local used: { number } = {}
	for symbol = 1, symbolCount do
		if frequencies[symbol] > 0 then
			table.insert(used, symbol)
		end
	end
	if #used == 0 then
		return lengths
	elseif #used == 1 then
		lengths[used[1]] = 1
		return lengths
	end
	table.sort(used, function(left: number, right: number): boolean
		local a = frequencies[left]
		local b = frequencies[right]
		if a == b then
			return left < right
		end
		return a < b
	end)
	local leafCount = #used
	local weight = table.create(leafCount * 2, 0)
	local parent = table.create(leafCount * 2, 0)
	for index = 1, leafCount do
		weight[index] = frequencies[used[index]]
	end
	local nextLeaf = 1
	local nextInternal = leafCount + 1
	local created = leafCount
	local function smallest(): number
		if nextLeaf <= leafCount and (nextInternal > created or weight[nextLeaf] <= weight[nextInternal]) then
			nextLeaf += 1
			return nextLeaf - 1
		end
		nextInternal += 1
		return nextInternal - 1
	end
	for _ = 1, leafCount - 1 do
		local first = smallest()
		local second = smallest()
		created += 1
		weight[created] = weight[first] + weight[second]
		parent[first] = created
		parent[second] = created
	end
	local depth = table.create(created, 0)
	for node = created - 1, 1, -1 do
		depth[node] = depth[parent[node]] + 1
	end
	local perLength = table.create(64, 0)
	local deepest = 0
	for index = 1, leafCount do
		local d = depth[index]
		perLength[d] += 1
		if d > deepest then
			deepest = d
		end
	end
	if deepest > limit then
		for d = limit + 1, deepest do
			perLength[limit] += perLength[d]
			perLength[d] = 0
		end
		local total = 0
		for d = limit, 1, -1 do
			total += perLength[d] * 2 ^ (limit - d)
		end
		while total ~= 2 ^ limit do
			perLength[limit] -= 1
			for d = limit - 1, 1, -1 do
				if perLength[d] > 0 then
					perLength[d] -= 1
					perLength[d + 1] += 2
					break
				end
			end
			total -= 1
		end
	end
	local cursor = leafCount
	for d = 1, limit do
		for _ = 1, perLength[d] do
			lengths[used[cursor]] = d
			cursor -= 1
		end
	end
	return lengths
end

local function canonicalCodes(lengths: { number }): { number }
	local counts = table.create(16, 0)
	for _, length in lengths do
		if length > 0 then
			counts[length] += 1
		end
	end
	local nextCode = table.create(16, 0)
	local code = 0
	for length = 1, 15 do
		code = (code + (counts[length - 1] or 0)) * 2
		nextCode[length] = code
	end
	local codes = table.create(#lengths, 0)
	for symbol, length in lengths do
		if length > 0 then
			codes[symbol] = reverseBits(nextCode[length], length)
			nextCode[length] += 1
		end
	end
	return codes
end

export type Block = {
	symbols: buffer,
	distances: buffer,
	count: number,
	start: number,
	stop: number,
}

local function codeLengthRuns(lengths: { number }): ({ number }, { number })
	local symbols: { number } = {}
	local extras: { number } = {}
	local total = #lengths
	local index = 1
	while index <= total do
		local value = lengths[index]
		local run = 1
		while index + run <= total and lengths[index + run] == value do
			run += 1
		end
		if value == 0 then
			local remaining = run
			while remaining > 0 do
				if remaining >= 11 then
					local take = math.min(remaining, 138)
					table.insert(symbols, 18)
					table.insert(extras, take - 11)
					remaining -= take
				elseif remaining >= 3 then
					table.insert(symbols, 17)
					table.insert(extras, remaining - 3)
					remaining = 0
				else
					table.insert(symbols, 0)
					table.insert(extras, 0)
					remaining -= 1
				end
			end
		else
			table.insert(symbols, value)
			table.insert(extras, 0)
			local remaining = run - 1
			while remaining > 0 do
				if remaining >= 3 then
					local take = math.min(remaining, 6)
					table.insert(symbols, 16)
					table.insert(extras, take - 3)
					remaining -= take
				else
					table.insert(symbols, value)
					table.insert(extras, 0)
					remaining -= 1
				end
			end
		end
		index += run
	end
	return symbols, extras
end

local FIXED_LITERAL_LENGTHS = table.create(288, 0)
for symbol = 0, 287 do
	FIXED_LITERAL_LENGTHS[symbol + 1] = if symbol < 144
		then 8
		elseif symbol < 256 then 9
		elseif symbol < 280 then 7
		else 8
end
local FIXED_DISTANCE_LENGTHS = table.create(30, 5)
local FIXED_LITERAL_CODES = canonicalCodes(FIXED_LITERAL_LENGTHS)
local FIXED_DISTANCE_CODES = canonicalCodes(FIXED_DISTANCE_LENGTHS)

local function writeSymbols(
	writer: Writer,
	block: Block,
	literalLengths: { number },
	literalCodes: { number },
	distanceLengths: { number },
	distanceCodes: { number }
)
	local symbols = block.symbols
	local distances = block.distances
	for index = 0, block.count - 1 do
		local symbol = buffer.readu16(symbols, index * 2)
		if symbol < 256 then
			putBits(writer, literalCodes[symbol + 1], literalLengths[symbol + 1])
		else
			local size = symbol - 256
			local code = buffer.readu8(LENGTH_CODE, size)
			putBits(writer, literalCodes[code + 258], literalLengths[code + 258])
			local extra = LENGTH_EXTRA[code + 1]
			if extra > 0 then
				putBits(writer, size - LENGTH_BASE[code + 1], extra)
			end
			local distance = buffer.readu16(distances, index * 2)
			local distanceCode = buffer.readu8(DISTANCE_CODE, distance)
			putBits(writer, distanceCodes[distanceCode + 1], distanceLengths[distanceCode + 1])
			local distanceExtra = DISTANCE_EXTRA[distanceCode + 1]
			if distanceExtra > 0 then
				putBits(writer, distance - DISTANCE_BASE[distanceCode + 1], distanceExtra)
			end
		end
	end
	putBits(writer, literalCodes[257], literalLengths[257])
end

local function flushBlock(writer: Writer, block: Block, input: buffer, final: boolean)
	local literalFrequency = table.create(286, 0)
	local distanceFrequency = table.create(30, 0)
	local symbols = block.symbols
	local distances = block.distances
	local extraBits = 0
	for index = 0, block.count - 1 do
		local symbol = buffer.readu16(symbols, index * 2)
		if symbol < 256 then
			literalFrequency[symbol + 1] += 1
		else
			local code = buffer.readu8(LENGTH_CODE, symbol - 256)
			literalFrequency[code + 258] += 1
			extraBits += LENGTH_EXTRA[code + 1]
			local distanceCode = buffer.readu8(DISTANCE_CODE, buffer.readu16(distances, index * 2))
			distanceFrequency[distanceCode + 1] += 1
			extraBits += DISTANCE_EXTRA[distanceCode + 1]
		end
	end
	literalFrequency[257] += 1
	local literalUsed = 0
	for _, frequency in literalFrequency do
		if frequency > 0 then
			literalUsed += 1
		end
	end
	if literalUsed < 2 then
		if literalFrequency[1] == 0 then
			literalFrequency[1] = 1
		else
			literalFrequency[2] = 1
		end
	end
	local distanceUsed = 0
	for _, frequency in distanceFrequency do
		if frequency > 0 then
			distanceUsed += 1
		end
	end
	if distanceUsed < 2 then
		if distanceFrequency[1] == 0 then
			distanceFrequency[1] = 1
		else
			distanceFrequency[2] = 1
		end
	end
	local literalLengths = huffmanLengths(literalFrequency, 15)
	local distanceLengths = huffmanLengths(distanceFrequency, 15)
	local literalCount = 286
	while literalCount > 257 and literalLengths[literalCount] == 0 do
		literalCount -= 1
	end
	local distanceCount = 30
	while distanceCount > 1 and distanceLengths[distanceCount] == 0 do
		distanceCount -= 1
	end
	local combined = table.create(literalCount + distanceCount, 0)
	for index = 1, literalCount do
		combined[index] = literalLengths[index]
	end
	for index = 1, distanceCount do
		combined[literalCount + index] = distanceLengths[index]
	end
	local runSymbols, runExtras = codeLengthRuns(combined)
	local codeFrequency = table.create(19, 0)
	for _, symbol in runSymbols do
		codeFrequency[symbol + 1] += 1
	end
	local codeUsed = 0
	for _, frequency in codeFrequency do
		if frequency > 0 then
			codeUsed += 1
		end
	end
	if codeUsed < 2 then
		if codeFrequency[1] == 0 then
			codeFrequency[1] = 1
		else
			codeFrequency[2] = 1
		end
	end
	local codeLengths = huffmanLengths(codeFrequency, 7)
	local codeCount = 19
	while codeCount > 4 and codeLengths[CODE_LENGTH_ORDER[codeCount] + 1] == 0 do
		codeCount -= 1
	end

	local dynamicBits = 3 + 5 + 5 + 4 + codeCount * 3 + extraBits
	for _, symbol in runSymbols do
		dynamicBits += codeLengths[symbol + 1]
		if symbol == 16 then
			dynamicBits += 2
		elseif symbol == 17 then
			dynamicBits += 3
		elseif symbol == 18 then
			dynamicBits += 7
		end
	end
	local fixedBits = 3 + extraBits
	for symbol = 1, 286 do
		local frequency = literalFrequency[symbol]
		dynamicBits += frequency * literalLengths[symbol]
		fixedBits += frequency * FIXED_LITERAL_LENGTHS[symbol]
	end
	for symbol = 1, 30 do
		local frequency = distanceFrequency[symbol]
		dynamicBits += frequency * distanceLengths[symbol]
		fixedBits += frequency * 5
	end
	local rawLength = block.stop - block.start
	local storedChunks = math.max(1, math.ceil(rawLength / 65535))
	local storedBits = storedChunks * 40 + rawLength * 8 + 8

	if storedBits <= dynamicBits and storedBits <= fixedBits then
		local cursor = block.start
		for chunk = 1, storedChunks do
			local size = math.min(65535, block.stop - cursor)
			putBits(writer, if final and chunk == storedChunks then 1 else 0, 1)
			putBits(writer, 0, 2)
			alignByte(writer)
			ensure(writer, size + 4)
			buffer.writeu16(writer.out, writer.size, size)
			buffer.writeu16(writer.out, writer.size + 2, bit32.bxor(size, 0xFFFF))
			buffer.copy(writer.out, writer.size + 4, input, cursor, size)
			writer.size += size + 4
			cursor += size
		end
	elseif fixedBits <= dynamicBits then
		putBits(writer, if final then 1 else 0, 1)
		putBits(writer, 1, 2)
		writeSymbols(
			writer,
			block,
			FIXED_LITERAL_LENGTHS,
			FIXED_LITERAL_CODES,
			FIXED_DISTANCE_LENGTHS,
			FIXED_DISTANCE_CODES
		)
	else
		putBits(writer, if final then 1 else 0, 1)
		putBits(writer, 2, 2)
		putBits(writer, literalCount - 257, 5)
		putBits(writer, distanceCount - 1, 5)
		putBits(writer, codeCount - 4, 4)
		for index = 1, codeCount do
			putBits(writer, codeLengths[CODE_LENGTH_ORDER[index] + 1], 3)
		end
		local codeCodes = canonicalCodes(codeLengths)
		for index, symbol in runSymbols do
			putBits(writer, codeCodes[symbol + 1], codeLengths[symbol + 1])
			if symbol == 16 then
				putBits(writer, runExtras[index], 2)
			elseif symbol == 17 then
				putBits(writer, runExtras[index], 3)
			elseif symbol == 18 then
				putBits(writer, runExtras[index], 7)
			end
		end
		writeSymbols(
			writer,
			block,
			literalLengths,
			canonicalCodes(literalLengths),
			distanceLengths,
			canonicalCodes(distanceLengths)
		)
	end
end

local WINDOW = 32768
local HASH_SIZE = 32768
local MAX_MATCH = 258
local MIN_MATCH = 3
local BLOCK_SYMBOLS = 32768

return {
	BLOCK_SYMBOLS = BLOCK_SYMBOLS,
	HASH_SIZE = HASH_SIZE,
	MAX_MATCH = MAX_MATCH,
	MIN_MATCH = MIN_MATCH,
	WINDOW = WINDOW,
	alignByte = alignByte,
	flushBlock = flushBlock,
	writerNew = writerNew,
}
