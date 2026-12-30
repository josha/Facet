--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	local Facet = require("../src")
	local Kit = require("./facet_compose_library_fixtures").Kit
	local Design = require("./facet_compose_library_fixtures").Design
	local engines = require("./lib/native_engine")
	type Context = { UI: Facet.Controls, types: typeof(engines.new().types), runtime: Facet.Runtime }
	local mount = require("./facet_compose_library_fixtures").mount
	local live = require("./facet_compose_library_fixtures").live
	local case = Cases.harness(verifyHarness, "facet_compose_library::")
	local sceneProperties = require("./facet_compose_library_scene_fixtures").sceneProperties

	for className, properties in sceneProperties do
		verifyHarness:case("authors native scene properties for " .. className, {
			id = "facet_compose_library::authors native scene properties for " .. className,
			run = function(test: Verify.Context)
				local amount = Facet.Compose.cell<<Facet.DesignLiteral?>>(0.4)
				local target: { [string]: unknown }? = nil
				test:defer(mount(function(ctx: Context): unknown
					local Host = ctx.runtime.constructors
					local library = Kit.library({
						UI = ctx.UI,
						types = ctx.types,
						space = "3d",
						host = function(name: string, layer: string, props: { [unknown]: unknown }): unknown
							return Host[name](props, layer)
						end,
					})
					local value = Design.document.new("SceneProperties", library, "Part")
					local id = "n1"
					if className ~= "Part" then
						value, id = Design.document.insert(value, library, id, className)
					end
					for key, literal in properties do
						value = Design.document.change(value, library, id, key, { literal = literal })
					end
					value = Design.document.setContract(value, library, {
						inputs = { { id = "amount", kind = "readable", type = "number" } },
						outputs = {},
					})
					local liveProperty = if className == "Part"
						then "Reflectance"
						elseif className == "PointLight" or className == "SurfaceLight" then "Brightness"
						else "Transparency"
					value = Design.document.change(value, library, id, liveProperty, { input = "amount" })
					local code = Design.emit(value, library)
					Verify.expect(Design.emit(Design.parse(code, library), library)):toBe(code)
					local built = Design.render(value, library, { bindings = { amount = { readable = amount } } })
					assert(typeof(built) == "Instance")
					local node = if className == "Part" then built else assert(built:FindFirstChildWhichIsA(className))
					local actual = Nodes.fields(node)
					for key, literal in properties do
						local expected: unknown = if key == liveProperty then 0.4 else literal
						if key == "Color" or key == "Color3" then
							expected = ctx.types.Color3.fromHex("123456")
						elseif key == "Shape" then
							expected = ctx.types.Enum.PartType.Ball
						elseif key == "Face" then
							expected = if literal == "Top"
								then ctx.types.Enum.NormalId.Top
								else ctx.types.Enum.NormalId.Front
						end
						Verify.expect(actual[key]):toBe(expected)
					end
					target = actual
					return built
				end).dispose)
				amount:set(0.7)
				local key = if className == "Part"
					then "Reflectance"
					elseif className == "PointLight" or className == "SurfaceLight" then "Brightness"
					else "Transparency"
				Verify.expect(assert(target)[key]):toBe(0.7)
			end,
		})
	end

	case("round trips and mounts bound gradient sequences", function(test: Verify.Context)
		test:defer(mount(function(ctx: Context): unknown
			local Host = ctx.runtime.constructors
			local library = Kit.library({
				UI = ctx.UI,
				types = ctx.types,
				host = function(name: string, layer: string, props: { [unknown]: unknown }): unknown
					return Host[name](props, layer)
				end,
			})
			local panel = Design.document.new("TintedPanel", library, "Frame")
			local doc, id = Design.document.insert(panel, library, "n1", "UIGradient")
			doc = Design.document.setContract(doc, library, {
				inputs = {
					{
						id = "tint",
						kind = "value",
						type = "record",
						luauType = "ColorSequence",
						required = true,
					},
					{
						id = "fade",
						kind = "value",
						type = "record",
						luauType = "NumberSequence",
						required = true,
					},
				},
				outputs = {},
			})
			doc = Design.document.change(doc, library, id, "Color", { input = "tint" })
			doc = Design.document.change(doc, library, id, "Transparency", { input = "fade" })
			local source = Design.emit(doc, library)
			local parsed = Design.parse(source, library)
			Verify.expect(Design.emit(parsed, library)):toBe(source)
			local tint =
				ctx.types.ColorSequence.new(ctx.types.Color3.fromHex("113344"), ctx.types.Color3.fromHex("F0C050"))
			local fade = ctx.types.NumberSequence.new(0.1, 0.8)
			local built = Design.render(parsed, library, {
				bindings = { tint = { value = tint }, fade = { value = fade } },
			})
			assert(typeof(built) == "Instance")
			local gradient = assert(built:FindFirstChildWhichIsA("UIGradient"))
			Verify.expect(gradient.Color):toBe(tint)
			Verify.expect(gradient.Transparency):toBe(fade)
			return built
		end).dispose)
	end)

	case("keeps native TextSize live beside a typography role", function(test: Verify.Context)
		local size = Facet.Compose.cell<<Facet.DesignLiteral?>>(23)
		local label: TextLabel? = nil
		test:defer(mount(function(ctx: Context): unknown
			local library = live(ctx)
			local value = Design.document.new("SizedText", library, "Text")
			value = Design.document.setContract(value, library, {
				inputs = { { id = "size", kind = "readable", type = "number" } },
				outputs = {},
			})
			value = Design.document.change(value, library, "n1", "textRole", { literal = "title" })
			value = Design.document.change(value, library, "n1", "textSize", { literal = 17 })
			value = Design.document.change(value, library, "n1", "TextSize", { input = "size" })
			local code = Design.emit(value, library)
			Verify.expect(string.find(code, "TextSize = props.size", 1, true) ~= nil):toBe(true)
			Verify.expect(Design.emit(Design.parse(code, library), library)):toBe(code)
			local built = Design.render(value, library, { bindings = { size = { readable = size } } })
			assert(typeof(built) == "Instance" and built:IsA("TextLabel"))
			Verify.expect(built:HasTag("facet-type-title")):toBe(true)
			Verify.expect(built.TextSize):toBe(23)
			label = built
			local Host = ctx.runtime.constructors
			local sheet =
				Facet.themes.createStyleSheet(ctx.runtime, Facet.themes.neutralPackage(), { types = ctx.types })
			return Host.Frame { sheet, Host.StyleLink { StyleSheet = Facet.Compose.static(sheet) }, built }
		end).dispose)
		Verify.expect(assert(label):GetStyled("TextSize")):toBe(23)
		size:set(31)
		Verify.expect(assert(label).TextSize):toBe(31)
		Verify.expect(assert(label):GetStyled("TextSize")):toBe(31)
	end)

	case("renders authored page templates in the preview", function(test: Verify.Context)
		test:defer(mount(function(ctx: Context): unknown
			local library = live(ctx)
			for _, kind in { "PageView", "TabView" } do
				local field = if kind == "PageView" then "pages" else "tabs"
				local value = Design.document.new("Guide", library, kind)
				value.root.children = {
					{
						id = "n2",
						kind = "Text",
						name = "Lesson",
						props = { text = { literal = "First step" } },
						children = {},
					},
				}
				value.nextId = 3
				value.root.props[field] =
					{ literal = { { id = "first", label = "Start", content = { ["$template"] = "n2" } } } }
				local preview = Design.render(Design.parse(Design.emit(value, library), library), library)
				assert(typeof(preview) == "Instance")
				local found = false
				for _, node in preview:GetDescendants() do
					if node:IsA("TextLabel") and node.Text == "First step" then
						found = true
					end
				end
				Verify.expect(found):toBe(true)
			end
			return ctx.runtime.constructors.Frame {}
		end).dispose)
	end)

	verifyHarness:case("respects omitted and explicit labels on icon buttons in the preview", {
		id = "facet_compose_library::icon button label parity",
		run = function(test: Verify.Context)
			test:defer(mount(function(ctx: Context): unknown
				local library = live(ctx)
				local value = Design.document.new("Inbox", library, "Button")
				value = Design.document.change(value, library, "n1", "icon", { literal = "chat" })
				value = Design.document.change(value, library, "n1", "name", { literal = "Chat" })
				for _, worded in { false, true } do
					value = Design.document.change(
						value,
						library,
						"n1",
						"label",
						if worded then { literal = "Continue" } else nil
					)
					local preview = Design.render(Design.parse(Design.emit(value, library), library), library)
					assert(typeof(preview) == "Instance")
					local found = false
					for _, node in preview:GetDescendants() do
						if node:IsA("TextLabel") and node.Text == "Continue" then
							found = true
						end
					end
					Verify.expect(found):toBe(worded)
				end
				return ctx.runtime.constructors.Frame {}
			end).dispose)
		end,
	})

	case("keeps an authored textSize role or size without the default textRole", function(test: Verify.Context)
		local built: { TextLabel } = {}
		test:defer(mount(function(ctx: Context): unknown
			local library = live(ctx)
			local Host = ctx.runtime.constructors
			local sizes: { Facet.DesignLiteral } = { "heading", 19 }
			for _, size in sizes do
				local value = Design.document.new("SizedText", library, "Text")
				value = Design.document.change(value, library, "n1", "text", { literal = "turn" })
				value = Design.document.change(value, library, "n1", "textRole", nil)
				value = Design.document.change(value, library, "n1", "textSize", { literal = size })
				for _ = 1, 2 do
					local label = Design.render(value, library)
					assert(typeof(label) == "Instance" and label:IsA("TextLabel"))
					table.insert(built, label)
				end
			end
			return Host.Frame {}
		end).dispose)
		Verify.expect(#built):toBe(4)
		Verify.expect(built[1]:HasTag("facet-type-heading")):toBe(true)
		Verify.expect(built[2]:HasTag("facet-type-body")):toBe(false)
		Verify.expect(built[3].TextSize):toBe(19)
		Verify.expect(built[4]:HasTag("facet-type-body")):toBe(false)
	end)

	case("offers textAlign and direction and not the native fields that UI.Text refuses", function(test: Verify.Context)
		test:defer(mount(function(ctx: Context): unknown
			local library = live(ctx)
			for _, kind in { "Text", "Timer", "Typewriter" } do
				local fields = library.kinds[kind].fields
				Verify.expect(`{kind} {fields.TextXAlignment == nil} {fields.TextDirection == nil}`)
					:toBe(`{kind} true true`)
			end
			Verify.expect(library.kinds.Text.fields.textAlign.type):toBe("choice")
			Verify.expect(library.kinds.Text.fields.direction.type):toBe("choice")
			return ctx.runtime.constructors.Frame {}
		end).dispose)
	end)

	case("binds tag lists until the Compose owner is disposed", function(test: Verify.Context)
		local tags = Facet.Compose.cell({ "consumer-owned", "first", "second" })
		local direct = Facet.Compose.cell<<string | { string }>>("direct")
		local evaluations = 0
		local node: Frame? = nil
		local mounted = mount(function(ctx: Context): unknown
			local frame = ctx.UI.HStack {}
			Facet.tag(frame, "consumer-owned")
			Facet.tag(frame, { "fixed" })
			Facet.tag(frame, direct)
			Facet.tag(frame, function(use: Facet.Use): { string }
				evaluations += 1
				return use(tags)
			end)
			node = frame
			return frame
		end)
		test:defer(mounted.dispose)
		local frame = assert(node)
		Verify.expect(frame:HasTag("first")):toBe(true)
		Verify.expect(frame:HasTag("second")):toBe(true)
		Verify.expect(frame:HasTag("direct")):toBe(true)
		direct:set({ "updated" })
		Verify.expect(frame:HasTag("direct")):toBe(false)
		Verify.expect(frame:HasTag("updated")):toBe(true)
		tags:set({ "second", "third" })
		Verify.expect(frame:HasTag("first")):toBe(false)
		Verify.expect(frame:HasTag("second")):toBe(true)
		Verify.expect(frame:HasTag("third")):toBe(true)
		tags:set({})
		Verify.expect(frame:HasTag("second")):toBe(false)
		Verify.expect(frame:HasTag("third")):toBe(false)
		Verify.expect(frame:HasTag("consumer-owned")):toBe(true)
		Verify.expect(frame:HasTag("fixed")):toBe(true)
		mounted.dispose()
		local stoppedAt = evaluations
		tags:set({ "late" })
		Verify.expect(evaluations):toBe(stoppedAt)
	end)

	case("accepts emitted bound tag formulas and replaces owned tags", function(test: Verify.Context)
		local current = Facet.Compose.cell({ id = "rail", paint = "rail-hot" })
		local rail: Frame? = nil
		test:defer(mount(function(ctx: Context): unknown
			local library = live(ctx)
			local value = Design.document.new("Rail", library, "HStack")
			value = Design.document.setContract(value, library, {
				inputs = {
					{
						id = "rails",
						kind = "readable",
						type = "list",
						fields = { { id = "id", type = "string" }, { id = "paint", type = "string" } },
					},
				},
				outputs = {},
			})
			local child
			value, child = Design.document.insert(value, library, "n1", "HStack")
			value = Design.document.bind(value, library, "n1", { from = "rails", key = "id" })
			value = Design.document.bindTags(value, library, child, { item = "paint" })
			local code = Design.emit(value, library)
			Verify.expect(string.find(code, "return use(current).paint", 1, true) ~= nil):toBe(true)
			Verify.expect(Design.emit(Design.parse(code, library), library)):toBe(code)
			local node = ctx.UI.HStack "Rail" {}
			node:AddTag("consumer-owned")
			Verify.expect(Facet.tag(node, function(use: Facet.Use): string
				return use(current).paint
			end)):toBe(node)
			rail = node
			Verify.expect(node:HasTag("rail-hot")):toBe(true)
			return node
		end).dispose)
		current:set({ id = "rail", paint = "rail-cold" })
		local node = assert(rail)
		Verify.expect(node:HasTag("rail-hot")):toBe(false)
		Verify.expect(node:HasTag("rail-cold")):toBe(true)
		Verify.expect(node:HasTag("consumer-owned")):toBe(true)
	end)

	case("replaces bound input tags through public Design rendering", function(test: Verify.Context)
		local paint = Facet.Compose.cell<<Facet.DesignLiteral?>>("rail-hot")
		local rail: Instance? = nil
		test:defer(mount(function(ctx: Context): unknown
			local library = live(ctx)
			local value = Design.document.new("Rail", library, "HStack")
			value = Design.document.setContract(value, library, {
				inputs = { { id = "paint", kind = "readable", type = "string" } },
				outputs = {},
			})
			value = Design.document.bindTags(value, library, "n1", { input = "paint" })
			local code = Design.emit(value, library)
			Verify.expect(Design.emit(Design.parse(code, library), library)):toBe(code)
			local built = Design.render(value, library, { bindings = { paint = { readable = paint } } })
			assert(typeof(built) == "Instance")
			built:AddTag("consumer-owned")
			rail = built
			Verify.expect(built:HasTag("rail-hot")):toBe(true)
			return built
		end).dispose)
		paint:set("rail-cold")
		local node = assert(rail)
		Verify.expect(node:HasTag("rail-hot")):toBe(false)
		Verify.expect(node:HasTag("rail-cold")):toBe(true)
		Verify.expect(node:HasTag("consumer-owned")):toBe(true)
	end)

	case("authors NavBar trailing as content and a caller slot", function(test: Verify.Context)
		for _, form in { "child", "slot", "direct" } do
			test:defer(mount(function(ctx: Context): unknown
				if form == "direct" then
					local action = ctx.UI.Button "Action" { label = "Filter" }
					return ctx.UI.NavBar { title = "Collection", trailing = action }
				end
				local library = live(ctx)
				local value = Design.document.new("Navigation", library, "NavBar")
				if form == "child" then
					value = Design.document.content(value, library, "n1", "trailing", "Button")
				else
					value = Design.document.setContract(value, library, {
						inputs = { { id = "actions", kind = "value", type = "slot", required = true } },
						outputs = {},
					})
					value = Design.document.change(value, library, "n1", "trailing", { input = "actions" })
				end
				local code = Design.emit(value, library)
				Verify.expect(Design.emit(Design.parse(code, library), library)):toBe(code)
				local calls = 0
				local built = Design.render(value, library, {
					bindings = {
						actions = {
							slot = function(): unknown
								calls += 1
								return ctx.UI.Button "Action" { label = "Filter" }
							end,
						},
					},
				})
				assert(typeof(built) == "Instance")
				local trailing = assert(built:FindFirstChild("Trailing"))
				Verify.expect(trailing:FindFirstChildWhichIsA("TextButton") ~= nil):toBe(true)
				Verify.expect(calls):toBe(if form == "slot" then 1 else 0)
				return built
			end).dispose)
		end
	end)

	case("authors TextInput trailing as content and a caller slot", function(test: Verify.Context)
		for _, form in { "child", "slot" } do
			test:defer(mount(function(ctx: Context): unknown
				local library = live(ctx)
				local value = Design.document.new("Search", library, "TextInput")
				if form == "child" then
					value = Design.document.content(value, library, "n1", "trailing", "Button")
				else
					value = Design.document.setContract(value, library, {
						inputs = { { id = "find", kind = "value", type = "slot", required = true } },
						outputs = {},
					})
					value = Design.document.change(value, library, "n1", "trailing", { input = "find" })
				end
				local code = Design.emit(value, library)
				Verify.expect(Design.emit(Design.parse(code, library), library)):toBe(code)
				local calls = 0
				local built = Design.render(value, library, {
					bindings = {
						find = {
							slot = function(): unknown
								calls += 1
								return ctx.UI.Button "Find" { label = "Find" }
							end,
						},
					},
				})
				assert(typeof(built) == "Instance")
				Verify.expect(built:FindFirstChildWhichIsA("TextButton", true) ~= nil):toBe(true)
				Verify.expect(calls):toBe(if form == "slot" then 1 else 0)
				return built
			end).dispose)
		end
	end)
end
