module css

import dom

// Keep identical names in different selector components in separate buckets.
// These salts must be shared by both the selector and element hash producers.
fn ancestor_filter_hash_for_tag_name(hash u32) u32 {
	return hash * u32(13)
}

fn ancestor_filter_hash_for_id(hash u32) u32 {
	return hash * u32(17)
}

fn ancestor_filter_hash_for_class(hash u32) u32 {
	return hash * u32(19)
}

fn ancestor_filter_hash_for_attribute(hash u32) u32 {
	return hash * u32(23)
}

fn selector_ascii_lowercase_hash(value string) u32 {
	mut hash := u32(2166136261)
	for byte in value {
		lower := if byte >= `A` && byte <= `Z` { byte + u8(32) } else { byte }
		hash = (hash ^ u32(lower)) * u32(16777619)
	}
	return hash
}

// Visit hashes synchronously. Class spans are borrowed only while hashing;
// neither an intermediate token vector nor folded strings escape this call.
fn (mut filter CountingBloomFilter) update_element_hashes(element &dom.Element, adding bool) {
	filter.update_element_hashes_with_classes(element, element.get_attribute('class') or { '' }, adding)
}

fn (mut filter CountingBloomFilter) update_element_hashes_with_classes(element &dom.Element,
	classes string, adding bool) {
	filter.update_element_hash(ancestor_filter_hash_for_tag_name(selector_ascii_lowercase_hash(element.local_name())), adding)
	quirks := element.document() != unsafe { nil } && element.document().in_quirks_mode()
	if id := element.id() {
		hash := if quirks { selector_ascii_lowercase_hash(id) } else { selector_string_hash(id) }
		filter.update_element_hash(ancestor_filter_hash_for_id(hash), adding)
	}
	if classes.len != 0 {
		filter.update_ancestor_class_hashes(element, classes, quirks, adding)
	}
	if attributes := element.attribute_list() {
		for index in 0 .. attributes.length() {
			if attribute := attributes.item(index) {
				filter.update_element_hash(ancestor_filter_hash_for_attribute(selector_ascii_lowercase_hash(attribute.name())), adding)
			}
		}
	}
}
