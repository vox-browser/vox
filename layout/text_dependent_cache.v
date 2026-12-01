module layout

import css
import dom
import platform

struct TextForRenderingCacheKey {
	text_transform       css.TextTransform
	white_space_collapse css.WhiteSpaceCollapse
	language             string
	is_password_input    bool
	source_range_start   int
	source_range_length  ?int
}

fn (node &TextNode) text_for_rendering_cache_key() TextForRenderingCacheKey {
	style := node.Node.computed_values()
	transform := style.text_transform()
	mut language := ''
	mut password := false
	if source := node.dom_node() {
		password = source.is_text() && unsafe { &dom.Text(source) }.is_password_input()
		if transform in [.uppercase, .lowercase, .capitalize] {
			if parent := source.parent_or_shadow_host_element() {
				language = parent.lang() or { '' }
			}
		}
	}
	return TextForRenderingCacheKey{
		text_transform:       transform
		white_space_collapse: style.white_space_collapse()
		language:             language
		is_password_input:    password
		source_range_start:   node.source_range_start_
		source_range_length:  node.source_range_length_
	}
}

// Text, source-offset mappings, segmenters and chunks all depend on these
// inputs. A retained layout node can inherit new values without being rebuilt.
// CharacterData and generated-text mutations keep their explicit invalidation.
fn (node &TextNode) ensure_text_dependent_cache() {
	key := node.text_for_rendering_cache_key()
	if node.text_for_rendering_valid_ {
		if previous := node.text_for_rendering_cache_key_ {
			if previous == key { return }
		}
	}
	mut mutable_node := unsafe { &TextNode(node) }
	mutable_node.invalidate_text_for_rendering()
	persistent := platform.enter_persistent_if(platform.transient_arena_entered())
	defer { platform.leave_persistent(persistent) }
	mutable_node.text_for_rendering_cache_key_ = TextForRenderingCacheKey{
		...key
		language: key.language.clone()
	}
	mutable_node.compute_text_for_rendering()
}
