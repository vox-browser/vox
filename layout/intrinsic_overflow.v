module layout

import os
import platform

const retain_scalar_overflow_splits = os.getenv('VOX_RETAIN_SCALAR_OVERFLOW_SPLITS') == '1'
const retain_per_glyph_break_lookups = os.getenv('VOX_RETAIN_PER_GLYPH_BREAK_LOOKUPS') == '1'

// At zero available width an independently breakable, positive-width glyph
// fills a line by itself. A disposable probe needs only the widest completed
// line. Keep the final glyph in the ordinary builder so following items can
// still join it and the final line retains its original shaping context.
fn (mut builder LineBuilder) measure_independent_overflow_prefix(mut item InlineLevelItem) bool {
	if item.length_in_node < 2 || builder.first_line_style_source != none
		|| item.style_source != none || builder.text_indent.raw_value() != 0
		|| !builder.current_line_is_empty() || builder.ensure_last_line_box().inline_length().raw_value() != 0
		|| item.margin_start.raw_value() != 0 || item.margin_end.raw_value() != 0
		|| item.border_start.raw_value() != 0 || item.border_end.raw_value() != 0
		|| item.padding_start.raw_value() != 0 || item.padding_end.raw_value() != 0 {
		return false
	}
	run := item.glyph_run or { return false }
	if run.text_type() != .ltr || run.face() != .document || run.font().font_rendering_policy != .chromium
		|| run.glyphs_.len != item.length_in_node || run.glyphs_[0].position.x != 0
		|| run.width() > 256 || item.width != shaped_inline_width(run, 0) {
		return false
	}
	node := item.node or { return false }
	if node.computed_values().white_space_collapse() !in [.collapse, .preserve_breaks] {
		return false
	}
	text := node.as_text_node() or { return false }
	rendered := text.text_for_rendering()
	if !text.rendered_text_is_ascii_ || item.offset_in_node < 0
		|| item.offset_in_node + item.length_in_node > rendered.len { return false }
	// The ordinary splitter translates the remaining glyphs after each cut.
	// Positive 16.16 pens up to 256px subtract exactly in f32, so one final
	// translation gives the identical remainder. Check every grapheme and
	// both shaping boundaries before changing any builder state.
	mut pen := f64(0)
	mut widest := f32(0)
	last := run.glyphs_.len - 1
	for index, glyph in run.glyphs_ {
		offset := item.offset_in_node + index
		if rendered[offset] < 33 || rendered[offset] > 126 || glyph.length_in_code_units != 1
			|| glyph.glyph_index == 0 || glyph.is_automatic_hyphen || glyph.advance < 1.0 / 64
			|| f64(glyph.position.x) != pen || f64(glyph.advance) * 65536 != f64(int(f64(glyph.advance) * 65536)) {
			return false
		}
		if retain_per_glyph_break_lookups {
			width := chromium_cached_safe_line_end(node, offset, 1, run) or { return false }
			if width != glyph.advance { return false }
		}
		if index < last && glyph.advance > widest { widest = glyph.advance }
		pen += f64(glyph.advance)
	}
	if pen != f64(run.width()) { return false }
	if !retain_per_glyph_break_lookups {
		mut cache := text.safe_break_width_cache()
		letter := f32(resolved_text_spacing_for_shaping(node, .letter_spacing))
		word := f32(resolved_text_spacing_for_shaping(node, .word_spacing))
		if !platform.shaped_text_matches_independent_advances(mut cache, letter, word,
			rendered, item.offset_in_node, run) {
			return false
		}
	}
	mut tail := run.translated_slice_for_layout(last, 1, -run.glyphs_[last].position.x, 0)
	tail.width_ = run.width() - run.glyphs_[last].position.x
	item = InlineLevelItem{
		type_: .text
		node: node
		glyph_run: tail
		offset_in_node: item.offset_in_node + last
		length_in_node: 1
		width: shaped_inline_width(tail, 0)
	}
	builder.intrinsic_completed_width = css_pixels_max(builder.intrinsic_completed_width,
		inline_advance_to_css_pixels(f64(widest), run.font()))
	return true
}
