module libjs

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
	if text.len > 64 { return vm.decode_primitive_string(text) }
	if cached := vm.short_utf8_strings[text] {
		$if test { if short_string_cache_diagnostic { short_string_cache_hits++ } }
		return cached
	}
	created := vm.decode_primitive_string(text)
	// A bounded content cache avoids UTF-16 conversion on hits. UTF-8 keys
	// and PrimitiveString values own their storage independently of callers.
	if vm.short_utf8_strings.len >= 128 { vm.short_utf8_strings.clear() }
	vm.short_utf8_strings[text.clone()] = created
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
