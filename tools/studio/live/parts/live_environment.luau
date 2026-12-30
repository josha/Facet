--!strict
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local storage = game:GetService("ReplicatedStorage")
local loadVerify: (Instance) -> VerifyModule = require
local loadVerifyRoblox: (Instance) -> typeof(require("@verify/src/roblox")) = require
local loadStandardIcons: (ModuleScript) -> typeof(require("@repo/examples/standard_icons")) = require
type FacetModule = typeof(require("@repo/tools/typecheck/aliases").FacetModule)
type RobloxTypes = typeof(require("@repo/tools/typecheck/aliases").RobloxTypes)
type Context = typeof(require("@repo/tools/typecheck/live").Context)
type Environment = typeof(require("@repo/tools/typecheck/live").Environment)
type GalleryContext = typeof(require("@repo/tools/typecheck/live").GalleryContext)
type GalleryExtras = typeof(require("@repo/tools/typecheck/live").GalleryExtras)
type ThemeEntry = typeof(require("@repo/tools/typecheck/live").ThemeEntry)
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
type VerifyModule = typeof(require("@verify/src/core"))
type GalleryScreen = typeof(require("@repo/examples/gallery/client/screen"))
type Demo = typeof(require("@repo/examples/types").Demo)

export type Use = <T>(ReadOnlyValue<T>) -> T

local function virtualInput(): VirtualInput
	local virtual = game:GetService("UserInputService"):CreateVirtualInput()
	assert(virtual:IsA("VirtualInput"), "native virtual input is unavailable")
	return virtual
end
local StandardIcons = loadStandardIcons(storage:WaitForChild("FacetStandardIcons") :: ModuleScript)

local Verify = loadVerify(storage:WaitForChild("FacetVerify"):WaitForChild("core"))
local VerifyRoblox = loadVerifyRoblox(storage:WaitForChild("FacetVerify"):WaitForChild("roblox"))
export type ReportOptions = {
	read runId: string?,
	read progressToken: string?,
	read device: string?,
	read keepGallery: boolean?,
	read only: string?,
	read ids: { string }?,
}

local function robloxTypes(): RobloxTypes
	return {
		UDim = UDim,
		UDim2 = UDim2,
		Vector2 = Vector2,
		Vector3 = Vector3,
		Color3 = Color3,
		CFrame = CFrame,
		RaycastParams = RaycastParams,
		Rect = Rect,
		Enum = Enum,
		Font = Font,
		NumberRange = NumberRange,
		BrickColor = BrickColor,
		TweenInfo = TweenInfo,
		Path2DControlPoint = Path2DControlPoint,
		NumberSequence = NumberSequence,
		NumberSequenceKeypoint = NumberSequenceKeypoint,
		ColorSequence = ColorSequence,
		ColorSequenceKeypoint = ColorSequenceKeypoint,
		FloatCurveKey = FloatCurveKey,
	}
end

local function findScript(kind: string, name: string, ...: string): ModuleScript
	local source: Instance = if kind == "example"
		then storage:WaitForChild("FacetExamples")
		elseif kind == "reference" then storage:WaitForChild("FacetReference")
		else storage:WaitForChild("FacetScenarios")
	local target: Instance = source:WaitForChild(name)
	for _, child in { ... } do
		target = target:WaitForChild(child)
	end
	assert(target:IsA("ModuleScript"), name .. " is not a ModuleScript")
	return target
end

local function traceback(message: string): string
	return debug.traceback(message, 2)
end

local function round(value: number): number | string
	if value ~= value or value == math.huge or value == -math.huge then
		return tostring(value)
	end
	return math.floor(value * 100 + 0.5) / 100
end

local function encode(value: unknown): unknown
	if typeof(value) == "Vector2" then
		return { round(value.X), round(value.Y) }
	elseif typeof(value) == "UDim2" then
		return { value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset }
	elseif typeof(value) == "UDim" then
		return { value.Scale, value.Offset }
	elseif typeof(value) == "EnumItem" then
		return tostring(value)
	elseif type(value) == "number" then
		return round(value)
	elseif type(value) == "table" then
		local out: { [unknown]: unknown } = {}
		for key, item in value do
			out[key] = encode(item)
		end
		return out
	elseif typeof(value) == "Instance" then
		return value:GetFullName()
	end
	return value
end

local function themeModules(Facet: FacetModule): { ThemeEntry }
	local list: { ThemeEntry } = {
		{
			name = "Neutral",
			package = assert((Facet.themes.define(StandardIcons.apply(Facet.themes.neutralPackage())))),
		},
	}
	local folder = storage:FindFirstChild("FacetThemes")
	local found: { ThemeEntry } = {}
	if folder then
		for _, module in folder:GetChildren() do
			if module:IsA("ModuleScript") then
				local ok, definition = pcall(require, module)
				if
					ok
					and type(definition) == "table"
					and not definition.testOnly
					and type(definition.build) == "function"
				then
					local built, package = pcall(definition.build, Facet.themes)
					if built and package then
						table.insert(found, { name = module.Name, package = StandardIcons.apply(package) })
					end
				end
			end
		end
	end
	table.sort(found, function(a: ThemeEntry, b: ThemeEntry)
		return a.name < b.name
	end)
	for _, entry in found do
		table.insert(list, entry)
	end
	return list
end

local function environment(): Environment
	local camera = workspace.CurrentCamera
	local inset = GuiService:GetGuiInset()
	return {
		viewport = { round(camera.ViewportSize.X), round(camera.ViewportSize.Y) },
		guiInset = { round(inset.X), round(inset.Y) },
		preferredTextSize = tostring(GuiService.PreferredTextSize),
		preferredTransparency = GuiService.PreferredTransparency,
		reducedMotion = GuiService.ReducedMotionEnabled,
		touch = game:GetService("UserInputService").TouchEnabled,
		preferredInput = tostring(game:GetService("UserInputService").PreferredInput),
		studio = RunService:IsStudio(),
		version = version(),
		stamp = workspace:GetAttribute("Facet_SourceStamp"),
	}
end

local function demos(screen: GalleryScreen): { Demo }
	local list = screen.list()
	local added = workspace:GetAttribute("Facet_Demos")
	if type(added) == "string" then
		for _, demo in HttpService:JSONDecode(added) do
			table.insert(list, demo)
		end
	end
	return list
end

local function extend(context: Context, extras: GalleryExtras): GalleryContext
	local fields = (context :: unknown) :: { [string]: unknown }
	fields.show, fields.dispatch, fields.environmentFacts = extras.show, extras.dispatch, extras.environmentFacts
	return fields :: GalleryContext
end

return {
	StandardIcons = StandardIcons,
	Verify = Verify,
	VerifyRoblox = VerifyRoblox,
	demos = demos,
	encode = encode,
	environment = environment,
	extend = extend,
	findScript = findScript,
	robloxTypes = robloxTypes,
	themeModules = themeModules,
	traceback = traceback,
	virtualInput = virtualInput,
}
