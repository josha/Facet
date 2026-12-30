--!strict
local SUITES: { { id: string, cases: { string }, controller: boolean?, touch: boolean? } } = {
	{
		id = "ports_overlays",
		controller = true,
		cases = {
			"dialog-body-pad-scrolls-then-moves",
			"dialog-short-room-pad-walk",
			"menu-real-pad-opens-and-closes",
			"popover-real-pad-and-trigger-click",
			"sheet-short-room-pad-walk",
		},
	},
	{
		id = "ports_pickers",
		cases = {
			"chip-edit-live",
			"color-first-visit",
			"color-hidden-technique-size",
			"color-open-readiness",
			"color-phone-sheet-apply-on-screen",
			"color-picker-hex-selection-settles",
			"color-picker-rightmost-mode-stays-put",
			"color-placement-real-layout",
			"color-plane-layers-and-ring",
			"color-touch-bubble-room",
			"dtp-anchor-below",
			"dtp-grid-layout",
			"dtp-icon-toggle",
			"dtp-menu-centred",
			"dtp-native-navigation",
			"dtp-paint",
			"dtp-panel-hugs",
			"dtp-phone-fit",
			"dtp-ten-foot",
			"fields-accessories",
			"fields-error-still",
			"fields-label-above",
			"fields-visible-lines",
			"garage-sprint-kart-growth-probe",
			"number-units",
			"picker-cards-live",
			"picker-field-live",
			"picker-segmented-garage-rightmost",
			"picker-segmented-rightmost-stays-put",
			"pickers-avatar-row-press",
			"slider-axis-live",
			"slider-label-shrinks-live",
			"slider-range-live",
			"slider-rotation-live",
			"slider-thumb-auto-live",
			"toggle-row-align",
		},
	},
	{
		id = "ports_pickers",
		controller = true,
		cases = {
			"color-grid-wraps-two-dimensions",
			"color-ten-foot-pad-open-and-back",
			"dtp-ten-foot-pad-open-and-back",
		},
	},
	{
		id = "ports_pickers",
		controller = true,
		cases = {
			"picker-menu-scroll-live",
		},
	},

	{
		id = "primitives",
		cases = {
			"scroll-view-canvas-and-stretch",
		},
	},
	{
		id = "reorder_displacement",
		cases = {
			"held-tile-opens-its-slot-and-settles-on-drop",
		},
	},
	{
		id = "reward_sequence",
		cases = {
			"reward-pointer",
		},
	},
	{
		id = "reward_sequence",
		controller = true,
		cases = {
			"reward-gamepad",
		},
	},
	{
		id = "scroll_live",
		cases = {
			"compact-gallery-selected-rects",
			"horizontal-scroll-view-steps-along-x",
			"inline-color-picker-keeps-keyboard-selection-in-the-page",
			"scroll-view-canvas-covers-rows-and-gaps",
			"selected-scroll-rows",
			"sheet-content-clears-theme-frame",
			"sipworks-native-selection-reveals-cards",
			"table-columns-stay-stable-when-vertical-overflow-changes",
			"table-header-uses-native-scroll-window",
		},
	},
	{
		id = "segmented_motion",
		cases = {
			"selection-has-one-continuous-motion",
		},
	},
	{
		id = "shake",
		cases = {
			"shake-faces-preserve-native-layout",
			"shake-reduced-motion-has-no-native-transform-writes",
		},
	},
	{
		id = "spatial_transitions",
		cases = {
			"inline-journal-page-turn",
			"journal-limited-motion",
			"journal-no-motion",
			"journal-page-turn",
			"sheet-custom-open-close",
			"transition-limited",
			"transition-none",
			"transition-normal",
		},
	},
	{
		id = "spatial_transitions",
		controller = true,
		cases = {
			"pad-journal-page-turn",
		},
	},
	{
		id = "sweep_b",
		cases = {
			"demo-sweep-desktop",
			"demo-sweep-phone",
			"disabled-subtree",
			"theme-sweep",
		},
	},
	{
		id = "table_resize",
		cases = {
			"playlist-edit-done-frame-rects-390",
			"table-scrollbar-and-large-heading-resize",
		},
	},
	{
		id = "text_live",
		cases = {
			"button-labels-centred-in-every-package",
			"described-toggle-fits-a-narrow-row",
			"hidden-wallet-form-shrinks-before-reveal",
			"padded-text-draws-inside-its-inset",
			"styled-caption-does-not-hide-the-composition",
			"wrapped-region-readouts-use-the-offered-column-width",
			"wrapped-text-resizes-and-keeps-explicit-sizing",
		},
	},
	{
		id = "toast_placement",
		cases = {
			"imperative-toasts-use-their-edge-stack",
		},
	},
	{
		id = "visual_review",
		cases = {
			"radial-menu-board",
		},
	},
	{
		id = "weak3_geometry",
		cases = {
			"uicorner-per-corner-probe",
		},
	},
	{
		id = "weak3_pointer",
		cases = {
			"color-plane-drag",
			"range-slider-drag",
			"skinned-part-press-state",
			"underline-hover",
		},
	},
	{
		id = "weak3_surfaces",
		cases = {
			"color-brick-field-above-grid",
			"color-swatch-square-cells",
			"dialog-actions-stack-and-row",
			"dtp-draft-footer-rects",
			"navigation-link-one-line",
			"notice-preparation-preserves-visible-motion",
			"outline-disclosure-indent",
			"picker-dense-pointer-rows-live",
			"picker-panel-widest-row",
			"picker-start-inline-hug",
			"picker-touch-inline-hug",
			"plain-checkbox-row-tap",
			"sheet-adaptive-side-edge",
			"slider-custom-knob-footprint",
			"slider-custom-track-centred",
			"slider-rung-thin-rail-whole-target",
			"tabview-rung-centred",
		},
	},
	{
		id = "zoom_double_tap",
		cases = {
			"double-tap-over-cell-buttons-toggles-zoom",
		},
	},
	{
		id = "zoom_travel",
		cases = {
			"shuffle-pointer",
			"travel-pointer",
			"travel-recycled-destination",
			"zoom-capture-camera",
			"zoom-collection-capture-camera",
		},
	},
	{
		id = "zoom_travel",
		controller = true,
		cases = {
			"shuffle-gamepad",
			"travel-gamepad",
		},
	},
	{
		id = "ascent",
		cases = {
			"ascent-portrait-touch-and-themes",
		},
	},
	{
		id = "classb_examples",
		cases = {
			"playlist-320x640-edit-mode-cells",
		},
	},
	{
		id = "container_transfer",
		cases = {
			"reserved-slots-pointer-recall",
		},
	},
	{
		id = "frame_stability",
		cases = {
			"native-feedback/desktop/Medium",
		},
	},
	{
		id = "in24",
		cases = {
			"draggable-immediate-cross-axis-X",
			"touch-page-view-swipes-one-page",
			"touch-reorder-arms-and-pans",
		},
	},
	{
		id = "live_bugs",
		cases = {
			"mail-row-grip",
		},
	},
	{
		id = "navigation_split_view",
		cases = {
			"files-grid-action-bounds",
			"three-pane-layout",
		},
	},
	{
		id = "needs_live_input",
		cases = {
			"sheet-content-replacement",
		},
	},
	{
		id = "visual_review",
		cases = {
			"changed-controls-board",
		},
	},
	{
		id = "zoom_travel",
		cases = {
			"zoom-pointer",
		},
	},
	{
		id = "focus_opened",
		controller = true,
		cases = {
			"opened-date-picker",
		},
	},
	{
		id = "focus_walk",
		controller = true,
		cases = {
			"focus-walk/all-controls/actions/alerts",
			"focus-walk/all-controls/actions/buttons",
			"focus-walk/all-controls/actions/help",
			"focus-walk/all-controls/actions/menus",
			"focus-walk/all-controls/actions/overlays",
			"focus-walk/all-controls/actions/recipes",
			"focus-walk/all-controls/actions/sheets",
			"focus-walk/all-controls/indicators/feedback",
			"focus-walk/all-controls/indicators/identity",
			"focus-walk/all-controls/indicators/levels",
			"focus-walk/all-controls/indicators/status",
			"focus-walk/all-controls/indicators/toasts",
			"focus-walk/all-controls/inputs/basics",
			"focus-walk/all-controls/inputs/basics/stick",
			"focus-walk/all-controls/inputs/choices",
			"focus-walk/all-controls/inputs/choices/stick",
			"focus-walk/all-controls/inputs/writing",
			"focus-walk/all-controls/inputs/writing/stick",
			"focus-walk/all-controls/navigation/disclosure",
			"focus-walk/all-controls/navigation/journey",
			"focus-walk/all-controls/navigation/pages",
			"focus-walk/all-controls/navigation/paging",
			"focus-walk/all-controls/navigation/steps",
			"focus-walk/arcade/stick",
			"focus-walk/ascent/stick",
			"focus-walk/collections/rows/declared",
			"focus-walk/collections/rows/declared/stick",
			"focus-walk/collections/rows/measured",
			"focus-walk/collections/rows/measured/stick",
			"focus-walk/collections/rows/permissions",
			"focus-walk/collections/rows/permissions/stick",
			"focus-walk/collections/rows/swipe",
			"focus-walk/collections/rows/swipe/stick",
			"focus-walk/ex02/stick",
			"focus-walk/ex03",
			"focus-walk/ex03/stick",
			"focus-walk/ex05",
			"focus-walk/ex05/stick",
			"focus-walk/ex06",
			"focus-walk/ex06/stick",
			"focus-walk/ex07",
			"focus-walk/ex07/stick",
			"focus-walk/files",
			"focus-walk/garage",
			"focus-walk/garage/stick",
			"focus-walk/hud/stick",
			"focus-walk/motion-layout/motion/animation",
			"focus-walk/radial-menu",
			"focus-walk/radial-menu/stick",
			"focus-walk/sipworks",
		},
	},
	{
		id = "needs_live_c",
		controller = true,
		cases = {
			"gallery-previews-keep-page-and-pad-routes",
		},
	},
}

return SUITES
