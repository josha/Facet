--!strict
type Context = typeof(require("@repo/examples/types").Context)
type Built = {
	read screen: () -> Instance,
	read dispose: (() -> ())?,
}
export type Scenario = { read build: (Context) -> Built }
type Group = { read id: string, read tabs: { read [number]: { read id: string, read scenario: Scenario } } }

local loadScenario: (path: string) -> Scenario = require
local loadGroups: (path: string) -> { read groups: { read [number]: Group } } = require

local function load(kind: string, name: string): Scenario
	return loadScenario("../../examples/gallery/" .. (if kind == "example" then "examples/" else "scenarios/") .. name)
end

local function groups(name: string): { read [number]: Group }
	return loadGroups("../../examples/gallery/scenarios/" .. name).groups
end

return { load = load, groups = groups }
