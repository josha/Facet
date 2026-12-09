--!strict
local verify = ".lpm/verify@f1d5f7686ba1d5fd6616d3e6338ceb0291526275/"
return {
	lute = {
		lint = {
			ruleconfigs = {
				unused_variable = { off = true },
				global_function_in_scope = { ignores = { "src/vendor/compose/core/runtime/props.luau" } },
				bad_string_escape = {
					ignores = {
						"examples/facet-lab/src/browser.luau",
						"src/ui/color_picker_kit.luau",
						"src/ui/context_metrics.luau",
						"src/ui/date_time_options.luau",
						"src/ui/nav_callout.luau",
						"src/ui/nav_notice.luau",
						"src/ui/nav_popover.luau",
						"src/ui/nav_toast.luau",
						"tools/engine/verify_integration.luau",
						"tools/facet/commands/perf.luau",
						"tools/facet/commands/studio.luau",
						"tools/facet/lib/control_props.luau",
						"tools/facet/lib/scaffold.luau",
					},
				},
				divide_by_zero = {
					ignores = {
						"tests/capped_scroll.verify.luau",
						"tests/hud_format.verify.luau",
						"tests/native_dialog.verify.luau",
						"tests/native_game_hud.verify.luau",
						"tests/native_picker_fields.verify.luau",
						"tests/native_popover.verify.luau",
						"tests/native_sheet_parts.verify.luau",
						"tests/native_slider_shapes.verify.luau",
						"tests/native_themes_media.verify.luau",
						"tests/native_toast_action.verify.luau",
						"tests/play_mount.verify.luau",
						"tests/resolution_scale.verify.luau",
					},
				},
				global_table_usage = {
					ignores = {
						"examples/facet-lab/tools/focus_walk.luau",
						"tools/studio/live/init.luau",
						"tools/studio/live/interactive.luau",
						"tools/studio/live/suites/focus_opened.luau",
						"tools/studio/live/suites/focus_probe.luau",
						"tools/studio/live/suites/focus_walk.luau",
						"tools/studio/live/suites/visual_review.luau",
					},
				},
				source_directives = {
					ignores = {
						"examples/gallery/examples/words/len2.luau",
						"examples/gallery/examples/words/len3.luau",
						"examples/gallery/examples/words/len4.luau",
						"examples/gallery/examples/words/len5.luau",
						"examples/gallery/examples/words/len6.luau",
						"examples/gallery/examples/words/len7.luau",
						"examples/gallery/examples/words/solutions.luau",
						"examples/themes/fantasy_parchment.luau",
						"pkg.lock.luau",
					},
				},
			},
			rulepaths = {
				"tools/facet/checks/boundary_lint.luau",
				verify .. "src/checks/lint-rules/source_directives.luau",
				verify .. "src/checks/lint-rules/global_table_usage.luau",
				verify .. "src/checks/lint-rules/type_check_inside_call.luau",
				verify .. "src/checks/lint-rules/bad_string_escape.luau",
				"tools/facet/checks/specification_lint.luau",
			},
		},
	},
}
