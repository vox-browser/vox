// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause
// LibUnicode/Collator.cpp: one Unicode needle searched across many rendered strings.
module unicodesearch

#pkgconfig icu-i18n
#include "@VMODROOT/unicodesearch/search.h"

fn C.vox_unicode_search_create(&u16, int, int) voidptr
fn C.vox_unicode_search_destroy(voidptr)
fn C.vox_unicode_search_set_text(voidptr, &u16, int) int
fn C.vox_unicode_search_find(voidptr, int, &int) int
fn C.vox_unicode_search_grapheme_end(voidptr, int) int
fn C.vox_unicode_search_nfkd(&u16, int, &u16, int) int
fn C.vox_unicode_search_is_kana(int) int
fn C.vox_unicode_search_extends_cluster(int) int

pub struct Match {
pub:
	start int
	end int
}

@[heap]
pub struct Searcher {
mut:
	handle voidptr
	needle []u16
	text []u16
	kana_needle []u16
	case_sensitive bool
	ascii bool
}

pub fn create(needle []u16, case_sensitive bool) !&Searcher {
	if needle.len == 0 { return error('A search needle must not be empty') }
	handle := C.vox_unicode_search_create(needle.data, needle.len, int(case_sensitive))
	if handle == unsafe { nil } { return error('Could not initialize Unicode text search') }
	decomposed := decompose(needle)
	mut kana := false
	for codepoint in codepoints(decomposed) {
		if C.vox_unicode_search_is_kana(codepoint) != 0 { kana = true; break }
	}
	return &Searcher{handle: handle, needle: needle.clone(), case_sensitive: case_sensitive,
		kana_needle: if kana { decomposed } else { []u16{} }}
}

// The read-only array stays reachable here while ICU borrows its storage. Callers
// must not mutate it before the next set_text or close. No haystack copy is needed.
pub fn (mut searcher Searcher) set_text(text []u16) {
	searcher.text = unsafe { text }
	searcher.ascii = ascii_text(searcher.needle) && ascii_text(text)
	if searcher.handle != unsafe { nil } {
		if C.vox_unicode_search_set_text(searcher.handle, text.data, text.len) == 0 {
			searcher.text = []u16{}
		}
	}
}

pub fn (mut searcher Searcher) close() {
	C.vox_unicode_search_destroy(searcher.handle)
	searcher.handle = unsafe { nil }
	searcher.text = []u16{}
}

pub fn (searcher &Searcher) find_from(offset int) ?Match {
	if searcher.handle == unsafe { nil } || offset < 0 { return none }
	mut next := offset
	for next < searcher.text.len {
		mut end := 0
		start := if searcher.ascii {
			index := ascii_index(searcher.text, searcher.needle, next, searcher.case_sensitive) or { return none }
			end = index + searcher.needle.len
			index
		} else {
			C.vox_unicode_search_find(searcher.handle, next, &end)
		}
		if start < 0 || end <= start { return none }
		if searcher.kana_needle.len > 0 && !kana_agree(searcher.kana_needle, decompose(searcher.text[start..end])) {
			next = next_codepoint_offset(searcher.text, start)
			continue
		}
		if !searcher.ascii { end = C.vox_unicode_search_grapheme_end(searcher.handle, end) }
		return Match{start: start, end: end}
	}
	return none
}

pub fn next_codepoint_offset(text []u16, index int) int {
	if index >= text.len { return text.len }
	return index + if text[index] >= 0xd800 && text[index] <= 0xdbff && index + 1 < text.len
		&& text[index + 1] >= 0xdc00 && text[index + 1] <= 0xdfff { 2 } else { 1 }
}

fn ascii_text(text []u16) bool {
	// Restrict this fast path to characters with independent, non-ignorable
	// collation elements and grapheme boundaries. All other text uses ICU.
	for unit in text { if unit < 0x20 || unit > 0x7e { return false } }
	return true
}

fn ascii_index(text []u16, needle []u16, start int, sensitive bool) ?int {
	for index := start; index <= text.len - needle.len; index++ {
		mut matches := true
		for i, unit in needle {
			left := if !sensitive && unit >= 0x41 && unit <= 0x5a { unit + 0x20 } else { unit }
			right := text[index + i]
			folded := if !sensitive && right >= 0x41 && right <= 0x5a { right + 0x20 } else { right }
			if left != folded { matches = false; break }
		}
		if matches { return index }
	}
	return none
}

fn decompose(text []u16) []u16 {
	length := C.vox_unicode_search_nfkd(text.data, text.len, unsafe { nil }, 0)
	if length <= 0 { return []u16{} }
	mut output := []u16{len: length}
	if C.vox_unicode_search_nfkd(text.data, text.len, output.data, length) != length { return []u16{} }
	return output
}

fn codepoints(text []u16) []int {
	mut output := []int{}
	for i := 0; i < text.len; {
		next := next_codepoint_offset(text, i)
		output << if next == i + 2 { 0x10000 + ((int(text[i]) - 0xd800) << 10) + int(text[i + 1]) - 0xdc00 } else { int(text[i]) }
		i = next
	}
	return output
}

fn small_kana(codepoint int) bool {
	if (codepoint >= 0x31f0 && codepoint <= 0x31ff) || (codepoint >= 0x1b150 && codepoint <= 0x1b152)
		|| (codepoint >= 0x1b164 && codepoint <= 0x1b167) || codepoint in [0x1b132, 0x1b155] { return true }
	value := if codepoint >= 0x30a1 && codepoint <= 0x30f6 { codepoint - 0x60 } else { codepoint }
	return value in [0x3041, 0x3043, 0x3045, 0x3047, 0x3049, 0x3063, 0x3083, 0x3085, 0x3087, 0x308e, 0x3095, 0x3096]
}

fn kana_signatures(text []u16) [][]int {
	points := codepoints(text)
	mut signatures := [][]int{}
	for i := 0; i < points.len; i++ {
		letter := points[i]
		if C.vox_unicode_search_is_kana(letter) == 0 { continue }
		mut signature := [int(small_kana(letter))]
		if letter in [0x3032, 0x3034] { signature << 0x3099 }
		for j := i + 1; j < points.len && C.vox_unicode_search_extends_cluster(points[j]) != 0; j++ {
			if points[j] in [0x3099, 0x309a] { signature << points[j] }
		}
		signatures << signature
	}
	return signatures
}

fn kana_agree(needle []u16, matched []u16) bool {
	return kana_signatures(needle) == kana_signatures(matched)
}
