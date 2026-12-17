--!strict
local Verify = require("@verify/src/core")
local Index = require("../tools/facet/lib/docs_index")
local Lute = require("@verify/src/lute")
local Loader = require("./lib/loader")
local Roblox = require("@verify/src/roblox")
type FacetModule = typeof(require("@repo/tools/typecheck/aliases").FacetModule)
type EngineLibrary = typeof(require("./lib/native_engine"))
type Runtime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)

local function fixture()
	local loader = Loader.new()
	local Facet = (loader.require("src") :: unknown) :: FacetModule
	local engines = (loader.require("tests/lib/native_engine.luau") :: unknown) :: EngineLibrary
	local engine = engines.new()
	local createRuntime = (Facet.Roblox.createRuntime :: unknown) :: (unknown) -> Runtime
	local runtime = createRuntime(engine)
	return Facet, engine, runtime
end

return function(harness: Verify.Harness)
	harness:case("a named control used as a directive explains the missing props call", function(t)
		local Facet, engine, runtime = fixture()
		t:defer(function()
			runtime:dispose()
		end)
		local app = Facet.app({ runtime = runtime, types = engine.types, parent = engine.new("Folder") })
		t:defer(app.dispose)
		local example = [[app.mount(function()
			return UI.VStack { UI.Card("Power") }
		end)]]
		local build = Lute.chunk.load(example, { environment = { UI = app.UI, app = app }, name = "missing-props" })
		t:expect(function()
			build()
		end):toThrow("missing props table")
	end)

	harness:case("the consumer skill runs every Luau example with the public runtime", function(t)
		local Facet, engine, runtime = fixture()
		t:defer(function()
			runtime:dispose()
		end)
		local parent = engine.new("Folder")
		local scriptNode = engine.new("Folder")
		local mounted = false
		local facade = setmetatable({
			app = function(options: typeof(require("@repo/tools/typecheck/aliases").AppOptions))
				options.runtime = runtime
				options.parent = parent
				options.types = engine.types
				local app = Facet.app(options)
				t:defer(app.dispose)
				mounted = true
				return app
			end,
		}, { __index = Facet })
		local source = Lute.fixture.host.readFile("skills/use-facet/SKILL.md")
		local _, fences = string.gsub(source, "```", "")
		local executed = 0
		for code in string.gmatch(source, "```luau\n(.-)\n```") do
			executed += 1
			local environment: { [string]: unknown } = {
				script = scriptNode,
				Color3 = engine.types.Color3,
				Enum = engine.types.Enum,
				game = { ReplicatedStorage = { Packages = { Facet = Facet } } },
				require = function(module: unknown)
					assert(module == Facet)
					return facade
				end,
			}
			Lute.chunk.load(assert(code), { environment = environment, name = "use-facet-" .. executed })()
		end
		t:expect(executed >= 2):toBe(true)
		t:expect(executed * 2):toBe(fences)
		t:expect(mounted):toBe(true)
		t:expect(parent:FindFirstChild("Power", true) ~= nil):toBe(true)
		scriptNode:Destroy()
		t:expect(#parent:GetChildren()):toBe(0)
	end)

	harness:case(
		"the neon theme keeps repeated panels quiet while selected action emphasis follows one key",
		function(t)
			local loader = Loader.new()
			local Facet = (loader.require("src") :: unknown) :: FacetModule
			local engines = (loader.require("tests/lib/native_engine.luau") :: unknown) :: EngineLibrary
			local source = string.gsub(
				Lute.fixture.host.readFile("skills/use-facet/assets/neon-circuit-theme.luau"),
				"local Facet = require%([^\n]+%)\n",
				""
			)
			local theme =
				Lute.chunk.load(source, { environment = { Facet = Facet }, name = "neon-theme" })() :: ThemePackage
			local engine = engines.new()
			local createRuntime = (Facet.Roblox.createRuntime :: unknown) :: (unknown) -> Runtime
			local runtime = createRuntime(engine)
			t:defer(function()
				runtime:dispose()
			end)
			local app = Facet.app({
				runtime = runtime,
				types = engine.types,
				parent = engine.new("Folder"),
				theme = theme,
				motionLevel = "none",
			})
			t:defer(app.dispose)
			local UI, C = app.UI, Facet.Compose
			local selected = C.cell("first")
			local rows: { Frame } = {}
			local function row(key: string): Frame
				local frame = UI.VStack {
					surface = "panel",
					UI.Button(key) {
						label = key,
						selected = function(use)
							return use(selected) == key
						end,
						appearance = function(use): string
							return if use(selected) == key then "emphasis" else "utility"
						end,
					},
				}
				table.insert(rows, frame)
				return frame
			end
			app.mount(function()
				return UI.VStack { row("first"), row("second"), row("third") }
			end)
			for _, key in { "first", "third" } do
				selected:set(key)
				local accents = 0
				for _, frame in rows do
					for _, node in frame:GetDescendants() do
						if node:IsA("UIShadow") then
							t:expect(node.Enabled):toBe(false)
						end
						if node:HasTag("facet-accent") then
							accents += 1
							t:expect(node.Name):toBe(key)
						end
					end
				end
				t:expect(accents):toBe(1)
			end
		end
	)
	harness:case("hub pages and inspector execute together with a bounded Stage and cleanup", function(t)
		local Facet, engine, runtime = fixture()
		local parent = engine.new("Folder")
		local app = Facet.app({
			runtime = runtime,
			types = engine.types,
			parent = parent,
			motionLevel = "none",
			suspendGameplay = true,
		})
		t:defer(function()
			app.dispose()
			runtime:dispose()
		end)
		local nodes = Index.load(".")
		local fragments: { string } = {}
		for _, name in { "Tasks.hub", "Tasks.pages", "Tasks.inspect" } do
			local body = assert(Index.find(nodes, name)).body
			local code = assert(string.match(body, "```luau\n(.-)\n```"))
			table.insert(fragments, (string.gsub(code, "local Facet = require%([^\n]+%)\n", "")))
		end
		local open: (() -> ())? = nil
		local sceneBuilds = 0
		local environment: { [string]: unknown } = {
			Facet = Facet,
			app = app,
			Enum = engine.types.Enum,
			UDim2 = engine.types.UDim2,
			Vector3 = engine.types.Vector3,
			CFrame = engine.types.CFrame,
			command = engine.new("InputAction"),
			saveOpen = function(callback: () -> ())
				open = callback
			end,
			sceneBuilt = function()
				sceneBuilds += 1
			end,
		}
		table.insert(
			fragments,
			[[
return function()
  local UI = app.UI
  return pages(app, "Workbench", function(openTasks)
    saveOpen(openTasks)
    return hub(app, "North ridge", "Pack equipped", "Begin expedition", command, function() end, openTasks)
  end, function()
    return inspect(app, function()
      return UI.Stage {
        Size = UDim2.fromScale(1, 1),
        camera = CFrame.lookAt(Vector3.new(0, 2, 6), Vector3.new(0, 0, 0)), fieldOfView = 35,
        content = function(runtime, world)
          sceneBuilt()
          local Host = Facet.host(runtime)
          Host.Part { Parent = Facet.Compose.static(world), Anchored = true, Size = Vector3.new(2, 2, 2) }
          return nil
        end,
      }
    end, function() return UI.Text { text = "Hard volcanic rock", wrap = true } end,
      "Basalt specimen", "Record in your journal", "Record specimen", function() end)
  end)
end
]]
		)
		local component = Lute.chunk.load(
			table.concat(fragments, "\n"),
			{ environment = environment, name = "composition-recipes" }
		)()
		app.mount(component :: () -> Child)
		t:expect(sceneBuilds):toBe(0)
		local actions = parent:FindFirstChild("Actions", true)
		assert(actions and actions.Parent)
		t:expect(actions.Parent.Name):toBe("BottomRight")
		local labels: { [string]: boolean } = {}
		for _, node in parent:GetDescendants() do
			if node:IsA("TextLabel") or node:IsA("TextButton") then
				labels[node.Text] = true
			end
		end
		t:expect(labels["Pack equipped"]):toBe(true)
		t:expect(labels["Begin expedition"]):toBe(true)
		t:expect(labels["Back"]):toBe(nil)
		assert(open)()
		t:expect(sceneBuilds):toBe(1)
		local terms = false
		for _, node in parent:GetDescendants() do
			if node:IsA("TextLabel") and node.Text == "Record in your journal" then
				terms = true
			end
		end
		t:expect(terms):toBe(true)
		app.dispose()
		t:expect(#parent:GetChildren()):toBe(0)
	end)

	harness:case("recipe declarations and control cards load through the public API", function(t)
		local loader = Loader.new()
		local Facet = (loader.require("src") :: unknown) :: FacetModule
		local engines = (loader.require("tests/lib/native_engine.luau") :: unknown) :: EngineLibrary
		local failures: { string } = {}
		for _, item in Index.load(".") do
			if item.kind ~= "card" and item.kind ~= "recipe" then
				continue
			end
			local engine = engines.new()
			local parent = engine.new("Folder")
			local createRuntime = (Facet.Roblox.createRuntime :: unknown) :: (unknown) -> Runtime
			local runtime = createRuntime(engine)
			local storage = engine.new("Folder")
			local purchase = engine.new("RemoteFunction")
			purchase.Name = "Purchase"
			purchase.Parent = storage
			local app = Facet.app({ runtime = runtime, types = engine.types, parent = parent, motionLevel = "none" })
			local code = assert(string.match(item.body, "```luau\n(.-)\n```"), item.path)
			local environment: { [string]: unknown } = {
				UI = app.UI,
				Facet = Facet,
				app = app,
				Compose = Facet.Compose,
				Vector2 = engine.types.Vector2,
				Vector3 = engine.types.Vector3,
				CFrame = engine.types.CFrame,
				Color3 = engine.types.Color3,
				Enum = engine.types.Enum,
				UDim2 = engine.types.UDim2,
				game = { ReplicatedStorage = storage },
			}
			local ok, failure = pcall(function()
				if item.kind == "card" then
					local last: number? = nil
					local cursor = 1
					while true do
						local at = string.find("\n" .. code, "\nUI%.", cursor)
						if at == nil then
							break
						end
						last = at
						cursor = at + 1
					end
					local tail = string.match(code, "[^\n]*$") or ""
					local start = last or #code - #tail + 1
					code = string.sub(code, 1, start - 1) .. "return " .. string.sub(code, start)
					local component = Lute.chunk.load(
						"return function()\n" .. code .. "\nend",
						{ environment = environment, name = item.path }
					)()
					app.mount(component :: () -> Child)
				else
					code = string.gsub(code, "local Facet = require%([^\n]+%)\n", "")
					code = string.gsub(code, "local app = Facet%.app%([^\n]+%)\n", "")
					code = string.gsub(code, "script%.Destroying:Connect%(app%.dispose%)", "")
					Lute.chunk.load(code, { environment = environment, name = item.path })()
				end
			end)
			app.dispose()
			runtime:dispose()
			if not ok then
				table.insert(failures, item.path .. ": " .. tostring(failure))
			end
		end
		t:expect(table.concat(failures, "\n")):toBe("")
	end)
end
