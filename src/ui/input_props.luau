--!strict
local Colors = require("./color_picker_types")
local Dates = require("./date_time_picker_types")
local Engine = require("./engine_types")
local Inputs = require("./input_types")

type ToggleCommon =
	Engine.TextButtonFields
	& Inputs.EnabledOptions
	& Inputs.ButtonVisualOptions
	& Inputs.ButtonInputOptions
	& Inputs.ToggleOptions
	& Inputs.TextButtonOptions
type TextInputCommon = Engine.TextBoxFields & Inputs.FieldChrome & Inputs.TextInputOptions & Inputs.NumberOptions
type NumberInputCommon =
	Engine.TextBoxFields
	& Inputs.FieldChrome
	& Inputs.TextInputOptions
	& Inputs.NumberOptions
	& Inputs.NumberInputModel
type StepperCommon = Engine.FrameFields & Inputs.ValueOptions & Inputs.StepperOptions
type SliderCommon = Engine.FrameFields & Inputs.ValueOptions & Inputs.SliderOptions
type RatingCommon = Engine.TextButtonFields & Inputs.RatingOptions
type LevelPickerCommon = Engine.TextButtonFields & Inputs.LevelPickerOptions
type ChipCommon =
	Engine.TextButtonFields
	& Inputs.EnabledOptions
	& Inputs.ButtonVisualOptions
	& Inputs.ButtonInputOptions
	& Inputs.ChipOptions
	& Inputs.TextButtonOptions
type ShortcutHintCommon = Engine.TextLabelFields & Inputs.ShortcutHintOptions
type Forms =
	Engine.Forms<{
		ButtonProps: Engine.Root<"ButtonProps", TextButton> & Engine.TextButtonFields & Inputs.EnabledOptions & Inputs.ButtonVisualOptions & Inputs.ButtonInputOptions & Inputs.ButtonOptions & Inputs.TextButtonOptions,
		ToggleCellProps: Engine.Root<"ToggleCellProps", TextButton> & ToggleCommon & Inputs.CellBinding<boolean>,
		ToggleRequestProps: Engine.Root<"ToggleRequestProps", TextButton> & ToggleCommon & Inputs.RequestBinding<boolean>,
		TextInputCellProps: Engine.Root<"TextInputCellProps", TextBox> & TextInputCommon & Inputs.CellBinding<string> & Inputs.TextPresentation,
		TextInputRequestProps: Engine.Root<"TextInputRequestProps", TextBox> & TextInputCommon & Inputs.RequestBinding<string> & Inputs.TextPresentation,
		TextInputNumberCellProps: Engine.Root<"TextInputNumberCellProps", TextBox> & TextInputCommon & Inputs.CellBinding<string> & Inputs.NumberPresentation,
		TextInputNumberRequestProps: Engine.Root<"TextInputNumberRequestProps", TextBox> & TextInputCommon & Inputs.RequestBinding<string> & Inputs.NumberPresentation,
		NumberInputCellProps: Engine.Root<"NumberInputCellProps", TextBox> & NumberInputCommon & Inputs.CellBinding<string>,
		NumberInputRequestProps: Engine.Root<"NumberInputRequestProps", TextBox> & NumberInputCommon & Inputs.RequestBinding<string>,
		StepperCellProps: Engine.Root<"StepperCellProps", Frame> & StepperCommon & Inputs.CellBinding<number>,
		StepperRequestProps: Engine.Root<"StepperRequestProps", Frame> & StepperCommon & Inputs.RequestBinding<number>,
		SliderCellProps: Engine.Root<"SliderCellProps", Frame> & SliderCommon & Inputs.SliderCellBinding,
		SliderRequestProps: Engine.Root<"SliderRequestProps", Frame> & SliderCommon & Inputs.SliderRequestBinding,
		SliderRangeProps: Engine.Root<"SliderRangeProps", Frame> & SliderCommon & Inputs.SliderRangeBinding,
		RatingCellProps: Engine.Root<"RatingCellProps", TextButton> & RatingCommon & Inputs.LevelCellBinding,
		RatingRequestProps: Engine.Root<"RatingRequestProps", TextButton> & RatingCommon & Inputs.LevelRequestBinding,
		RatingReadOnlyProps: Engine.Root<"RatingReadOnlyProps", TextButton> & RatingCommon & Inputs.LevelReadOnlyBinding,
		LevelPickerCellProps: Engine.Root<"LevelPickerCellProps", TextButton> & LevelPickerCommon & Inputs.LevelCellBinding,
		LevelPickerRequestProps: Engine.Root<"LevelPickerRequestProps", TextButton> & LevelPickerCommon & Inputs.LevelRequestBinding,
		LevelPickerReadOnlyProps: Engine.Root<"LevelPickerReadOnlyProps", TextButton> & LevelPickerCommon & Inputs.LevelReadOnlyBinding,
		ChipCellProps: Engine.Leaf<"ChipCellProps"> & ChipCommon & Inputs.ChipCellSelection,
		ChipRequestProps: Engine.Leaf<"ChipRequestProps"> & ChipCommon & Inputs.ChipRequestSelection,
		ChipRemovableProps: Engine.Leaf<"ChipRemovableProps"> & ChipCommon & Inputs.ChipRemoval,
		ShortcutHintKeysProps: Engine.Leaf<"ShortcutHintKeysProps"> & ShortcutHintCommon & Inputs.ShortcutKeys & { modifiers: nil },
		ShortcutHintActionProps: Engine.Leaf<"ShortcutHintActionProps"> & ShortcutHintCommon & Inputs.ShortcutAction & { modifiers: nil },
		ShortcutHintKeyProps: Engine.Leaf<"ShortcutHintKeyProps"> & ShortcutHintCommon & Inputs.ShortcutAdaptiveKey,
		ShortcutHintGamepadProps: Engine.Leaf<"ShortcutHintGamepadProps"> & ShortcutHintCommon & Inputs.ShortcutAdaptiveGamepad,
		ButtonGuideProps: Engine.Leaf<"ButtonGuideProps"> & Engine.FrameFields & Inputs.ButtonGuideOptions,
		ButtonGuidePropsInput: { read inputs: { read [number]: string }? },
		DateTimePickerProps: Engine.Root<"DateTimePickerProps", Frame> & Engine.FrameFields & Dates.DateTimePickerOptions,
		DateTimePickerPropsInput: { read presets: { read [number]: Dates.Preset }? },
		ColorPickerProps: Engine.Root<"ColorPickerProps", Frame> & Engine.FrameFields & Colors.ColorPickerOptions,
		ColorPickerPropsInput: { read modes: { read [number]: Colors.Mode }? },
	}>
export type ButtonProps = index<Forms, "ButtonProps">
export type ButtonPropsInput = index<Forms, "ButtonPropsInput">
export type ToggleCellProps = index<Forms, "ToggleCellProps">
export type ToggleCellPropsInput = index<Forms, "ToggleCellPropsInput">
export type ToggleRequestProps = index<Forms, "ToggleRequestProps">
export type ToggleRequestPropsInput = index<Forms, "ToggleRequestPropsInput">
export type ToggleProps = ToggleCellProps | ToggleRequestProps
export type TogglePropsInput = ToggleCellPropsInput | ToggleRequestPropsInput
export type TextInputCellProps = index<Forms, "TextInputCellProps">
export type TextInputCellPropsInput = index<Forms, "TextInputCellPropsInput">
export type TextInputRequestProps = index<Forms, "TextInputRequestProps">
export type TextInputRequestPropsInput = index<Forms, "TextInputRequestPropsInput">
export type TextInputNumberCellProps = index<Forms, "TextInputNumberCellProps">
export type TextInputNumberCellPropsInput = index<Forms, "TextInputNumberCellPropsInput">
export type TextInputNumberRequestProps = index<Forms, "TextInputNumberRequestProps">
export type TextInputNumberRequestPropsInput = index<Forms, "TextInputNumberRequestPropsInput">
export type TextInputProps =
	TextInputCellProps
	| TextInputRequestProps
	| TextInputNumberCellProps
	| TextInputNumberRequestProps
export type TextInputPropsInput =
	TextInputCellPropsInput
	| TextInputRequestPropsInput
	| TextInputNumberCellPropsInput
	| TextInputNumberRequestPropsInput
export type NumberInputCellProps = index<Forms, "NumberInputCellProps">
export type NumberInputCellPropsInput = index<Forms, "NumberInputCellPropsInput">
export type NumberInputRequestProps = index<Forms, "NumberInputRequestProps">
export type NumberInputRequestPropsInput = index<Forms, "NumberInputRequestPropsInput">
export type NumberInputProps = NumberInputCellProps | NumberInputRequestProps
export type NumberInputPropsInput = NumberInputCellPropsInput | NumberInputRequestPropsInput
export type StepperCellProps = index<Forms, "StepperCellProps">
export type StepperCellPropsInput = index<Forms, "StepperCellPropsInput">
export type StepperRequestProps = index<Forms, "StepperRequestProps">
export type StepperRequestPropsInput = index<Forms, "StepperRequestPropsInput">
export type StepperProps = StepperCellProps | StepperRequestProps
export type StepperPropsInput = StepperCellPropsInput | StepperRequestPropsInput
export type SliderCellProps = index<Forms, "SliderCellProps">
export type SliderCellPropsInput = index<Forms, "SliderCellPropsInput">
export type SliderRequestProps = index<Forms, "SliderRequestProps">
export type SliderRequestPropsInput = index<Forms, "SliderRequestPropsInput">
export type SliderRangeProps = index<Forms, "SliderRangeProps">
export type SliderRangePropsInput = index<Forms, "SliderRangePropsInput">
export type SliderProps = SliderCellProps | SliderRequestProps | SliderRangeProps
export type SliderPropsInput = SliderCellPropsInput | SliderRequestPropsInput | SliderRangePropsInput
export type RatingCellProps = index<Forms, "RatingCellProps">
export type RatingCellPropsInput = index<Forms, "RatingCellPropsInput">
export type RatingRequestProps = index<Forms, "RatingRequestProps">
export type RatingRequestPropsInput = index<Forms, "RatingRequestPropsInput">
export type RatingReadOnlyProps = index<Forms, "RatingReadOnlyProps">
export type RatingReadOnlyPropsInput = index<Forms, "RatingReadOnlyPropsInput">
export type RatingProps = RatingCellProps | RatingRequestProps | RatingReadOnlyProps
export type RatingPropsInput = RatingCellPropsInput | RatingRequestPropsInput | RatingReadOnlyPropsInput
export type LevelPickerCellProps = index<Forms, "LevelPickerCellProps">
export type LevelPickerCellPropsInput = index<Forms, "LevelPickerCellPropsInput">
export type LevelPickerRequestProps = index<Forms, "LevelPickerRequestProps">
export type LevelPickerRequestPropsInput = index<Forms, "LevelPickerRequestPropsInput">
export type LevelPickerReadOnlyProps = index<Forms, "LevelPickerReadOnlyProps">
export type LevelPickerReadOnlyPropsInput = index<Forms, "LevelPickerReadOnlyPropsInput">
export type LevelPickerProps = LevelPickerCellProps | LevelPickerRequestProps | LevelPickerReadOnlyProps
export type LevelPickerPropsInput =
	LevelPickerCellPropsInput
	| LevelPickerRequestPropsInput
	| LevelPickerReadOnlyPropsInput
export type ChipCellProps = index<Forms, "ChipCellProps">
export type ChipCellPropsInput = index<Forms, "ChipCellPropsInput">
export type ChipRequestProps = index<Forms, "ChipRequestProps">
export type ChipRequestPropsInput = index<Forms, "ChipRequestPropsInput">
export type ChipRemovableProps = index<Forms, "ChipRemovableProps">
export type ChipRemovablePropsInput = index<Forms, "ChipRemovablePropsInput">
export type ChipProps = ChipCellProps | ChipRequestProps | ChipRemovableProps
export type ChipPropsInput = ChipCellPropsInput | ChipRequestPropsInput | ChipRemovablePropsInput
export type ShortcutHintKeysProps = index<Forms, "ShortcutHintKeysProps">
export type ShortcutHintKeysPropsInput = index<Forms, "ShortcutHintKeysPropsInput">
export type ShortcutHintActionProps = index<Forms, "ShortcutHintActionProps">
export type ShortcutHintActionPropsInput = index<Forms, "ShortcutHintActionPropsInput">
export type ShortcutHintKeyProps = index<Forms, "ShortcutHintKeyProps">
export type ShortcutHintKeyPropsInput = index<Forms, "ShortcutHintKeyPropsInput">
export type ShortcutHintGamepadProps = index<Forms, "ShortcutHintGamepadProps">
export type ShortcutHintGamepadPropsInput = index<Forms, "ShortcutHintGamepadPropsInput">
export type ShortcutHintProps =
	ShortcutHintKeysProps
	| ShortcutHintActionProps
	| ShortcutHintKeyProps
	| ShortcutHintGamepadProps
export type ShortcutHintPropsInput =
	ShortcutHintKeysPropsInput
	| ShortcutHintActionPropsInput
	| ShortcutHintKeyPropsInput
	| ShortcutHintGamepadPropsInput
export type ButtonGuideProps = index<Forms, "ButtonGuideProps">
export type ButtonGuidePropsInput = index<Forms, "ButtonGuidePropsInput">
export type DateTimePickerProps = index<Forms, "DateTimePickerProps">
export type DateTimePickerPropsInput = index<Forms, "DateTimePickerPropsInput">
export type ColorPickerProps = index<Forms, "ColorPickerProps">
export type ColorPickerPropsInput = index<Forms, "ColorPickerPropsInput">

return {}
