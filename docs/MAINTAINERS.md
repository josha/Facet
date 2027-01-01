# Maintaining Facet

This page tells you where a change goes and what proves it. The
[API reference](reference/api.md) holds each public name, property and default.
The [architecture](guide/architecture.md) tells you why each boundary
exists. This page does not repeat them.

A check compares each table on this page with the tree. See
[How this page stays true](#how-this-page-stays-true).

## Guidance and the showcase

Changes to the consumer skills, their design guides and the internal showcase follow [Maintaining guidance and the showcase](extending/guidance.md).

## Documentation nodes

`facet docs` derives its index from Markdown files in `docs/reference/nodes`.
The file name without `.md` is the query path. `Map` is the map. `Tasks.*`
nodes are recipes. `*.card` nodes are control cards. `Controls`, `Controls.N`,
`Tasks`, `Reference`, `*.index` and `Themes.*.tokens` are indexes. Other names
that start with a letter and contain only letters, digits, dots, underscores
or hyphens are details. Use `<!-- kind: index -->` for an index whose name
does not identify its kind.

Each node needs a title and a short first sentence. The first sentence is its
search summary. Links to nodes supply children in source order. Repeated links
remain in that order. Code examples and external links do not supply children.
Control cards derive their aliases from the control name and `UI.` plus that
name. Keep other search aliases on one line:
`<!-- aliases: first name | second name -->`.
An exact control card or path takes priority over an alias. A shared alias
selects the shortest path.

`docs-nodes` checks titles, kinds, summaries, source byte budgets and
reachability from `Map`. Marker lines count toward the source byte budget.
Queries omit marker lines and keep the response byte limit.
It also compares `docs/reference/nodes/Icons.names.md` with the icon registry
and the glyph uses in `tools/facet/lib/docs_props.luau`. The same check compares
the control table and public icon list in `skills/use-facet/SKILL.md` with the
public prop types and registry. Choose fields in `quickOptions`, then run
`lute run tools/facet check docs-nodes --write` to refresh both documents.
The `docs_examples` spec executes every fenced Luau example in that skill.

`docs <Control>.props` derives option names and types from the public property
types. It works in the repository and in an author kit. Lowercase fields are
Facet options. Native properties keep their engine names. The output marks
required inputs, known defaults and omitted inputs that use control or theme
policy. A control name with an unknown option selects its `.props` list.

`docs-samples` type-checks every Luau fence in task recipes and control cards.
It adds strict mode and the app mount context for a card. It uses the same
consumer analyzer, solver flags and pinned Roblox definitions as `facet verify`.
Failures name the Markdown file and source line.

Source and consumer analysis use the current Luau solver. In Studio, set
Workspace's `UseNewLuauTypeSolver` property to `Enabled`.

## Structure

The public root exports Compose, its Roblox host, the control factory, the
themes and the control types. `src/ui` implements the controls directly over
the supplied runtime. A tool generates `src/vendor/compose`. The [rules for code](../CONTRIBUTING.md#rules-for-code) say how to change it.

Facet has none of these:

- a client adapter layer,
- a Facet scene,
- a renderer,
- an application,
- a general layout solver,
- a focus graph.

## Areas

Each module under `src/` belongs to one area. The **Owns** column names the
modules. A directory with a trailing slash owns each module in it.

<!-- maintainer-map:areas -->

| Area | Owns | Responsibility | Public seam |
|---|---|---|---|
| **spatial presentation** | `src/ui/world_surface.luau`, `src/ui/diegetic_screen.luau`, `src/ui/diegetic_geometry.luau`, `src/ui/diegetic_types.luau`, `src/ui/camera_rig.luau`, `src/ui/camera_rig_types.luau`, `src/ui/camera_rig_options.luau`, `src/ui/camera_rig_world.luau` | Reversible presentation of existing application layers on native world surfaces and bounded camera input. | `UI.DiegeticScreen`, `UI.cameraRig` |
| **consumer lint** | `src/checks/lint-rules/facet_boundaries.luau` | Optional Lute check for shared controls and focus ownership in consumer source. | `facet_boundaries` |
| **headless mount** | `src/compose_mount.luau`, `src/headless.luau` | Maps `vendor/compose` under an installed Facet to the Compose installed beside it, for a headless Lute loader. Configures Verify's simulated engine for Facet and mounts each given screen with a teardown check. `tests/lib/native_engine.luau` adds the test-only probes. | `compose_mount`, `headless` |
| **library root** | `src/init.luau`, `src/ui/compose_version.luau`, `src/ui/init.luau`, `src/ui/app.luau`, `src/ui/specimen.luau`, `src/ui/adaptive.luau`, `src/ui/gamepad_contention.luau`, `src/ui/freeze.luau`, `src/ui/environment.luau`, `src/ui/environment_types.luau`, `src/ui/focus_navigation.luau`, `src/ui/safe_area.luau`, `src/ui/layout.luau`, `src/ui/stack_tail.luau`, `src/ui/layout_kit.luau`, `src/ui/layout_types.luau`, `src/ui/layout_props.luau`, `src/ui/glass.luau`, `src/ui/art_ground.luau`, `src/ui/composition.luau`, `src/ui/composition_resolve.luau`, `src/ui/composition_neighbors.luau`, `src/ui/region_presence.luau`, `src/ui/extent_match.luau`, `src/ui/size_floor.luau`, `src/ui/size_limits.luau`, `src/ui/measured_scroll.luau`, `src/ui/scroll_lock.luau`, `src/ui/scroll_chain.luau`, `src/ui/scrolling.luau`, `src/ui/scroll_initial.luau`, `src/ui/scroll_anchor.luau`, `src/ui/review.luau`, `src/ui/review_rules.luau`, `src/ui/review_types.luau`, `src/ui/paint_bounds.luau`, `src/surface.luau`, `src/surface_studio.luau`, `src/surface_types.luau`, `src/ui/app_presentations.luau`, `src/ui/app_types.luau`, `src/ui/composition_claims.luau`, `src/ui/composition_content.luau`, `src/ui/composition_frame.luau`, `src/ui/composition_hidden.luau`, `src/ui/composition_miss.luau`, `src/ui/composition_region.luau`, `src/ui/composition_rows.luau`, `src/ui/composition_solver.luau`, `src/ui/composition_topbar.luau`, `src/ui/composition_unfit.luau`, `src/ui/composition_zones.luau`, `src/ui/environment_focus_section.luau`, `src/ui/environment_values.luau`, `src/ui/environment_world_anchor.luau`, `src/ui/layout_adaptive.luau`, `src/ui/layout_dividers.luau`, `src/ui/layout_grid.luau`, `src/ui/layout_kit_children.luau`, `src/ui/layout_kit_lift.luau`, `src/ui/layout_kit_shadow.luau`, `src/ui/layout_kit_topbar.luau`, `src/ui/layout_kit_touch.luau`, `src/ui/layout_kit_types.luau`, `src/ui/layout_layers.luau`, `src/ui/layout_rows.luau`, `src/ui/layout_screen.luau`, `src/ui/layout_scroll.luau`, `src/ui/review_collect.luau`, `src/ui/review_rules_controls.luau`, `src/ui/review_rules_hierarchy.luau`, `src/ui/review_rules_scene.luau`, `src/ui/review_rules_surfaces.luau`, `src/ui/review_rules_text.luau` | Exports the public table and the public types. Assembles the control families into one frozen controls table for each runtime and loads each family on its first read. Holds the layout primitives, scrolling, the adaptive facts and the app mount. | `Facet.VERSION`, `Facet.controls`, `Facet.bind`, `Facet.present`, `Facet.review` |
| **design library** | `src/design/init.luau`, `src/design/library.luau`, `src/design/types.luau`, `src/design/studio.luau`, `src/design/controls.luau`, `src/design/fields.luau`, `src/design/motion.luau`, `src/ui/style_tags.luau`, `src/ui/visual_target.luau`, `src/design/controls_input.luau`, `src/design/controls_navigation.luau`, `src/design/controls_schema.luau`, `src/design/library_behaviors.luau`, `src/design/library_fields.luau` | The Facet library for Compose Design. It maps each control to a design kind with fields, defaults, children and a build function. `fields.luau` is generated from the control prop types by `lute run tools/facet types props`. `Facet.composeDesign()` gives the Compose Design plugin and the playground the library, theme previews and device sizes. | `Facet.design()`, `Facet.composeDesign()`, `Facet.tag` |
| **Compose snapshot** | `src/vendor/compose/` | The pinned Compose reactive runtime and its Roblox host. Generated. Do not edit it. | `Facet.Compose`, `Facet.Roblox` |
| **control context** | `src/ui/context.luau`, `src/ui/input_read.luau`, `src/ui/source_read.luau`, `src/ui/tag.luau`, `src/ui/tag_tracker.luau`, `src/ui/context_actions.luau`, `src/ui/context_config.luau`, `src/ui/roblox_types.luau`, `src/ui/ambient.luau`, `src/ui/control_environment.luau`, `src/ui/context_construct.luau`, `src/ui/context_content.luau`, `src/ui/context_environment.luau`, `src/ui/context_metrics.luau`, `src/ui/context_native.luau`, `src/ui/context_observe.luau`, `src/ui/types.luau`, `src/ui/engine_types.luau`, `src/ui/child_types.luau`, `src/ui/control_types.luau`, `src/ui/help.luau`, `src/ui/native_decoration.luau`, `src/ui/arithmetic.luau`, `src/ui/motion.luau`, `src/ui/bound_roblox.luau`, `src/ui/font_readiness.luau`, `src/ui/presentation_readiness.luau`, `src/ui/first_frame.luau`, `src/ui/geometry_signature.luau`, `src/ui/preparation.luau`, `src/ui/text_measure.luau`, `src/ui/text_changes.luau`, `src/ui/settle.luau`, `src/ui/selection.luau`, `src/ui/host_selection.luau`, `src/ui/reserved_keys.luau`, `src/ui/input_modifiers.luau`, `src/ui/selection_keys.luau`, `src/ui/text_press.luau`, `src/ui/segment_metrics.luau`, `src/ui/drag.luau`, `src/ui/drag_lift.luau`, `src/ui/drag_types.luau`, `src/ui/drag_pointer.luau`, `src/ui/pointer_drag.luau`, `src/ui/drag_session.luau`, `src/ui/drag_travel.luau`, `src/ui/drag_plane.luau`, `src/ui/drag_world.luau`, `src/ui/drag_world_visual.luau`, `src/ui/gesture_arbitration.luau`, `src/ui/gesture_service.luau`, `src/ui/text_reveal.luau`, `src/ui/preferred_input.luau`, `src/ui/context_action_capture.luau`, `src/ui/context_action_keys.luau`, `src/ui/context_icons.luau`, `src/ui/drag_session_ghost.luau`, `src/ui/drag_session_status.luau`, `src/ui/drag_session_targets.luau`, `src/ui/selection_navigation.luau`, `src/ui/selection_scope.luau` | The shared context for each runtime and the shared types. It also holds the help text, the text reveal, drag and drop, native decoration, native property observations, the modifier-key hold on `PreferredInput`, the host selection seam (`host_selection.luau`), the Tab and Escape dispatch shared per `UserInputService` (`reserved_keys.luau`), the modifier reads that `ctx.modifiers` gives (`input_modifiers.luau`), the key subscriptions shared per `UserInputService`, whose `codes` are fixed when `subscribe` is called, and the live held-key and stick reads for a selected control (`selection_keys.luau`), the velocity-seeded settle (`settle.luau`), and the first-frame hold that shows new content only when the engine has styled it (`first_frame.luau`). | None. The families receive it from the library root. |
| **pointer input** | `src/ui/pointer_service.luau`, `src/ui/pointer_follow.luau`, `src/ui/outside_press.luau`, `src/ui/multi_touch.luau`, `src/ui/listener_calls.luau` | The shared pointer observer per context (`FacetPointer`: mouse and touch positions and world-begun mouse presses), following a press that began on a control (a mouse press through its InputObject and `FacetPointer`; a touch through its InputObject and the `multi_touch` contacts, each move and the end delivered once), and the two measured `UserInputService` fallbacks shared per service: presses anywhere, the mouse wheel with its InputObject and processed flag and, where `FacetPointer` is inert, mouse movement for a followed press (`outside_press.luau`), and fingers (also where a scroll chain starts), pan, pinch and the engine long-press (`multi_touch.luau`); each shared dispatch calls every listener even when one fails and reports the failure afterwards (`listener_calls.luau`). | None. Control modules call it with their context. |
| **inputs** | `src/ui/input_actions.luau`, `src/ui/input_kit.luau`, `src/ui/input_contacts.luau`, `src/ui/input_adjustment.luau`, `src/ui/input_button.luau`, `src/ui/input_button_cooldown.luau`, `src/ui/input_button_content.luau`, `src/ui/input_toggle.luau`, `src/ui/input_stepper.luau`, `src/ui/input_level.luau`, `src/ui/input_chip.luau`, `src/ui/input_shortcut_hint.luau`, `src/ui/input_button_guide.luau`, `src/ui/input_key_glyph.luau`, `src/ui/command_scope.luau`, `src/ui/command_types.luau`, `src/ui/feedback_paint.luau`, `src/ui/input_value.luau`, `src/ui/input_types.luau`, `src/ui/input_props.luau`, `src/ui/slider.luau`, `src/ui/text_field.luau`, `src/ui/field_chrome.luau`, `src/ui/color_picker.luau`, `src/ui/color_picker_kit.luau`, `src/ui/color_picker_state.luau`, `src/ui/color_picker_panel.luau`, `src/ui/color_picker_well.luau`, `src/ui/color_picker_spectrum.luau`, `src/ui/color_picker_sliders.luau`, `src/ui/color_picker_swatches.luau`, `src/ui/color_picker_readout.luau`, `src/ui/color_picker_types.luau`, `src/ui/color_value.luau`, `src/ui/date_time_picker.luau`, `src/ui/date_time_parts.luau`, `src/ui/date_time_options.luau`, `src/ui/date_time_state.luau`, `src/ui/date_time_field.luau`, `src/ui/date_time_panel.luau`, `src/ui/date_time_header.luau`, `src/ui/date_time_calendar.luau`, `src/ui/date_time_time.luau`, `src/ui/date_time_picker_types.luau`, `src/ui/civil_date.luau`, `src/ui/civil_date_types.luau`, `src/ui/input_button_busy.luau`, `src/ui/input_button_dress.luau`, `src/ui/input_button_floor.luau`, `src/ui/input_button_hint.luau`, `src/ui/input_button_keyboard.luau`, `src/ui/input_button_options.luau`, `src/ui/input_button_press.luau`, `src/ui/input_button_shape.luau`, `src/ui/input_button_state.luau`, `src/ui/input_button_text.luau`, `src/ui/slider_layout.luau`, `src/ui/slider_range.luau`, `src/ui/slider_track.luau`, `src/ui/text_field_checks.luau`, `src/ui/text_field_frame.luau`, `src/ui/text_field_number.luau`, `src/ui/text_field_parts.luau` | Buttons, toggles, text input, steppers, sliders, ratings, level pickers, chips, shortcut hints and button guides. | None. Reach it through `Facet.controls`. |
| **navigation** | `src/ui/nav_modal.luau`, `src/ui/nav_modal_stack.luau`, `src/ui/nav_surface_kit.luau`, `src/ui/nav_overlay_portal.luau`, `src/ui/nav_overlay_presence.luau`, `src/ui/nav_popover_placement.luau`, `src/ui/nav_help.luau`, `src/ui/nav_menu.luau`, `src/ui/nav_menu_items.luau`, `src/ui/nav_menu_panel.luau`, `src/ui/nav_menu_rows.luau`, `src/ui/nav_picker.luau`, `src/ui/nav_picker_parts.luau`, `src/ui/nav_picker_options.luau`, `src/ui/nav_picker_menu.luau`, `src/ui/nav_picker_cards.luau`, `src/ui/nav_split_button.luau`, `src/ui/nav_combo_box.luau`, `src/ui/nav_surface_parts.luau`, `src/ui/nav_alert.luau`, `src/ui/nav_callout.luau`, `src/ui/nav_disclosure.luau`, `src/ui/nav_collapsible.luau`, `src/ui/nav_page_layers.luau`, `src/ui/transition.luau`, `src/ui/nav_tab_view.luau`, `src/ui/nav_tab_item.luau`, `src/ui/nav_tab_metrics.luau`, `src/ui/nav_tab_accessories.luau`, `src/ui/nav_stack.luau`, `src/ui/gameplay_hold.luau`, `src/ui/gameplay_input.luau`, `src/ui/entry_upgrade.luau`, `src/ui/nav_page_view.luau`, `src/ui/nav_path_shapes.luau`, `src/ui/navigation_types.luau`, `src/ui/navigation_props.luau`, `src/ui/navigation_split_view.luau`, `src/ui/navigation_split_resize.luau`, `src/ui/navigation_surface_types.luau`, `src/ui/nav_alert_transition.luau`, `src/ui/nav_callout_panel.luau`, `src/ui/nav_menu_ancestors.luau`, `src/ui/nav_menu_focus.luau`, `src/ui/nav_menu_placement.luau`, `src/ui/nav_page_back.luau`, `src/ui/nav_page_footer.luau`, `src/ui/nav_picker_option_row.luau`, `src/ui/nav_picker_slide.luau`, `src/ui/nav_picker_strip.luau`, `src/ui/nav_stack_chrome.luau`, `src/ui/nav_stack_focus.luau`, `src/ui/nav_stack_gameplay.luau`, `src/ui/nav_tab_badge.luau`, `src/ui/nav_tab_links.luau`, `src/ui/nav_tab_mark.luau`, `src/ui/nav_tab_model.luau`, `src/ui/nav_tab_pages.luau`, `src/ui/nav_tab_strip.luau` | Menus, pickers, presented surfaces, tab views, navigation stacks and page views. | None. Reach it through `Facet.controls`. |
| **overlays** | `src/ui/keyboard_inset.luau`, `src/ui/nav_dialog.luau`, `src/ui/nav_popover.luau`, `src/ui/nav_sheet.luau`, `src/ui/nav_sheet_content.luau`, `src/ui/nav_sheet_detents.luau`, `src/ui/nav_sheet_gesture.luau`, `src/ui/nav_notice.luau`, `src/ui/overlay_parts.luau`, `src/ui/overlay_arrival.luau`, `src/ui/materialize.luau`, `src/ui/overlay_placement.luau`, `src/ui/overlay_types.luau`, `src/ui/overlay_props.luau`, `src/ui/sheet_release.luau`, `src/ui/reservations.luau`, `src/ui/activation.luau`, `src/ui/nav_toast.luau`, `src/ui/toast_schedule.luau`, `src/ui/nav_dialog_panel.luau`, `src/ui/nav_notice_affix.luau`, `src/ui/nav_notice_bar.luau`, `src/ui/nav_popover_panel.luau`, `src/ui/nav_sheet_grabber.luau`, `src/ui/nav_sheet_header.luau`, `src/ui/nav_sheet_space.luau`, `src/ui/nav_toast_action.luau`, `src/ui/nav_toast_rows.luau`, `src/ui/nav_toast_stack.luau`, `src/ui/overlay_parts_actions.luau`, `src/ui/overlay_parts_checks.luau`, `src/ui/overlay_parts_room.luau`, `src/ui/overlay_parts_tail.luau` | Dialogs, popovers, sheets, snackbars, toasts, notices, the navigation bar, the shared placement, the layer insets and the Composition zone claims of one screen. | None. Reach it through `Facet.controls`. |
| **radial** | `src/ui/nav_radial.luau`, `src/ui/nav_radial_menu.luau`, `src/ui/nav_radial_layout.luau`, `src/ui/nav_radial_sectors.luau`, `src/ui/nav_radial_center.luau`, `src/ui/nav_radial_gestures.luau`, `src/ui/nav_radial_geometry.luau`, `src/ui/radial_types.luau`, `src/ui/radial_props.luau`, `src/ui/nav_radial_sector.luau`, `src/ui/nav_radial_sector_paint.luau` | The radial menu and its geometry. | None. Reach it through `Facet.controls`. |
| **collections** | `src/ui/collections.luau`, `src/ui/spatial_grid.luau`, `src/ui/spatial_grid_geometry.luau`, `src/ui/spatial_grid_types.luau`, `src/ui/spatial_grid_props.luau`, `src/ui/collection_state.luau`, `src/ui/collection_slots.luau`, `src/ui/collection_rows.luau`, `src/ui/collection_focus.luau`, `src/ui/collection_navigation.luau`, `src/ui/collection_fling.luau`, `src/ui/collection_policy.luau`, `src/ui/collection_paint.luau`, `src/ui/collection_tree.luau`, `src/ui/collection_selection.luau`, `src/ui/collection_highlight.luau`, `src/ui/collection_reorder.luau`, `src/ui/collection_reorder_state.luau`, `src/ui/collection_reorder_row.luau`, `src/ui/collection_reorder_pointer.luau`, `src/ui/collection_reorder_keys.luau`, `src/ui/collection_reorder_drop.luau`, `src/ui/collection_reorder_feedback.luau`, `src/ui/collection_snap.luau`, `src/ui/collection_row_actions.luau`, `src/ui/collection_table.luau`, `src/ui/collection_table_metrics.luau`, `src/ui/collection_table_columns.luau`, `src/ui/collection_table_header.luau`, `src/ui/collection_table_rows.luau`, `src/ui/collection_table_toolbar.luau`, `src/ui/collection_table_editors.luau`, `src/ui/collection_types.luau`, `src/ui/collection_props.luau`, `src/ui/collection_ordered_rows.luau`, `src/ui/collection_reorder_handle.luau`, `src/ui/collection_reorder_session.luau`, `src/ui/collection_reorder_steps.luau`, `src/ui/collection_reorder_types.luau`, `src/ui/collection_row_actions_extras.luau`, `src/ui/collection_row_actions_keys.luau`, `src/ui/collection_row_actions_swipe.luau`, `src/ui/collection_row_arrival.luau`, `src/ui/collection_row_glide.luau`, `src/ui/collection_row_hit.luau`, `src/ui/collection_row_lifecycle.luau`, `src/ui/collection_row_measure.luau`, `src/ui/collection_row_spring.luau`, `src/ui/collection_row_surface.luau`, `src/ui/collection_row_types.luau`, `src/ui/collection_state_nodes.luau`, `src/ui/collection_table_row_extras.luau`, `src/ui/collection_table_sort.luau`, `src/ui/collection_tree_keys.luau` | Keyed and virtual collections, animated hierarchies, selection, reorder, snap, row actions, reusable CellEditor drafts and tables. | None. Reach it through `Facet.controls`. |
| **media** | `src/ui/media_shared.luau`, `src/ui/media_text.luau`, `src/ui/media_label.luau`, `src/ui/text_fit.luau`, `src/ui/text_direction.luau`, `src/ui/media_image.luau`, `src/ui/media_async_image.luau`, `src/ui/media_badge.luau`, `src/ui/media_progress.luau`, `src/ui/media_skeleton.luau`, `src/ui/media_avatar.luau`, `src/ui/media_stage.luau`, `src/ui/media_path.luau`, `src/ui/media_readiness.luau`, `src/ui/media_memo.luau`, `src/ui/media_types.luau`, `src/ui/media_props.luau`, `src/ui/rich_text.luau`, `src/ui/format.luau`, `src/ui/timer.luau`, `src/ui/stat.luau`, `src/ui/typewriter.luau`, `src/ui/world_marker.luau`, `src/ui/hud_types.luau`, `src/ui/hud_props.luau`, `src/ui/media_progress_ring.luau`, `src/ui/text_cut.luau`, `src/ui/text_hug.luau`, `src/ui/text_layout.luau`, `src/ui/text_layout_attach.luau`, `src/ui/text_layout_floor.luau`, `src/ui/text_layout_types.luau` | Labels, badges, status, progress, skeletons, images, avatars, stages, paths, world markers and rich text escaping. | `Facet.format`, `Facet.richText`, `Facet.pathShapes`, or through `Facet.controls`. |
| **content** | `src/ui/pagination.luau`, `src/ui/pagination_window.luau`, `src/ui/step_indicator.luau`, `src/ui/vote.luau`, `src/ui/card.luau`, `src/ui/badge_seal.luau`, `src/ui/content_values.luau`, `src/ui/content_types.luau`, `src/ui/content_props.luau`, `src/ui/card_actions.luau`, `src/ui/card_artwork.luau`, `src/ui/card_badges.luau`, `src/ui/card_facts.luau`, `src/ui/card_lift.luau`, `src/ui/pagination_focus.luau`, `src/ui/pagination_model.luau`, `src/ui/step_indicator_model.luau` | Pagination, step indicators, votes, cards, and the checks that keep the last legal value. | None. Reach it through `Facet.controls`. |
| **effects** | `src/ui/effect_types.luau`, `src/ui/effect_props.luau`, `src/ui/effect_sequence.luau`, `src/ui/effect_flash.luau`, `src/ui/effect_shake.luau` | Ordered effect policy, numeric motion, transient GUI paint and restored rotation feedback. | Through `Facet.controls`. |
| **zoom and travel** | `src/ui/zoom_view.luau`, `src/ui/zoom_geometry.luau`, `src/ui/travel.luau`, `src/ui/travel_engine.luau`, `src/ui/zoom_travel_types.luau`, `src/ui/zoom_travel_props.luau`, `src/ui/zoom_view_gestures.luau`, `src/ui/zoom_view_targets.luau` | Board zoom, pan, focus limits and travel between native containers. | None. Reach it through `Facet.controls`. |
| **themes** | `src/ui/themes.luau`, `src/ui/theme_support.luau`, `src/ui/theme_define.luau`, `src/ui/theme_quick.luau`, `src/ui/theme_finish.luau`, `src/ui/theme_motion.luau`, `src/ui/theme_rule_kit.luau`, `src/ui/theme_stylesheet.luau`, `src/ui/theme_skin.luau`, `src/ui/theme_icons.luau`, `src/ui/theme_types.luau`, `src/ui/theme_distance.luau`, `src/ui/icons.luau`, `src/ui/icon_strokes.luau`, `src/ui/theme_define_checks.luau`, `src/ui/theme_define_palettes.luau`, `src/ui/theme_skin_layers.luau`, `src/ui/theme_stylesheet_compile.luau`, `src/ui/theme_stylesheet_inputs.luau`, `src/ui/theme_support_paint.luau`, `src/ui/themes_palette.luau`, `src/ui/themes_rules_base.luau`, `src/ui/themes_rules_choices.luau`, `src/ui/themes_rules_controls.luau`, `src/ui/themes_rules_tools.luau` | Theme packages, their compilation to native StyleSheets, the ten-foot metric ladder, chrome skins and the standard icons. | `Facet.themes` |

## Proof

The same areas, in the same order. The **Tests** column names entry specs. It
does not name each spec. A spec covers an area when one of its own `require`
calls names a module of that area. A spec that requires only `src` or `src/ui`
covers the library root. To see the number of specs for each area, run
`lute run tools/facet check maintainer-map --counts`.

<!-- maintainer-map:proof -->

| Area | Tests | Studio scenario | Extend via |
|---|---|---|---|
| **spatial presentation** | `tests/native_diegetic_screen.verify.luau`, `tests/native_camera_rig.verify.luau` | None — native transition, touch pinch and gamepad review is pending. | [Mounting into native targets](extending/new-render-target.md) |
| **consumer lint** | `tests/tools/consumer_lint.verify.luau` | None — Lute analyzes source files on disk. | [Consumer lint](reference/api.md#optional-consumer-lint) |
| **headless mount** | `tests/lute/installed_package.verify.luau` | None — Roblox resolves Compose through the Rojo mount. | [Your own Compose](reference/nodes/Your-own-Compose.md) |
| **library root** | `tests/blocks.verify.luau`, `tests/compose_design_host.verify.luau`, `tests/lab_loader.verify.luau`, `tests/native_public_surface.verify.luau`, `tests/native_compose_contract.verify.luau`, `tests/native_compose_binding.verify.luau`, `tests/native_bound_compose.verify.luau`, `tests/native_navigation.verify.luau`, `tests/native_radial_controls.verify.luau`, `tests/review.verify.luau` | `all_controls` | [Adding a control](extending/new-control.md) |
| **design library** | `tests/facet_compose_library.verify.luau` | None — the design editor runs in the Studio plugin, not in a gallery scenario. | [Compose Design](reference/nodes/Design-library.md). Change the design format upstream in Compose. Then run `lute run tools/facet sync compose`. Regenerate the fields with `lute run tools/facet types props`. |
| **Compose snapshot** | `tests/native_themes_media.verify.luau`, `tests/native_perf_runner.verify.luau` | `component_motion` | [Adopting an engine feature](extending/new-engine-feature.md). Change Compose upstream. Then run `lute run tools/facet sync compose`. |
| **control context** | `tests/native_registration.verify.luau`, `tests/input_foundation_keys.verify.luau`, `tests/input_routes_keys.verify.luau`, `tests/native_text_measure.verify.luau`, `tests/native_inputs.verify.luau`, `tests/gesture_arbitration.verify.luau`, `tests/world_drag.verify.luau`, `tests/container_transfer.verify.luau` | `all_controls` | [Native primitives](extending/new-primitive.md) |
| **pointer input** | `tests/input_foundation_pointer.verify.luau` | None — mouse and touch coordinates need a live Studio check through the first caller. | [Native primitives](extending/new-primitive.md) |
| **inputs** | `tests/command_scope.verify.luau`, `tests/native_inputs.verify.luau` | `action_controls`, `text_controls` | [Adding a control](extending/new-control.md) |
| **navigation** | `tests/native_collections.verify.luau` | `menu`, `navigation_stack`, `sheet`, `alert` | [Adapting to another platform context](extending/new-platform-mode.md) |
| **overlays** | `tests/native_dialog.verify.luau`, `tests/native_popover.verify.luau`, `tests/native_sheet_parts.verify.luau`, `tests/native_toast_action.verify.luau`, `tests/native_notice_navbar.verify.luau`, `tests/native_callout_help.verify.luau`, `tests/sheet_release.verify.luau` | `overlays`, `notice`, `sheet` | [Adding a control](extending/new-control.md) |
| **radial** | `tests/radial_geometry.verify.luau`, `tests/native_collections.verify.luau` | `radial_menu` | [Adding a control](extending/new-control.md) |
| **collections** | `tests/native_collections.verify.luau` | `collections`, `table_virtualized`, `row_actions` | [Adding a control](extending/new-control.md) |
| **media** | `tests/native_themes_media.verify.luau`, `tests/hud_format.verify.luau`, `tests/hud_timer.verify.luau`, `tests/hud_typewriter.verify.luau` | `async_images`, `avatar`, `badge` | [Mounting into native targets](extending/new-render-target.md) |
| **content** | `tests/native_pagination.verify.luau` | `paging`, `steps` | [Adding a control](extending/new-control.md) |
| **effects** | `tests/effect_sequence.verify.luau`, `tests/effect_shake.verify.luau` | None — use the reward_sequence and shake live suites and Lab pages. | [Adding a control](extending/new-control.md) |
| **zoom and travel** | `tests/zoom_travel.verify.luau` | None — use the zoom and travel live suite and Lab pages. | [Adding a control](extending/new-control.md) |
| **themes** | `tests/native_themes_media.verify.luau`, `tests/native_themes_media.verify.luau` | `all_controls` | [Adding a theme package](extending/new-theme.md) and [Adding artwork to a control](extending/skinned-control.md) |

## Repository

Each top-level directory has one row. The tree table does not list the
directories that `.gitignore` excludes.

<!-- maintainer-map:tree -->

| Directory | Holds | Check |
|---|---|---|
| `src/` | The library. See [Areas](#areas). | `lute run tools/facet gate full` |
| `tests/` | The behavioral specs, the native engine double and the type witnesses. | `lute run tools/facet gate spec <spec-name>` |
| `examples/` | The starter blocks in `examples/blocks`, the gallery, the Facet Lab, the consumer project, the reference apps, the virtual monitors, the example themes and the performance lab. | `lute run tools/facet check scenario-requires` |
| `bench/` | The benchmark scenes, profiles and baselines. | `lute run tools/facet bench` |
| `tools/` | The Verify gate runner, the Lute maintainer commands and checks, the native engine double programs and the Studio tools. | `lute run tools/facet check --all` |
| `docs/` | The guides, extension playbooks, reference and this map. | `lute run tools/facet check doc-style` |
| `assets/` | The icon images and the theme art. The generators in `tools/facet/art/` make them, and the package build includes them. | `lute run tools/facet art all --check` |
| `package/` | The Roblox Package configuration and the publish receipts. See [the package interface](../package/README.md). | `lute run tools/facet package status` |
| `skills/` | The agent skills for Compose and for Facet. | None. A reviewer reads them with the guide. |
| `eval/` | The thirty-minute blank-project game run, its author setups and acceptance requirements. See [the run](../eval/README.md). | `lute run tools/facet check facetbench` |

## Quick answers

<!-- maintainer-map:quick -->

| Question | Answer | Read |
|---|---|---|
| Where does a new control go? | In the area of its family, under `src/ui/`. | [Adding a control](extending/new-control.md) |
| How do I change the look? | Change or derive a theme package. Do not change a control. | [Custom themes](guide/themes.md) |
| How do I change Compose? | Change Compose upstream. Then update the pinned snapshot. | [Adopting an engine feature](extending/new-engine-feature.md) |
| What does a passing native run prove? | Only that the selected commands passed. | [Verification scope](guide/verification-scope.md) |
| How do I release? | The maintainer publishes. A change only builds the package locally. | [The package interface](../package/README.md) |

## Controls

A control implementation consumes its behavioral options. It forwards native
properties, event keys, attributes and children unchanged. The common private
helpers only make native components or observe native properties. They do not
own a runtime, a frame loop or an application lifetime.

## Themes

Theme definitions compile to native StyleSheets. The callers own the
StyleLinks. Do not write explicit default paint properties that hide the
stylesheet rules.

## Gate producers

The gate declares each producer and tier in
[`tools/facet/producers.json`](../tools/facet/producers.json). `tool-specs`
includes the planted-fault proofs for types, public surface and memory.
`vendor` checks both dependency pins. `standalone-builds` builds the example
and reference places. `theme-artifacts` builds and probes themes.
`package-build` builds and verifies the model and package. `art` also checks
plate samples. `perf` reports budgets and metrics; `perf-scenes` checks both
production and theme scenes. `perf-place` keeps its Studio environment.

`input-routes` keeps each `UserInputService` input route in `src` inside a
measured fallback module, at an exact count (see
[input routes](guide/architecture.md#input-routes)). The rule and its
`FALLBACKS` list are in `tools/facet/checks/input_routes.luau`. Its planted
cases and the case for the real tree run in `tests/tools/rules.verify.luau`.

`studio-live` uses the committed [live source plan](../tools/studio/live/plan.json).
The `plan` producer checks its source coverage. The [CI guide](../tools/studio/CI.md)
defines complete native runs, hosted CI coverage and the final Verify job.
Hosted CI uses the engine double; native Studio coverage remains deferred.

Hosted CI splits the full tier into eight Linux shards with Verify's `--shard`.
[`tools/facet/ci-weights.json`](../tools/facet/ci-weights.json) holds the
estimated wall time for each item. Each shard records raw seconds in its
`ci-weights` artifact. To refresh the estimates, take the median for each
item across three recent complete runs. Keep command times in seconds.
The engine and tool specs run in separate groups. Keep the full time for
engine specs that take at least 30 seconds. Each can keep its group running
after the other workers finish. Divide the remaining spec times by three to
estimate parallel work on four CPU threads. Round to 0.1 seconds. Set a
minimum of 0.1 seconds per spec to spread worker startup costs across
shards. A release runs the complete full tier on macOS and Windows before it
publishes.

Commands and test workers share a process budget equal to the host CPU count.
Each command and each test worker uses one slot. Tests can use a command's slot
when the command exits. The gate reserves 2 GiB of memory, allows 2 GiB per
worker and caps the test pool at eight workers and the selected source count.
Set `FACET_TEST_WORKERS` to a positive integer for a controlled comparison.
The shared process budget, memory, source and eight-worker limits still apply.
Performance timing remains serial.

The Lab option check reads field origins from the props generator and its
option tables. Run the [Lab coverage tool](../examples/facet-lab/tools/coverage.luau)
with `fields` from `examples/facet-lab` to list each control, field and origin.

## Evidence

Control policy tests use a native engine double. Geometry, hit testing,
Input Method Editor (IME) text, scrolling and input eligibility need live
Studio evidence. The live runner uses Verify to produce case reports.
Hand-written observations do not replace those reports. The `plan` producer
checks that `tests/plan.json` lists each spec file on disk exactly once. When
you retire tests of removed mechanisms, keep the behavior coverage of each control family.
The
[verification scope](guide/verification-scope.md) describes the checks and
their limits.

Read the [contributor workflow](../CONTRIBUTING.md), the
[API reference](reference/api.md) and the
[control playbook](extending/new-control.md).

Run `lute run tools/facet perf footprint` for the control resource census.
The report subtracts an empty screen from each mounted control. It records
active and idle instances, connections and Compose holdings, then checks
zero resources after disposal. Menu and VirtualList samples with one and
two rows show the cost of one more row. These fixed headless fixtures use
the native engine double. They do not measure engine layout or device memory.
The `perf-footprint` producer checks `bench/footprint_budgets.json`.

Run `lute run tools/facet perf profile SCENE` for a Lute sampling trace of
the unchanged scene. Profiles include setup and warmup. Use paired runs
for timing claims.

Paired performance also checks retained Luau heap while each scene is mounted
and after teardown. It uses Verify's bounded heap estimator in a separate pass,
with eight collection witness cycles at each endpoint.
The heap comparison requires growth above 5% and 64 KiB in every paired round
and in the median. Run `lute run tools/facet perf prove-retained-memory` to check
each scene for three rounds. Two unchanged runs must agree. An 8 MiB buffer
held while mounted must register as mounted growth. An 8 MiB buffer kept
after teardown must register as teardown growth. If the unchanged runs flag
growth, the proof adds three more unchanged pairs and checks all six together.
The planted controls always use their original three pairs. The proof keeps
the raw measurements in the output directory.
The `prove-retained-memory` producer belongs to the release tier. CI also runs
the proof when the proof, the scene adapter or a file that they require changes.

`lute run tools/facet perf affected BASE` checks paired performance inputs.
Every changed path counts except documents: Markdown outside the measured
directories, `docs/`, `skills/` and the licence.
Exit 0 requires paired measurements. Exit 3 means that only documents changed.
With `--retained`, it follows the requires of the retained heap proof and the
scene adapter, stopping at the measured `src/` and `examples/`, and adds the
package lock and toolchain files.

## How this page stays true

Run `lute run tools/facet check maintainer-map`. It reads the tree and this
page, and it fails when they disagree. Run it with `--rules` to see each rule.
Run it with `--selftest` to see each rule fail on a planted fault.
