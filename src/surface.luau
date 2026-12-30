--!strict
local Compose = require("./vendor/compose/src/core")
local ComposeDesign = require("./vendor/compose/src/design/types")
local FacetDesign = require("./design/types")
local SurfaceTypes = require("./surface_types")
local ControlTypes = require("./ui/control_types")
local AppTypes = require("./ui/app_types")
local updateStyleTags = require("./ui/style_tags")
local boundRoblox = require("./ui/bound_roblox")
local createControls: ControlTypes.Factory = require("./ui")
local bindThemes = require("./ui/themes")
local createApp = require("./ui/app")
local civilDate = require("./ui/civil_date")
local arithmetic = require("./ui/arithmetic")
local adaptive = require("./ui/adaptive")
local gamepadContention = require("./ui/gamepad_contention")
local pathShapes = require("./ui/nav_path_shapes")
local richText = require("./ui/rich_text")
local format = require("./ui/format")
local freeze = require("./ui/freeze")

type ComposeModule = SurfaceTypes.ComposeModule
type ComposeRobloxModule = SurfaceTypes.ComposeRobloxModule
type DesignModule = SurfaceTypes.DesignModule
type DesignEditorModule = SurfaceTypes.DesignEditorModule
type DesignModules = SurfaceTypes.DesignModules
type DesignKit = SurfaceTypes.DesignKit
type DesignStudioOptions = FacetDesign.StudioOptions
type DesignStudioEditorKit = FacetDesign.StudioEditorKit
type DesignContext = FacetDesign.Context
type StyleTags = SurfaceTypes.StyleTags
type Runtime = Compose.Runtime
type Use = Compose.Use
type Controls = ControlTypes.Controls
type ControlOptions = ControlTypes.Config
type App = AppTypes.App
type AppOptions = AppTypes.AppOptions

local loadedStudio: typeof(require("./surface_studio"))? = nil
local COMPOSE_MINIMUM = "0.9.0"
local USED = {
	"boundary",
	"cell",
	"cleanup",
	"createContext",
	"createFocusScope",
	"createPool",
	"createSharedResource",
	"currentOwner",
	"focusNeighbor",
	"formula",
	"fragment",
	"isValue",
	"keyed",
	"portal",
	"presence",
	"sharedCell",
	"show",
	"static",
	"switch",
	"watch",
	"withOwner",
	"withRootOwner",
}

local recipes: { arithmetic: { parse: (unknown) -> number? } } =
	freeze({ arithmetic = freeze({ parse = arithmetic.parse }) })
local INPUT_PRIORITY = table.freeze({ belowControls = 25, aboveFacet = 12000 })

local wrappedHosts: { [unknown]: unknown } = {}
setmetatable(wrappedHosts, { __mode = "ks" })
local function wrapHost(raw: { [string]: (unknown) -> unknown }): unknown
	local cached = wrappedHosts[raw]
	if cached == nil then
		cached = table.freeze(setmetatable({}, {
			__index = raw,
			__call = function(
				_: unknown,
				className: string,
				props: { [unknown]: unknown }?,
				children: { unknown }?
			): unknown
				local ctor = raw[className]
				assert(type(ctor) == "function", `Facet.host: unknown Roblox class '{tostring(className)}'`)
				local merged: { [unknown]: unknown } = if type(props) == "table" then table.clone(props) else {}
				if type(children) == "table" then
					local count = #merged
					for index = 1, #children do
						merged[count + index] = children[index]
					end
				end
				return ctor(merged)
			end,
		}))
		wrappedHosts[raw] = cached
	end
	return cached
end

local checkedCores: { [unknown]: true } = setmetatable({}, { __mode = "ks" })
local function verify(core: ComposeModule, found: unknown, composeVersion: string, version: string, mounted: boolean)
	if not checkedCores[core] then
		if found ~= composeVersion then
			require("./ui/compose_version")(found, COMPOSE_MINIMUM, composeVersion, version, mounted, 5)
		end
		checkedCores[core] = true
	end
end

local function create(
	core: ComposeModule,
	fields: { [string]: unknown },
	roblox: ComposeRobloxModule,
	designModules: DesignModules?,
	version: string,
	composeCommit: string,
	composeVersion: string
)
	verify(core, fields.version, composeVersion, version, false)
	for _, name in USED do
		if type(fields[name]) ~= "function" then
			error(
				`Facet.bind: this Compose has no function '{name}'. Facet {version} supports Compose `
					.. `{string.sub(composeCommit, 1, 7)} and later commits that keep the functions Facet uses.`,
				3
			)
		end
	end
	if type(roblox) ~= "table" or type(roblox.createRuntime) ~= "function" then
		error("Facet.bind: pass the Compose Roblox module from the same Compose copy as the second argument", 3)
	end
	if designModules ~= nil then
		local Design = if type(designModules) == "table" then designModules.design else nil
		if type(Design) ~= "table" or type(Design.extend) ~= "function" or type(Design.document) ~= "table" then
			error(
				"Facet.bind: the third argument is { design = ComposeDesign, editor = function() return ComposeDesignEditor end? } from the same Compose copy",
				3
			)
		end
		if designModules.editor ~= nil and type(designModules.editor) ~= "function" then
			error(
				"Facet.bind: editor is a function that returns the Compose Design editor module, so only Studio loads it",
				3
			)
		end
	end
	boundRoblox.set(core, roblox)
	local themes = bindThemes(core)
	local readTags = require("./ui/input_read")(core.isValue)
	local function tag<T>(instance: T, tags: StyleTags): T
		if typeof(instance) == "Instance" then
			local tagged: Instance = instance
			local previous: { [string]: true } = {}
			local function apply(current: string | { string })
				previous = updateStyleTags(tagged, current, previous)
				if next(previous) ~= nil and tagged:IsA("GuiObject") and tagged:HasTag("facet-layout") then
					tagged:ResetPropertyToDefault("BackgroundTransparency")
					tagged:ResetPropertyToDefault("BorderSizePixel")
				end
			end
			if core.isValue(tags) or type(tags) == "function" then
				core.watch(function(use: Use)
					apply(readTags<<string | { string }>>(tags, use))
				end)
			else
				apply(readTags<<string | { string }>>(tags))
			end
		end
		return instance
	end
	local function controls(runtime: Runtime, options: ControlOptions?): Controls
		return createControls(core, runtime, options)
	end
	local function designModule(): DesignModule
		return if designModules ~= nil then designModules.design else require("./vendor/compose/src/design")
	end
	local loadedEditor: DesignEditorModule? = nil
	local editorLoader: (() -> DesignEditorModule)? = if designModules ~= nil then designModules.editor else nil
	local function designEditor(load: () -> DesignEditorModule)
		if type(load) ~= "function" then
			error("Facet.designEditor: pass a function that returns the Compose Design editor module", 2)
		end
		editorLoader = load
		loadedEditor = nil
	end
	local function loadEditor(): DesignEditorModule
		local load = editorLoader
		if load == nil then
			error(
				"Facet: no Design editor. Call Facet.designEditor(function() return ComposeDesignEditor end) in the authoring host, or pass editor = function() return ComposeDesignEditor end in the third Facet.bind argument",
				4
			)
		end
		local loaded = load()
		if type(loaded) ~= "table" or type(loaded.create) ~= "function" then
			error("Facet: the editor function must return the Compose Design editor module", 4)
		end
		return loaded
	end
	local function editorModule(): DesignEditorModule
		local editor = loadedEditor or loadEditor()
		loadedEditor = editor
		return editor
	end
	local function roblox3DSchema(): ComposeDesign.Library
		return require("./vendor/compose/src/design/roblox-3d-library").schema()
	end
	local designKit: DesignKit? = nil
	local function design(): DesignKit
		local kit = designKit
		if kit == nil then
			local FacetDesignModule = require("./design")
			local Design = designModule()
			local dependencies = { core = core, design = Design, roblox3DSchema = roblox3DSchema }
			local made: DesignKit = freeze({
				Design = Design,
				library = function(context: DesignContext): ComposeDesign.Library
					return FacetDesignModule.library(context, dependencies)
				end,
				controls = FacetDesignModule.controls,
				seeds = FacetDesignModule.seeds,
				motion = FacetDesignModule.motion,
			})
			designKit = made
			return made
		end
		return kit
	end
	local function composeDesign(options: DesignStudioOptions?): DesignStudioEditorKit
		local editor = editorModule()
		local mountStudio = loadedStudio or require("./surface_studio")
		loadedStudio = mountStudio
		return mountStudio(core, roblox, editor, designModule, controls, design, tag, themes, options)
	end
	return {
		design = design,
		composeDesign = composeDesign,
		designEditor = designEditor,
		tag = tag,
		present = function<T>(active: Compose.Value<T?>, value: T): Compose.Value<boolean>
			local open = core.cell(active:peek() == value)
			core.watch(function(use: Use)
				local matched = use(active) == value
				if open:peek() ~= matched then
					open:set(matched)
				end
			end)
			core.watch(function(use: Use)
				local want = use(open)
				if want and active:peek() ~= value then
					active:set(value)
				elseif not want and active:peek() == value then
					active:set(nil)
				end
			end)
			return open
		end,
		controls = controls,
		app = function(options: AppOptions?): App
			return createApp(core, roblox, createControls, themes, options)
		end,
		themes = themes,
		civilDate = civilDate,
		adaptive = adaptive,
		gamepadContention = gamepadContention,
		pathShapes = pathShapes,
		richText = richText,
		format = format,
		recipes = recipes,
		inputPriority = INPUT_PRIORITY,
	}
end

return { create = create, verify = verify, wrapHost = wrapHost }
