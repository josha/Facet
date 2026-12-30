--!strict
local Compose = require("./vendor/compose/src/core")
local ComposeDesign = require("./vendor/compose/src/design/types")
local FacetDesign = require("./design/types")
local SurfaceTypes = require("./surface_types")
local ControlTypes = require("./ui/control_types")
local SharedTypes = require("./ui/types")
local ThemeTypes = require("./ui/theme_types")
local studio = require("./design/studio")

type Use = Compose.Use
type ReadOnlyThemePackage = ThemeTypes.ReadOnlyThemePackage
type DesignKind = ComposeDesign.Kind
type DesignResolved = ComposeDesign.Resolved

return function(
	core: SurfaceTypes.ComposeModule,
	roblox: SurfaceTypes.ComposeRobloxModule,
	DesignEditor: SurfaceTypes.DesignEditorModule,
	designModule: () -> SurfaceTypes.DesignModule,
	controls: (Compose.Runtime, ControlTypes.Config?) -> ControlTypes.Controls,
	design: () -> SurfaceTypes.DesignKit,
	tag: <T>(instance: T, tags: SurfaceTypes.StyleTags) -> T,
	themes: ThemeTypes.Themes,
	options: FacetDesign.StudioOptions?
): FacetDesign.StudioEditorKit
	return studio(function(workspaceThemes: { studio.WorkspaceTheme }): studio.Workspace
		local runtime = roblox.createRuntime()
		local ok, result = pcall(function(): studio.Workspace
			local Host = runtime.constructors
			local themeChoices: { string } = {}
			local byName: { [string]: studio.WorkspaceTheme } = {}
			for _, choice in workspaceThemes do
				table.insert(themeChoices, choice.name)
				byName[choice.name] = choice
			end
			local selectedTheme = core.cell(workspaceThemes[1])
			local theme = core.formula(function(use: Use): ReadOnlyThemePackage
				return use(selectedTheme).theme
			end)
			local palette = core.formula(function(use: Use): string
				return use(selectedTheme).palette
			end)
			local textSize = core.cell("Medium")
			local UI = controls(runtime, { theme = theme, environment = { preferredTextSize = textSize } })
			local kit = design()
			local authored = kit.library({
				theme = if options and options.theme then options.theme else workspaceThemes[1].theme,
				UI = UI,
				designs = if options then options.registry else nil,
				extension = if options then options.extension else nil,
				tokens = if options then options.tokens else nil,
				motion = kit.motion(UI),
				host = function(className: string, name: string, props: { [unknown]: unknown }): unknown
					return runtime.constructors[className](props, name)
				end,
				provide = function(content: unknown): unknown
					local sheet = themes.createStyleSheet(runtime, theme, { theme = palette })
					local styles: Compose.Child = sheet
					local linkProps: SharedTypes.StyleLinkNativeProps = { StyleSheet = core.static(sheet) }
					local link: Compose.Child = Host.StyleLink(linkProps)
					local design: Compose.Child? = if typeof(content) == "Instance" then content else nil
					local themeProps: SharedTypes.FrameNativeProps = {
						Name = "FacetTheme",
						ClipsDescendants = true,
						Size = UDim2.fromScale(1, 1),
						BorderSizePixel = 0,
						styles,
						link,
						design,
					}
					return tag(Host.Frame(themeProps), { "facet-surface", "facet-design-preview" })
				end,
			})
			local inheriting: { [string]: DesignKind } = {}
			for name, kind in authored.kinds do
				local build = kind.build
				local copy = table.clone(kind)
				copy.build = function(props: { [string]: DesignResolved }, children: { unknown }, node: string): unknown
					return UI.provide(function(): unknown
						return build(props, children, node)
					end)
				end
				inheriting[name] = copy
			end
			local library = table.clone(authored)
			library.kinds = inheriting
			return {
				UI = UI,
				runtime = runtime,
				environment = roblox.designEnvironment(),
				library = library,
				root = "Screen",
				resolveToken = if options then options.resolveToken else nil,
				tokens = if options then options.tokenPaths else nil,
				devices = if options and options.resolution
					then { DesignEditor.devices.custom("Canvas", options.resolution) }
					elseif options then options.stages
					else nil,
				previews = {
					{
						name = "Theme",
						choices = themeChoices,
						select = function(choice: string)
							selectedTheme:set(assert(byName[choice], "Unknown workspace theme: " .. choice))
						end,
					},
					{
						name = "Text size",
						choices = if options and options.textSizes
							then options.textSizes
							else { "Medium", "Large", "Larger", "Largest" },
						select = function(choice: string)
							textSize:set(choice)
						end,
					},
				},
				dispose = function()
					runtime:dispose()
				end,
			}
		end)
		if not ok then
			runtime:dispose()
			error(result, 0)
		end
		return result
	end, options, themes.neutralPackage(), { core = core, design = designModule(), editor = DesignEditor })
end
