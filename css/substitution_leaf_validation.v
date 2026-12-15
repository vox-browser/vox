@[has_globals]
module css

import os

const disable_direct_var_lookup = os.getenv('VOX_DISABLE_DIRECT_VAR_LOOKUP') != ''
const disable_leaf_substitution_skip = os.getenv('VOX_DISABLE_LEAF_SUBSTITUTION_SKIP') != ''
const leaf_substitution_diagnostics = os.getenv('VOX_LEAF_SUBSTITUTION_DIAGNOSTICS') != ''

__global leaf_substitution_skip_reported bool

fn report_leaf_substitution_skip() {
	if leaf_substitution_diagnostics && !leaf_substitution_skip_reported {
		leaf_substitution_skip_reported = true
		eprintln('Vox substitution validation: leaf tokens need no argument workspace')
	}
}

const separate_substitution_scans = os.getenv('VOX_SEPARATE_SUBSTITUTION_SCANS') == '1'

enum ReplacementKind {
	invalid
	flat
	nested
}

// Validate the entire replacement before expanding any child. An invalid
// sibling must suppress the whole replacement, including earlier functions.
fn substitution_replacement_kind(values []ComponentValue) ReplacementKind {
	if separate_substitution_scans {
		if contains_guaranteed_invalid_value(values) { return .invalid }
		return if substitution_values_have_nested_values(values) { .nested } else { .flat }
	}
	mut kind := ReplacementKind.flat
	for value in values {
		if value.value is &Token || value.value is RawComponentValue { continue }
		if value.contains_guaranteed_invalid_value() { return .invalid }
		kind = .nested
	}
	if leaf_substitution_diagnostics { eprintln('Vox substitution: classified replacement ${kind}') }
	return kind
}
