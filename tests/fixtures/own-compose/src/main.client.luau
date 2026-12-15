--!strict
-- A game that mounts its own Compose install under Facet and uses Facet's types with its own Compose APIs.
local storage = game:GetService("ReplicatedStorage")
local Packages = storage:WaitForChild("Packages")
local Mounted = Packages:WaitForChild("Facet"):WaitForChild("vendor"):WaitForChild("compose")
local Compose = require(Mounted:WaitForChild("core"))
local ComposeRoblox = require(Mounted:WaitForChild("roblox"))
local ComposeDesign = require(Mounted:WaitForChild("design"))
local Design = Mounted:WaitForChild("design")
local Environment = require(Design:WaitForChild("environment"))
local Roblox3D = require(Design:WaitForChild("roblox-3d-library"))
local FacetModule = require(Packages:WaitForChild("Facet"))

local Facet = FacetModule.bind(Compose, ComposeRoblox, { design = ComposeDesign })
local runtime: FacetModule.Runtime = ComposeRoblox.createRuntime()

local function render(environment: Environment.Environment)
	return Roblox3D.create(runtime, environment)
end

local same: Compose.Runtime = runtime
local UI = Facet.controls(same)
return { render = render, UI = UI }
