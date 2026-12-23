--!strict

type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
local Facet = require("../../src")
local engineLib = require("./native_engine")

local alive: { [unknown]: boolean } = setmetatable({}, { __mode = "k" })

local function mountAndDispose()
	local engine = engineLib.new()
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local gui = engine.new("GuiService")
	local UI = Facet.controls(runtime, {
		types = engine.types,
		services = { GuiService = gui },
		motionLevel = function(): "normal" | "limited" | "none"
			return if runtime ~= nil then "normal" else "none"
		end,
	})
	local stop = runtime.mount(function()
		return UI.VStack { UI.Button "Save" { label = "Save" } }
	end, engine.new("ScreenGui"))
	stop()
	runtime:dispose()
	alive[runtime] = true
end

for _ = 1, 50 do
	mountAndDispose()
end
for _ = 1, 3 do
	local cycle = setmetatable({ [{}] = true }, { __mode = "k" })
	local rounds = 0
	while next(cycle) and rounds < 100000 do
		rounds += 1
		table.clear(table.create(4096, {}))
	end
end
local count = 0
for _ in alive do
	count += 1
end
print(`retained {count}`)

local motion = require("../../src/ui/motion")
local engine = engineLib.new()
local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
local gui = engine.new("GuiService")
local contexts: { [unknown]: boolean } = setmetatable({}, { __mode = "k" })
for _ = 1, 50 do
	local stop = runtime.mount(function()
		local UI: Facet.Controls? = nil
		local made = Facet.controls(runtime, {
			types = engine.types,
			services = { GuiService = gui },
			motionLevel = function(): "normal" | "limited" | "none"
				return if UI ~= nil then "normal" else "none"
			end,
		})
		UI = made
		contexts[made] = true
		return made.VStack { made.Button "Save" { label = "Save" } }
	end, engine.new("ScreenGui"))
	stop()
end
for _ = 1, 3 do
	local cycle = setmetatable({ [{}] = true }, { __mode = "k" })
	local rounds = 0
	while next(cycle) and rounds < 100000 do
		rounds += 1
		table.clear(table.create(4096, {}))
	end
end
local live = 0
for _ in contexts do
	live += 1
end
print(`published {#motion.published(runtime)} contexts {live}`)
runtime:dispose()
