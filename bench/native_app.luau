--!strict

type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type RobloxTypes = typeof(require("@repo/tools/typecheck/aliases").RobloxTypes)
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
local Facet = require("../src")
local engineLib = require("../tests/lib/native_engine")

export type State = {
	Facet: Facet.Facet,
	Compose: Facet.ComposeModule,
	runtime: Facet.Runtime,
	Host: RobloxHost,
	UI: Facet.Controls,
	engine: engineLib.Engine,
	target: Folder,
	textService: TextService?,
	read guiService: GuiService?,
	types: RobloxTypes,
	viewport: { w: number, h: number },
	frame: (number?) -> (),
	dispose: () -> (),
}
export type Options = { textService: boolean?, viewport: { w: number, h: number }? }
return function(options: Options?): State
	local opts: Options = options or {}
	local measured = opts.textService == true
	local engine = engineLib.new(if measured
		then {
			textFits = function()
				return true
			end,
		}
		else nil)
	local elapsed = 0
	engine.clock = function()
		return elapsed
	end
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local target = engine.new("Folder")
	local textService: TextService? = nil
	if measured then
		textService = engine.new("TextService")
		engine.environment.fake(
			"TextService.GetTextBoundsAsync",
			function(_service: unknown, params: GetTextBoundsParams): Vector2
				return engine.types.Vector2.new(#params.Text * params.Size * 0.5, params.Size)
			end
		)
	end
	local root = Facet.Compose.createRootOwner(function()
		runtime.adopt(target)
	end, runtime.reactor)
	return {
		Facet = Facet,
		Compose = Facet.Compose,
		runtime = runtime,
		Host = (runtime.constructors :: unknown) :: RobloxHost,
		UI = Facet.controls(runtime, {
			types = engine.types,
			services = if textService then { TextService = textService } else nil,
		}),
		textService = textService,
		engine = engine,
		target = target,
		types = engine.types,
		viewport = opts.viewport or { w = 800, h = 600 },
		frame = function(dt: number?)
			elapsed += dt or 1 / 60
			engine.heartbeat:Fire(dt or 1 / 60)
		end,
		dispose = function()
			root.dispose()
			runtime:dispose()
			assert(#target:GetChildren() == 0, "benchmark leaked mounted nodes")
		end,
	}
end
