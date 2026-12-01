module url

import vunicode
import encoding.punycode
import encoding.utf8

// https://url.spec.whatwg.org/#concept-domain-to-ascii
pub fn domain_to_ascii(domain string, be_strict bool) ?string {
	if be_strict {
		return idna_to_ascii(domain, true)
	}
	// Non-strict ASCII input is lowercased even when an xn-- label would fail
	// Unicode ToASCII. That failure is only a validation diagnostic, not a URL
	// parsing failure. Non-ASCII input still requires successful IDNA processing.
	ascii_domain := if domain.is_ascii() {
		domain.to_lower()
	} else {
		idna_to_ascii(domain, false)?
	}
	if ascii_domain == '' { return none }
	for character in ascii_domain {
		if is_forbidden_domain_code_point(u32(character)) { return none }
	}
	return ascii_domain
}

fn idna_to_ascii(domain string, strict bool) ?string {
	if !utf8.validate_str(domain) { return none }
	mapped := vunicode.idna_map(domain.runes().map(u32(it)), strict)?
	text := mapped.map(rune(it)).string()
	labels := text.split('.')
	mut decoded := [][]u32{cap: labels.len}
	mut bidi := false
	for label in labels {
		mut points := label.runes().map(u32(it))
		if label.starts_with('xn--') {
			unicode_label := punycode.decode(label[4..]) or { return none }
			points = unicode_label.runes().map(u32(it))
			if points.len == 0 || points.all(it < 128) { return none }
			encoded := punycode.encode(unicode_label) or { return none }
			if encoded != label[4..] { return none }
		}
		if points.any(vunicode.bidi_class(it) in [u32(1), 13, 5]) { bidi = true }
		decoded << points
	}
	mut result := []string{cap: labels.len}
	for i, points in decoded {
		// An optional root dot is excluded from label length validation.
		if !strict && i == labels.len - 1 && points.len == 0 && i > 0 {
			result << ''
			continue
		}
		if !vunicode.idna_valid_label(points, strict, bidi) { return none }
		label := points.map(rune(it)).string()
		ascii_label := if points.all(it < 128) {
			label
		} else {
			encoded := punycode.encode(label) or { return none }
			'xn--' + encoded
		}
		if strict && (ascii_label.len == 0 || ascii_label.len > 63) { return none }
		result << ascii_label
	}
	ascii_domain := result.join('.')
	if ascii_domain == '' { return none }
	length := ascii_domain.len - if ascii_domain.ends_with('.') { 1 } else { 0 }
	if strict && length > 253 { return none }
	return ascii_domain
}
