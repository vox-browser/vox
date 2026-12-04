module libjs

import os

const direct_virtual_length_reads = os.getenv('VOX_LIBJS_DIRECT_VIRTUAL_LENGTH_READS') != '0'
const builtin_length_spelling = utf16_string('length')

@[inline]
fn matches_builtin_length(text &Utf16String) bool {
	return text.count == 6 && utf16_spans_equal(text.units, builtin_length_spelling.units, 6)
}

// Reuse the immutable spelling, while every Get/Set still goes through the
// ordinary or exotic object operation. Array length comparisons need no key
// allocation, including when the requested property is an index or a symbol.
pub struct BuiltinKeyActivity {
pub:
	cached         u64
	ascii_compares u64
	legacy         u64
}

$if test {
	__global builtin_key_cache_disabled_for_test bool
	__global builtin_key_diagnostic_for_test bool
	__global builtin_keys_cached_for_test u64
	__global builtin_keys_compared_for_test u64
	__global builtin_keys_legacy_for_test u64
	pub fn set_builtin_key_cache_for_testing(enabled bool) {
		builtin_key_cache_disabled_for_test = !enabled
	}
	pub fn diagnose_builtin_keys_for_testing(enabled bool) BuiltinKeyActivity {
		previous := BuiltinKeyActivity{builtin_keys_cached_for_test, builtin_keys_compared_for_test, builtin_keys_legacy_for_test}
		builtin_keys_cached_for_test = 0
		builtin_keys_compared_for_test = 0
		builtin_keys_legacy_for_test = 0
		builtin_key_diagnostic_for_test = enabled
		return previous
	}
}

fn (key PropertyName) is_length_property() bool {
	$if test {
		if builtin_key_cache_disabled_for_test {
			if builtin_key_diagnostic_for_test { builtin_keys_legacy_for_test++ }
			return key.equals(PropertyName.from_str('length'))
		}
		if builtin_key_diagnostic_for_test { builtin_keys_compared_for_test++ }
	}
	if !key.is_string() || key.string_value == unsafe { nil } { return false }
	if direct_virtual_length_reads { return matches_builtin_length(key.string_value) }
	return utf16_equals_ascii(key.string_value.as_slice(), 'length')
}

fn (vm &VM) length_key() PropertyName {
	$if test {
		if builtin_key_cache_disabled_for_test {
			if builtin_key_diagnostic_for_test { builtin_keys_legacy_for_test++ }
			return PropertyName.from_str('length')
		}
		if builtin_key_diagnostic_for_test { builtin_keys_cached_for_test++ }
	}
	return vm.length_property_key
}
