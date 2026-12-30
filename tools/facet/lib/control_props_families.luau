--!strict

export type Variant = {
	name: string,
	parts: { string },
	params: string?,
	arguments: string?,
	inputs: { [string]: string }?,
}
export type Recipe = {
	name: string,
	params: string?,
	native: string?,
	parts: { string }?,
	variants: { Variant }?,
	alias: string?,
	overrides: { [string]: string }?,
	hidden: boolean?,
	flat: boolean?,
}
export type Family = { output: string, modules: { [string]: string }, recipes: { Recipe } }

local BUTTON = { "Inputs.EnabledOptions", "Inputs.ButtonVisualOptions", "Inputs.ButtonInputOptions" }
local FIELD = { "Inputs.FieldChrome", "Inputs.TextInputOptions", "Inputs.NumberOptions" }

local function with(base: { string }, ...: string): { string }
	local result = table.clone(base)
	for _, part in { ... } do
		table.insert(result, part)
	end
	return result
end

local function keyed(name: string, children: string): Variant
	return { name = name, parts = { children, "Collections.Keyed<V, K>" } }
end

local function identity(name: string, children: string): Variant
	return { name = name, params = "V", arguments = "V, V", parts = { children, "Collections.Identity" } }
end

local FAMILIES: { Family } = {
	{
		output = "src/ui/spatial_grid_props.luau",
		modules = { Spatial = "./spatial_grid_types" },
		recipes = {
			{
				name = "SpatialGridSpec",
				params = "V, K",
				native = "FrameProps",
				parts = { "Spatial.Options<V, K>" },
			},
		},
	},
	{
		output = "src/ui/hud_props.luau",
		modules = { Hud = "./hud_types", Media = "./media_types" },
		recipes = {
			{ name = "TimerProps", native = "TextLabelNativeProps", parts = { "Hud.TimerOptions" } },
			{ name = "StatProps", native = "FrameProps", parts = { "Hud.StatOptions" } },
			{ name = "WorldMarkerProps", native = "FrameProps", parts = { "Hud.WorldMarkerOptions" } },
			{
				name = "TypewriterProps",
				native = "TextLabelNativeProps",
				parts = { "Media.TextOptions", "Hud.TypewriterOptions" },
			},
		},
	},
	{
		output = "src/ui/layout_props.luau",
		modules = { Layout = "./layout_types" },
		recipes = {
			{ name = "GroupProps", native = "CanvasGroupProps", parts = { "Layout.GroupOptions" } },
			{ name = "StackProps", native = "FrameProps", parts = { "Layout.StackOptions" } },
			{ name = "ScreenProps", native = "FrameProps", parts = { "Layout.ScreenOptions" } },
			{ name = "ZStackProps", native = "FrameProps", parts = { "Layout.ZStackOptions" } },
			{ name = "ScrollViewProps", native = "ScrollingFrameProps", parts = { "Layout.ScrollViewOptions" } },
			{ name = "GridProps", native = "FrameProps", parts = { "Layout.GridOptions" } },
			{ name = "AdaptiveStackProps", native = "FrameProps", parts = { "Layout.AdaptiveStackOptions" } },
			{ name = "ViewThatFitsProps", native = "FrameProps", parts = { "Layout.ViewThatFitsOptions" } },
			{ name = "ErrorBoundaryProps", native = "FrameProps", parts = { "Layout.ErrorBoundaryOptions" } },
			{ name = "DividerProps", native = "FrameProps", parts = { "Layout.DividerOptions" } },
			{ name = "SpacerProps", native = "FrameProps", parts = { "Layout.SpacerOptions" } },
			{ name = "RegionProps", native = "FrameProps", parts = { "Layout.RegionOptions" } },
			{ name = "CompositionProps", native = "FrameProps", parts = { "Layout.CompositionOptions" } },
		},
	},
	{
		output = "src/ui/media_props.luau",
		modules = { Media = "./media_types" },
		recipes = {
			{ name = "TextProps", native = "TextLabelNativeProps", parts = { "Media.TextOptions" } },
			{ name = "LabelProps", native = "FrameNativeProps", parts = { "Media.LabelOptions" } },
			{ name = "ImageProps", native = "ImageLabelNativeProps", parts = { "Media.ImageOptions" } },
			{ name = "BadgeProps", native = "TextLabelProps", parts = { "Media.BadgeOptions" } },
			{ name = "StatusIndicatorProps", native = "TextLabelProps", parts = { "Media.StatusIndicatorOptions" } },
			{ name = "PathProps", native = "FrameProps", parts = { "Media.PathOptions" } },
			{ name = "ProgressViewProps", native = "FrameProps", parts = { "Media.ProgressViewOptions" } },
			{ name = "SkeletonProps", native = "FrameProps", parts = { "Media.SkeletonOptions" } },
			{ name = "AsyncImageProps", native = "FrameProps", parts = { "Media.AsyncImageOptions" } },
			{ name = "AvatarProps", native = "TextButtonProps", parts = { "Media.AvatarOptions" } },
			{ name = "AvatarGroupProps", native = "FrameProps", parts = { "Media.AvatarGroupOptions" } },
			{ name = "StageProps", flat = true, native = "ViewportFrameProps", parts = { "Media.StageOptions" } },
		},
	},
	{
		output = "src/ui/input_props.luau",
		modules = {
			Inputs = "./input_types",
			Dates = "./date_time_picker_types",
			Colors = "./color_picker_types",
		},
		recipes = {
			{
				name = "ButtonProps",
				native = "TextButtonProps",
				parts = with(BUTTON, "Inputs.ButtonOptions", "Inputs.TextButtonOptions"),
			},
			{
				name = "ToggleProps",
				native = "TextButtonProps",
				parts = with(BUTTON, "Inputs.ToggleOptions", "Inputs.TextButtonOptions"),
				variants = {
					{ name = "ToggleCellProps", parts = { "Inputs.CellBinding<boolean>" } },
					{ name = "ToggleRequestProps", parts = { "Inputs.RequestBinding<boolean>" } },
				},
			},
			{
				name = "TextInputProps",
				native = "TextBoxProps",
				parts = FIELD,
				variants = {
					{
						name = "TextInputCellProps",
						parts = { "Inputs.CellBinding<string>", "Inputs.TextPresentation" },
					},
					{
						name = "TextInputRequestProps",
						parts = { "Inputs.RequestBinding<string>", "Inputs.TextPresentation" },
					},
					{
						name = "TextInputNumberCellProps",
						parts = { "Inputs.CellBinding<string>", "Inputs.NumberPresentation" },
					},
					{
						name = "TextInputNumberRequestProps",
						parts = { "Inputs.RequestBinding<string>", "Inputs.NumberPresentation" },
					},
				},
			},
			{
				name = "NumberInputProps",
				native = "TextBoxProps",
				parts = with(FIELD, "Inputs.NumberInputModel"),
				variants = {
					{ name = "NumberInputCellProps", parts = { "Inputs.CellBinding<string>" } },
					{ name = "NumberInputRequestProps", parts = { "Inputs.RequestBinding<string>" } },
				},
			},
			{
				name = "StepperProps",
				native = "FrameProps",
				parts = { "Inputs.ValueOptions", "Inputs.StepperOptions" },
				variants = {
					{ name = "StepperCellProps", parts = { "Inputs.CellBinding<number>" } },
					{ name = "StepperRequestProps", parts = { "Inputs.RequestBinding<number>" } },
				},
			},
			{
				name = "SliderProps",
				native = "FrameProps",
				parts = { "Inputs.ValueOptions", "Inputs.SliderOptions" },
				variants = {
					{ name = "SliderCellProps", parts = { "Inputs.SliderCellBinding" } },
					{ name = "SliderRequestProps", parts = { "Inputs.SliderRequestBinding" } },
					{ name = "SliderRangeProps", parts = { "Inputs.SliderRangeBinding" } },
				},
			},
			{
				name = "RatingProps",
				native = "TextButtonProps",
				parts = { "Inputs.RatingOptions" },
				variants = {
					{ name = "RatingCellProps", parts = { "Inputs.LevelCellBinding" } },
					{ name = "RatingRequestProps", parts = { "Inputs.LevelRequestBinding" } },
					{ name = "RatingReadOnlyProps", parts = { "Inputs.LevelReadOnlyBinding" } },
				},
			},
			{
				name = "LevelPickerProps",
				native = "TextButtonProps",
				parts = { "Inputs.LevelPickerOptions" },
				variants = {
					{ name = "LevelPickerCellProps", parts = { "Inputs.LevelCellBinding" } },
					{ name = "LevelPickerRequestProps", parts = { "Inputs.LevelRequestBinding" } },
					{ name = "LevelPickerReadOnlyProps", parts = { "Inputs.LevelReadOnlyBinding" } },
				},
			},
			{
				name = "ChipProps",
				native = "TextButtonNativeProps",
				parts = with(BUTTON, "Inputs.ChipOptions", "Inputs.TextButtonOptions"),
				variants = {
					{ name = "ChipCellProps", parts = { "Inputs.ChipCellSelection" } },
					{ name = "ChipRequestProps", parts = { "Inputs.ChipRequestSelection" } },
					{ name = "ChipRemovableProps", parts = { "Inputs.ChipRemoval" } },
				},
			},
			{
				name = "ShortcutHintProps",
				native = "TextLabelNativeProps",
				parts = { "Inputs.ShortcutHintOptions" },
				variants = {
					{ name = "ShortcutHintKeysProps", parts = { "Inputs.ShortcutKeys" } },
					{ name = "ShortcutHintActionProps", parts = { "Inputs.ShortcutAction" } },
					{ name = "ShortcutHintKeyProps", parts = { "Inputs.ShortcutAdaptiveKey" } },
					{ name = "ShortcutHintGamepadProps", parts = { "Inputs.ShortcutAdaptiveGamepad" } },
				},
			},
			{ name = "ButtonGuideProps", native = "FrameNativeProps", parts = { "Inputs.ButtonGuideOptions" } },
			{ name = "DateTimePickerProps", native = "FrameProps", parts = { "Dates.DateTimePickerOptions" } },
			{ name = "ColorPickerProps", native = "FrameProps", parts = { "Colors.ColorPickerOptions" } },
		},
	},
	{
		output = "src/ui/navigation_props.luau",
		modules = { Nav = "./navigation_types", Inputs = "./input_types" },
		recipes = {
			{
				name = "MenuSpec",
				params = "V = string",
				native = "FrameProps",
				parts = { "Nav.MenuOptions<V>" },
			},
			{
				name = "PickerSpec",
				params = "V = string",
				native = "GuiObjectProps",
				parts = { "Nav.PickerCommon<V>" },
				variants = {
					{ name = "SinglePickerSpec", parts = { "Nav.SingleSelection<V>" } },
					{ name = "MultiplePickerSpec", parts = { "Nav.MultipleSelection<V>" } },
				},
			},
			{
				name = "SplitButtonSpec",
				params = "V = string",
				native = "FrameProps",
				parts = { "Nav.SplitButtonOptions<V>" },
			},
			{ name = "ComboBoxSpec", native = "FrameProps", parts = { "Nav.ComboBoxOptions" } },
			{ name = "DisclosureGroupSpec", native = "FrameProps", parts = { "Nav.DisclosureGroupOptions" } },
			{
				name = "CollapsibleViewSpec",
				native = "TextButtonProps",
				parts = with(BUTTON, "Nav.CollapsibleViewOptions"),
			},
			{
				name = "AlertSpec",
				params = "P = unknown",
				native = "FrameProps",
				parts = { "Nav.AlertOptions<P>" },
			},
			{ name = "SheetSpec", native = "FrameProps", parts = { "Nav.SheetOptions" } },
			{ name = "CalloutSpec", native = "FrameProps", parts = { "Nav.CalloutOptions" } },
			{ name = "TabViewSpec", native = "FrameProps", parts = { "Nav.TabViewOptions" } },
			{
				name = "NavigationStackSpec",
				params = "P = unknown",
				native = "FrameProps",
				parts = { "Nav.NavigationStackOptions<P>" },
			},
			{ name = "PageViewSpec", native = "FrameProps", parts = { "Nav.PageViewOptions" } },
			{
				name = "NavigationSplitViewProps",
				native = "FrameProps",
				parts = { "Nav.NavigationSplitViewOptions" },
			},
		},
	},
	{
		output = "src/ui/radial_props.luau",
		modules = { Radial = "./radial_types" },
		recipes = {
			{
				name = "RadialMenuSpec",
				params = "V = string",
				native = "FrameProps",
				parts = { "Radial.RadialMenuOptions<V>" },
			},
		},
	},
	{
		output = "src/ui/overlay_props.luau",
		modules = { Overlay = "./overlay_types" },
		recipes = {
			{ name = "DialogSpec", native = "FrameProps", parts = { "Overlay.DialogOptions" } },
			{ name = "PopoverSpec", native = "FrameProps", parts = { "Overlay.PopoverOptions" } },
			{ name = "NoticeSpec", native = "FrameProps", parts = { "Overlay.NoticeOptions" } },
			{ name = "NavBarSpec", native = "FrameProps", parts = { "Overlay.NavBarOptions" } },
			{ name = "ToastSpec", native = "FrameProps", parts = { "Overlay.ToastOptions" } },
		},
	},
	{
		output = "src/ui/collection_props.luau",
		modules = { Collections = "./collection_types" },
		recipes = {
			{
				name = "CollectionShape",
				hidden = true,
				params = "V, K",
				overrides = { rowActions = "((current: Compose.ReadOnlyValue<V>, key: K) -> RowActionsOptionsInput?)?" },
				native = "ScrollingFrameProps",
				parts = {
					"Collections.SelectionOptions<V, K>",
					"Collections.ReorderOptions<V, K>",
					"Collections.HierarchyOptions<V, K>",
					"Collections.CollectionOptions<V, K>",
				},
				variants = {
					keyed("KeyedCollectionSpec", "Collections.OptionalChildren<V>"),
					identity("IdentityCollectionSpec", "Collections.OptionalChildren<V>"),
					keyed("KeyedOutlineSpec", "Collections.RequiredChildren<V>"),
					identity("IdentityOutlineSpec", "Collections.RequiredChildren<V>"),
				},
			},
			{ name = "RowActionsOptions", native = "FrameProps", parts = { "Collections.RowActionsFields" } },
			{
				name = "RowActionsSpec",
				native = "FrameProps",
				parts = { "Collections.RowActionsFields", "Collections.RowActionsContent" },
			},
			{ name = "CellEditorSpec", native = "FrameProps", parts = { "Collections.CellEditorOptions" } },
			{
				name = "TableShape",
				hidden = true,
				params = "V, K",
				overrides = { rowActions = "((current: Compose.ReadOnlyValue<V>, key: K) -> RowActionsOptionsInput?)?" },
				native = "FrameProps",
				parts = {
					"Collections.SelectionOptions<V, K>",
					"Collections.ReorderOptions<V, K>",
					"Collections.HierarchyOptions<V, K>",
					"Collections.TableOptions<V, K>",
				},
				variants = {
					{
						name = "KeyedTableSpec",
						parts = { "Collections.OptionalChildren<V>", "Collections.Keyed<V, K>" },
						inputs = { key = "(((item: V, index: number) -> K) | string)?" },
					},
					identity("IdentityTableSpec", "Collections.OptionalChildren<V>"),
				},
			},
			{
				name = "CollectionSpec",
				params = "V, K",
				alias = "KeyedCollectionSpec<V, K> | IdentityCollectionSpec<V>",
			},
			{ name = "OutlineSpec", params = "V, K", alias = "KeyedOutlineSpec<V, K> | IdentityOutlineSpec<V>" },
			{ name = "TableSpec", params = "V, K", alias = "KeyedTableSpec<V, K> | IdentityTableSpec<V>" },
		},
	},
	{
		output = "src/ui/content_props.luau",
		modules = { Content = "./content_types" },
		recipes = {
			{ name = "PaginationSpec", native = "FrameProps", parts = { "Content.PaginationOptions" } },
			{ name = "StepIndicatorSpec", native = "FrameProps", parts = { "Content.StepIndicatorOptions" } },
			{ name = "VoteSpec", native = "FrameProps", parts = { "Content.VoteOptions" } },
			{ name = "CardSpec", native = "FrameProps", parts = { "Content.CardOptions" } },
		},
	},
	{
		output = "src/ui/effect_props.luau",
		modules = { Effects = "./effect_types" },
		recipes = {
			{ name = "FlashProps", native = "FrameProps", parts = { "Effects.FlashOptions" } },
		},
	},
	{
		output = "src/ui/zoom_travel_props.luau",
		modules = { ZoomTravel = "./zoom_travel_types" },
		recipes = {
			{ name = "ZoomViewProps", native = "ScrollingFrameProps", parts = { "ZoomTravel.ZoomViewOptions" } },
			{ name = "TravelProps", native = "FrameProps", parts = { "ZoomTravel.TravelOptions" } },
		},
	},
}

return { FAMILIES = FAMILIES }
