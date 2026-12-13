module libjsdom

import dom
import libjs
import os
import platform

// Scripts such as Vite's preload helper compare `link.href` of every link in
// the document on each call. Keep the JavaScript string each element's href
// last produced while its attribute, document, and base URL are unchanged,
// instead of resolving and widening the same URL again on every read.
// VOX_ELEMENT_HREF_STRINGS=0 disables the cache.
const element_href_strings_enabled = os.getenv('VOX_ELEMENT_HREF_STRINGS') != '0'
// The strings live as long as the host; stop adding once they hold this much.
const element_href_strings_byte_limit = 512 * 1024

struct ElementHrefString {
	document &dom.Document
	input    string
	base     string
	encoding string
	value    &libjs.PrimitiveString
}

$if test {
	__global element_href_strings_disabled_for_test bool
	__global element_href_string_hits_for_test u64
}

fn (mut host Host) element_href_value(mut vm libjs.VM, element &dom.Element, input string) libjs.Value {
	mut document := element.as_node().document()
	base := document.base_url()
	encoding := document.encoding_or_default()
	mut enabled := element_href_strings_enabled
	$if test { if element_href_strings_disabled_for_test { enabled = false } }
	// An entry exists only for inputs whose resolution was stable, and stays
	// usable while the attribute, document, base URL and encoding match.
	if enabled {
		if entry := host.element_href_strings[voidptr(element)] {
			if voidptr(entry.document) == voidptr(document) && entry.input == input && entry.base == base.value
				&& entry.encoding == encoding {
				$if test { element_href_string_hits_for_test++ }
				return libjs.Value.from_string(entry.value)
			}
		}
	}
	stable := enabled && dom.href_resolution_is_stable(input, base.value, encoding)
	value := document.encoding_parse_and_serialize_href(input) or { document.url.serialize() }
	bytes := input.len + base.value.len + 2 * value.len + 96
	if !stable || host.element_href_string_bytes + bytes > element_href_strings_byte_limit {
		return libjs.Value.from_string(vm.create_string_from_str(value))
	}
	// The entry and its string outlive the current task, like node wrappers.
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	created := vm.create_string(libjs.utf16_string(value))
	host.element_href_strings[voidptr(element)] = ElementHrefString{document, input.clone(), base.value.clone(),
		encoding.clone(), created}
	host.element_href_string_bytes += bytes
	return libjs.Value.from_string(created)
}
