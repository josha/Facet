--!strict
local Nodes = require("./lib/nodes")
local Facet = require("../src")
local worlds = require("./lib/content_world")
local engines = require("./lib/native_engine")
local overlay = require("./lib/overlay_world")
local function stack(UI: Facet.Controls, spec: Facet.NavigationStackSpec<string>): Frame
	return UI.NavigationStack(spec)
end
local function defineTheme(definition: Facet.ThemeDefinition): Facet.ThemePackage
	local package = Nodes.invoke(Facet.themes.define, definition)
	return assert(package)
end
local function play(engine: engines.Engine, seconds: number)
	local steps = math.ceil(seconds * 60)
	for _ = 1, steps do
		engine.heartbeat:Fire(seconds / steps)
	end
end
local function zoomOf(node: Instance): UIScale?
	local found = node:FindFirstChild("TransitionScale", true)
	return if found and found:IsA("UIScale") then found else nil
end
local function near(value: number, expected: number): boolean
	return math.abs(value - expected) < 0.001
end
local function textStable(page: Instance): boolean
	local texts = 0
	for _, node in page:GetDescendants() do
		if node:IsA("TextLabel") or node:IsA("TextButton") then
			texts += 1
			local at: Instance? = node
			while at and at ~= page.Parent do
				if at:FindFirstChildWhichIsA("UIScale") then
					return false
				end
				at = at.Parent
			end
		end
	end
	return texts > 0
end
local function stackWorld(transition: Facet.Transition, opaque: boolean, theme: Facet.ThemePackage?)
	local path = Facet.Compose.cell<<{ Facet.NavigationEntry<string> }>>({})
	local w = worlds.new(function(UI: Facet.Controls, Host, engine)
		return Host.Frame {
			Name = "Backdrop",
			BackgroundTransparency = if opaque then 0 else 1,
			BackgroundColor3 = engine.types.Color3.new(0.2, 0.3, 0.4),
			Size = engine.types.UDim2.fromScale(1, 1),
			stack(UI, {
				path = path,
				chrome = "hidden",
				transition = transition,
				root = {
					content = function(): Instance
						return UI.Button "HomeAction" { label = "Home" }
					end,
				},
				destinations = {
					details = {
						content = function(): Instance
							return UI.Button "DetailAction" { label = "Detail" }
						end,
					},
				},
			}),
		}
	end, if theme then { theme = theme } else nil)
	return w, path
end
local stallTheme = defineTheme({ metrics = { motion = { frameLimit = 0.05 } } })
local function preparedSplit(stalls: boolean?)
	local column = Facet.Compose.cell<<"sidebar" | "detail">>("sidebar")
	local shown = Facet.Compose.cell(false)
	local w = overlay.new(function(UI, Host, engine)
		return Host.Frame {
			Name = "Backdrop",
			BackgroundTransparency = 0,
			Size = engine.types.UDim2.fromScale(1, 1),
			UI.NavigationSplitView {
				preferredCompactColumn = column,
				detailVisible = shown,
				detailLabel = false,
				transition = { scale = true },
				sidebar = function(): Instance
					return UI.Button "Row" { label = "Row" }
				end,
				detail = function(): Instance
					return UI.Button "Board" { label = "Board" }
				end,
			},
		}
	end, if stalls then { theme = stallTheme } else nil, { runService = true, preRender = true })
	w.size(w.get("NavigationSplitView", "Frame"), 400, 600)
	w.size(w.get("Sidebar", "Frame"), 400, 600)
	w.advance(0.2, 12)
	w.runtime:batch(function()
		shown:set(true)
		column:set("detail")
	end)
	return w, w.get("Detail", "Frame")
end

return {
	play = play,
	zoomOf = zoomOf,
	near = near,
	textStable = textStable,
	stackWorld = stackWorld,
	stallTheme = stallTheme,
	preparedSplit = preparedSplit,
}
