module css

import dom
import os

const disable_sheet_class_index = os.getenv('VOX_DISABLE_SHEET_CLASS_INDEX') == '1'

// CSS-in-JS libraries can insert hundreds of class rules before the next
// cascade. Index light-tree class membership once per burst, dropping the
// index when the rule cache is rebuilt. Isolated edits keep the tree walk.
@[heap]
struct SheetClassIndex {
	elements u64
	tokens   u64
mut:
	queries int
	by_name map[string][]&dom.Element
}

fn (mut index SheetClassIndex) collect(node &dom.Node) {
	if element := node.as_element() {
		for name in element.classes {
			mut members := index.by_name[name] or { []&dom.Element{} }
			members << element
			index.by_name[name] = members
		}
	}
	for child in node.children {
		index.collect(child)
	}
}

fn invalidate_sheet_class_candidates(root &dom.Node, set InvalidationSet) bool {
	if disable_sheet_class_index || !set.has_first_property_ || set.additional_properties_ != none
		|| set.first_property_.type_ != .class || set.needs_invalidate_whole_subtree()
		|| set.needs_invalidate_self_ { return false }
	document := root.document()
	mut scope := css_style_scope_for_document(document)
	elements := document.light_dom_element_version()
	tokens := document.light_dom_id_class_attribute_version()
	if mut index := scope.sheet_class_index_ {
		if index.elements == elements && index.tokens == tokens {
			index.queries++
			if index.queries < 4 { return false }
			if index.queries == 4 {
				index.collect(root)
				if style_sheet_change_diagnostics {
					eprintln('VOX_STYLE_SHEET_CHANGE action=index-classes classes=${index.by_name.len}')
				}
			}
			name := set.first_property_.value
			candidates := index.by_name[name] or { return true }
			for element in candidates {
				if !element.needs_style_update() {
					mark_style_sheet_invalidation_element(element)
				}
			}
			return true
		}
	}
	scope.sheet_class_index_ = &SheetClassIndex{
		elements: elements
		tokens: tokens
		queries: 1
	}
	return false
}
