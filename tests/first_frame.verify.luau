--!strict
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local Facet = require("../src")
local firstFrame = require("../src/ui/first_frame")
local engineLib = require("./lib/native_engine")

type World = {
	screen: any,
	on: any,
	built: { card: any?, label: any? },
	styled: { value: boolean },
	frame: () -> (),
	probes: () -> number,
	stop: () -> (),
}

local function world(): World
	local styled = { value = false }
	local engine = engineLib.new({
		lenientProperties = true,
		getStyled = function(object: any, property: string): unknown
			if property == "BackgroundTransparency" and styled.value and object.Name == "FacetFirstFrame" then
				return firstFrame.STYLED
			end
			return object[property]
		end,
	})
	local runtime = Facet.Roblox.createRuntime(engine)
	local Host = Facet.host(runtime)
	local C = Facet.Compose
	local screen = engine.new("ScreenGui")
	local on = C.cell(false)
	local built: { card: any?, label: any? } = {}
	local stopMount = runtime.mount(function(): any
		return Host.Frame("Live")({
			C.show(on, function(): any
				local label = Host.TextLabel({ Text = "Karts coming" })
				local card = Host.Frame("Card")({ label })
				built.card, built.label = card, label
				return card
			end),
		})
	end, screen)
	local stopWatch = firstFrame.watch(runtime, screen)
	local function probes(): number
		local count = 0
		for _, child in screen:GetDescendants() do
			if child.Name == "FacetFirstFrame" then
				count += 1
			end
		end
		return count
	end
	return {
		screen = screen,
		on = on,
		built = built,
		styled = styled,
		frame = function()
			engine.heartbeat:Fire(1 / 60)
		end,
		probes = probes,
		stop = function()
			stopWatch()
			stopMount()
		end,
	}
end

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect

	describe("first frame", function()
		it("holds a subtree shown into a live tree until the engine has styled it", {
			id = "first_frame::first frame::holds a subtree shown into a live tree until the engine has styled it",
			run = function()
				local w = world()
				w.on:set(true)
				local card = assert(w.built.card)
				expect(card.Visible):toBe(false)
				expect(assert(w.built.label).Visible):toBe(true)
				expect(w.probes()):toBe(1)
				expect(firstFrame.holding(w.built.label)):toBe(true)
				w.frame()
				expect(card.Visible):toBe(false)
				w.styled.value = true
				w.frame()
				expect(card.Visible):toBe(true)
				expect(w.probes()):toBe(0)
				expect(firstFrame.holding(w.built.label)):toBe(false)
				w.stop()
			end,
		})

		it("keeps an author's show that arrives during the hold for the reveal", {
			id = "first_frame::first frame::keeps an author's show that arrives during the hold for the reveal",
			run = function()
				local w = world()
				w.on:set(true)
				local card = assert(w.built.card)
				card.Visible = true
				expect(card.Visible):toBe(false)
				w.styled.value = true
				w.frame()
				expect(card.Visible):toBe(true)
				w.stop()
			end,
		})

		it("reveals after a bounded number of frames when nothing styles the probe", {
			id = "first_frame::first frame::reveals after a bounded number of frames when nothing styles the probe",
			run = function()
				local w = world()
				w.on:set(true)
				local card = assert(w.built.card)
				for _ = 1, firstFrame.LIMIT - 1 do
					w.frame()
				end
				expect(card.Visible):toBe(false)
				w.frame()
				expect(card.Visible):toBe(true)
				expect(w.probes()):toBe(0)
				w.stop()
			end,
		})

		it("does not hold a subtree mounted before the screen is watched or one already hidden", {
			id = "first_frame::first frame::does not hold a subtree mounted before the screen is watched or one already hidden",
			run = function()
				local w = world()
				local live = w.screen:FindFirstChild("Live")
				expect(live.Visible):toBe(true)
				w.on:set(true)
				w.styled.value = true
				w.frame()
				w.on:set(false)
				w.on:set(true)
				expect(assert(w.built.card).Visible):toBe(false)
				w.frame()
				expect(assert(w.built.card).Visible):toBe(true)
				w.stop()
			end,
		})
	end)
end
