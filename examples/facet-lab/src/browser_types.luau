--!strict
local catalog = require("./catalog")
local labSettings = require("./lab_settings")
type Settings = labSettings.Settings
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ExampleContext = typeof(require("@repo/examples/types").Context)
type FacetModule = typeof(require("@repo/tools/typecheck/aliases").FacetModule)
type App = typeof(require("@repo/tools/typecheck/aliases").App)
type Controls = typeof(require("@repo/tools/typecheck/aliases").Controls)
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type UnknownCell = typeof(require("@repo/tools/typecheck/aliases").UnknownCell)
type Value<T> = typeof(require("@repo/examples/types").Value<<T>>())
export type Page = {
	id: string,
	title: string,
	family: string,
	kind: string,
	data: catalog.PageDefinition,
	helpers: { Page }?,
}
export type CatalogData = {
	families: { { id: string, label: string, pages: { Page } } },
	pages: { [string]: Page },
	missing: { string },
	stale: { string },
}
export type PageState = {
	examples: BooleanCell,
	axis: { [string]: UnknownCell },
	flags: { [string]: BooleanCell },
	values: { [string]: UnknownCell },
	version: NumberCell,
	revision: NumberCell,
	log: Value<{ string }>,
}
export type Context = {
	Facet: FacetModule,
	Compose: ComposeModule,
	UI: Controls,
	Host: RobloxHost,
	runtime: typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime),
	types: typeof(require("@repo/tools/typecheck/aliases").RobloxTypes),
	packages: { [string]: ThemePackage },
	theme: Value<ThemePackage>,
	themeName: StringCell,
	themeMode: StringCell,
	sceneVisible: BooleanCell,
	preview: (ExampleContext, Instance, GuiObject) -> Frame,
}
export type MountOpts = { Facet: FacetModule, app: App, ctx: Context, settings: Settings, catalog: CatalogData }
return {}
