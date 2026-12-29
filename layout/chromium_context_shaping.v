module layout

import os
import platform

// Opt in for comparisons. GitHub used more process CPU despite fewer copies.
const direct_chunk_compare = os.getenv('VOX_DIRECT_CHUNK_COMPARE') == '1'
const trace_direct_chunk_compare = os.getenv('VOX_TRACE_DIRECT_CHUNK_COMPARE') == '1'
const skip_short_shaping_context = os.getenv('VOX_SKIP_SHORT_SHAPING_CONTEXT') != '0'
const trace_short_shaping_context = os.getenv('VOX_TRACE_SKIP_SHORT_SHAPING_CONTEXT') == '1'

struct ChromiumTextContextRun {
	start int
	end   int
	run   &platform.GlyphRun
}

// Context runs are immutable while the iterator emits a text node's chunks.
// Keep the last UTF-16 boundary so successive words visit each glyph once.
struct ChromiumContextSliceCursor {
mut:
	run    &platform.GlyphRun = unsafe { nil }
	index  int
	offset int
}

// Blink shapes across soft word boundaries, including hyphens. Shaping
// "N. America" or "Что-то" as independent chunks loses their boundary kerning.
fn (iterator &InlineLevelIterator) chromium_single_script_context_run(text_node &TextNode,
	chunks []TextNodeChunk) ?&platform.GlyphRun {
	if skip_short_shaping_context && chunks.len < 2 { return none }
	return iterator.chromium_context_run_for_text(text_node, chunks,
		text_node.text_for_rendering(), 0)
}

// Chunk offsets count UTF-16 units. They are byte offsets only when the
// entire source is ASCII. Keep borrowed text within the comparison.
@[inline]
fn chromium_chunk_matches_source(text string, units []u16, start int, length int, view string) bool {
	limit := if units.len == 0 { text.len } else { units.len }
	if start < 0 || start > limit || length < 0 || length > limit - start { return false }
	if units.len == 0 {
		if !direct_chunk_compare { return view == text[start..start + length] }
		if trace_direct_chunk_compare { eprintln('VOX_DIRECT_CHUNK_COMPARE ascii') }
		return view.len == length && view == unsafe { text.substr_unsafe(start, start + length) }
	}
	if direct_chunk_compare && view.len == length && view.is_ascii() {
		if trace_direct_chunk_compare { eprintln('VOX_DIRECT_CHUNK_COMPARE mixed') }
		for i, byte_ in view {
			if units[start + i] != u16(byte_) { return false }
		}
		return true
	}
	return view == string_from_utf16_code_units_for_line_box(units[start..start + length])
}

fn (iterator &InlineLevelIterator) chromium_context_run_for_text(text_node &TextNode,
	chunks []TextNodeChunk, text string, text_start int) ?&platform.GlyphRun {
	if chunks.len < 2 { return none }
	if !iterator.is_unidirectional_left_to_right {
		style := text_node.Node.computed_values()
		// An LTR isolate is independent of the containing paragraph's
		// directional runs. Keep context when its punctuation became a chunk.
		if style.direction() != .ltr || style.unicode_bidi() != .isolate { return none }
	}
	font := chunks[0].font
	if font.font_rendering_policy != .chromium { return none }
	mut units := []u16{}
	if !text.is_ascii() {
		if !chromium_context_has_single_supported_script(text) { return none }
		units = utf16_code_units_for_line_box(text)
	}
	for chunk in chunks {
		if voidptr(chunk.font) != voidptr(font) || chunk.has_breaking_newline
			|| chunk.has_breaking_tab || chunk.start < text_start {
			return none
		}
		start := chunk.start - text_start
		if !chromium_chunk_matches_source(text, units, start, chunk.length, chunk.view) {
			return none
		}
	}
	letter_spacing :=
		resolved_text_spacing_for_shaping(unsafe { &Node(text_node) }, .letter_spacing)
	word_spacing :=
		resolved_text_spacing_for_shaping(unsafe { &Node(text_node) }, .word_spacing)
	context := chromium_collapsed_context_text(text_node, text)
	run := iterator.shape_text_for_layout(text_node, 0, f32(letter_spacing), f32(word_spacing),
		context.text, font, .ltr).glyph_run
	// A cluster may emit multiple glyphs, each retaining its complete UTF-16
	// span. Summing those spans would misidentify every later chunk boundary.
	// Keep segmented shaping until the run carries explicit cluster offsets.
	mut covered_units := 0
	for glyph in run.glyphs_ { covered_units += glyph.length_in_code_units }
	if covered_units != if context.source_offsets.len > 0 {
		context.source_offsets.len
	} else if units.len > 0 {
		units.len
	} else {
		text.len
	} {
		return none
	}
	return context.restore_source_offsets(run)
}

enum ChromiumContextScript {
	common
	latin
	cyrillic
}

// Spaces, digits, punctuation and combining marks are common to both scripts.
fn chromium_context_code_point_script(code_point u32) ChromiumContextScript {
	if code_point in u32(`A`) .. u32(`Z` + 1) || code_point in u32(`a`) .. u32(`z` + 1)
		|| code_point in u32(0x00c0) .. u32(0x0300) {
		return .latin
	}
	return if code_point in u32(0x0400) .. u32(0x0530) { .cyrillic } else { .common }
}

// The script of a chunk's first Latin or Cyrillic letter.
fn chromium_context_chunk_script(view string) ChromiumContextScript {
	if view.is_ascii() {
		for character in view {
			if (character >= `A` && character <= `Z`) || (character >= `a` && character <= `z`) {
				return .latin
			}
		}
		return .common
	}
	for character in view.runes() {
		script := chromium_context_code_point_script(u32(character))
		if script != .common { return script }
	}
	return .common
}

// Blink itemizes text into script runs before shaping (ScriptRunIterator):
// common characters continue the preceding letter's run and, before any
// letter, join the following one. A space after Cyrillic text therefore never
// shapes, or kerns, with a following Latin word, even in a shared face.
fn chromium_context_chunk_scripts(chunks []TextNodeChunk) []ChromiumContextScript {
	mut scripts := []ChromiumContextScript{len: chunks.len}
	mut previous := ChromiumContextScript.common
	mut leading := 0
	for index, chunk in chunks {
		script := chromium_context_chunk_script(chunk.view)
		if script == .common {
			scripts[index] = previous
			continue
		}
		scripts[index] = script
		if previous == .common {
			for leading < index { scripts[leading] = script; leading++ }
		}
		previous = script
	}
	return scripts
}

// The UTF-8 byte offsets at which a new Blink script run begins in `text`,
// after its first run. Common characters continue the preceding letter's run,
// which can precede the text in its node (`before`); otherwise leading ones
// join the first letter's run.
fn chromium_script_run_starts(text string, before ChromiumContextScript) []int {
	mut starts := []int{}
	// Only text holding both Latin and Cyrillic letters can change script.
	mut has_latin := before == .latin
	mut has_cyrillic := before == .cyrillic
	for byte_ in text {
		has_latin = has_latin || (byte_ >= `A` && byte_ <= `Z`) || (byte_ >= `a` && byte_ <= `z`)
			|| (byte_ >= 0xc3 && byte_ <= 0xcb)
		has_cyrillic = has_cyrillic || (byte_ >= 0xd0 && byte_ <= 0xd4)
	}
	if !has_latin || !has_cyrillic { return starts }
	mut script := before
	mut offset := 0
	for character in text.runes() {
		current := chromium_context_code_point_script(u32(character))
		if current != .common {
			if script != .common && current != script && offset > 0 { starts << offset }
			script = current
		}
		offset += character.length_in_bytes()
	}
	return starts
}

// Blink itemizes text into script runs before shaping (ScriptRunIterator). A
// chunk mixing Latin and Cyrillic letters, such as a preserved "й VK" or an
// unbreakable "й,VK", shapes each run apart and never kerns across their
// boundary. So does a chunk whose leading space continues Cyrillic text in a
// different face, as a Latin-subset " VK" after it. Each run starts at the
// exact sum of the advances before it.
fn chromium_script_itemized_shape(initial_x f32, letter_spacing f32, word_spacing f32,
	text string, font &platform.Font, text_type platform.GlyphRunTextType,
	before ChromiumContextScript) ?platform.ShapedText {
	if font.font_rendering_policy != .chromium || text_type != .ltr { return none }
	starts := chromium_script_run_starts(text, before)
	if starts.len == 0 { return none }
	mut glyphs := []platform.Glyph{}
	mut pen := f64(initial_x)
	mut face := platform.GlyphRunFace.document
	mut trailing := platform.TrailingWhitespace{}
	mut previous := 0
	for index in 0 .. starts.len + 1 {
		end := if index < starts.len { starts[index] } else { text.len }
		shaped := platform.shape_text_with_spacing(0, letter_spacing, word_spacing, text[previous..end],
			font, text_type)
		run := shaped.glyph_run
		if index == 0 {
			face = run.face()
		} else if run.face() != face {
			return none
		}
		for glyph in run.glyphs_ {
			mut placed := glyph
			placed.position.x = f32(pen + f64(glyph.position.x))
			glyphs << placed
		}
		for glyph in run.glyphs_ { pen += f64(glyph.advance) }
		trailing = shaped.trailing_whitespace
		previous = end
	}
	return platform.ShapedText{
		glyph_run:           platform.GlyphRun.new_with_face(font, text_type, glyphs, face)
		trailing_whitespace: trailing
	}
}

fn chromium_shape_text_for_layout(initial_x f32, letter_spacing f32, word_spacing f32, text string,
	font &platform.Font, text_type platform.GlyphRunTextType) platform.ShapedText {
	if shaped := chromium_script_itemized_shape(initial_x, letter_spacing, word_spacing, text, font,
		text_type, .common) {
		return shaped
	}
	return platform.shape_text_with_spacing(initial_x, letter_spacing, word_spacing, text, font, text_type)
}

// Latin and Cyrillic letters are one- or two-byte UTF-8 sequences; decode only
// the first character, without allocating.
fn chromium_text_starts_with_common_character(text string) bool {
	if text.len == 0 { return false }
	first := text[0]
	if first < 0x80 { return chromium_context_code_point_script(u32(first)) == .common }
	if first & 0xe0 != 0xc0 || text.len < 2 { return true }
	code_point := (u32(first & 0x1f) << 6) | u32(text[1] & 0x3f)
	return chromium_context_code_point_script(code_point) == .common
}

// A chunk's leading common characters continue the script of the last letter
// before it in its text node. Only that case depends on the chunk's position,
// so it bypasses the per-node shape cache keyed by text.
fn (iterator &InlineLevelIterator) shape_chunk_text_for_layout(text_node &TextNode, chunk_start int,
	initial_x f32, letter_spacing f32, word_spacing f32, text string, font &platform.Font,
	text_type platform.GlyphRunTextType) platform.ShapedText {
	if chunk_start > 0 && !text_node.rendered_text_is_ascii_ && font.font_rendering_policy == .chromium
		&& text_type == .ltr && chromium_text_starts_with_common_character(text) {
		before := chromium_script_before_offset(text_node, chunk_start)
		if before != .common {
			if shaped := chromium_script_itemized_shape(initial_x, letter_spacing, word_spacing, text,
				font, text_type, before) {
				return shaped
			}
		}
	}
	return iterator.shape_text_for_layout(text_node, initial_x, letter_spacing, word_spacing, text, font,
		text_type)
}

// A fallback symbol must not remove the kerning context of later words in
// the primary face. Keep each compatible, contiguous font segment independent;
// unsupported scripts, bidi paths and multi-glyph clusters still fall back.
// A script run boundary also ends a segment.
fn (iterator &InlineLevelIterator) chromium_segmented_context_runs(text_node &TextNode,
	chunks []TextNodeChunk) []ChromiumTextContextRun {
	mut runs := []ChromiumTextContextRun{}
	// Every segment is a subset of chunks and requires at least two.
	// Avoid UTF-16 conversion and script itemization when none can qualify.
	if skip_short_shaping_context && chunks.len < 2 {
		if trace_short_shaping_context { eprintln('VOX_SKIP_SHORT_SHAPING_CONTEXT ${chunks.len}') }
		return runs
	}
	text := text_node.text_for_rendering()
	units := if text.is_ascii() { []u16{} } else { utf16_code_units_for_line_box(text) }
	scripts := chromium_context_chunk_scripts(chunks)
	mut first := 0
	for index, chunk in chunks {
		eligible := chunk.font.font_rendering_policy == .chromium
			&& !chunk.has_breaking_newline && !chunk.has_breaking_tab
			&& chromium_context_has_single_supported_script(chunk.view)
		boundary := !eligible || (index > first
			&& (voidptr(chunk.font) != voidptr(chunks[first].font)
				|| scripts[index] != scripts[first]
				|| chunk.start != chunks[index - 1].start + chunks[index - 1].length))
		if boundary {
			if run := iterator.chromium_context_segment(text_node, chunks[first..index], text, units) {
				runs << run
			}
			first = if eligible { index } else { index + 1 }
		}
	}
	if run := iterator.chromium_context_segment(text_node, chunks[first..], text, units) {
		runs << run
	}
	return runs
}

fn (iterator &InlineLevelIterator) chromium_context_segment(text_node &TextNode,
	chunks []TextNodeChunk, text string, units []u16) ?ChromiumTextContextRun {
	if chunks.len < 2 { return none }
	start := chunks[0].start
	end := chunks.last().start + chunks.last().length
	if start < 0 || end < start { return none }
	segment := if units.len > 0 {
		if end > units.len { return none }
		string_from_utf16_code_units_for_line_box(units[start..end])
	} else {
		if end > text.len { return none }
		text[start..end]
	}
	run := iterator.chromium_context_run_for_text(text_node, chunks, segment, start)?
	return ChromiumTextContextRun{start, end, run}
}

$if test {
	fn chromium_segmented_context_slice(runs []ChromiumTextContextRun,
		chunk TextNodeChunk) ?platform.ShapedText {
		mut cursor := ChromiumContextSliceCursor{}
		return chromium_segmented_context_slice_with_cursor(runs, chunk, mut cursor)
	}
}

fn chromium_segmented_context_slice_with_cursor(runs []ChromiumTextContextRun,
	chunk TextNodeChunk, mut cursor ChromiumContextSliceCursor) ?platform.ShapedText {
	for segment in runs {
		if chunk.start >= segment.start && chunk.start + chunk.length <= segment.end {
			return chromium_context_slice_with_cursor(segment.run, TextNodeChunk{
				...chunk
				start: chunk.start - segment.start
			}, mut cursor)
		}
	}
	return none
}

fn chromium_context_has_single_supported_script(text string) bool {
	if text.is_ascii() { return true }
	mut has_latin := false
	mut has_cyrillic := false
	for character in text.runes() {
		code_point := u32(character)
		if code_point in u32(`A`) .. u32(`Z` + 1) || code_point in u32(`a`) .. u32(`z` + 1)
			|| code_point in u32(0x00c0) .. u32(0x0300) {
			has_latin = true
		} else if code_point in u32(0x0400) .. u32(0x0530) {
			has_cyrillic = true
		} else if code_point > 0x036f && code_point !in u32(0x2000) .. u32(0x2070) {
			return false
		}
		// Common punctuation and combining marks can share either script's
		// context. Mixed scripts need itemization and keep segmented shaping.
		if has_latin && has_cyrillic { return false }
	}
	return true
}

fn chromium_context_slice(run &platform.GlyphRun, chunk TextNodeChunk) ?platform.ShapedText {
	mut cursor := ChromiumContextSliceCursor{}
	return chromium_context_slice_with_cursor(run, chunk, mut cursor)
}

fn chromium_context_slice_with_cursor(run &platform.GlyphRun, chunk TextNodeChunk,
	mut cursor ChromiumContextSliceCursor) ?platform.ShapedText {
	if voidptr(cursor.run) != voidptr(run) || chunk.start < cursor.offset {
		cursor = ChromiumContextSliceCursor{ run: run }
	}
	mut offset := cursor.offset
	mut first := -1
	mut end := -1
	for index := cursor.index; index < run.glyphs_.len; index++ {
		glyph := run.glyphs_[index]
		if offset == chunk.start { first = index }
		if offset == chunk.start + chunk.length {
			end = index
			break
		}
		offset += glyph.length_in_code_units
	}
	if offset == chunk.start + chunk.length && end < 0 { end = run.glyphs_.len }
	// Never cut a ligature or a cluster at a line-break chunk boundary.
	if first < 0 || end <= first { return none }
	cursor.index = end
	cursor.offset = offset
	return run.ltr_context_slice_for_layout(first, end)
}
