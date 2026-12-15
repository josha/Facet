--!strict
local storage = game:GetService("ReplicatedStorage")
local Packages = storage:WaitForChild("Packages")
local Mounted = Packages:WaitForChild("Facet"):WaitForChild("vendor"):WaitForChild("compose"):WaitForChild("src")
local Compose = require(Mounted:WaitForChild("core"))
local ComposeRoblox = require(Mounted:WaitForChild("roblox"))
local ComposeDesign = require(Mounted:WaitForChild("design"))
local Design = Mounted:WaitForChild("design")
local Environment = require(Design:WaitForChild("environment"))
local Roblox3D = require(Design:WaitForChild("roblox-3d-library"))
local FacetModule = require(Packages:WaitForChild("Facet"))

local runtime: FacetModule.Runtime = ComposeRoblox.createRuntime()
local Bound = FacetModule.bind(Compose, ComposeRoblox, { design = ComposeDesign })

local function render(environment: Environment.Environment)
	return Roblox3D.create(runtime, environment)
end

local same: Compose.Runtime = runtime
local UI = FacetModule.controls(same)
local BoundUI = Bound.controls(runtime)
local kit = FacetModule.design()
return { render = render, UI = UI, BoundUI = BoundUI, kit = kit }
