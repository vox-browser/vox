module layout

import platform

fn chromium_cached_safe_line_end(node &Node, start int, length int,
	run &platform.GlyphRun) ?f32 {
	if run.font().font_rendering_policy != .chromium || run.text_type() != .ltr
		|| run.face() != .document {
		return none
	}
	text_node := node.as_text_node() or { return none }
	text := text_node.text_for_rendering()
	mut cache := text_node.safe_break_width_cache()
	collapses_spaces := text_node.Node.computed_values().white_space_collapse() in [.collapse, .preserve_breaks]
	letter := f32(resolved_text_spacing_for_shaping(node, .letter_spacing))
	word := f32(resolved_text_spacing_for_shaping(node, .word_spacing))
	return platform.shaped_text_safe_break_width_cached(mut cache,
		letter, word, text, start, length, run.font(), collapses_spaces)
}

fn (text_node &TextNode) safe_break_width_cache() &platform.SafeBreakWidthCache {
	mut mutable_text := unsafe { &TextNode(text_node) }
	if isnil(mutable_text.safe_break_width_cache_) {
		persistent := platform.enter_persistent()
		mutable_text.safe_break_width_cache_ = &platform.SafeBreakWidthCache{}
		platform.leave_persistent(persistent)
	}
	return mutable_text.safe_break_width_cache_
}
