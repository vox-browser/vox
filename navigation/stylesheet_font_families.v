module main

const max_warmed_stylesheet_font_families = 12

// Family names of a stylesheet's font-family and font declarations, in source
// order and without duplicates, for warming the platform's font lookups.
// Generic names use the spelling style passes to system font matching. Values
// this scan misreads only warm another family.
fn stylesheet_font_families(css string, mut families []string) {
	mut start := 0
	for index in 0 .. css.len + 1 {
		if index < css.len && css[index] !in [`;`, `{`, `}`] { continue }
		declaration := css[start..index]
		start = index + 1
		colon := declaration.index_u8(`:`)
		if colon < 0 { continue }
		property := declaration[..colon].trim_space().to_lower()
		if property != 'font-family' && property != 'font' { continue }
		mut value := declaration[colon + 1..].all_before('!').trim_space()
		for position, part in value.split(',') {
			mut name := part.trim_space()
			if property == 'font' && position == 0 {
				// The shorthand's style, size and line height precede the first family.
				name = if name.ends_with('"') || name.ends_with("'") {
					quote := name[name.len - 1]
					name[..name.len - 1].all_after_last(quote.ascii_str())
				} else {
					name.fields().last()
				}
			}
			name = name.trim('"\'').trim_space()
			lower := name.to_lower()
			if name == '' || lower in ['inherit', 'initial', 'unset', 'revert', 'revert-layer']
				|| lower.contains('(') { continue }
			if lower in ['sans-serif', 'ui-serif', 'ui-sans-serif', 'ui-monospace', 'ui-rounded', 'system-ui'] {
				name = lower.replace('-', '')
			}
			if name !in families { families << name }
			if families.len >= max_warmed_stylesheet_font_families { return }
		}
	}
}
