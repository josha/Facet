--!strict
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	local fs = require("@std/fs")
	local process = require("@std/process")
	local json = require("@std/json")
	local Lute = require("@verify/src/lute")
	local Zlib = require("../tools/facet/lib/zlib")

	local DIR = process.env.FACET_FOCUS_ATLAS or "tests/fixtures/focus_atlas"
	local FAMILIES = { "dpad", "stick", "keys" }

	local function recordingText(source: string): string
		if string.sub(source, 1, 2) == "\31\139" then
			return buffer.tostring(Zlib.gunzip(buffer.fromstring(source)))
		end
		return source
	end

	type Scene = { added: { { path: string } }?, goneStopIndices: { number }?, rectStopIndices: { [string]: unknown }? }
	type Atlas = {
		containers: { [string]: { entry: string? } },
		stops: { { path: string, chain: { string } } },
		scenes: { [string]: { [string]: { [string]: Scene } } }?,
		traces: { { from: string } }?,
		moves: { [string]: { [string]: { [string]: string } } },
		page: string?,
	}

	local function load(file: string): Atlas
		local path = `{DIR}/{file}`
		local source = fs.readFileToString(if fs.exists(path) then path else path .. ".gz")
		local parsed: unknown = Lute.parse(recordingText(source))
		return parsed :: Atlas
	end

	local function entryOf(atlas: Atlas, container: string): string?
		local entry = atlas.containers[container].entry
		local first: string? = nil
		for _, stop in atlas.stops do
			if stop.chain[1] == container then
				first = first or stop.path
				if entry and string.match(stop.path, "([^/]+)$") == entry then
					return stop.path
				end
			end
		end
		return first
	end

	local function sceneOf(atlas: Atlas, family: string, from: string, key: string): Scene?
		local rows = assert(atlas.scenes)[family]
		local row = if rows then rows[from] else nil
		return if row then row[key] else nil
	end

	local function problemsOf(atlas: Atlas): { string }
		local problems: { string } = {}
		local known: { [string]: boolean } = {}
		for _, stop in atlas.stops do
			known[stop.path] = true
		end
		for _, family in FAMILIES do
			for from, row in (atlas.scenes or {})[family] or {} do
				for key, scene in row do
					local function check(index: unknown)
						if
							type(index) ~= "number"
							or index < 1
							or index > #atlas.stops
							or math.floor(index) ~= index
						then
							table.insert(problems, `unknown scene stop: {from} {key} {tostring(index)}`)
						end
					end
					for _, index in scene.goneStopIndices or {} do
						check(index)
					end
					for index in scene.rectStopIndices or {} do
						check(tonumber(index))
					end
				end
			end
		end

		if type(atlas.traces) == "table" then
			local pressed: { [string]: boolean } = {}
			for _, trace in atlas.traces do
				pressed[trace.from] = true
			end
			for _, stop in atlas.stops do
				if not pressed[stop.path] then
					table.insert(problems, `unvisited: {stop.path}`)
				end
			end
		end

		local recorded = type(atlas.scenes) == "table"
		local edges: { [string]: { string } } = {}
		for _, family in FAMILIES do
			local rows = atlas.moves[family]
			if type(rows) ~= "table" then
				continue
			end
			for from, row in rows do
				if type(row) ~= "table" then
					continue
				end
				for key, target in row do
					if type(target) ~= "string" then
						continue
					end
					if string.sub(target, 1, 10) == "unsettled:" then
						table.insert(problems, `unsettled: {from} {key} {target}`)
						continue
					end
					local landed: string? = if known[target] then target else nil
					if landed == nil and atlas.containers[target] then
						landed = entryOf(atlas, target) or target
					end
					if landed == nil and recorded then
						local scene = sceneOf(atlas, family, from, key)
						for _, added in (if scene then scene.added else nil) or {} do
							if added.path == target then
								landed = target
							end
						end
						if landed == nil then
							table.insert(problems, `unknown target: {from} {key} -> {target}`)
						end
					end
					if landed and known[landed] then
						edges[from] = edges[from] or {}
						table.insert(edges[from], landed)
					end
				end
			end
		end
		if recorded then
			local first = atlas.stops[1].path
			local seen: { [string]: boolean } = { [first] = true }
			local queue: { string } = { first }
			local head = 1
			while queue[head] do
				local at = queue[head]
				head += 1
				local targets: { string } = edges[at] or {}
				for _, target in targets do
					if not seen[target] then
						seen[target] = true
						table.insert(queue, target)
					end
				end
			end
			for _, stop in atlas.stops do
				if not seen[stop.path] then
					table.insert(problems, `unreachable: {stop.path}`)
				end
			end
		end
		table.sort(problems)
		return problems
	end

	verifyHarness:suite("focus recording scenes", function()
		verifyHarness:case("reads raw and gzip recordings without changing their JSON bytes", {
			id = "native_focus_walk::focus recording scenes::reads raw and gzip recordings without changing their JSON bytes",
			run = function()
				local source =
					'{"path":"PreviewRoot/Tea/é","rect":[0,-0.5,1436.000015258789],"stops":[],"entry":null}\n'
				Verify.expect(recordingText(source)):toBe(source)
				local compressed = buffer.tostring(Zlib.gzip(buffer.fromstring(source)))
				Verify.expect(recordingText(compressed)):toBe(source)
				Verify.expect(Lute.parse(recordingText(compressed))):toEqual(Lute.parse(source))
			end,
		})
		verifyHarness:case("keeps discovery on the recorded page after a sibling tab receives focus", {
			id = "native_focus_walk::focus recording scenes::keeps discovery on the recorded page after a sibling tab receives focus",
			run = function()
				local identity = require("../tools/studio/live/focus_page")
				local before = identity({ current = "all-controls", demo = { active = "shortcuts" } })
				Verify.expect(identity({ current = "all-controls", demo = { active = "menus" } }) == before)
					:toEqual(false)
				Verify.expect(identity({ current = "all-controls", demo = { active = "shortcuts" } }) == before)
					:toEqual(true)
				Verify.expect(identity({ current = "hud" }) == before):toEqual(false)
			end,
		})
		verifyHarness:case("records past the boundary of a 360-step slider", {
			id = "native_focus_walk::focus recording scenes::records past the boundary of a 360-step slider",
			run = function()
				local budget = require("../tools/studio/live/focus_boundary")
				Verify.expect(budget(-180, 180, 0, -1)):toEqual(362)
				Verify.expect(budget(0, 1, 0.5, 0.51)):toEqual(128)
				Verify.expect(budget(nil, nil, 0, 1)):toEqual(128)
				Verify.expect(budget(-180, 180, 0, 0)):toEqual(128)
			end,
		})
		verifyHarness:case("rejects an unknown compact scene stop", {
			id = "native_focus_walk::focus recording scenes::rejects an unknown compact scene stop",
			run = function()
				local atlas: Atlas = {
					stops = { { path = "Start", chain = {} } },
					containers = {},
					moves = { dpad = {} },
					scenes = { dpad = { Start = { DPadDown = { goneStopIndices = { 2 } } } } },
				}
				Verify.expect(problemsOf(atlas)):toEqual({ "unknown scene stop: Start DPadDown 2" })
			end,
		})
		verifyHarness:case("requires a route to a later visible stop", {
			id = "native_focus_walk::focus recording scenes::requires a route to a later visible stop",
			run = function()
				local rows: { [string]: { [string]: string } } = { Start = {}, Later = { DPadLeft = "Start" } }
				local atlas: Atlas = {
					stops = { { path = "Start", chain = {} }, { path = "Later", chain = {} } },
					containers = {},
					moves = { dpad = rows },
					scenes = { dpad = {} },
				}
				Verify.expect(problemsOf(atlas)):toEqual({ "unreachable: Later" })
				rows.Start.DPadDown = "Later"
				Verify.expect(problemsOf(atlas)):toEqual({})
			end,
		})
	end)

	local atlases: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, entry in fs.listDirectory(DIR) do
		local name = string.gsub(entry.name, "%.gz$", "")
		if not seen[name] then
			seen[name] = true
			table.insert(atlases, name)
		end
	end
	table.sort(atlases)
	for _, file in atlases do
		if string.sub(file, -5) ~= ".json" then
			continue
		end
		local atlas = load(file)
		verifyHarness:suite(`focus walk {file}`, function()
			verifyHarness:case("the engine reaches every stop, and each recorded move lands on a known stop", {
				id = "native_focus_walk::"
					.. `focus walk {file}`
					.. "::the engine reaches every stop, and each recorded move lands on a known stop",
				run = function()
					local found = problemsOf(atlas)
					local report = process.env.FACET_FOCUS_WALK_REPORT
					if report and #found > 0 then
						fs.writeStringToFile(`{report}/{file}`, json.serialize({ page = atlas.page, problems = found }))
					end
					Verify.expect(found):toEqual({})
				end,
			})
		end)
	end
end
