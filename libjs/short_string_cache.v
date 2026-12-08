module libjs

import os
import platform

const short_utf8_capacity = 128
const short_utf8_slot_count = 2 * short_utf8_capacity
const short_utf8_max_length = 64
const use_short_utf8_slots = os.getenv('VOX_LIBJS_SHORT_UTF8_SLOT_CACHE') != '0'

struct ShortUtf8Entry {
mut:
	value &PrimitiveString = unsafe { nil }
	hash  u64
	len   u8
	bytes [short_utf8_max_length]u8
}

@[heap]
struct ShortUtf8Cache {
mut:
	entries [short_utf8_capacity]ShortUtf8Entry
	// One-based indices into entries. At most half the slots are occupied.
	slots   [short_utf8_slot_count]u8
	count   int
	recent  &ShortUtf8Entry = unsafe { nil }
}

$if test {
	__global short_string_cache_disabled bool
	__global short_string_cache_diagnostic bool
	__global short_string_cache_hits u64
	pub fn set_short_string_cache_for_testing(enabled bool) { short_string_cache_disabled = !enabled }
	pub fn diagnose_short_string_cache_for_testing(enabled bool) u64 {
		previous := short_string_cache_hits
		short_string_cache_hits = 0
		short_string_cache_diagnostic = enabled
		return previous
	}
}

fn (mut vm VM) create_cached_utf8_string(text string) &PrimitiveString {
	$if test { if short_string_cache_disabled { return vm.decode_primitive_string(text) } }
	if text.len == 0 { return vm.empty_string() }
	if text.len == 1 && text[0] < 128 { return vm.single_ascii_character_string(text[0]) }
	if text.len > short_utf8_max_length { return vm.decode_primitive_string(text) }
	if use_short_utf8_slots {
		cache := vm.short_utf8_cache
		if cache.recent != unsafe { nil } && cache.recent.matches(text) {
			vm.record_short_utf8_hit()
			return cache.recent.value
		}
		return vm.create_indexed_utf8_string(text)
	}
	if cached := vm.short_utf8_strings[text] {
		$if test { if short_string_cache_diagnostic { short_string_cache_hits++ } }
		return cached
	}
	created := vm.decode_primitive_string(text)
	// A bounded content cache avoids UTF-16 conversion on hits. UTF-8 keys
	// and PrimitiveString values own their storage independently of callers.
	if vm.short_utf8_strings.len >= short_utf8_capacity { vm.short_utf8_strings.clear() }
	vm.short_utf8_strings[text.clone()] = created
	return created
}

// Cover the entire key with overlapping word loads up to three words.
@[inline]
@[ignore_overflow]
fn short_utf8_hash(text string) u64 {
	if text.len > 24 {
		return code_cache_checksum(text.str, u64(text.len))
	}
	mut first := u64(0)
	mut middle := u64(0)
	mut last := u64(0)
	unsafe {
		if text.len > 8 {
			C.memcpy(&first, text.str, 8)
			C.memcpy(&last, text.str + text.len - 8, 8)
			if text.len > 16 { C.memcpy(&middle, text.str + 8, 8) }
		} else if text.len >= 4 {
			C.memcpy(&first, text.str, 4)
			C.memcpy(&last, text.str + text.len - 4, 4)
		} else {
			first = u64(text.str[0]) | (u64(text.str[text.len - 1]) << 16)
			last = u64(text.str[text.len / 2])
		}
	}
	mixed := (first ^ (middle * u64(0xe7037ed1a0b428db)) ^ (last * u64(0xa0761d6478bd642f))
		^ u64(text.len)) * u64(0x9e3779b97f4a7c15)
	return mixed ^ (mixed >> 32)
}

// The byte match applies equally to malformed UTF-8 and embedded NUL.
@[inline]
fn (entry &ShortUtf8Entry) matches(text string) bool {
	return int(entry.len) == text.len
		&& unsafe { C.memcmp(&entry.bytes[0], text.str, uint(text.len)) == 0 }
}

@[inline]
fn (mut vm VM) record_short_utf8_hit() {
	$if test { if short_string_cache_diagnostic { short_string_cache_hits++ } }
	if mut tier := vm.native_tier {
		if tier.diagnostics { tier.activity.short_utf8_slot_hits++ }
	}
}

@[direct_array_access]
fn (mut vm VM) create_indexed_utf8_string(text string) &PrimitiveString {
	hash := short_utf8_hash(text)
	mut cache := vm.short_utf8_cache
	mask := short_utf8_slot_count - 1
	mut slot := int(hash & u64(mask))
	for cache.slots[slot] != 0 {
		entry := unsafe { &cache.entries[cache.slots[slot] - 1] }
		if entry.hash == hash && entry.matches(text) {
			cache.recent = entry
			vm.record_short_utf8_hit()
			return entry.value
		}
		slot = (slot + 1) & mask
	}
	if cache.count == short_utf8_capacity {
		// Drop the old values before decoding can collect. Keep the table
		// allocation and use it for the next generation of keys.
		unsafe {
			C.memset(&cache.slots[0], 0, sizeof(cache.slots))
			C.memset(&cache.entries[0], 0, sizeof(cache.entries))
		}
		cache.recent = unsafe { nil }
		cache.count = 0
		slot = int(hash & u64(mask))
	}
	// The table owns the UTF-8 key inline, so a miss allocates only the value.
	mut retained := platform.enter_retained_allocations()
	created := vm.decode_primitive_string(text)
	retained.finish()
	mut entry := unsafe { &cache.entries[cache.count] }
	unsafe { C.memcpy(&entry.bytes[0], text.str, uint(text.len)) }
	entry.len = u8(text.len)
	entry.value = created
	entry.hash = hash
	cache.recent = entry
	cache.count++
	cache.slots[slot] = u8(cache.count)
	if mut tier := vm.native_tier {
		if tier.diagnostics { tier.activity.short_utf8_slot_misses++ }
	}
	return created
}

fn (mut vm VM) decode_primitive_string(text string) &PrimitiveString {
	if text.len <= 64 && text.is_ascii() {
		// Widen ASCII text directly into the string's own storage.
		units := alloc_utf16_units(text.len)
		for index in 0 .. text.len { unsafe { units[index] = u16(text[index]) } }
		return vm.adopt_string(Utf16String{units: units, count: text.len})
	}
	decoded := utf16_string(text)
	if decoded.len() <= 1 || decoded.has_short_ascii_storage() {
		return vm.create_string(decoded)
	}
	$if !prealloc {
		// In a collecting build, let the larger UTF-8-sized buffer go when
		// decoding produced fewer code units than input bytes.
		if decoded.len() != text.len { return vm.create_string(decoded) }
	}
	return &PrimitiveString{utf16: decoded}
}
