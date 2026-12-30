--!strict
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local Facet = require("../src")
	local Kit = require("./facet_compose_library_fixtures").Kit
	local Design = require("./facet_compose_library_fixtures").Design
	local engines = require("./lib/native_engine")
	type Context = { UI: Facet.Controls, types: typeof(engines.new().types), runtime: Facet.Runtime }
	type Engine = typeof(engines.new())
	local mount = require("./facet_compose_library_fixtures").mount
	local designEnvironment = require("./facet_compose_library_fixtures").designEnvironment
	local offline = require("./facet_compose_library_fixtures").offline
	local anchoredCallout = require("./facet_compose_library_fixtures").anchoredCallout

	verifyHarness:case("round trips captured optional Callout references", function()
		local library = offline()
		local code = Design.emit(anchoredCallout(library), library)
		Verify.expect(string.find(code, "Facet.Value<GuiObject?>", 1, true) ~= nil):toBe(true)
		Verify.expect(string.find(code, "Facet.Compose.cell<<GuiObject?>>(nil)", 1, true) ~= nil):toBe(true)
		local parsed = Design.parse(code, library)
		Verify.expect(parsed.root.children[2].props.anchor.node):toBe(parsed.root.children[1].id)
		Verify.expect(Design.emit(parsed, library)):toBe(code)
	end)

	verifyHarness:case("keeps the authored Callout anchor in live rendering", function(test: Verify.Context)
		local received: Instance? = nil
		local trigger: unknown = nil
		test:defer(mount(function(ctx: Context): unknown
			local controls = setmetatable({
				Callout = function(props: Facet.CalloutSpec, name: string?): Frame
					received = props.anchor
					return ctx.UI.Callout(props, name)
				end,
			}, { __index = ctx.UI })
			local library = Kit.library({ UI = controls, types = ctx.types })
			return Design.render(anchoredCallout(library), library, {
				decorate = function(node: Facet.DesignNode, made: unknown)
					if node.name == "AuthoredTrigger" then
						trigger = made
					elseif node.kind == "Callout" then
						local root = VerifyRoblox.assertInstance(made)
						Verify.expect(root.Name):toBe("Callout")
					end
				end,
			})
		end).dispose)
		Verify.expect(received ~= nil):toBe(true)
		Verify.expect(received):toBe(trigger)
	end)

	verifyHarness:case("keeps the authored Callout anchor at every editor device stage", function(test: Verify.Context)
		local DesignEditor = require("../src/vendor/compose/design-editor")
		local editor: DesignEditor.Editor? = nil
		local runtime: Facet.Runtime? = nil
		local anchors: { unknown } = {}
		test:defer(mount(function(ctx: Context, engine: Engine): unknown
			runtime = ctx.runtime
			local controls = setmetatable({
				Callout = function(props: Facet.CalloutSpec, name: string?): Frame
					table.insert(anchors, props.anchor)
					return ctx.UI.Callout(props, name)
				end,
			}, { __index = ctx.UI })
			local library = Kit.library({ UI = controls, types = ctx.types })
			local host = ctx.UI.VStack "Editor" { width = "fill" }
			editor = DesignEditor.create(library, anchoredCallout(library), host, {
				runtime = ctx.runtime,
				environment = designEnvironment(ctx, engine),
				devices = DesignEditor.devices.all,
			})
			return host
		end).dispose)
		local opened = assert(editor)
		test:defer(opened.dispose)
		for _, device in DesignEditor.devices.all do
			Verify.expect(opened.execute({ action = "Device", id = device.id }).ok):toBe(true)
			assert(runtime):settle()
			Verify.expect(opened.session.problem:peek()):toBeNil()
			local frame = opened.canvas.current()
			Verify.expect(frame.device.id):toBe(device.id)
			local stage = assert(frame.stage)
			local trigger = VerifyRoblox.assertInstance(stage.nodes.n2)
			Verify.expect(trigger.Name):toBe("AuthoredTrigger")
			Verify.expect(table.find(anchors, trigger) ~= nil):toBe(true)
			local callout = VerifyRoblox.assertInstance(stage.nodes.n3)
			Verify.expect(callout.Name):toBe("Callout")
			Verify.expect(VerifyRoblox.assertInstance(stage.nodes.n1):FindFirstChild("CalloutAnchor", true)):toBeNil()
		end
	end)

	for _, mode in { "Sheet", "Dialog", "Toast", "ActionToast" } do
		verifyHarness:case(`resolves the presented {mode} surface inside its preview stage`, function()
			local presented = Facet.Compose.cell(true)
			local selected: unknown = nil
			local anchor: Instance? = nil
			local stage: Frame? = nil
			local resolve: ((unknown, Facet.Use) -> unknown)? = nil
			local function peek<T>(value: Facet.ReadOnlyValue<T>): T
				return value:peek()
			end
			local session = mount(function(ctx: Context): unknown
				local Host = Facet.host(ctx.runtime)
				local container = Host.Frame "DeviceStage" { Size = ctx.types.UDim2.fromOffset(480, 320) }
				stage = container
				local UI = Facet.controls(ctx.runtime, {
					types = ctx.types,
					motionLevel = "none",
					overlayParent = container,
					strictBuild = true,
				})
				local library = Kit.library({ UI = UI, types = ctx.types })
				resolve = assert(library.kinds[if mode == "ActionToast" then "Toast" else mode].selectionTarget)
				ctx.runtime.mount(function(): Instance
					local built: Frame
					if mode == "Sheet" then
						built = UI.Sheet {
							isPresented = presented,
							title = "Details",
							content = function(): Instance
								return UI.Text { text = "Details" }
							end,
						}
					elseif mode == "Dialog" then
						built = UI.Dialog { isPresented = presented, title = "Details", closeButton = false }
					else
						built = UI.Toast {
							isPresented = presented,
							onPresentedChange = function(value: boolean)
								presented:set(value)
							end,
							message = "Saved",
							duration = 0,
							action = if mode == "ActionToast"
								then { label = "Done", onActivate = function() end }
								else nil,
						}
					end
					anchor = built
					Facet.Compose.watch(function(use: Facet.Use)
						selected = assert(resolve)(built, use)
					end)
					return built
				end, container)
				return container
			end)
			local first = selected
			assert(typeof(first) == "Instance" and first:IsA("GuiObject"))
			Verify.expect(first == anchor):toBe(false)
			Verify.expect(first:IsDescendantOf(assert(stage))):toBe(true)
			Verify.expect(first.Name):toBe(
				if mode == "Sheet"
					then "SheetPanel"
					elseif mode == "Dialog" then "Panel"
					elseif mode == "Toast" then "ToastRow"
					else "Snack"
			)
			presented:set(false)
			Verify.expect(selected):toBeNil()
			presented:set(true)
			local reopened = selected
			assert(typeof(reopened) == "Instance" and reopened:IsA("GuiObject"))
			Verify.expect(reopened:IsDescendantOf(assert(stage))):toBe(true)
			Verify.expect(reopened == first):toBe(false)
			session.dispose()
			Verify.expect(assert(resolve)(anchor, peek)):toBeNil()
		end)
	end

	verifyHarness:suite("Facet library in Compose Design", function()
		require("./facet_compose_library_scene_properties")(verifyHarness)
		require("./facet_compose_library_capped_scroll")(verifyHarness)
		require("./facet_compose_library_text_input")(verifyHarness)
		require("./facet_compose_library_room")(verifyHarness, require("../src/design").controls)
		require("./facet_compose_library_controls")(verifyHarness)
		require("./facet_compose_library_game_views")(verifyHarness)
	end)
end
