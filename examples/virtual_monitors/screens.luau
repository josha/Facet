--!strict

type FacetModule = typeof(require("@repo/tools/typecheck/aliases").FacetModule)
type Runtime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
local modelModule = require("./model")
type Actions = modelModule.Actions
type Context = modelModule.Context
local screens = { CANVAS = { w = 920, h = 640 }, SHORT_HEIGHT = 500 }
screens.APPS = table.freeze({ "Discover", "Avatar", "Chat", "Flap" })

function screens.create(Facet: FacetModule, runtime: Runtime, actions: Actions)
	local discovery = require("./discovery")(Facet, runtime, actions, screens)
	local elements = discovery.details.chromeView.elements
	local Compose = elements.Compose
	local Host = elements.Host
	local model = elements.model
	local types = elements.types
	local D = elements.D
	local D2 = elements.D2
	local V2 = elements.V2
	local C3 = elements.C3
	local CF = elements.CF
	local E = elements.E
	local UI = elements.UI
	local rounded = elements.rounded
	local words = elements.words
	local quiet = elements.quiet
	local button = elements.button
	local measure = elements.measure
	local observeSize = elements.observeSize
	local collection = elements.collection
	local stage = elements.stage
	local panelShadow = elements.panelShadow
	local toastFor = elements.toastFor
	local shell = discovery.details.chromeView.shell
	local discoverContent = discovery.discoverContent
	local ctx: Context = {
		Facet = Facet,
		Compose = Compose,
		Host = Host,
		UI = UI,
		runtime = runtime,
		model = model,
		types = types,
		D = D,
		D2 = D2,
		V2 = V2,
		C3 = C3,
		CF = CF,
		E = E,
		words = words,
		quiet = quiet,
		button = button,
		stage = stage,
		observeSize = observeSize,
		measure = measure,
		collection = collection,
		actions = actions,
		rounded = rounded,
		panelShadow = panelShadow,
		toastFor = toastFor,
	}
	local function Discover(): Frame
		local collapsed = Compose.cell(false)
		return shell("Discover", function(region)
			return discoverContent(region, collapsed, function()
				return Host.InputBinding { KeyCode = E.KeyCode.Slash }
			end)
		end, collapsed)
	end
	local function Avatar(): Frame
		return shell("Avatar", function()
			return require("./avatar")(ctx)
		end)
	end
	local function Chat(): Frame
		return shell("Chat", function()
			return require("./chat")(ctx)
		end)
	end
	local function Flap(): Frame
		return shell("Flap", function()
			return require("./flap")(ctx), nil
		end)
	end
	local views: { [string]: () -> Instance } = { Discover = Discover, Avatar = Avatar, Chat = Chat, Flap = Flap }
	return views
end

return screens
