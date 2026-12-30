--!strict
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")
local context = require("../src/ui/context")
local engineLib = require("./lib/native_engine")
local function wrappedLabel(t: Verify.Context, lines: () -> number)
	local engine = engineLib.new()
	local runtime = Facet.Roblox.createRuntime(engine)
	local service: TextService = engine.new("TextService")
	engine.environment.fake("TextService.GetTextBoundsAsync", function(_self: unknown, params: GetTextBoundsParams)
		return engine.types.Vector2.new(params.Width, lines() * params.Size)
	end)
	local ctx = context(Facet.Compose, runtime, { types = engine.types, services = { TextService = service } })
	local D2, E = engine.types.UDim2, engine.types.Enum
	local text = Facet.Compose.cell("A caption that wraps")
	local function mount(floor: string?, inset: number?): TextButton
		local label: TextButton = engine.new("TextButton")
		local stop = runtime.mount(function()
			runtime.decorate(label, {
				Text = text,
				TextWrapped = true,
				TextSize = 20,
				Size = D2.fromScale(1, 0),
				AutomaticSize = E.AutomaticSize.Y,
			})
			if floor then
				local limit = engine.new("UISizeConstraint")
				limit.Name = floor
				limit.Parent = label
			end
			if inset then
				local padding = engine.new("UIPadding")
				padding.PaddingTop = engine.types.UDim.new(0, inset)
				padding.PaddingBottom = engine.types.UDim.new(0, inset)
				padding.Parent = label
			end
			engine.environment.poke(
				VerifyRoblox.assertInstance(label),
				"AbsoluteSize",
				engine.types.Vector2.new(200, 20)
			)
			ctx.textLayout(label)
			return label
		end, engine.new("ScreenGui"))
		t:defer(function()
			stop()
			runtime:dispose()
			t:expect(engine.census().connections):toBe(0)
		end)
		return label
	end
	return engine, text, mount
end

return {
	wrappedLabel = wrappedLabel,
}
