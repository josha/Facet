--!strict
local T = require("./catalog_types")

export type Context = T.Context
export type Properties = T.Properties
export type PageDefinition = T.PageDefinition

type FacetControls = T.FacetControls
type Use = T.Use

local Kit = require("./catalog_helpers")
type Helpers = Kit.Helpers
return function(helpers: Helpers)
	local UDim2 = helpers.native.UDim2
	local Enum = helpers.native.Enum
	local Color3 = helpers.native.Color3
	local task = helpers.native.task
	local NONE = helpers.NONE
	local DEFAULT = helpers.DEFAULT
	local ART = helpers.ART
	local LONG = helpers.LONG
	local EMPTY = helpers.EMPTY
	local axis = helpers.axis
	local state = helpers.state
	local liveState = helpers.liveState
	local logState = helpers.logState
	local fixed = helpers.fixed
	local merged = helpers.merged
	local sharedResourceState = helpers.sharedResourceState
	local SIZES = helpers.SIZES
	local pages: { [string]: PageDefinition } = {
		Badge = {
			family = "status",
			alias = "Badge · StatusBadge",
			purpose = "A short read-only label or status seal.",
			alternatives = "StatusIndicator for a dot/count; Chip when it can be selected.",
			scenarios = { "badge", "status_family" },
			snippet = 'UI.Badge { label = "New", appearance = "status", status = "success" }',
			base = function()
				return { label = "Badge" }
			end,
			axes = {
				axis("appearance", { "standard", "status", "utility" }),
				SIZES,
				axis("corners", { DEFAULT, "square", "rounded", "capsule", 4 }),
			},
			states = {
				state("icon only (named)", { label = "", icon = "checkmark", name = "Verified" }),
				state("success", { appearance = "status", status = "success" }),
				state("warning", { appearance = "status", status = "warning" }),
				state("error", { appearance = "status", status = "error" }),
				state("info", { appearance = "status", status = "info" }),
				state("accent", { appearance = "status", status = "accent" }),
				state("neutral", { appearance = "status", status = "neutral" }),
				state("voice", { appearance = "status", status = "voice" }),
				state("contrast", { appearance = "status", status = "contrast" }),
				state("icon", { icon = "checkmark" }),
				state("trailing icon", { icon = "checkmark", iconPosition = "trailing" }),
				state("bound empty label (hidden)", {
					label = function(): string?
						return nil
					end,
				}),
			},
		},
		badged = {
			host = "Badge",
			family = "status",
			alias = "Badge placement A (corner seal)",
			purpose = "Puts a count or a dot on the corner of a Button, icon Button or Avatar without moving its box.",
			alternatives = "An inline Badge in a row.",
			scenarios = { "badge" },
			snippet = 'UI.badged(UI.Button { icon = "flag", shape = "circle", label = "Inbox" }, count)',
			base = EMPTY,
			axes = { axis("value", { 3, 120, "1.2K", true, 0 }), axis("host", { "icon button", "button", "avatar" }) },
			states = { state("right to left", { direction = "rtl" }), state("accent status", { status = "accent" }) },
			make = function(
				UI: FacetControls,
				p: {
					host: string?,
					value: (string | number | boolean)?,
					direction: ("ltr" | "rtl")?,
					status: T.Status?,
				}
			): Instance
				local host = if p.host == "button"
					then UI.Button { label = "Inbox" }
					elseif p.host == "avatar" then UI.Avatar { name = "Ada Quill" }
					else UI.Button { label = "Inbox", icon = "flag", shape = "circle" }
				return UI.badged(host, p.value, { direction = p.direction, status = p.status })
			end,
		},
		StatusIndicator = {
			family = "status",
			alias = "StatusIndicator",
			purpose = "A dot, ring, square or dash in a status colour, optionally with a count.",
			alternatives = "Badge for words.",
			scenarios = { "status_indicator", "status_family" },
			snippet = 'UI.StatusIndicator { status = "success" }',
			base = function()
				return { status = "success", name = "Online" }
			end,
			axes = {
				axis("form", { "dot", "ring", "square", "dash" }),
				SIZES,
				axis("status", { "neutral", "info", "success", "warning", "error", "accent", "voice", "contrast" }),
			},
			states = {
				state("diameter 28", { diameter = 28 }),
				state("count", { count = 7 }),
				state("count over max", { count = 150, max = 99 }),
				state("cutout", { cutout = true }),
			},
			stateAxis = "status",
		},
		ProgressView = {
			family = "status",
			cellWidth = 240,
			alias = "Progress · Loading",
			purpose = "Determinate or indeterminate progress: a bar, ring, needle gauge or spinner; segments and a damage trail.",
			alternatives = "Skeleton for content that is still loading.",
			scenarios = { "progress_ring" },
			snippet = 'UI.ProgressView { value = 0.4, presentation = "bar" }',
			base = function()
				return { value = 0.4, label = "Uploading", Size = UDim2.fromScale(1, 0) }
			end,
			axes = {
				axis(
					"presentation",
					{ "bar", "circular", "gauge", "spinner" },
					nil,
					nil,
					{ spinner = { value = NONE } }
				),
				SIZES,
			},
			states = {
				state("indeterminate", { value = NONE }),
				state("value shown", { showValue = true }),
				state("end label", { endLabel = "3 of 7 files" }),
				state("complete", { value = 1 }),
				state("success role", { role = "success" }),
				state("danger role", { role = "danger" }),
				state("min/max 0–200, formatted", {
					value = 120,
					min = 0,
					max = 200,
					showValue = true,
					format = function(v)
						return `{v} HP`
					end,
				}),
				state("segments 5", { segments = 5 }),
				state("thickness 10", { thickness = 10 }),
				state("damage trail", { trail = { delay = 0.3, duration = 0.6 } }),
				state("ring sizes", { presentation = "circular" }, "controlSize", nil, nil, true),
				state("spinner sizes", { presentation = "spinner", value = NONE }, "controlSize", nil, nil, true),
				state(
					"ring diameter 96, value shown",
					{ presentation = "circular", diameter = 96, showValue = true },
					false,
					nil,
					nil,
					true
				),
				state("gauge, value shown", { presentation = "gauge", showValue = true }),
				state("gauge sweep 180", { presentation = "gauge", sweep = 180 }),
				state("gauge sweep 300", { presentation = "gauge", sweep = 300 }),
				state("gauge without needle", { presentation = "gauge", needle = false }),
				state("gauge sizes", { presentation = "gauge" }, "controlSize", nil, nil, true),
			},
			valid = function(p: Properties)
				local shape = p.presentation or "bar"
				return not (shape == "spinner" and p.value ~= nil)
					and not (shape == "gauge" and p.value == nil)
					and not ((p.sweep ~= nil or p.needle ~= nil) and shape ~= "gauge")
					and not (p.showValue and p.value == nil)
					and not (p.segments ~= nil and shape ~= "bar")
					and not (p.diameter ~= nil and shape ~= "bar")
					and not (shape == "bar" and p.controlSize ~= nil and p.thickness ~= nil)
					and not (p.trail ~= nil and p.value == nil)
			end,
		},
		Skeleton = {
			family = "status",
			alias = "Skeleton",
			purpose = "Placeholder shapes while content loads; stops its clock when hidden or reduced.",
			alternatives = "ProgressView when progress is known.",
			scenarios = { "skeleton" },
			snippet = 'UI.Skeleton { form = "line", lines = 3 }',
			base = function()
				return merged(fixed(200), { form = "line" })
			end,
			axes = {
				axis("form", { "box", "line", "circle" }, nil, nil, {
					circle = { Size = UDim2.fromOffset(64, 64) },
					box = { Size = UDim2.fromOffset(200, 64) },
				}),
				SIZES,
				axis("corners", { DEFAULT, "square", 4, "control", "panel", "pill" }),
			},
			states = { state("3 lines", { lines = 3 }) },
		},
		Avatar = {
			family = "status",
			valid = function(p: Properties)
				local faces = (if p.content ~= nil and p.content ~= "initials" then 1 else 0)
					+ (if p.image ~= nil then 1 else 0)
					+ (if p.resource ~= nil then 1 else 0)
				return faces <= 1
					and not (p.form == "icon" and p.presence ~= nil)
					and not (p.diameter ~= nil and p.controlSize ~= nil)
					and not (p.presenceLabel ~= nil and p.presence == nil)
			end,
			alias = "Avatar · AvatarIcon",
			purpose = "A person's picture or initials with an optional presence mark.",
			alternatives = "Image for decorative pictures.",
			scenarios = { "avatar", "identity" },
			snippet = 'UI.Avatar { name = "Ada Lovelace", presence = "online" }',
			base = function()
				return { name = "Ada Lovelace" }
			end,
			axes = {
				axis("content", { "initials", "image", "icon", "userId", "failed" }),
				SIZES,
				axis("form", { "standard", "icon" }),
				axis("presence", { DEFAULT, "online", "away", "busy", "offline", "inExperience" }),
			},
			make = function(UI: FacetControls, p: T.AvatarProps & { content: string? }): Instance
				local content = p.content
				p.content = nil
				if content == "image" then
					p.image = ART
				elseif content == "icon" then
					p.icon = "person"
				elseif content == "userId" then
					p.userId = 156
				elseif content == "failed" then
					p.image = "rbxassetid://999999999999999"
				end
				return UI.Avatar(p)
			end,
			demonstrates = { "image", "userId", "icon" },
			states = {
				state("diameter 72", { diameter = 72, controlSize = NONE }),
				state("localized presence", { presence = "online", presenceLabel = "En ligne" }),
				state("no presence mark", { presence = "online", presenceMark = false }),
				state("backplate", { backplate = true }),
				state("background: accent", { background = "accent" }),
				state("background: success", { background = "success" }),
				logState("activatable", { "onActivate" }),
				logState("custom loader + status", { "onStatus" }, {
					image = ART,
					loader = function(source, resolve)
						task.delay(0.5, resolve, source)
						return nil
					end,
				}),
				sharedResourceState(),
			},
		},
		AvatarGroup = {
			family = "status",
			alias = "AvatarGroup · AvatarIconGroup",
			purpose = "Several avatars stacked or spread, with an overflow count.",
			alternatives = "A list of Avatars when every person matters.",
			scenarios = { "avatar_group" },
			snippet = "UI.AvatarGroup { items = members, max = 3 }",
			base = function()
				local members: { T.AvatarMember } = {}
				for i, name in { "Ada", "Grace", "Linus", "Margaret", "Alan", "Barbara" } do
					table.insert(members, { id = tostring(i), name = name })
				end
				members[1].image, members[2].userId, members[3].presence, members[4].icon = ART, 156, "online", "person"
				return { items = members, max = 4 }
			end,
			axes = {
				axis("layout", { "stacked", "spread" }),
				axis("overflow", { "count", "ellipsis" }),
				SIZES,
				axis("form", { "standard", "icon" }),
			},
			states = {
				state("diameter 48", { diameter = 48 }),
				state("localized overflow", { overflowLabel = "et 2 autres" }),
				logState("activatable overflow", { "onOverflow" }),
			},
			valid = function(p: Properties)
				return not (p.diameter ~= nil and p.controlSize ~= nil)
			end,
		},
		Label = {
			family = "status",
			alias = "InputLabel (icon + title) · Icon",
			purpose = "An icon beside a title, with presentation rules for compact spaces.",
			alternatives = "Text alone when no icon is needed.",
			scenarios = { "identity" },
			snippet = 'UI.Label { title = "Settings", icon = "settings" }',
			base = function()
				return { title = "Settings", icon = "settings" }
			end,
			axes = {
				axis("presentation", { "titleAndIcon", "titleOnly", "iconOnly" }),
				axis("iconPosition", { "leading", "trailing" }),
				axis("icon", {
					"settings",
					"star",
					"heart",
					"chat",
					"gift",
					"coin",
					"gem",
					"bag",
					"trophy",
					"crown",
					"lock",
					"bolt",
					"wrench",
					"timer",
					"car",
				}, nil, { presentation = "iconOnly" }),
			},
			states = {
				state("large icon", { iconSize = 32 }),
				state("grows between 80 and 200 px", { title = LONG, grow = 1, minWidth = 80, maxWidth = 200 }),
				state("wide gap", { gap = "m" }),
				state("long text", { title = LONG }),
				state("strong", { textSize = "strong" }),
				state("heading", { textSize = "heading" }),
				state("filled icon", { icon = "person.fill" }),
				state("error icon role", { icon = "heart", iconRole = "error" }),
			},
		},
		Notice = {
			family = "status",
			cellWidth = 320,
			alias = "BannerContext · Alert (inline)",
			purpose = "Inline or affixed status message with severity, link, actions and dismiss.",
			alternatives = "Toast for transient confirmation; Alert/Dialog for decisions.",
			scenarios = { "notice" },
			snippet = 'UI.Notice { severity = "warning", message = "Low storage" }',
			base = function()
				return {
					title = "Update available",
					message = "A new track pack is ready.",
					Size = UDim2.fromScale(1, 0),
				}
			end,
			axes = {
				axis("severity", { "info", "success", "warning", "error" }),
				axis("appearance", { "standard", "emphasis" }),
				axis("placement", { "inline", "affixed" }, false),
				axis("controlSize", SIZES.values, nil, function(c)
					return { actions = { { id = "install", label = "Install", onActivate = c.log("install") } } }
				end),
			},
			states = {
				state("no icon", { icon = false }),
				state("custom icon", { icon = "flag" }),
				liveState("actions + link", function(c: Context)
					return {
						link = { label = "Release notes", onActivate = c.log("link") },
						actions = { { id = "install", label = "Install", onActivate = c.log("install") } },
					}
				end),
				logState("dismissable", { "onDismiss" }),
				state("long text", { message = LONG .. ". " .. LONG }),
			},
		},
		AsyncImage = {
			family = "status",
			alias = "Image (async)",
			purpose = "An image with loading and failure states, a placeholder and an optional loader or shared resource.",
			alternatives = "Image for already-available content.",
			scenarios = { "async_images" },
			snippet = 'UI.AsyncImage { source = id, failureLabel = "Picture unavailable" }',
			base = function()
				return { source = "rbxthumb://type=AvatarHeadShot&id=156&w=150&h=150", Size = UDim2.fromOffset(150, 84) }
			end,
			axes = {},
			states = {
				state("fit mode (imageProperties)", { imageProperties = { ScaleType = Enum.ScaleType.Fit } }),
				state("dimmed", { dimmed = true }),
				state(
					"unavailable + label",
					{ source = "rbxassetid://999999999999999", failureLabel = "Picture unavailable" }
				),
				state("image key", { source = NONE, image = ART }),
				liveState("custom placeholder", function(c: Context)
					return {
						source = "rbxassetid://999999999999998",
						placeholder = function(stateNow)
							return c.UI.Text {
								text = function(use: Use)
									return `state: {use(stateNow)}`
								end,
								textRole = "caption",
							}
						end,
					}
				end),
				logState("slow loader + status", { "onStatus" }, {
					loader = function(source, resolve)
						task.delay(1, resolve, source)
						return nil
					end,
				}),
				sharedResourceState({ source = NONE }),
			},
		},
		Image = {
			family = "status",
			alias = "Image · Images · Icon",
			purpose = "Images with framing, scale modes, tint, circle shape and resampling.",
			alternatives = "Avatar for people; AsyncImage for loaded images.",
			scenarios = { "leaf_capabilities" },
			snippet = 'UI.Image { image = "rbxassetid://…", scaleMode = "crop" }',
			base = function()
				return { image = ART, Size = UDim2.fromOffset(120, 80) }
			end,
			axes = { axis("scaleMode", { "fit", "fill", "crop", "stretch" }) },
			states = {
				state("pixelated", { resample = "pixelated" }),
				state("tinted", { tint = Color3.fromRGB(60, 94, 246) }),
				state("width 160, height 90", { Size = NONE, width = 160, height = 90 }, false),
				state("width 200, aspect ratio 2", { Size = NONE, width = 200, aspectRatio = 2 }, false),
				state(
					"paint rect (the bounds for review and a ground)",
					{ paintRect = { x0 = 16, y0 = 16, x1 = 240, y1 = 240, width = 256, height = 256 } },
					false
				),
				state("circle", { shape = "circle", Size = UDim2.fromOffset(80, 80) }, false),
				state("tiled 40x40", { scaleMode = "tile", tileSize = { width = 40, height = 40 } }, false),
				state(
					"nine-slice",
					{ scaleMode = "slice", sliceCenter = { x0 = 64, y0 = 64, x1 = 192, y1 = 192 }, sliceScale = 0.5 },
					false
				),
			},
			valid = function(p: Properties)
				return (p.tileSize ~= nil) == (p.scaleMode == "tile")
					and (p.sliceCenter ~= nil) == (p.scaleMode == "slice")
			end,
		},
	}
	return pages
end
