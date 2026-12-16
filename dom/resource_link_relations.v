module dom

import os

const split_resource_relations = os.getenv('VOX_SPLIT_RESOURCE_RELATIONS') == '1'
const trace_resource_relations = os.getenv('VOX_TRACE_RESOURCE_RELATIONS') == '1'

// Only the membership of these tokens matters for resource discovery.
// Keep the full reflected rel list and its ordering separate.
pub struct ResourceLinkRelations {
pub mut:
	stylesheet    bool
	alternate     bool
	preload       bool
	modulepreload bool
	icon          bool
}

pub fn resource_link_relations(value string) ResourceLinkRelations {
	// Preserve Unicode case folding for non-ASCII attribute values.
	if split_resource_relations || !value.is_pure_ascii() {
		tokens := value.to_lower().fields()
		return ResourceLinkRelations{
			stylesheet: 'stylesheet' in tokens
			alternate: 'alternate' in tokens
			preload: 'preload' in tokens
			modulepreload: 'modulepreload' in tokens
			icon: 'icon' in tokens
		}
	}
	if trace_resource_relations { eprintln('Vox resource relation scan') }
	mut result := ResourceLinkRelations{}
	mut start := 0
	// Match the delimiters used by string.fields() in the existing loaders.
	for start < value.len {
		mut end := start
		for end < value.len && value[end] !in [` `, `\t`, `\n`] { end++ }
		// The borrowed token never outlives this comparison.
		match to_ascii_lowercase(value.substr_unsafe(start, end)) {
			'stylesheet' { result.stylesheet = true }
			'alternate' { result.alternate = true }
			'preload' { result.preload = true }
			'modulepreload' { result.modulepreload = true }
			'icon' { result.icon = true }
			else {}
		}
		start = end + 1
	}
	return result
}
