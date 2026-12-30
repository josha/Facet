--!strict
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type FacetControls = Facet.Controls
type GlassBands = { width: number, height: number, top: number, left: number, bottom: number, right: number }
local engineLib = require("./lib/native_engine")
local PORTRAIT: GlassBands = { width = 390, height = 844, top = 106, left = 0, bottom = 34, right = 0 }
local function glassWorld(bands: GlassBands, build: (FacetControls) -> Frame)
	local engine = engineLib.new()
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local T = engine.types
	local gui = engine.new("GuiService")
	local service = VerifyRoblox.assertInstance(gui)
	local function guiInset(_self: VerifyRoblox.Instance): (Vector2, Vector2)
		return T.Vector2.new(bands.left, bands.top), T.Vector2.new(bands.right, bands.bottom)
	end
	local function insetArea(_self: VerifyRoblox.Instance, inset: Enum.ScreenInsets): Rect
		if inset == T.Enum.ScreenInsets.None then
			return T.Rect.new(0, 0, bands.width, bands.height)
		end
		return T.Rect.new(bands.left, bands.top, bands.width - bands.right, bands.height - bands.bottom)
	end
	engine.environment.fakeOn(service, "GetGuiInset", guiInset)
	engine.environment.fakeOn(service, "GetInsetArea", insetArea)
	engine.environment.poke(service, "TopbarInset", T.Rect.new(0, 0, bands.width, bands.top))
	local UI = Facet.controls(runtime, {
		types = T,
		guiService = gui,
		motionLevel = "none",
		services = { GuiService = gui },
	})
	local layer = engine.new("ScreenGui")
	layer.ScreenInsets = T.Enum.ScreenInsets.CoreUISafeInsets
	layer.ClipToDeviceSafeArea = true
	local wide, tall = bands.width - bands.left - bands.right, bands.height - bands.top - bands.bottom
	local safe = T.Vector2.new(wide, tall)
	engine.environment.poke(layer, "AbsoluteSize", safe)
	local built: Frame? = nil
	local stop = runtime.mount(function()
		local node = build(UI)
		built = node
		return node
	end, layer)
	local function poke(node: Instance, property: string, value: unknown)
		engine.environment.poke(VerifyRoblox.assertInstance(node), property, value)
	end
	return {
		T = T,
		layer = layer,
		root = assert(built),
		safe = safe,
		poke = poke,
		stop = function()
			stop()
			runtime:dispose()
		end,
	}
end

return {
	PORTRAIT = PORTRAIT,
	glassWorld = glassWorld,
}
