module css

import dom
import os

const disable_sheet_tag_list = os.getenv('VOX_DISABLE_SHEET_TAG_LIST') == '1'

// CSS resets can list dozens of tags. Index them once per change instead
// of comparing each clean element against the entire selector list.
fn sheet_tag_list(set &InvalidationSet) ?map[string]bool {
	if disable_sheet_tag_list || set.property_count() < 8 || set.first_property_.type_ != .tag_name
		|| set.needs_invalidate_self_ || set.needs_invalidate_whole_subtree_ {
		return none
	}
	mut tags := map[string]bool{}
	tags[set.first_property_.name()] = true
	if additional := set.additional_properties_ {
		for _, property in additional {
			if property.type_ != .tag_name {
				return none
			}
			tags[property.name()] = true
		}
	}
	return tags
}

fn invalidate_sheet_tag_list(root &dom.Node, set &InvalidationSet) bool {
	tags := sheet_tag_list(set) or { return false }
	if style_sheet_change_diagnostics {
		eprintln('VOX_STYLE_SHEET_CHANGE action=index-tags tags=${tags.len}')
	}
	invalidate_sheet_tag_subtree(root, tags)
	return true
}

fn invalidate_sheet_tag_subtree(node &dom.Node, tags map[string]bool) {
	if element := node.as_element() {
		if !element.needs_style_update() && element.local_name() in tags {
			mark_style_sheet_invalidation_element(element)
		}
	}
	for child in node.children {
		invalidate_sheet_tag_subtree(child, tags)
	}
}
