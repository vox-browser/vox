module layout

import vunicode

// Weak Arabic-script numbers need their resolved paragraph levels, including
// the separators and surrounding neutrals, before shaping/font fragmentation.
// Paired brackets also need their resolved direction before HarfBuzz
// chooses mirrored glyphs, even in a punctuation-only sibling of a link.
fn chromium_text_needs_bidi_levels(text string, rtl bool) bool {
	if text.is_ascii() {
		return rtl && text.contains_any('()[]{}')
	}
	for r in text.runes() {
		cp := u32(r)
		if rtl {
			mate, _ := vunicode.bracket(cp)
			if mate != 0 { return true }
		}
		if cp in u32(0x0660) .. u32(0x066a) || cp in u32(0x06f0) .. u32(0x06fa) { return true }
	}
	return false
}

fn chromium_numeric_direction_is_not_overridden(text_node &TextNode) bool {
	mut parent := unsafe { &Node(text_node) }.parent()
	for parent != none {
		node := parent or { break }
		if styled := node.as_node_with_style() {
			if styled.computed_values().unicode_bidi() in [.bidi_override, .isolate_override] {
				return false
			}
		}
		if !node.is_inline() { break }
		parent = node.parent()
	}
	return true
}
