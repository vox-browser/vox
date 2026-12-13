module layout

import platform

// Resolve separate text/font fragments together. Reversing every fragment in
// an RTL line also reverses adjacent LTR spans, including split number runs.
// Leave mixed-direction fragments to their existing glyph-run ordering.
fn chromium_rtl_fragment_offsets(line &LineBox) []CSSPixels {
	if line.direction_ != .rtl || line.writing_mode_ != .horizontal_tb || line.fragments_.len < 2 {
		return []CSSPixels{}
	}
	mut text := []u16{}
	mut starts := []int{}
	mut has_rtl_isolate := false
	for fragment in line.fragments_ {
		if fragment.layout_node_.document().font_rendering_policy() != .chromium {
			return []CSSPixels{}
		}
		starts << text.len
		if fragment.is_atomic_inline() {
			// UAX #9 treats an inline object as a single neutral character.
			text << u16(0xfffc)
			continue
		}
		node := fragment.layout_node_.as_text_node() or { return []CSSPixels{} }
		if !chromium_numeric_direction_is_not_overridden(node) {
			return []CSSPixels{}
		}
		mut parent := fragment.layout_node_.parent()
		for parent != none {
			current := parent or { break }
			if !current.is_inline() { break }
			if styled := current.as_node_with_style() {
				values := styled.computed_values()
				if values.unicode_bidi() == .isolate && values.direction() == .rtl {
					has_rtl_isolate = true
				} else if values.unicode_bidi() != .normal {
					return []CSSPixels{}
				}
			}
			parent = current.parent()
		}
		text << utf16_code_units_for_line_box(fragment.text() or { return []CSSPixels{} })
	}
	levels := platform.bidi_paragraph_levels(text, true)
	if levels.len != text.len { return []CSSPixels{} }
	// When all levels match the RTL base, mirroring logical positions
	// preserves margins, borders and padding between fragments. Same-direction
	// isolates (e.g. inline list items) cannot change this visual order.
	if levels.all(it == 1) {
		mut offsets := []CSSPixels{cap: starts.len}
		for fragment in line.fragments_ {
			offsets << line.inline_length().minus(fragment.inline_offset()).minus(fragment.inline_length())
		}
		return offsets
	}
	if has_rtl_isolate { return []CSSPixels{} }
	mut fragment_levels := []u8{}
	for index, start in starts {
		end := if index + 1 < starts.len { starts[index + 1] } else { text.len }
		if start == end { return []CSSPixels{} }
		level := levels[start]
		for offset in start .. end {
			if text[offset] != u16(` `) && levels[offset] != level { return []CSSPixels{} }
		}
		fragment_levels << level
	}
	order := platform.bidi_visual_order(fragment_levels)
	mut result := []CSSPixels{len: starts.len}
	mut position := CSSPixels.new(0)
	for index in order {
		result[index] = position
		position = position.plus(line.fragments_[index].inline_length())
	}
	// Non-text edges/gaps must retain the inline box model's original geometry.
	if position != line.inline_length() { return []CSSPixels{} }
	return result
}
