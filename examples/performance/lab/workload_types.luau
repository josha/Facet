--!strict
type FacetModule = typeof(require("@repo/tools/typecheck/aliases").FacetModule)
type Runtime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type Host = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type Controls = typeof(require("@repo/tools/typecheck/aliases").Controls)
type RobloxTypes = typeof(require("@repo/tools/typecheck/aliases").RobloxTypes)
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type NumberMapCell = typeof(require("@repo/tools/typecheck/aliases").NumberMapCell)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type CollectionStatusCell = typeof(require("@repo/tools/typecheck/aliases").CollectionStatusCell)
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))

export type Row = {
	read id: string,
	read name: string,
	read detail: string?,
	read imageKey: string?,
	read enabled: boolean?,
	read rank: number?,
	read team: string?,
	read value: number?,
}
export type Context = {
	read Facet: FacetModule,
	read runtime: Runtime,
	read Host: Host,
	read UI: Controls,
	read types: RobloxTypes,
	read viewport: { w: number, h: number },
	read frame: ((number?) -> ())?,
	read engine: unknown,
	read target: Instance?,
	read rowCount: number?,
	read rowSize: number?,
	rowModels: { values: { [string]: NumberCell }, toggles: { [string]: BooleanCell } }?,
	onRowActivate: ((Row) -> ())?,
	read rowBuilder: (Context, ReadOnlyValue<Row>, { full: boolean }) -> GuiObject,
	read themePackages: { ThemePackage }?,
	read themeNames: { string }?,
}
export type LabContext = {
	read Facet: FacetModule,
	read runtime: Runtime,
	read Host: Host,
	read UI: Controls,
	read types: RobloxTypes,
	read viewport: { w: number, h: number },
	read engine: unknown,
	read target: Instance?,
	read heartbeat: RBXScriptSignal<number>,
	read themeName: ReadOnlyValue<string>?,
	read setTheme: ((string) -> ())?,
	read probe: ((Probe) -> ())?,
	read captureFacts: () -> { [string]: unknown },
	read emitCapture: ((CaptureRow) -> ())?,
}
export type Arm = {
	rows: number,
	pressesDriven: number,
	effectsBuilt: number,
	requests: number,
	mountMs: number?,
	pressMs: number?,
}
export type Counters = {
	enabled: boolean,
	built: number,
	requests: number,
	presses: number,
	physicalOutputMeasured: boolean,
	arms: { [string]: Arm },
}
export type Workload = {
	build: () -> GuiObject,
	step: () -> (),
	disclosure: () -> Frame,
	ready: boolean?,
	counters: Counters?,
	setEnabled: ((boolean) -> ())?,
	read rows: ReadOnlyValue<{ Row }>?,
	n: number?,
	list: ScrollingFrame?,
	status: CollectionStatusCell?,
	extents: NumberMapCell?,
	values: { [string]: StringCell }?,
	read rowModels: { values: { [string]: NumberCell }, toggles: { [string]: BooleanCell } }?,
}
export type CaptureRow = {
	[string]: unknown,
	rows: number,
	datasetDigest: string,
	viewport: string?,
	evidenceClass: string,
	studioVersion: string,
}
export type ProbeState = {
	read selected: string,
	read playing: boolean,
	read rows: number,
	read iterations: number,
	read queued: number,
	read captures: number,
	read active: Workload?,
	read ready: boolean,
}
export type Probe = {
	read select: (string, number?) -> (),
	read step: (number) -> (),
	read run: () -> (),
	read stop: () -> (),
	read reset: () -> (),
	read capture: () -> CaptureRow,
	read clean: (boolean) -> (),
	read theme: (string) -> (),
	read sweep: () -> (),
	read ramp: () -> (),
	read state: () -> ProbeState,
}

return (nil :: unknown) :: {
	Context: Context,
	Row: Row,
	LabContext: LabContext,
	Workload: Workload,
	CaptureRow: CaptureRow,
	Probe: Probe,
}
