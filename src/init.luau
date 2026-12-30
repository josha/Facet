--!strict
local Compose = require("@self/vendor/compose/src/core")
local Roblox = require("@self/vendor/compose/src/roblox")
local ComposeDesign = require("@self/vendor/compose/src/design/types")
local FacetDesign = require("@self/design/types")
local ControlTypes = require("@self/ui/control_types")
local DiegeticTypes = require("@self/ui/diegetic_types")
export type DiegeticScreenProps = DiegeticTypes.DiegeticScreenProps
local CameraRigTypes = require("@self/ui/camera_rig_types")
export type CameraPose = CameraRigTypes.CameraPose
export type CameraRigOptions = CameraRigTypes.CameraRigOptions
export type CameraRig = CameraRigTypes.CameraRig
local SharedTypes = require("@self/ui/types")
local CollectionProps = require("@self/ui/collection_props")
local SpatialProps = require("@self/ui/spatial_grid_props")
local ContentProps = require("@self/ui/content_props")
local EffectProps = require("@self/ui/effect_props")
local InputProps = require("@self/ui/input_props")
local LayoutProps = require("@self/ui/layout_props")
local MediaProps = require("@self/ui/media_props")
local HudProps = require("@self/ui/hud_props")
local HudTypes = require("@self/ui/hud_types")
local format = require("@self/ui/format")
export type TimerProps = HudProps.TimerProps
export type StatProps = HudProps.StatProps
export type StatFormat = HudTypes.StatFormat
export type StatLayout = HudTypes.StatLayout
export type StatTier = HudTypes.StatTier
export type StatValue = HudTypes.StatValue
export type WorldMarkerProps = HudProps.WorldMarkerProps
export type TimerControls = HudTypes.TimerControls
export type TypewriterProps = HudProps.TypewriterProps
export type TypewriterControls = HudTypes.TypewriterControls
export type CompactOptions = format.CompactOptions
export type GroupedOptions = format.GroupedOptions
export type DurationOptions = format.DurationOptions
local review = require("@self/ui/review_types")
type ReviewModule = typeof(require("@self/ui/review"))
local loadedReview: ReviewModule? = nil
local function reviewModule(): ReviewModule
	local module = loadedReview
	if module == nil then
		local loaded = require("@self/ui/review")
		loadedReview = loaded
		return loaded
	end
	return module
end
local lazyReview = (
	table.freeze({
		analyze = function(...)
			return reviewModule().analyze(...)
		end,
		collect = function(...)
			return reviewModule().collect(...)
		end,
		paintRect = function(...)
			return reviewModule().paintRect(...)
		end,
		screen = function(...)
			return reviewModule().screen(...)
		end,
		screens = function(...)
			return reviewModule().screens(...)
		end,
		fixes = table.freeze(setmetatable({}, {
			__index = function(_: unknown, key: unknown): unknown
				return ((reviewModule().fixes :: unknown) :: { [unknown]: unknown })[key]
			end,
			__iter = function(): (typeof(next), { [string]: string })
				return next, reviewModule().fixes
			end,
		})),
	}) :: unknown
) :: ReviewModule
export type ReviewReport = review.ReviewReport
export type ReviewSnapshot = review.ReviewSnapshot
export type ReviewElement = review.ReviewElement
export type ReviewFinding = review.ReviewFinding
export type ReviewOptions = { root: Instance? }
local NavigationProps = require("@self/ui/navigation_props")
local OverlayProps = require("@self/ui/overlay_props")
local RadialProps = require("@self/ui/radial_props")
local ZoomTravelProps = require("@self/ui/zoom_travel_props")
local InputTypes = require("@self/ui/input_types")
local CommandTypes = require("@self/ui/command_types")
export type CommandTarget<K> = CommandTypes.CommandTarget<K>
export type Command<K> = CommandTypes.Command<K>
export type CommandSpec<K> = CommandTypes.CommandSpec<K>
export type CommandScope<K> = CommandTypes.CommandScope<K>
local NavigationTypes = require("@self/ui/navigation_types")
local RadialTypes = require("@self/ui/radial_types")
local CollectionTypes = require("@self/ui/collection_types")
local MediaTypes = require("@self/ui/media_types")
local ContentTypes = require("@self/ui/content_types")
local ThemeTypes = require("@self/ui/theme_types")
local LayoutTypes = require("@self/ui/layout_types")
local AppTypes = require("@self/ui/app_types")
local SurfaceTypes = require("@self/surface_types")
local createSurface = require("@self/surface")
local freeze = require("@self/ui/freeze")
local OverlayTypes = require("@self/ui/overlay_types")
local ColorPickerTypes = require("@self/ui/color_picker_types")
local DateTimePickerTypes = require("@self/ui/date_time_picker_types")
local CivilTypes = require("@self/ui/civil_date_types")
local adaptive = require("@self/ui/adaptive")
local GestureTypes = require("@self/ui/gesture_arbitration")
local EnvironmentTypes = require("@self/ui/environment_types")
local EffectTypes = require("@self/ui/effect_types")
export type SequenceStep = EffectTypes.SequenceStep
export type SequenceSpec = EffectTypes.SequenceSpec
export type Sequence = EffectTypes.Sequence
export type ShakeOptions = EffectTypes.ShakeOptions
export type FlashProps = EffectProps.FlashProps
local ZoomTravelTypes = require("@self/ui/zoom_travel_types")
export type ZoomViewProps = ZoomTravelProps.ZoomViewProps
export type ZoomControls = ZoomTravelTypes.ZoomControls
export type ZoomRect = ZoomTravelTypes.Rect
export type TravelProps = ZoomTravelProps.TravelProps
export type NavigationSplitViewProps = NavigationProps.NavigationSplitViewProps
export type SplitColumn = NavigationTypes.SplitColumn
export type ButtonProps = InputProps.ButtonProps
export type Cooldown = InputTypes.Cooldown
export type HelpSpec = InputTypes.HelpSpec
export type HelpRow = InputTypes.HelpRow
export type ToggleProps = InputProps.ToggleProps
export type TextInputProps = InputProps.TextInputProps
export type NumberInputProps = InputProps.NumberInputProps
export type StepperProps = InputProps.StepperProps
export type SliderProps = InputProps.SliderProps
export type RatingProps = InputProps.RatingProps
export type LevelPickerProps = InputProps.LevelPickerProps
export type ChipProps = InputProps.ChipProps
export type ShortcutHintProps = InputProps.ShortcutHintProps
export type ToggleCellProps = InputProps.ToggleCellProps
export type ToggleRequestProps = InputProps.ToggleRequestProps
export type TextInputCellProps = InputProps.TextInputCellProps
export type TextInputRequestProps = InputProps.TextInputRequestProps
export type TextInputNumberCellProps = InputProps.TextInputNumberCellProps
export type TextInputNumberRequestProps = InputProps.TextInputNumberRequestProps
export type NumberInputCellProps = InputProps.NumberInputCellProps
export type NumberInputRequestProps = InputProps.NumberInputRequestProps
export type StepperCellProps = InputProps.StepperCellProps
export type StepperRequestProps = InputProps.StepperRequestProps
export type SliderCellProps = InputProps.SliderCellProps
export type SliderRequestProps = InputProps.SliderRequestProps
export type SliderRangeProps = InputProps.SliderRangeProps
export type RatingCellProps = InputProps.RatingCellProps
export type RatingRequestProps = InputProps.RatingRequestProps
export type RatingReadOnlyProps = InputProps.RatingReadOnlyProps
export type LevelPickerCellProps = InputProps.LevelPickerCellProps
export type LevelPickerRequestProps = InputProps.LevelPickerRequestProps
export type LevelPickerReadOnlyProps = InputProps.LevelPickerReadOnlyProps
export type ChipCellProps = InputProps.ChipCellProps
export type ChipRequestProps = InputProps.ChipRequestProps
export type ChipRemovableProps = InputProps.ChipRemovableProps
export type ShortcutHintKeysProps = InputProps.ShortcutHintKeysProps
export type ShortcutHintActionProps = InputProps.ShortcutHintActionProps
export type ButtonGuideProps = InputProps.ButtonGuideProps
export type ButtonGuideEntry = InputTypes.ButtonGuideEntry
export type ButtonRole = InputTypes.ButtonRole
export type TextCommitReason = InputTypes.TextCommitReason
export type CommitReason = InputTypes.CommitReason
export type ClearButtonMode = InputTypes.ClearButtonMode
export type MenuItem<V = string> = NavigationTypes.MenuItem<V>
export type MenuCommand = NavigationTypes.MenuCommand
export type MenuSpec<V = string> = NavigationProps.MenuSpec<V>
export type PickerOption<V = string> = NavigationTypes.PickerOption<V>
export type PickerSpec<V = string> = NavigationProps.PickerSpec<V>
export type SinglePickerSpec<V = string> = NavigationProps.SinglePickerSpec<V>
export type MultiplePickerSpec<V = string> = NavigationProps.MultiplePickerSpec<V>
export type SplitButtonSpec<V = string> = NavigationProps.SplitButtonSpec<V>
export type ComboBoxSpec = NavigationProps.ComboBoxSpecInput
export type DisclosureGroupSpec = NavigationProps.DisclosureGroupSpecInput
export type CollapsibleViewSpec = NavigationProps.CollapsibleViewSpecInput
export type AlertAction<P = unknown> = NavigationTypes.AlertAction<P>
export type AlertSpec<P = unknown> = NavigationProps.AlertSpec<P>
export type SheetDetent = NavigationTypes.SheetDetent
export type SheetSpec = NavigationProps.SheetSpecInput
export type CalloutSpec = NavigationProps.CalloutSpecInput
export type Tab = NavigationTypes.Tab
export type TabViewSpec = NavigationProps.TabViewSpecInput
export type NavigationEntry<P = unknown> = NavigationTypes.NavigationEntry<P>
export type NavigationPath<P = unknown> = { NavigationTypes.NavigationEntry<P> }
export type NavigationDestination<P = unknown> = NavigationTypes.NavigationDestination<P>
export type NavigationStackSpec<P = unknown> = NavigationProps.NavigationStackSpec<P>
export type PageViewSpec = NavigationProps.PageViewSpecInput
export type RadialItem<V = string> = RadialTypes.RadialItem<V>
export type RadialChoice<V = string> = RadialTypes.RadialChoice<V>
export type RadialAction<V = string> = RadialTypes.RadialAction<V>
export type RadialMenuSpec<V = string> = RadialProps.RadialMenuSpec<V>
export type SlotControls<K> = CollectionTypes.SlotControls<K>
export type FocusControls<K> = CollectionTypes.FocusControls<K>
export type CollectionPlacement = Compose.Placement
export type Transition = NavigationTypes.Transition
export type TransitionContext = NavigationTypes.TransitionContext
export type SpatialPlacement = EnvironmentTypes.DropPlacement
export type SpatialGridSpec<V, K> = SpatialProps.SpatialGridSpecInput<V, K>
export type KeyedCollectionSpec<V, K> = CollectionProps.KeyedCollectionSpecInput<V, K>
export type IdentityCollectionSpec<V> = CollectionProps.IdentityCollectionSpecInput<V>
export type CollectionSpec<V, K> = CollectionProps.CollectionSpecInput<V, K>
export type RowAction = CollectionTypes.RowAction
export type RowActionsOptions = CollectionProps.RowActionsOptionsInput
export type RowActionsSpec = CollectionProps.RowActionsSpecInput
export type CellDraft = CollectionTypes.CellDraft
export type CellEditorSpec = CollectionProps.CellEditorSpecInput
export type TableColumn<V, K> = CollectionTypes.TableColumn<V, K>
export type KeyedTableSpec<V, K> = CollectionProps.KeyedTableSpecInput<V, K>
export type IdentityTableSpec<V> = CollectionProps.IdentityTableSpecInput<V>
export type TableSpec<V, K> = CollectionProps.TableSpecInput<V, K>
export type OutlineSpec<V, K> = CollectionProps.OutlineSpecInput<V, K>
export type KeyedOutlineSpec<V, K> = CollectionProps.KeyedOutlineSpecInput<V, K>
export type IdentityOutlineSpec<V> = CollectionProps.IdentityOutlineSpecInput<V>
export type HierarchyOptions<V, K> = CollectionTypes.HierarchyOptions<V, K>
export type TextProps = MediaProps.TextProps
export type LabelProps = MediaProps.LabelProps
export type ImageProps = MediaProps.ImageProps
export type BadgeProps = MediaProps.BadgeProps
export type StatusIndicatorProps = MediaProps.StatusIndicatorProps
export type PathProps = MediaProps.PathProps
export type PathPoint = MediaTypes.PathPoint
export type ProgressViewProps = MediaProps.ProgressViewProps
export type SkeletonProps = MediaProps.SkeletonProps
export type ImageResource = MediaTypes.ImageResource
export type AsyncImageProps = MediaProps.AsyncImageProps
export type AvatarProps = MediaProps.AvatarProps
export type AvatarMember = MediaTypes.AvatarMember
export type AvatarGroupProps = MediaProps.AvatarGroupProps
export type StageProps = MediaProps.StageProps
export type PaginationSpec = ContentProps.PaginationSpecInput
export type StepIndicatorSpec = ContentProps.StepIndicatorSpecInput
export type Step = ContentTypes.Step
export type VoteSpec = ContentProps.VoteSpecInput
export type CardSpec = ContentProps.CardSpecInput
export type CardControls = ContentTypes.CardControls
export type CardAction = ContentTypes.CardAction
export type CardMenu = ContentTypes.CardMenu
export type CardBadge = ContentTypes.CardBadge
export type CardBadges = ContentTypes.CardBadges
export type BadgeValue = ContentTypes.BadgeValue
export type BadgedOptions = ContentTypes.BadgedOptions
export type Space = LayoutTypes.Space
export type Padding = LayoutTypes.Padding
export type Sides = LayoutTypes.Sides
export type Extent = LayoutTypes.Extent
export type StackTail = LayoutTypes.StackTail
export type StackTailSide = LayoutTypes.StackTailSide
export type StackProps = LayoutProps.StackProps
export type ScreenProps = LayoutProps.ScreenProps
export type ZStackProps = LayoutProps.ZStackProps
export type GroupProps = LayoutProps.GroupProps
export type ScrollViewProps = LayoutProps.ScrollViewProps
export type GridProps = LayoutProps.GridProps
export type AdaptiveStackProps = LayoutProps.AdaptiveStackProps
export type ViewThatFitsProps = LayoutProps.ViewThatFitsProps
export type ErrorBoundaryProps = LayoutProps.ErrorBoundaryProps
export type DividerOrientation = LayoutTypes.DividerOrientation
export type DividerProps = LayoutProps.DividerProps
export type SpacerProps = LayoutProps.SpacerProps
export type CompositionProps = LayoutProps.CompositionProps
export type RegionProps = LayoutProps.RegionProps
export type Zone = LayoutTypes.Zone
export type OverlayAction = OverlayTypes.Action
export type DialogAction = OverlayTypes.DialogAction
export type ActionRole = OverlayTypes.ActionRole
export type ToastAction = OverlayTypes.ToastAction
export type PopoverSource = OverlayTypes.PopoverSource
export type OverlayRect = OverlayTypes.Rect
export type DialogDismissReason = OverlayTypes.DialogDismissReason
export type DialogPresentation = OverlayTypes.DialogPresentation
export type DialogBodyHeight = OverlayTypes.DialogBodyHeight
export type PopoverDismissReason = OverlayTypes.PopoverDismissReason
export type ToastDismissReason = OverlayTypes.ToastDismissReason
export type ToastReading = OverlayTypes.ToastReading
export type NoticeSeverity = OverlayTypes.NoticeSeverity
export type ColorSwatch = ColorPickerTypes.Swatch
export type ColorPickerMode = ColorPickerTypes.Mode
export type ColorPickerDismissReason = ColorPickerTypes.DismissReason
export type DateRangePreset = DateTimePickerTypes.Preset
export type DateTimePickerDismissReason = DateTimePickerTypes.DismissReason
export type ControlSize = MediaTypes.ControlSize
export type Status = MediaTypes.Status
export type TextRole = MediaTypes.TextRole
export type Presence = MediaTypes.Presence
export type ImageScaleMode = MediaTypes.ScaleMode
export type ImagePaintRect = MediaTypes.PaintRect
export type ImageLoader = MediaTypes.ImageLoader
export type VoteValue = ContentTypes.VoteValue
export type StepState = ContentTypes.StepState
export type PaginationForm = ContentTypes.PaginationForm
export type TabPlacement = NavigationTypes.Placement
export type TabSelectionIndicator = NavigationTypes.TabSelectionIndicator
export type OverlayMedia = OverlayTypes.Media
export type OverlayHero = OverlayTypes.Hero
export type DialogSpec = OverlayProps.DialogSpecInput
export type PopoverSpec = OverlayProps.PopoverSpecInput
export type NoticeSpec = OverlayProps.NoticeSpecInput
export type NavBarSpec = OverlayProps.NavBarSpecInput
export type ToastSpec = OverlayProps.ToastSpecInput
export type DateTimePickerProps = InputProps.DateTimePickerProps
export type ColorPickerProps = InputProps.ColorPickerProps
export type Controls = ControlTypes.Controls
export type AlertBuilder = ControlTypes.AlertBuilder
export type RadialMenuBuilder = ControlTypes.RadialMenuBuilder
export type Host = SharedTypes.NamedHost
export type Child = SharedTypes.Child
export type Environment = EnvironmentTypes.Environment
export type InteractionClasses = EnvironmentTypes.InteractionClasses
export type SafeInsets = EnvironmentTypes.SafeInsets
export type WorldAnchorOptions = EnvironmentTypes.WorldAnchorOptions
export type WorldAnchor = EnvironmentTypes.WorldAnchor
export type WorldAnchorPoint = EnvironmentTypes.WorldAnchorPoint
export type GameplayInputTarget = EnvironmentTypes.GameplayInputTarget
export type GameplayInputOptions = EnvironmentTypes.GameplayInputOptions
export type GameplayInput = EnvironmentTypes.GameplayInput
export type ScrollOptions = EnvironmentTypes.ScrollOptions
export type GestureKind = GestureTypes.Kind
export type GestureOptions = GestureTypes.Options
export type GestureDecision = GestureTypes.Decision
export type GestureBinding = GestureTypes.Binding
export type DraggableSpec = EnvironmentTypes.DraggableSpec
export type WorldDragOptions = EnvironmentTypes.WorldDragOptions
export type DropTargetSpec = EnvironmentTypes.DropTargetSpec
export type DropInfo = EnvironmentTypes.DropInfo
export type DropOperation = EnvironmentTypes.DropOperation
export type DropDestination = EnvironmentTypes.DropDestination
export type DropInsertion = EnvironmentTypes.DropInsertion
export type AdjustableOptions = InputTypes.AdjustableOptions
export type HapticKind = InputTypes.HapticKind
export type Adaptive = adaptive.Adaptive
export type App = AppTypes.App
export type AppOptions = AppTypes.AppOptions
export type Component = AppTypes.Component
export type AnchoredOptions = AppTypes.AnchoredOptions
export type ToastOptions = AppTypes.ToastOptions
export type MountOptions = AppTypes.MountOptions
export type ControlOptions = ControlTypes.Config
export type TouchReservation = SharedTypes.TouchReservation
export type ThemePackage = ThemeTypes.ThemePackage
export type ReadOnlyThemePackage = ThemeTypes.ReadOnlyThemePackage
export type ThemeDefinition = ThemeTypes.ThemeDefinition
export type ThemeFinish = ThemeTypes.Finish
export type IconEntry = ThemeTypes.IconEntry
export type IconGlyph = ThemeTypes.IconGlyph
export type PalettePatch = ThemeTypes.PalettePatch
export type PaletteExtra = ThemeTypes.PaletteExtra
export type SkinLayerPatch = ThemeTypes.SkinLayerPatch
export type ThemeRule = ThemeTypes.Rule
export type ThemeRuleProperties = ThemeTypes.AuthoredRuleProperties
export type TypographyPatch = ThemeTypes.TypographyPatch
export type RGB = ThemeTypes.RGB
export type Gradient = ThemeTypes.Gradient
export type CivilDate = CivilTypes.CivilDate
export type CivilRange = CivilTypes.Range
export type CivilLocale = CivilTypes.Locale
export type CivilDateModule = CivilTypes.Module
export type Value<T> = Compose.Value<T>
export type ReadOnlyValue<T> = Compose.ReadOnlyValue<T>
export type Input<T> = SharedTypes.Input<T>
export type ValueString = SharedTypes.ValueString
export type ValueBoolean = SharedTypes.ValueBoolean
export type ValueNumber = SharedTypes.ValueNumber
export type Activate = (InputObject?, number?) -> ()
export type Runtime = Compose.Runtime
export type Owner = Compose.Owner
export type Use = Compose.Use
export type ComposeModule = SurfaceTypes.ComposeModule
export type ComposeRobloxModule = SurfaceTypes.ComposeRobloxModule
export type DesignModule = SurfaceTypes.DesignModule
export type DesignEditorModule = FacetDesign.EditorModule
export type DesignModules = SurfaceTypes.DesignModules
export type DesignContext = FacetDesign.Context
export type DesignControlSpec = FacetDesign.ControlSpec
export type DesignSeed = FacetDesign.Seed
export type DesignStudioKit = FacetDesign.StudioKit
export type DesignStudioOptions = FacetDesign.StudioOptions
export type DesignStudioEditor = FacetDesign.StudioEditor
export type DesignStudioEditorKit = FacetDesign.StudioEditorKit
export type DesignStudioSample = FacetDesign.StudioSample
export type DesignStudioSampleBindings = FacetDesign.StudioSampleBindings
export type DesignStudioTheme = FacetDesign.StudioTheme
export type DesignStudioStage = FacetDesign.StudioStage
export type DesignStudioFrame = FacetDesign.StudioFrame
export type DesignStudioResult = FacetDesign.StudioResult
export type DesignMotion = FacetDesign.Motion
export type DesignLibrary = ComposeDesign.Library
export type DesignDocument = ComposeDesign.Document
export type DesignNode = ComposeDesign.Node
export type DesignValue = ComposeDesign.Value
export type DesignField = ComposeDesign.Field
export type DesignKind = ComposeDesign.Kind
export type DesignResolved = ComposeDesign.Resolved
export type DesignRegistered = FacetDesign.RegisteredDesign
export type DesignExtension = FacetDesign.Extension
export type DesignLiteral = ComposeDesign.Literal
export type DesignInput = ComposeDesign.Input
export type DesignItemField = ComposeDesign.ItemField
export type DesignOutput = ComposeDesign.Output
export type DesignInputType = ComposeDesign.InputType
export type DesignState = ComposeDesign.State
export type DesignSequence = ComposeDesign.Sequence
export type DesignPlayer = ComposeDesign.Player
export type DesignEmitOptions = ComposeDesign.EmitOptions
export type DesignKit = SurfaceTypes.DesignKit
export type StyleTags = SurfaceTypes.StyleTags
export type Facet = SurfaceTypes.Facet

local VERSION = "0.27.0"
local COMPOSE_COMMIT = "413ba481e5265f9edcbd6758ec5d0abbfdfb6ac4"
local COMPOSE_VERSION = "0.15.1"

local function host(runtimeOrApp: Runtime | { read runtime: Runtime }): Host
	if type(runtimeOrApp) == "table" then
		local bag = (runtimeOrApp :: unknown) :: {
			runtime: { constructors: { [string]: (unknown) -> unknown }? }?,
			constructors: { [string]: (unknown) -> unknown }?,
		}
		local resolved = if type(bag.runtime) == "table" then bag.runtime else bag
		if resolved ~= nil and type(resolved.constructors) == "table" then
			return createSurface.wrapHost(resolved.constructors) :: Host
		end
	end
	error("Facet.host: pass a Compose runtime or Facet app (for example, Facet.host(app.runtime))", 2)
end

local function bind(core: ComposeModule, roblox: ComposeRobloxModule, designModules: DesignModules?): Facet
	local fields = (core :: unknown) :: { [string]: unknown }
	local parts = createSurface.create(core, fields, roblox, designModules, VERSION, COMPOSE_COMMIT, COMPOSE_VERSION)
	local surface: Facet
	surface = freeze({
		VERSION = VERSION,
		COMPOSE_COMMIT = COMPOSE_COMMIT,
		COMPOSE_VERSION = COMPOSE_VERSION,
		Compose = core,
		Roblox = roblox,
		design = parts.design,
		composeDesign = parts.composeDesign,
		designEditor = parts.designEditor,
		tag = parts.tag,
		present = parts.present,
		controls = parts.controls,
		host = host,
		app = parts.app,
		themes = parts.themes,
		civilDate = parts.civilDate,
		adaptive = parts.adaptive,
		gamepadContention = parts.gamepadContention,
		pathShapes = parts.pathShapes,
		richText = parts.richText,
		format = parts.format,
		review = lazyReview,
		recipes = parts.recipes,
		inputPriority = parts.inputPriority,
		bind = bind,
	})
	return surface
end

local defaultSurface: Facet? = nil
local function defaultFields(): { [unknown]: unknown }
	if defaultSurface == nil then
		createSurface.verify(Compose, Compose.version, COMPOSE_VERSION, VERSION, true)
		defaultSurface = bind(Compose, Roblox)
	end
	return (defaultSurface :: unknown) :: { [unknown]: unknown }
end

local lazy: { [string]: unknown } = {}
lazy.__index = function(_: unknown, key: unknown): unknown
	if key == "bind" then
		return bind
	elseif key == "VERSION" then
		return VERSION
	elseif key == "COMPOSE_COMMIT" then
		return COMPOSE_COMMIT
	elseif key == "COMPOSE_VERSION" then
		return COMPOSE_VERSION
	end
	local fields = defaultFields()
	lazy.__index = fields
	return fields[key]
end
lazy.__iter = function()
	return next, defaultFields()
end

return (table.freeze(setmetatable({}, lazy)) :: unknown) :: Facet
