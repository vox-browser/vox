module css

import os
import platform

const disable_stylesheet_media_query_reuse = os.getenv('VOX_DISABLE_STYLESHEET_MEDIA_QUERY_REUSE') != ''
const max_stylesheet_media_query_memo_entries = 128
const max_stylesheet_media_query_memo_text = 1024

fn (mut parser RuleSelectorParser) media_list_for_rule(prelude []ComponentValue) &MediaList {
	// Transient whole-sheet conversion publishes all of its rules to one owner.
	// CSSOM and other single-rule parsers keep the ordinary path.
	if disable_stylesheet_media_query_reuse || !parser.component_input_transient {
		// A fresh list has no existing match state or owner to invalidate.
		// Publishing the rule through CSSOM advances the structural generation.
		text := parser_component_values_to_string(prelude)
		if text.trim_space() == '' { return MediaList.create_empty() }
		return MediaList.create(media_query_entries_from_queries(parse_css_media_query_list_value_logic(text)))
	}

	scratch := platform.begin_thread_scratch('stylesheet media query text')
	text := parser_component_values_to_string(prelude)
	empty := text.trim_space() == ''
	scratch.leave()
	defer { scratch.finish() }
	return parser.media_list_for_rule_text(text, empty, true)
}

// `text` is a rule's serialized prelude. A transient text is copied before
// the memo or the parsed queries keep it.
fn (mut parser RuleSelectorParser) media_list_for_rule_text(text string, empty bool, transient bool) &MediaList {
	// Each rule still invalidates the sheet's media evaluation candidates.
	invalidate_media_evaluation_candidates()
	if empty { return MediaList.create_empty() }
	if entries := parser.media_rule_query_memo[text] {
		parser.reused_media_rule_queries++
		return MediaList.create(entries.clone())
	}

	owned_text := if transient { text.clone() } else { text }
	entries := media_query_entries_from_queries(parse_css_media_query_list_value_logic(owned_text))
	if parser.media_rule_query_memo.len < max_stylesheet_media_query_memo_entries
		&& text.len <= max_stylesheet_media_query_memo_text {
		// The parsed condition graph is read-only through MediaList. Entries
		// carry each rule's match result and can be mutated through CSSOM.
		parser.media_rule_query_memo[owned_text] = entries
		return MediaList.create(entries.clone())
	}
	return MediaList.create(entries)
}
