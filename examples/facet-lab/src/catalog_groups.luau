--!strict
local T = require("./catalog_types")
type Context = T.Context
type Properties = T.Properties

return function(pages: { [string]: T.PageDefinition }, kit: T.Kit)
	local state, liveState, axis = kit.state, kit.liveState, kit.axis
	pages.Pagination = {
		family = "navigation",
		cellWidth = 360,
		alias = "Pagination",
		purpose = "Moves between numbered result pages, or next/previous for unknown counts.",
		alternatives = "PageView for swiped content.",
		scenarios = { "paging" },
		snippet = "UI.Pagination { page = page, pageCount = 12, onChange = function(n) page:set(n) end }",
		base = function(c: Context): Properties
			local page = c.cell("page", 4)
			return {
				page = page,
				pageCount = 12,
				onChange = function(n)
					page:set(n)
					c.log("onChange")(n)
				end,
			}
		end,
		axes = {
			axis("form", { "numbers", "arrows", "label", "step" }),
			kit.SIZES,
			axis("direction", { "ltr", "rtl" }),
		},
		states = {
			state("step with a label (a short set)", {
				form = "step",
				pageCount = 5,
				label = function(page: number, count: number?): string
					return if count then `Car {page} of {count}` else `Car {page}`
				end,
			}, false),
			state("two siblings, two at each end", { siblingCount = 2, boundaryCount = 2, pageCount = 20 }),
			kit.DISABLED,
			state("first/last", { showFirstLast = true }),
			state("grows with weight 1", { grow = 1 }),
			state("unknown total", { pageCount = kit.NONE, hasNext = true, hasPrevious = true }),
			state("no pages", { pageCount = 0 }),
			state("diagnostics table", { controls = {} }),
		},
	}
	pages.Group = {
		family = "layout",
		alias = "Group (one fade)",
		purpose = "Dims a strip's text, image, fill and child outlines together with native CanvasGroup compositing.",
		alternatives = "HStack for an unfaded row; a native CanvasGroup when no Facet sizing is needed.",
		scenarios = { "canvas_group" },
		snippet = "UI.Group { groupTransparency = dim, width = 360, height = 80, strip }",
		base = function(c: Context): Properties
			return {
				width = 360,
				height = 80,
				groupTransparency = 0.4,
				c.UI.HStack {
					gap = "s",
					c.UI.Image { image = kit.ART, Size = c.types.UDim2.fromOffset(40, 40) },
					c.UI.Text { text = "Audio" },
					c.UI.Button { label = "Apply" },
				},
			}
		end,
		axes = { axis("groupTransparency", { 0, 0.4, 1 }) },
		states = {
			state("padding s", { padding = "s" }),
			state("pill corners", { corners = "pill", padding = "s" }),
		},
	}
	pages.ZStack = {
		family = "layout",
		alias = "ZStack (layers)",
		purpose = "Layers children in one box; each layer aligns inside it (AnchorPoint + scale Position).",
		alternatives = "A stack when the children should not overlap.",
		scenarios = { "containers" },
		snippet = 'UI.ZStack { alignH = "end", alignV = "start", plate, badge }',
		base = function(c: Context): Properties
			return {
				width = 140,
				height = 96,
				kit.plate(c, "facet-panel", 140, 96),
				c.UI.Badge { label = "New", appearance = "status", status = "accent" },
			}
		end,
		axes = {
			axis("alignH", { "start", "center", "end" }),
			axis("alignV", { "start", "center", "end" }),
		},
		states = {
			state("padding s", { padding = "s" }),
			state("height 200 held to max height 120", { height = 200, maxHeight = 120 }),
			state("accessible label", { accessibleLabel = "New badge" }),
			liveState("ground behind the layers", function(c: Context)
				return { width = 180, height = 130, ground = kit.plate(c, "facet-status-info", 10, 10) }
			end),
			liveState("12 px corners on a filled box", function(c: Context)
				return {
					width = 180,
					height = 130,
					corners = 12,
					BackgroundTransparency = 0,
					BackgroundColor3 = c.types.Color3.fromRGB(60, 94, 246),
				}
			end),
		},
	}
end
