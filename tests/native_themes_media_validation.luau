--!strict
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local Compose = require("../src/vendor/compose/src/core")
local Facet = require("../src")
local ThemeTypes = require("../src/ui/theme_types")
local MediaTypes = require("../src/ui/media_types")
local MediaProps = require("../src/ui/media_props")
local InputProps = require("../src/ui/input_props")
local context = require("../src/ui/context")
local themes: ThemeTypes.Themes = require("../src/ui/themes")(Compose)
local Nodes = require("./lib/nodes")
local World = require("./lib/world")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local fresh = require("./native_themes_media_fixtures").fresh
	local mediaUI = require("./native_themes_media_fixtures").mediaUI
	local themeCell = require("./native_themes_media_fixtures").themeCell
	local contrastRatio = require("./native_themes_media_fixtures").contrastRatio
	local case = Cases.bdd(it, "native_themes_media::native themes and media::")

	case("rejects malformed type roles and unknown shadow presets, and repairs unreadable selected labels", function()
		local typed = themes.neutralPackage()
		local roles = Nodes.fields(typed.metrics.typography)
		roles.body = 5
		expect((select(2, themes.define(typed))).ok):toBe(false)
		local shadowed = themes.neutralPackage()
		shadowed.chrome = { control = { kind = "native", shadow = "floating" } }
		expect((select(2, themes.define(shadowed))).ok):toBe(false)
		local selected = themes.neutralPackage()
		local palette = selected.style.themes[1]
		palette.extra = if palette.extra then table.clone(palette.extra) else {}
		assert(palette.extra).controlSelected = { r = 0.9, g = 0.9, b = 0.92 }
		local mended, mending = themes.define(selected)
		expect(mending.ok):toBe(true)
		local mendedExtra = assert(assert(mended).style.themes[1].extra)
		expect(contrastRatio(assert(mendedExtra.onSelected), assert(mendedExtra.controlSelected)) >= 4.5):toBe(true)
		local told = false
		for _, note in mending.advice do
			told = told or World.mentions(note.message, "onSelected")
		end
		expect(told):toBeTrueWith("the report does not say that onSelected changed")
		local valid = themes.neutralPackage()
		valid.chrome = { control = { kind = "native", shadow = "raised" } }
		expect((select(2, themes.define(valid))).ok):toBe(true)
	end)

	case("validates the dimensions and overlap of panel arrow artwork", function()
		local cases: { { number | boolean } } = {
			{ 64, 64, 24, true },
			{ 0, 64, 24, false },
			{ math.huge, 64, 24, false },
			{ 64, 0, 24, false },
			{ 64, 64, 0, false },
			{ 64, 64, 65, false },
			{ 64, 64, math.nan, false },
			{ 32, 20, 12, true, 30 },
			{ 32, 20, 12, false, -1 },
			{ 32, 20, 12, false, math.huge },
			{ 32, 20, 12, false, math.nan },
		}
		for _, values in cases do
			local pkg = themes.neutralPackage()
			pkg.assets = { arrow = { content = "rbxassetid://123" } }
			pkg.chrome = {
				panelTail = {
					kind = "fill",
					asset = "arrow",
					size = { w = assert(values[1]), h = assert(values[2]) },
					overhang = assert(values[3]),
					margin = if type(values[5]) == "number" then values[5] else nil,
				},
			}
			expect(select(2, themes.define(pkg)).ok):toBe(values[4])
		end
	end, "native_themes_media::panel-tail-validation")

	case("keeps compiled theme data immutable and rejects callbacks or malformed values", function()
		local def = themes.neutralPackage()
		local pkg = themes.define(def)
		expect((table.isfrozen(assert(pkg).metrics.typography))):toBe(true)
		def.metrics.typography.body.size = 23
		expect(assert(pkg).metrics.typography.body.size):toBe(18)
		def.rules = { { selector = ".bad", properties = {
			Text = function()
				return "not data"
			end,
		} } }
		expect(select(2, themes.define(def)).ok):toBe(false)
		expect(select(2, Nodes.invoke(themes.define, false)).ok):toBe(false)
	end)

	case("uses neutral preview light across palettes and follows the active camera", function(own)
		local pkg = Compose.cell(themes.neutralPackage())
		local w = fresh(own, { theme = pkg })
		local T = w.types
		local borrowed = w.engine.new("Camera")
		local active = Compose.cell(borrowed)
		local stop, stage = Nodes.mount(w.runtime, function()
			return w.UI.Stage { CurrentCamera = active }
		end, w.engine.new("Folder"), "ViewportFrame")
		w.track(stop)
		for _, palette in themes.neutralPackage().style.themes do
			local nextPkg = themes.neutralPackage()
			nextPkg.style.defaultTheme = palette.name
			pkg:set(nextPkg)
			expect(stage.Ambient):toBe(w.C3.new(1, 1, 1))
			expect(stage.LightColor):toBe(w.C3.new(1, 1, 1))
			borrowed.CFrame = T.CFrame.lookAt(T.Vector3.new(6, 3, 0), T.Vector3.zero)
			expect(stage.LightDirection):toBe((borrowed.CFrame.LookVector + T.Vector3.new(0, -0.6, 0)).Unit)
		end
		local nextCam = w.engine.new("Camera")
		nextCam.CFrame = T.CFrame.lookAt(T.Vector3.new(-6, 2, 0), T.Vector3.zero)
		active:set(nextCam)
		expect(stage.LightDirection):toBe((nextCam.CFrame.LookVector + T.Vector3.new(0, -0.6, 0)).Unit)
	end, "native_themes_media::neutral-stage-light")

	case("preserves external cameras and forwards native viewport lighting", function(own)
		local w = fresh(own)
		local UI = mediaUI(w)
		local camera, original = w.engine.new("Camera"), w.engine.new("Folder")
		camera.Parent = original
		local ambient = w.C3.new(0.2, 0.3, 0.4)
		local stop, stage = Nodes.mount(w.runtime, function()
			return UI.Stage { camera = camera, Ambient = ambient, LightDirection = w.types.Vector3.new(1, -1, 0) }
		end, w.engine.new("Folder"), "ViewportFrame")
		expect(stage.CurrentCamera):toBe(camera)
		expect(stage.Ambient):toBe(ambient)
		expect(camera.Parent):toBe(original)
		stop()
		expect((Nodes.isDestroyed(camera))):toBe(false)
	end)

	case("preserves accessible media names native constraints and caller resource sharing", function(own)
		local w = fresh(own)
		local UI = mediaUI(w)
		local loaded, released, activated = 0, 0, 0
		local resource = Compose.createSharedResource(function(): (MediaTypes.ImageResource, (() -> ())?)
			loaded += 1
			return {
				state = Compose.cell<<"loading" | "ready" | "failed">>("ready"),
				value = Compose.cell<<string?>>("rbxassetid://21"),
			}, function()
				released += 1
			end
		end)
		local avatar: TextButton, group: Frame, badge: Frame, mark: TextLabel
		local stop = w.runtime.mount(function()
			avatar = UI.Avatar {
				name = "Ada",
				presence = "online",
				presenceLabel = "Disponible",
				diameter = 52,
				onActivate = function()
					activated += 1
				end,
			}
			local function useRes()
				return resource()
			end
			group = UI.AvatarGroup {
				items = {
					{ id = "a", name = "Ada", resource = useRes },
					{ id = "b", name = "Bo", resource = useRes },
					{ id = "c", name = "Cleo" },
				},
				max = 2,
				overflow = "ellipsis",
				overflowLabel = "Otra persona",
			}
			badge = Nodes.as(UI.Badge { icon = "checkmark", name = "Verified" }, "Frame")
			mark = UI.StatusIndicator { form = "dash", cutout = true, Size = w.D2.fromOffset(80, 12) }
			return w.Host.Frame { avatar, group, badge, mark }
		end, w.engine.new("Folder"))
		expect((avatar:GetAttribute("AccessibleLabel"))):toBe("Ada, Disponible")
		expect(avatar.Size.X.Offset):toBe(52)
		expect(avatar.Selectable):toBe(true)
		Nodes.fire(avatar.Activated)
		expect(activated):toBe(1)
		local overflow = Nodes.get(group, "Overflow", "TextButton")
		expect(overflow:GetAttribute("AccessibleLabel")):toBe("Otra persona")
		expect(overflow.Text):toBe("…")
		expect(loaded):toBe(1)
		expect(Nodes.get(Nodes.get(group, "a", "GuiObject"), "Initials", "GuiObject").Visible):toBe(false)
		expect(Nodes.get(avatar, "Initials", "TextLabel").Visible):toBe(true)
		local badgeText = assert(badge:FindFirstChildWhichIsA("TextLabel"))
		expect(badgeText:GetAttribute("AccessibleLabel")):toBe("Verified")
		expect(badge:HasTag("facet-badge")):toBe(true)
		expect(badgeText:HasTag("facet-badge")):toBe(false)
		expect(assert(badge:FindFirstChildWhichIsA("UIListLayout")).VerticalAlignment):toBe(
			w.E.VerticalAlignment.Center
		)
		local constraint = assert(mark:FindFirstChildWhichIsA("UIAspectRatioConstraint"))
		expect(constraint.AspectRatio):toBe(3)
		expect(constraint.AspectType):toBe(w.E.AspectType.FitWithinMaxSize)
		expect(Nodes.get(mark, "Cutout", "UIStroke").BorderStrokePosition):toBe(w.E.BorderStrokePosition.Inner)
		stop()
		expect(released):toBe(1)
	end)

	case("rejects malformed media policy and retains valid reactive captions", function(own)
		local builders: { (Facet.Controls) -> GuiObject } = {
			function(UI)
				return Nodes.invoke(UI.Badge, { label = 3 })
			end,
			function(UI)
				return UI.Badge { icon = "checkmark" }
			end,
			function(UI)
				return Nodes.invoke(UI.AvatarGroup, { items = {}, overflow = "unexpected" })
			end,
			function(UI)
				return UI.AvatarGroup { items = { { id = "a", name = "A" }, { id = "a", name = "B" } } }
			end,
			function(UI)
				return UI.StatusIndicator { count = 1, max = -1 }
			end,
		}
		for _, build in builders do
			local refused = World.refusal(function(UI: Facet.Controls)
				return build(UI)
			end)
			expect(refused == nil):toBe(false)
		end
		local w = fresh(own)
		local UI = mediaUI(w)
		local caption = Compose.cell("Ready")
		local stop, badge = Nodes.mount(w.runtime, function()
			return UI.Badge { label = caption }
		end, w.engine.new("Folder"), "TextLabel")
		w.track(stop)
		expect((pcall(function()
			Nodes.invoke(caption.set, caption, 3)
		end))):toBe(false)
		caption:set("Recovered")
		expect(badge.Text):toBe("Recovered")
	end)

	case("hides a Badge while its bound label is empty and refuses a fixed empty label", function(own)
		local function refused(spec: MediaProps.BadgeProps): boolean
			return World.refusal(function(UI: Facet.Controls)
				return UI.Badge(spec)
			end) ~= nil
		end
		expect(refused({ label = "" })):toBe(true)
		expect(refused({})):toBe(true)
		expect(refused({ icon = "checkmark", label = "" })):toBe(true)
		expect(refused({ label = "New" })):toBe(false)
		local w = fresh(own)
		local UI = mediaUI(w)
		local caption, shown = Compose.cell<<string?>>(nil), Compose.cell(true)
		local sale: GuiObject?, owned: GuiObject?, verified: GuiObject?
		local stop = w.runtime.mount(function()
			sale = UI.Badge { label = caption, Visible = shown }
			owned = UI.Badge {
				label = function(): string?
					return nil
				end,
			}
			verified = UI.Badge { icon = "checkmark", name = "Verified", label = caption }
			return w.Host.Frame { sale, owned, verified }
		end, w.engine.new("Folder"))
		w.track(stop)
		local badge, empty, named = assert(sale), assert(owned), assert(verified)
		expect(badge.Visible):toBe(false)
		expect(empty.Visible):toBe(false)
		expect(named.Visible):toBe(true)
		caption:set("Sale")
		expect(badge.Visible):toBe(true)
		expect(Nodes.as(badge, "TextLabel").Text):toBe("Sale")
		shown:set(false)
		expect(badge.Visible):toBe(false)
		shown:set(true)
		caption:set("")
		expect(badge.Visible):toBe(false)
		expect(named.Visible):toBe(true)
	end)

	case("preserves full size progress art endcaps centers and fill direction", function(own)
		local w = fresh(own)
		local pkg = themes.neutralPackage()
		pkg.assets = {
			fill = { content = "rbxassetid://1" },
			start = { content = "rbxassetid://2" },
			finish = { content = "rbxassetid://3" },
			center = { content = "rbxassetid://4" },
		}
		assert(pkg.chrome).barFill = { kind = "nineSlice", asset = "fill", direction = "rtl" }
		assert(pkg.chrome).barCap =
			{ kind = "nineSlice", startAsset = "start", endAsset = "finish", size = { w = 28, h = 36 } }
		assert(pkg.chrome).barCenter = { kind = "nineSlice", asset = "center", size = { w = 36, h = 28 } }
		local selected = themeCell(pkg)
		local UI = mediaUI(w, { theme = selected })
		local value = Compose.cell(0.25)
		local stop, root = Nodes.mount(w.runtime, function()
			return UI.ProgressView { value = value, thickness = 36 }
		end, w.engine.new("Folder"), "Frame")
		w.track(stop)
		local fill = Nodes.get(root, "Fill1", "Frame")
		local boundary = Nodes.get(fill, "SkinBoundary", "Frame")
		local skin, bounds = Nodes.get(fill, "Skin", "Frame"), Nodes.get(fill, "SkinBounds", "Frame")
		expect(fill.AnchorPoint.X):toBe(1)
		expect(fill.Size.X.Scale):toBe(0.25)
		w.size(fill, 25, 6)
		w.size(boundary, 1, 1)
		expect(boundary.Size):toBe(w.D2.fromOffset(1, 1))
		expect(skin.Size.X.Scale):toBe(4)
		expect(bounds.Size.X.Offset):toBe(25)
		expect(Nodes.get(root, "barCap-start", "ImageLabel").Position.X.Scale):toBe(1)
		expect(Nodes.get(root, "barCap-end", "ImageLabel").Image):toBe("rbxassetid://3")
		expect(Nodes.get(root, "barCenter", "ImageLabel").Size.X.Offset):toBe(36)
		value:set(0.5)
		w.size(fill, 50, 6)
		expect(skin.Size.X.Scale):toBe(2)
		expect(bounds.Size.X.Offset):toBe(50)
		local nextPkg = table.clone(pkg)
		nextPkg.chrome = table.clone(pkg.chrome)
		assert(nextPkg.chrome).barFill = { kind = "nineSlice", asset = "fill", direction = "btt" }
		selected:set(nextPkg)
		expect(fill.AnchorPoint.Y):toBe(1)
		expect(fill.Size.Y.Scale):toBe(0.5)
		expect(Nodes.get(root, "barCap-start", "ImageLabel").Position.Y.Scale):toBe(1)
	end)

	case("sizes spanning progress fill art to the filled length so both ends of the art show", function(own)
		local w = fresh(own)
		local pkg = themes.neutralPackage()
		pkg.assets = { fill = { content = "rbxassetid://1" } }
		assert(pkg.chrome).barFill = { kind = "nineSlice", asset = "fill", span = "fill" }
		local UI = mediaUI(w, { theme = pkg })
		local value, holder = Compose.cell(0.25), w.engine.new("Folder")
		local stop = w.runtime.mount(function()
			return UI.ProgressView { value = value, thickness = 12 }
		end, holder)
		w.track(stop)
		local fill = Nodes.get(holder, "Fill1", "Frame")
		local skin, bounds = Nodes.get(fill, "Skin", "Frame"), Nodes.get(fill, "SkinBounds", "Frame")
		expect(fill.Size.X.Scale):toBe(0.25)
		w.size(fill, 25, 6)
		w.size(Nodes.get(fill, "SkinBoundary", "Frame"), 1, 1)
		expect(skin.Size.X.Scale):toBe(1)
		expect(bounds.Size.X.Offset):toBe(25)
		value:set(0.5)
		w.size(fill, 50, 6)
		expect(skin.Size.X.Scale):toBe(1)
		expect(bounds.Size.X.Offset):toBe(50)
	end)

	case("applies rich native skin slots to editable fields toggles steppers and sliders", function(own)
		local pkg = themes.neutralPackage()
		pkg.assets = { art = { content = "rbxassetid://30" }, selected = { content = "rbxassetid://31" } }
		local asset: ThemeTypes.AssetVariants = { default = "art", selected = "selected" }
		for _, slot in { "field", "toggleTrack", "toggleKnob", "stepperPlate", "sliderTrack", "sliderThumb", "barFill" } do
			assert(pkg.chrome)[slot] = { kind = "nineSlice", asset = asset }
		end
		local w = fresh(own, { theme = pkg })
		local active = Compose.cell(false)
		local field: GuiObject?, toggle: TextButton?, stepper: Frame?, slider: Frame?
		local fieldProps: InputProps.TextInputCellProps = { value = Compose.cell("Ada"), label = "Name" }
		local toggleProps: InputProps.ToggleCellProps = { value = active }
		local stepperProps: InputProps.StepperCellProps = { value = Compose.cell(2), min = 0, max = 10 }
		local sliderProps: InputProps.SliderCellProps = { value = Compose.cell(0.5), min = 0, max = 1 }
		local stop = w.runtime.mount(function()
			field = w.UI.TextInput(fieldProps)
			toggle = w.UI.Toggle(toggleProps)
			stepper = w.UI.Stepper(stepperProps)
			slider = w.UI.Slider(sliderProps)
			return w.Host.Frame { field, toggle, stepper, slider }
		end, w.engine.new("Folder"))
		w.track(stop)
		local f, t, st, sl = assert(field), assert(toggle), assert(stepper), assert(slider)
		local roots: { [string]: GuiObject } = {
			field = f,
			toggleTrack = t,
			toggleKnob = t,
			stepperPlate = st,
			sliderTrack = sl,
			sliderThumb = sl,
			barFill = sl,
		}
		for slot, root in roots do
			expect(Nodes.get(root, slot .. "1", "ImageLabel").Image):toBe("rbxassetid://30")
		end
		expect(Nodes.get(f, "Field", "TextBox").Text):toBe("Ada")
		expect(Nodes.get(f, "Input", "Frame"):HasTag("facet-skinned")):toBe(true)
		active:set(true)
		expect(Nodes.get(t, "toggleTrack1", "ImageLabel").Image):toBe("rbxassetid://31")
		expect(Nodes.get(t, "toggleKnob1", "ImageLabel").Image):toBe("rbxassetid://31")
	end)

	case("uses native shadows with reactive theme parameters and Compose disposal", function()
		local w = World.create()
		local pkg = themes.neutralPackage()
		assert(pkg.chrome).control = { kind = "native", shadow = "raised" }
		local selected = themeCell(pkg)
		local stop, target = Nodes.mount(w.runtime, function()
			local btn = w.Host.TextButton { Text = "Play" }
			w.runtime.mount(function()
				return themes.skin(w.runtime, selected, "control", { types = w.types, target = btn })
			end, btn)
			return btn
		end, w.engine.new("Folder"), "TextButton")
		local shadow = Nodes.as(target:FindFirstChild("ChromeShadow"), "UIShadow")
		expect(shadow.ClassName):toBe("UIShadow")
		expect(shadow.BlurRadius.Offset):toBe(14)
		expect(shadow.Offset.Y.Offset):toBe(3)
		local nextPkg = themes.neutralPackage()
		assert(nextPkg.chrome).control = {
			kind = "native",
			shadow = { blurRadius = { offset = 16 }, transparency = 0.28, color = { r = 0.05, g = 0.42, b = 0.5 } },
		}
		selected:set(nextPkg)
		expect((target:FindFirstChild("ChromeShadow"))):toBe(shadow)
		expect(shadow.BlurRadius.Offset):toBe(16)
		expect(shadow.Transparency):toBe(0.28)
		selected:set(themes.neutralPackage())
		expect(shadow.Enabled):toBe(false)
		selected:set(nextPkg)
		expect((target:FindFirstChild("ChromeShadow"))):toBe(shadow)
		expect(shadow.Enabled):toBe(true)
		stop()
		expect((Nodes.isDestroyed(shadow))):toBe(true)
		w.stop()
	end)

	case("defers reactive control decoration until a theme needs it", function(own)
		local w = fresh(own)
		local selected = themeCell(themes.neutralPackage())
		local ctx = context(Compose, w.runtime, { types = w.types, theme = selected })
		local stop, node = Nodes.mount(w.runtime, function()
			local frame = ctx.Host.Frame { Size = w.D2.fromOffset(200, 44) }
			ctx.skin(frame, "control")
			return frame
		end, w.engine.new("Folder"), "Frame")
		expect(#node:GetDescendants()):toBe(1)
		expect(node:FindFirstChildWhichIsA("UIPadding") ~= nil):toBe(true)
		expect(node:FindFirstChild("SkinHost")):toBeNil()
		expect(node:FindFirstChild("SkinBoundary", true)):toBeNil()
		local art = themes.neutralPackage()
		assert(art.assets).image = { content = "rbxassetid://30" }
		assert(art.chrome).control = { kind = "nineSlice", asset = "image", shadow = "raised" }
		selected:set(art)
		local image = Nodes.get(node, "control1", "ImageLabel")
		expect(image.Image):toBe("rbxassetid://30")
		expect(node:FindFirstChild("ChromeShadow") ~= nil):toBe(true)
		selected:set(themes.neutralPackage())
		expect(image.Visible):toBe(false)
		selected:set(art)
		expect(node:FindFirstChild("control1", true)):toBe(image)
		expect(image.Visible):toBe(true)
		stop()
		expect(node.Parent):toBeNil()
	end)
end
