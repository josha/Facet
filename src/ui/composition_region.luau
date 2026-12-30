--!strict
local firstFrame = require("./first_frame")
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local Layout = require("./layout_types")
local Overlay = require("./overlay_types")
local layoutKit = require("./layout_kit")
local reducedMotion = require("./motion").reduced
local resolver = require("./composition_resolve")
local content = require("./composition_content")
local ControlTypes = require("./control_types")
local LayoutProps = require("./layout_props")
local regionPresence = require("./region_presence")
local themeSupport = require("./theme_support")

local COMPOSITION_REGION_KEYS = table.freeze({
	"zone",
	"rank",
	"mayDrop",
	"form",
	"expand",
	"reveal",
	"plate",
	"label",
	"icon",
	"leading",
	"trailing",
})

export type Declared = {
	zone: Layout.Zone,
	rank: number,
	mayDrop: boolean,
	sizes: { ComposeTypes.Value<Vector2> },
	form: ComposeTypes.Value<number>,
	yielding: ComposeTypes.Value<boolean>,
	lift: ComposeTypes.Value<number>,
	hangs: { ComposeTypes.Value<number> },
	authored: Types.Input<boolean>?,
	entering: ComposeTypes.Value<boolean>,
	floors: { () -> boolean },
	contents: { GuiObject },
	frames: { Frame },
	leading: boolean,
	trailing: boolean,
	animate: boolean,
	reveals: boolean,
	reveal: { host: (Instance) -> (), back: () -> () }?,
	label: string?,
	icon: string?,
}

local POP_TAG = "facet-region-pop"
local POP_REST = "Rest"
local EXPAND_EDGE: { Overlay.Edge } = { "trailing", "bottom", "leading" }

return function(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	kit: layoutKit.Kit,
	declared: { [Instance]: Declared },
	mark: (name: string, label: string?, icon: string?, region: string) -> Instance,
	moreMark: (name: string, fields: Types.FrameProps) -> Frame
)
	local Host, read, Compose, runtime = ctx.Host, ctx.read, ctx.Compose, ctx.runtime
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	local layoutSize = ctx.layoutSize
	local contentKit = content(ctx, kit)
	local overhang, holdFill = contentKit.overhang, contentKit.holdFill
	local bareText, outlineOverWorld = contentKit.bareText, contentKit.outlineOverWorld
	UI.Region = ctx.construct("Region", function(spec: LayoutProps.RegionProps): Frame
		local zone, rank = spec.zone, spec.rank
		assert(
			type(zone) == "string" and (zone == "action" or resolver.CELLS[zone] ~= nil),
			"Facet Region zone must be topLeft, top, topRight, left, center, right, bottomLeft, bottom, bottomRight, topbar or action"
		)
		assert(
			type(rank) == "number" and rank >= 1 and rank % 1 == 0,
			"Facet Region rank must be a whole number, 1 or more"
		)
		assert(spec.mayDrop == nil or type(spec.mayDrop) == "boolean", "Facet Region mayDrop must be a boolean")
		assert(
			spec.form == nil or (Compose.isValue(spec.form) and type(spec.form.set) == "function"),
			"Facet Region form must be a writable cell"
		)
		assert(
			spec.expand == nil or type(spec.expand) == "function",
			"Facet Region expand must be a function that returns the richest content"
		)
		assert(spec.reveal == nil or type(spec.reveal) == "boolean", "Facet Region reveal must be a boolean")
		assert(spec.plate == nil or type(spec.plate) == "boolean", "Facet Region plate must be a boolean")
		assert(spec.label == nil or type(spec.label) == "string", "Facet Region label must be a string")
		assert(spec.icon == nil or type(spec.icon) == "string", "Facet Region icon must be an icon name")
		local label = if spec.label ~= "" then spec.label else nil
		local icon = if spec.icon and ctx.iconShows(spec.icon) then spec.icon else nil
		assert(
			spec.leading == nil or (type(spec.leading) == "boolean" and (spec.leading == false or zone == "topbar")),
			"Facet Region leading must be a boolean, and only a topbar region can lead"
		)
		assert(
			spec.trailing == nil or (type(spec.trailing) == "boolean" and (spec.trailing == false or zone == "topbar")),
			"Facet Region trailing must be a boolean, and only a topbar region can trail"
		)
		assert(not (spec.leading and spec.trailing), "Facet Region cannot both lead and trail")
		local form: ComposeTypes.Value<number> = spec.form or Compose.cell(1)
		form:set(1)
		local absent = Compose.selector(form)(0)
		local reduced = reducedMotion(ctx)
		local popping = false
		local settles: { (ComposeTypes.Use?) -> () } = {}
		local popNode = Host.UIScale "Pop" {}
		themeSupport.setTag(runtime, popNode, POP_TAG, true)
		local popLater = if runtime.host.frames then runtime.scheduler() else nil
		local function popIn()
			local later = popLater
			if later == nil then
				return
			end
			popping = true
			popNode.Name = POP_REST
			later.replace("rest", 0, function()
				popNode.Name = "Pop"
			end)
			later.replace("settle", ctx.metric("motion.durations.regionPop"), function()
				popping = false
				for _, settle in settles do
					settle()
				end
			end)
		end
		local yielding = Compose.cell(false)
		local lift = Compose.cell(0)
		local properties: Types.FrameProps = ctx.props(spec, COMPOSITION_REGION_KEYS, {
			BorderSizePixel = 0,
			Size = D2.new(),
			AutomaticSize = E.AutomaticSize.XY,
		})
		local authored = spec.Visible
		local opening = Compose.cell(false)
		local entering = Compose.cell(false)
		properties.Visible = function(use: ComposeTypes.Use): boolean
			return not use(absent) and not use(yielding) and not use(opening) and read(authored, use) ~= false
		end
		local units: { ComposeTypes.ReadOnlyValue<number> } = {}
		local open, hosted = Compose.cell(false), Compose.cell(false)
		local richest: GuiObject? = nil
		local unnamed: Frame? = nil
		if spec.mayDrop == true and spec.reveal ~= false then
			if label or icon then
				local named = if type(spec.Name) == "string" then spec.Name else "Region"
				properties[#properties + 1] = mark("Reveal", label, icon, named)
			else
				local generic = moreMark("Reveal", {})
				unnamed = generic
				properties[#properties + 1] = generic
			end
		end
		local sizes: { ComposeTypes.Value<Vector2> } = {}
		local hangs: { ComposeTypes.Value<number> } = {}
		local floors: { () -> boolean } = {}
		local contents: { GuiObject } = {}
		local forms: { Frame } = {}
		local below = zone == "action" or resolver.CELLS[zone][2] == 3
		for index = 1, #properties do
			local given = properties[index]
			local child: GuiObject
			if typeof(given) == "Instance" and given:IsA("GuiObject") then
				child = given
			else
				local message =
					"Facet Region forms must be GuiObjects, richest first. Put reactive children inside a stable form."
				if not ctx.recover(message .. " This Region wraps the child in a form.") then
					error(message, 0)
				end
				child = Host.Frame {
					BackgroundTransparency = 1,
					Size = D2.new(),
					AutomaticSize = E.AutomaticSize.XY,
					given,
				}
			end
			local list = child:FindFirstChildWhichIsA("UIListLayout")
			local hugs = child.AutomaticSize == E.AutomaticSize.X or child.AutomaticSize == E.AutomaticSize.XY
			if list and hugs and list.FillDirection == E.FillDirection.Horizontal and list.Wraps then
				list.Wraps = false
			end
			if spec.plate ~= false then
				if zone == "topbar" and bareText(child) then
					child = UI.HStack "Readout" {
						surface = "panel",
						align = "center",
						padding = { top = "s", bottom = "s", left = "m", right = "m" },
						child,
					}
				else
					outlineOverWorld(child)
				end
			end
			contents[index] = child
			if index == 1 then
				richest = child
			end
			floors[index] = kit.follow(child, "y", function(use: ComposeTypes.Use?): number
				local raised = if use then use(lift) else lift:peek()
				local away = if use then use(hosted) else hosted:peek()
				return if away and index == 1 then 0 else raised
			end)
			local unit = ctx.layoutUnit(child)
			local observed, settled = layoutSize(child, unit), Compose.cell(V2.zero)
			sizes[index] = settled
			units[index] = unit
			local hang = Compose.cell(0)
			local reach = if below then overhang(child, unit) else nil
			local function settle(use: ComposeTypes.Use?)
				local size = if use then use(observed) else observed:peek()
				local value = if reach then (if use then use(reach) else reach:peek()) else 0
				local away = index == 1 and (if use then use(hosted) else hosted:peek())
				if not popping and not away then
					settled:set(size)
					hang:set(value)
				end
			end
			table.insert(settles, settle)
			Compose.watch(settle)
			hangs[index] = hang
			local frame = Host.Frame("Form" .. index)({
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Size = D2.new(),
				AutomaticSize = E.AutomaticSize.XY,
				Visible = form:peek() == index,
				child,
			})
			properties[index] = frame
			forms[index] = frame
			for _, inner in frame:GetDescendants() do
				if inner:IsA("UIFlexItem") then
					holdFill(inner, frame)
				end
			end
			runtime.connect(frame, "DescendantAdded", function(inner: Instance)
				if inner:IsA("UIFlexItem") then
					holdFill(inner, frame)
				end
			end)
		end
		assert(#sizes > 0, "Facet Region needs at least one form")
		local floor = ctx.hitFloor()
		properties[#properties + 1] = popNode
		local owner = assert(Compose.currentOwner())
		local home: Instance = forms[1]
		local function returnHome()
			if Compose.owner.isDisposed(owner) then
				return
			end
			local content = assert(richest)
			if content.Parent ~= home then
				content.Parent = home
			end
			hosted:set(false)
		end
		local function hostInto(parent: Instance)
			if spec.expand then
				spec.expand().Parent = parent
				return
			end
			hosted:set(true)
			assert(richest).Parent = parent
		end
		if spec.reveal ~= false and (#sizes > 1 or spec.expand) then
			local content = spec.expand
				or function(): Instance
					local holder = Host.Frame "Hosted" {
						BackgroundTransparency = 1,
						Size = D2.new(),
						AutomaticSize = E.AutomaticSize.XY,
					}
					hostInto(holder)
					Compose.cleanup(returnHome)
					return holder
				end
			local cell = resolver.CELLS[if zone == "action" then "bottom" else zone]
			local edge: Overlay.Edge = if cell[1] == 2 and cell[2] == 3 then "top" else EXPAND_EDGE[cell[1]]
			Compose.watch(function(use: ComposeTypes.Use)
				if use(form) <= 1 and open:peek() then
					open:set(false)
				end
			end)
			properties[#properties + 1] = UI.Popover "Expand" {
				isPresented = open,
				onPresentedChange = function(value: boolean)
					open:set(value and form:peek() > 1)
				end,
				compact = "popover",
				closeButton = false,
				edge = edge,
				content = content,
				trigger = Host.TextButton "Expand" {
					Text = "",
					BackgroundTransparency = 1,
					ZIndex = -1,
					AnchorPoint = V2.new(0.5, 0.5),
					Position = D2.fromScale(0.5, 0.5),
					Size = D2.fromScale(1, 1),
					Visible = function(use: ComposeTypes.Use): boolean
						return use(form) > 1
					end,
				},
			}
		end
		if spec.Size == nil and spec.AutomaticSize == nil and spec.reveal ~= false then
			properties.AutomaticSize = E.AutomaticSize.None
			properties.Size = function(use: ComposeTypes.Use): UDim2
				local index = use(form)
				local shown = sizes[index]
				local size = if shown then use(shown) else V2.zero
				local minimum = if index > 1 and (#sizes > 1 or spec.expand) then floor(use) else 0
				return D2.fromOffset(math.max(size.X, minimum), math.max(size.Y, minimum))
			end
		end
		local node = kit.plain(Host.Frame(properties), spec)
		if unnamed then
			unnamed:SetAttribute("FacetReveal", node.Name)
		end
		local present = Compose.formula(function(use: ComposeTypes.Use): boolean
			return (use(entering) or not use(absent)) and read(authored, use) ~= false
		end)
		regionPresence[node] = present
		local function measured()
			for index, content in contents do
				local away = index == 1 and hosted:peek()
				if not popping and not away then
					sizes[index]:set(content.AbsoluteSize / units[index]:peek())
				end
			end
			opening:set(false)
			entering:set(false)
		end
		local function arrive(): boolean
			local began = firstFrame.open(runtime, node, measured)
			if began then
				opening:set(true)
				entering:set(true)
			end
			return began
		end
		firstFrame.arrival(node, function(): boolean
			if opening:peek() or not present:peek() then
				return false
			end
			local shown = sizes[form:peek()]
			local size = if shown then shown:peek() else V2.zero
			return (size.X < 2 or size.Y < 2) and arrive()
		end)
		local wasPresent = false
		Compose.watch(function(use: ComposeTypes.Use)
			local now = use(present)
			if now and not wasPresent then
				arrive()
			elseif not now then
				opening:set(false)
				entering:set(false)
			end
			wasPresent = now
		end)
		local shown: number? = nil
		Compose.watch(function(use: ComposeTypes.Use)
			local current = use(form)
			if shown and forms[shown] then
				forms[shown].Visible = false
			end
			if forms[current] then
				forms[current].Visible = true
			end
			node:SetAttribute("FacetForm", current)
			if shown ~= nil and current > 0 and current ~= shown and declared[node].animate and not reduced() then
				popIn()
			end
			shown = current
		end)
		local function hasInteractive(target: Instance): boolean
			local function interactive(item: Instance): boolean
				return item:IsA("GuiButton")
					or item:IsA("TextBox")
					or item:HasTag("facet-button")
					or item:HasTag("facet-toggle")
					or item:HasTag("facet-chip")
					or item:HasTag("facet-picker")
					or item:HasTag("facet-field")
					or item:HasTag("facet-slider")
			end
			if interactive(target) then
				return true
			end
			for _, item in target:GetDescendants() do
				if interactive(item) then
					return true
				end
			end
			return false
		end
		local compactInteractive = contents[2] ~= nil and hasInteractive(contents[2])
		local reveals = if spec.reveal ~= nil then spec.reveal ~= false else not compactInteractive
		declared[node] = {
			zone = zone,
			rank = rank,
			mayDrop = spec.mayDrop == true,
			sizes = sizes,
			form = form,
			yielding = yielding,
			lift = lift,
			hangs = hangs,
			authored = authored,
			entering = entering,
			floors = floors,
			contents = contents,
			frames = forms,
			leading = spec.leading == true,
			trailing = spec.trailing == true,
			animate = false,
			reveals = reveals,
			reveal = if reveals then { host = hostInto, back = returnHome } else nil,
			label = label,
			icon = icon,
		}
		return node
	end)
end
