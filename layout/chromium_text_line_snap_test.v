module layout

import painting
import platform

fn text_line_snap_fragment(policy platform.FontRenderingPolicy, y f64) TextFragment {
	font := &platform.Font{family: 'Test', point_size: 10, font_rendering_policy: policy}
	run := platform.GlyphRun.new(font, .ltr, [platform.Glyph{code_point: u32(`a`), advance: 6}])
	return TextFragment{y: y, paint_line_top: 20.265625,
		paintable_fragment: painting.PaintableFragment{glyph_run: run}}
}

fn test_chromium_text_painting_rounds_the_line_origin_and_keeps_inline_alignment() {
	first := text_line_snap_fragment(.chromium, 21.5)
	second := text_line_snap_fragment(.chromium, 22.265625)
	assert text_fragment_paint_top(first) == 21.234375
	assert text_fragment_paint_top(second) == 22
	assert text_fragment_paint_top(second) - text_fragment_paint_top(first) == second.y - first.y
	assert text_fragment_paint_top(text_line_snap_fragment(.libweb, 21.5)) == 21.5
}

fn test_sticky_glyph_replay_snaps_the_line_once_and_preserves_shadow_offset() {
	for policy in [platform.FontRenderingPolicy.chromium, .libweb] {
		first := text_line_snap_fragment(policy, 21.5)
		second := text_line_snap_fragment(policy, 22.265625)
		for fragment in [first, second] {
			for offset in [f64(0), 1.25] {
				mut source := PaintCommand{}
				set_text_fragment_baseline(mut source, fragment, offset)
				for delta in [0.5, -0.5, 0.125, 2.0, 0.0] {
					mut replay := source
					apply_sticky_glyph_origin(mut replay, delta)
					moved := TextFragment{
						...fragment
						y: fragment.y + delta
						paint_line_top: 20.265625 + delta
					}
					assert replay.glyph_translation_y + delta == text_fragment_paint_top(moved) + offset
				}
			}
		}
	}
}
