module libjs

import os
import sync.stdatomic

const max_short_primitive_string_units = int(sizeof(voidptr)) - int(sizeof(u8))
const utf16_compare_mode = os.getenv('VOX_LIBJS_SHORT_UTF16_COMPARE')
const short_utf16_compare = utf16_compare_mode != '0'
const medium_utf16_compare = short_utf16_compare && utf16_compare_mode != '8'
const trace_medium_utf16_compare = os.getenv('VOX_LIBJS_UTF16_COMPARE_DIAGNOSTICS') == '1'

__global medium_utf16_comparisons u64

// Keep diagnostic string formatting and its stack frame out of every
// property lookup, including builds with runtime diagnostics disabled.
@[noinline]
fn report_medium_utf16_compare() {
	n := stdatomic.add_u64(&medium_utf16_comparisons, 1)
	if n == 1 || n % 10000 == 0 { eprintln('VOX_UTF16_COMPARE medium=${n}') }
}

// UTF-16 strings retain a code-unit span. Builders use ordinary V arrays
// until the final length is known.
@[heap]
struct Utf16Storage {
	bytes []u8
	raw_ascii bool
	ascii bool
	append_capacity int
mut:
	append_count u64
}

pub struct Utf16String {
	// AK's unchecked ASCII constructor owns bytes independently of their
	// code-unit projection. Utf16View::to_utf8 returns these bytes verbatim.
	// Unchecked byte and IPC constructors preserve their projected form here.
	// Consecutive short concatenations can also share backing capacity.
	storage_ &Utf16Storage = unsafe { nil }
	units &u16 = unsafe { nil }
	count int
}

fn Utf16String.new() Utf16String {
	return Utf16String{}
}

fn Utf16String.from_slice(s []u16) Utf16String {
	if s.len == 0 { return Utf16String{} }
	units := alloc_utf16_units(s.len)
	unsafe { vmemcpy(units, s.data, s.len * int(sizeof(u16))) }
	return Utf16String{units: units, count: s.len}
}

// Exactly sized code-unit storage without a V array data header (32 B per
// small array). Strings only expose it through unmanaged as_slice() views.
@[inline]
fn alloc_utf16_units(count int) &u16 {
	return unsafe { &u16(malloc_noscan(count * int(sizeof(u16)))) }
}

// Retain owned units or an existing view whose backing storage outlives the
// string. The caller must finish growing the buffer before passing it here.
@[inline]
fn Utf16String.from_units(units []u16) Utf16String {
	if units.len == 0 { return Utf16String{} }
	return Utf16String{units: unsafe { &u16(units.data) }, count: units.len}
}

// AK/Utf16String's unvalidated code-unit construction/span at the embedding
// boundary. Preserve unpaired surrogates and give callers an owned slice.
pub fn utf16_string_from_code_units(units []u16) Utf16String {
	// AK/Utf16String::from_utf16 delegates long input to
	// Utf16StringData::from_utf16, which also compresses all-ASCII code units.
	text := Utf16String.from_slice(units)
	return Utf16String{...text, storage_: &Utf16Storage{ascii: text.has_ascii_storage()}}
}

pub fn (text Utf16String) code_units() []u16 {
	return text.as_slice().clone()
}

// AK/Utf16String{,Data}::from_ipc_stream retains the encoded storage form.
pub fn utf16_string_from_code_units_with_storage(units []u16, ascii bool) !Utf16String {
	if ascii {
		for unit in units {
			if unit >= 128 { return error('Stream contains invalid ASCII data') }
		}
	}
	return Utf16String{...Utf16String.from_slice(units), storage_: &Utf16Storage{ascii: ascii}}
}

pub fn (text Utf16String) has_ascii_storage() bool {
	if text.storage_ != unsafe { nil } {
		if text.storage_.raw_ascii {
			if _ := text.retained_ascii_bytes() { return true }
		} else if text.storage_.append_capacity == 0 { return text.storage_.ascii }
	}
	for unit in text.as_slice() { if unit >= 128 { return false } }
	return true
}

pub fn (text Utf16String) has_short_ascii_storage() bool {
	// AK/StringData.h::MAX_SHORT_STRING_BYTE_COUNT and Utf16String.h's
	// actual ASCII inline-storage predicate, including IPC storage metadata.
	// Test the length first: has_ascii_storage() scans every code unit.
	return text.len() <= max_short_primitive_string_units && text.has_ascii_storage()
}

@[inline]
fn (u Utf16String) len() int {
	return u.count
}

@[inline]
fn (u Utf16String) is_empty() bool {
	return u.count == 0
}

// Borrow a fixed-size view. code_units() returns a copy for embedding callers.
@[inline]
fn (u Utf16String) as_slice() []u16 {
	return array{
		data: unsafe { u.units }
		len: u.count
		cap: u.count
		element_size: int(sizeof(u16))
		flags: .nofree | .nogrow
	}
}

@[inline]
fn (text Utf16String) has_plain_code_units() bool {
	return text.storage_ == unsafe { nil } || text.storage_.append_capacity != 0
}

fn (u Utf16String) clone() Utf16String {
	mut storage := unsafe { &Utf16Storage(nil) }
	if !u.has_plain_code_units() {
		storage = &Utf16Storage{ascii: u.has_ascii_storage()}
		if bytes := u.retained_ascii_bytes() {
			storage = &Utf16Storage{bytes: bytes.clone(), raw_ascii: true, ascii: true}
		}
	}
	return Utf16String{...Utf16String.from_slice(u.as_slice()), storage_: storage}
}

// WTF-8 preserves even unpaired UTF-16 surrogates in internal map keys.
pub fn (u Utf16String) str() string {
	if bytes := u.retained_ascii_bytes() { return bytes.bytestr() }
	return encode_utf16(u.as_slice(), false)
}

fn (a Utf16String) == (b Utf16String) bool {
	if use_string_key_scans() {
		return a.count == b.count && utf16_spans_equal(a.units, b.units, a.count)
	}
	return a.as_slice() == b.as_slice()
}

fn (a Utf16String) < (b Utf16String) bool {
	left, right := a.as_slice(), b.as_slice()
	min_len := if left.len < right.len { left.len } else { right.len }
	for i in 0 .. min_len {
		if left[i] < right[i] {
			return true
		}
		if left[i] > right[i] {
			return false
		}
	}
	return left.len < right.len
}

fn utf16_equals(a []u16, b []u16) bool {
	if a.len != b.len {
		return false
	}
	if use_string_key_scans() {
		return unsafe { utf16_spans_equal(&u16(a.data), &u16(b.data), a.len) }
	}
	for i in 0 .. a.len {
		if a[i] != b[i] {
			return false
		}
	}
	return true
}

// Both spans have the same checked length. Their backing storage can be an
// unaligned bytecode view and the code units may include lone surrogates.
@[inline]
fn utf16_spans_equal(a &u16, b &u16, count int) bool {
	if count == 0 || voidptr(a) == voidptr(b) { return true }
	if count == 1 { return unsafe { C.memcmp(a, b, sizeof(u16)) } == 0 }
	if u64(count) <= 8 && short_utf16_compare {
		if count == 2 { return unsafe { C.memcmp(a, b, sizeof(u32)) } == 0 }
		if count == 3 {
			return unsafe { C.memcmp(a, b, sizeof(u32)) == 0 && C.memcmp(a + 2, b + 2, sizeof(u16)) == 0 }
		}
		// The head and tail may overlap. Each comparison stays within
		// the checked length, including on unaligned mapped views.
		return unsafe { C.memcmp(a, b, sizeof(u64)) == 0
			&& (count == 4 || C.memcmp(a + (count - 4), b + (count - 4), sizeof(u64)) == 0) }
	}
	// Nine through sixteen units fit in two potentially overlapping
	// 16-byte reads. Neither load crosses the end of the mapped span.
	// VOX_LIBJS_SHORT_UTF16_COMPARE=8 keeps the previous cutoff.
	if count >= 9 && count <= 16 && medium_utf16_compare {
		if trace_medium_utf16_compare { report_medium_utf16_compare() }
		return unsafe { C.memcmp(a, b, 16) == 0
			&& C.memcmp(a + (count - 8), b + (count - 8), 16) == 0 }
	}
	return unsafe { C.memcmp(a, b, uint(count) * sizeof(u16)) } == 0
}

// Compare decoded identifier units with a fixed ASCII spelling without
// allocating and decoding the same keyword for every token/scope entry.
@[inline]
fn utf16_equals_ascii(units []u16, spelling string) bool {
	if units.len != spelling.len { return false }
	if short_utf16_compare {
		data := unsafe { &u8(units.data) }
		for index in 0 .. units.len {
			mut unit := u16(0)
			byte := unsafe { spelling.str[index] }
			if byte > 0x7f { return false }
			unsafe { C.memcpy(&unit, data + index * int(sizeof(u16)), sizeof(u16)) }
			if unit != u16(byte) { return false }
		}
		return true
	}
	for index, byte in spelling {
		if byte > 0x7f || units[index] != u16(byte) { return false }
	}
	return true
}

// Source offsets remain UTF-16 code-unit offsets, including supplementary text.
// One pass into storage of the byte length (no UTF-8 sequence yields more code
// units than bytes): ASCII bytes directly and well-formed multi-byte sequences
// decoded in place. Any other byte sequence converts through runes(), which
// defines the result for malformed input.
pub fn utf16(s string) []u16 {
	mut units := []u16{len: s.len}
	count := decode_utf16_into(s, mut units)
	if count < 0 { return utf16_from_runes(s) }
	unsafe { units.len = count }
	return units
}

// The caller supplies one unit per input byte. Only the returned prefix
// is initialized. A negative result requests the malformed-input fallback.
@[direct_array_access]
fn decode_utf16_into(s string, mut units []u16) int {
	mut count := 0
	mut i := 0
	for i < s.len {
		// Test a group of bytes together and widen it without a branch per
		// byte. The word copy also handles unaligned string views.
		for i <= s.len - 8 {
			mut bytes := u64(0)
			unsafe { vmemcpy(&bytes, s.str + i, 8) }
			if bytes & 0x8080808080808080 != 0 { break }
			for lane in 0 .. 8 {
				units[count + lane] = u16(s[i + lane])
			}
			count += 8
			i += 8
		}
		// Decode a window before trying another group, so Unicode-heavy
		// text keeps the ordinary decoder loop. A sequence may cross the
		// window boundary as long as it fits in the remaining source.
		scalar_end := if s.len - i < 256 { s.len } else { i + 256 }
		for i < scalar_end {
			b := s[i]
			if b < 0x80 {
				units[count] = u16(b)
				count++
				i++
				continue
			}
			if b >= 0xc2 && b <= 0xdf && i + 1 < s.len && s[i + 1] & 0xc0 == 0x80 {
				units[count] = (u16(b & 0x1f) << 6) | u16(s[i + 1] & 0x3f)
				count++
				i += 2
				continue
			}
			if b >= 0xe0 && b <= 0xef && i + 2 < s.len && s[i + 1] & 0xc0 == 0x80 && s[i + 2] & 0xc0 == 0x80 {
				code_point := (u32(b & 0x0f) << 12) | (u32(s[i + 1] & 0x3f) << 6) | u32(s[i + 2] & 0x3f)
				if code_point >= 0x800 && (code_point < 0xd800 || code_point > 0xdfff) {
					units[count] = u16(code_point)
					count++
					i += 3
					continue
				}
			}
			if b >= 0xf0 && b <= 0xf4 && i + 3 < s.len && s[i + 1] & 0xc0 == 0x80 && s[i + 2] & 0xc0 == 0x80
				&& s[i + 3] & 0xc0 == 0x80 {
				code_point := (u32(b & 0x07) << 18) | (u32(s[i + 1] & 0x3f) << 12) | (u32(s[i + 2] & 0x3f) << 6) | u32(s[i + 3] & 0x3f)
				if code_point >= 0x10000 && code_point <= 0x10ffff {
					value := code_point - 0x10000
					units[count] = u16(0xD800 + (value >> 10))
					units[count + 1] = u16(0xDC00 + (value & 0x3FF))
					count += 2
					i += 4
					continue
				}
			}
			return -1
		}
	}
	return count
}

fn utf16_from_runes(s string) []u16 {
	mut result := []u16{cap: s.len}
	for character in s.runes() {
		code_point := u32(character)
		if code_point <= 0xFFFF {
			result << u16(code_point)
		} else {
			value := code_point - 0x10000
			result << u16(0xD800 + (value >> 10))
			result << u16(0xDC00 + (value & 0x3FF))
		}
	}
	return result
}

// ch converts an ASCII byte to a u16 code unit.
fn ch(c u8) u16 {
	return u16(c)
}

// Diagnostic text replaces unpaired surrogates, matching Rust from_utf16_lossy.
fn string_from_utf16_lossy(data []u16) string {
	return encode_utf16(data, true)
}

fn encode_utf16(data []u16, lossy bool) string {
	if !disable_utf16_ascii_prefix && data.len == 0 { return '' }
	if !disable_utf16_ascii_prefix && !disable_direct_ascii_string {
		if text := utf16_direct_ascii_string(data) { return text }
	}
	mut buf := []u8{len: data.len}
	mut index := if disable_utf16_ascii_prefix { 0 } else { utf16_copy_ascii_prefix(data, mut buf) }
	// Only the prefix is initialized output. The existing encoder appends the
	// remaining Unicode/WTF-8 bytes using the same capacity as before.
	buf.trim(index)
	for index < data.len {
		unit := data[index]
		mut code_point := u32(unit)
		if is_utf16_high_surrogate(unit) && index + 1 < data.len
			&& is_utf16_low_surrogate(data[index + 1]) {
			code_point = 0x10000 + (u32(unit - 0xD800) << 10) + u32(data[index + 1] - 0xDC00)
			index++
		} else if lossy && (is_utf16_high_surrogate(unit) || is_utf16_low_surrogate(unit)) {
			code_point = 0xFFFD
		}
		if code_point < 0x80 {
			buf << u8(code_point)
		} else if code_point < 0x800 {
			buf << u8(0xC0 | (code_point >> 6))
			buf << u8(0x80 | (code_point & 0x3F))
		} else if code_point < 0x10000 {
			buf << u8(0xE0 | (code_point >> 12))
			buf << u8(0x80 | ((code_point >> 6) & 0x3F))
			buf << u8(0x80 | (code_point & 0x3F))
		} else {
			buf << u8(0xF0 | (code_point >> 18))
			buf << u8(0x80 | ((code_point >> 12) & 0x3F))
			buf << u8(0x80 | ((code_point >> 6) & 0x3F))
			buf << u8(0x80 | (code_point & 0x3F))
		}
		index++
	}
	return buf.bytestr()
}

__global direct_utf16_decodes u64

@[noinline]
fn report_direct_utf16_storage() {
	n := stdatomic.add_u64(&direct_utf16_decodes, 1)
	if n == 1 || n % 10000 == 0 { eprintln('VOX_UTF16_STORAGE direct=${n}') }
}
