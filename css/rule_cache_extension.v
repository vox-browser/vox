@[has_globals]
module css

import dom
import os
import platform

// Adding a style sheet used to rebuild every rule cache of the document: each
// selector of every author, user and user-agent sheet was indexed and its
// invalidation sets built again. Pages that add sheets after the first style
// pass (GitHub inserts two more among about 7,000 rules) paid that each time.
//
// Every structure the build fills is additive: rule buckets, the pseudo-subject
// index, disjunctive subject masks, invalidation plans and selector insights.
// Matching sorts its candidates by specificity, scope proximity, sheet index
// and rule index, so the position of a rule in a bucket does not matter, only
// the order of the sheet indexes. Complete builds number the author sheets
// with a stride; sheets inserted between kept ones take indexes in the gap.
// Keyframes and function definitions instead depend on processing order, so
// an inserted sheet defining a name that a later kept sheet also defines keeps
// the complete build. (YouTube's player sheet has keyframes of its own.) The adding invalidation still clears the scope's caches,
// so readers that consult them without building see none in between, and
// keeps the published cache aside. The next build extends it when the kept
// author sheets are all still present in the same order and no other
// invalidation happened since; otherwise it builds everything again.
const disable_rule_cache_extension = os.getenv('VOX_DISABLE_RULE_CACHE_EXTENSION') != ''
const rule_cache_extension_diagnostics = os.getenv('VOX_RULE_CACHE_EXTENSION_DIAGNOSTICS') != ''
// Same-binary control: refuse an inserted sheet with keyframes or functions
// before any kept sheet with rules, whatever names they define.
const retain_order_dependent_extension_refusal = os.getenv('VOX_RETAIN_ORDER_DEPENDENT_EXTENSION_REFUSAL') != ''

__global rule_cache_extensions u64

// The sheet index distance between consecutive sheets of a complete build.
// Each insertion between two kept sheets halves their gap at most, so a gap
// takes 20 insertions. YouTube inserts about 15 sheets at one place in its
// head; the former 4096 ran out on every load and rebuilt every rule cache.
// VOX_RULE_CACHE_SHEET_INDEX_STRIDE overrides it (the former value is 4096).
const rule_cache_sheet_index_stride = rule_cache_configured_index_stride()

fn rule_cache_configured_index_stride() uint {
	value := os.getenv('VOX_RULE_CACHE_SHEET_INDEX_STRIDE').u32()
	return if value > 0 { value } else { uint(1) << 20 }
}

// The stride for `count` sheets, smaller when the indexes would overflow.
fn rule_cache_index_stride(count int) uint {
	limit := u64(max_u32) / u64(count + 2)
	return uint(if u64(rule_cache_sheet_index_stride) < limit { u64(rule_cache_sheet_index_stride) } else if limit > 0 { limit } else { u64(1) })
}

@[heap]
struct ExtendableRuleCache {
	cache         &StyleCache = unsafe { nil }
	author_sheets []&CSSStyleSheet
	sheet_indexes []uint
	font_policy   dom.FontRenderingPolicy
	quirks        bool
	duplicate_groups map[string]&DuplicateSheetGroup
}

fn rule_cache_sheet_is_empty(sheet &CSSStyleSheet) bool {
	return sheet.rules.length() == 0
}

// Starts at one stride, leaving room before the first sheet as well.
fn rule_cache_strided_indexes(count int) []uint {
	stride := rule_cache_index_stride(count)
	return []uint{len: count, init: uint(index + 1) * stride}
}

// Rule caches extended with appended sheets in this process (tests and diagnostics).
pub fn rule_cache_extension_count() u64 {
	return rule_cache_extensions
}

fn invalidate_css_style_scope_for_appended_sheet(node &dom.Node) {
	mut scope := css_style_scope_for_node(node)
	scope.invalidate_rule_cache_for_appended_sheet()
}

// A sheet was inserted into the scope's sheet list. Invalidates like
// invalidate_rule_cache(), keeping the document's built cache for extension.
pub fn (mut scope StyleScope) invalidate_rule_cache_for_appended_sheet() {
	mut extendable := scope.extendable_rule_cache_
	if !disable_rule_cache_extension && extendable == unsafe { nil } {
		if cache := scope.rule_cache {
			if node := scope.node {
				if node.as_shadow_root() == none && scope.adopted_user_agent_only_shadow_cache_ == unsafe { nil } {
					if document := scope.document() {
						extendable = &ExtendableRuleCache{
							cache:         cache
							author_sheets: scope.rule_cache_author_sheets_
							sheet_indexes: scope.rule_cache_author_sheet_indexes_
							font_policy:   scope.rule_cache_font_policy_
							quirks:        document.in_quirks_mode()
							duplicate_groups: scope.rule_cache_duplicate_groups_
						}
					}
				}
			}
		}
	}
	scope.invalidate_rule_cache()
	scope.extendable_rule_cache_ = extendable
}

// What an added sheet contains that the extension must handle. Imported
// sheets load and change on their own schedule; they keep the complete build.
// A scope with a combined index can extend it with new layered rules.
// The first layer in an unlayered scope needs to index its existing rules too.
struct RuleCacheSheetContents {
mut:
	imports              bool
	order_dependent_defs bool
	layer_blocks         bool
	// Keyframes ('k' + name) and function ('f' + name) definitions, in or out
	// of conditional rules.
	definition_names map[string]bool
}

fn rule_cache_scan_rules(rules &CSSRuleList, mut contents RuleCacheSheetContents) {
	for rule in rules.rules {
		if rule.type_ == .import_rule { contents.imports = true }
		if rule.type_ == .keyframes {
			contents.order_dependent_defs = true
			contents.definition_names['k' + rule.keyframes_name()] = true
		}
		if rule.type_ == .function_rule {
			contents.order_dependent_defs = true
			contents.definition_names['f' + rule.kind_data().function_name] = true
		}
		if rule.type_ == .layer_block { contents.layer_blocks = true }
		if children := rule.rules {
			rule_cache_scan_rules(children, mut contents)
		}
	}
}

// The current author sheets with their indexes, and the added ones.
struct RuleCacheExtensionSheets {
	all           []&CSSStyleSheet
	indexes       []uint
	added         []&CSSStyleSheet
	added_indexes []uint
}

fn (scope &StyleScope) extension_sheets(saved &ExtendableRuleCache) !RuleCacheExtensionSheets {
	document := scope.document() or { return error('no document') }
	if saved.font_policy != document.font_rendering_policy() || saved.quirks != document.in_quirks_mode() {
		return error('environment')
	}
	if saved.sheet_indexes.len != saved.author_sheets.len { return error('no indexes') }
	sheets := scope.stylesheets_for_cascade_origin(.author)
	mut indexes := []uint{len: sheets.len}
	mut added := []&CSSStyleSheet{}
	mut added_indexes := []uint{}
	// Every kept sheet must still be there, in order. Each run of added sheets
	// takes evenly spaced indexes between its kept neighbours.
	mut kept := 0
	mut position := 0
	for position < sheets.len {
		if kept < saved.author_sheets.len && voidptr(sheets[position]) == voidptr(saved.author_sheets[kept]) {
			indexes[position] = saved.sheet_indexes[kept]
			kept++
			position++
			continue
		}
		run_start := position
		for position < sheets.len && (kept >= saved.author_sheets.len
			|| voidptr(sheets[position]) != voidptr(saved.author_sheets[kept])) {
			position++
		}
		run := sheets[run_start..position]
		low := if kept > 0 { i64(saved.sheet_indexes[kept - 1]) } else { i64(-1) }
		at_end := kept >= saved.author_sheets.len
		step := if at_end {
			i64(rule_cache_index_stride(sheets.len))
		} else {
			(i64(saved.sheet_indexes[kept]) - low) / i64(run.len + 1)
		}
		if step < 1 { return error('no index space') }
		mut later_definitions := ?RuleCacheSheetContents(none)
		for offset, sheet in run {
			mut contents := RuleCacheSheetContents{}
			rule_cache_scan_rules(sheet.rules, mut contents)
			if contents.imports { return error('import') }
			if contents.order_dependent_defs && !at_end {
				if later_definitions == none {
					mut later := RuleCacheSheetContents{}
					for later_sheet in saved.author_sheets[kept..] {
						if retain_order_dependent_extension_refusal && !rule_cache_sheet_is_empty(later_sheet) {
							later.definition_names['*'] = true
						}
						rule_cache_scan_rules(later_sheet.rules, mut later)
					}
					later_definitions = later
				}
				later := later_definitions or { RuleCacheSheetContents{} }
				if '*' in later.definition_names { return error('keyframes or function') }
				for name, _ in contents.definition_names {
					if name in later.definition_names { return error('keyframes or function') }
				}
			}
			if contents.layer_blocks && saved.cache.author_rule_cache.all == unsafe { nil } {
				return error('first layered stylesheet')
			}
			index := low + i64(offset + 1) * step
			if index < 0 || index > i64(max_u32) { return error('no index space') }
			indexes[run_start + offset] = uint(index)
			added << sheet
			added_indexes << uint(index)
		}
	}
	if kept != saved.author_sheets.len { return error('kept sheet missing') }
	return RuleCacheExtensionSheets{
		all:           sheets
		indexes:       indexes
		added:         added
		added_indexes: added_indexes
	}
}

fn (mut scope StyleScope) extend_author_rule_cache(insights &SelectorInsights,
	sheets []&CSSStyleSheet, indexes []uint) {
	$if prealloc {
		if sheets.len > 0 {
			if mut destination := scope.style_invalidation_data {
				// Keep the published plans readable while the appended selectors
				// accumulate in place. Rule buckets and selector insights still
				// belong to the scope, so only invalidation construction enters
				// this arena.
				mut storage := platform.new_arena('appended selector invalidation')
				defer { storage.release() }
				entry := storage.enter()
				staged := StyleInvalidationData.new()
				storage.leave(entry)
				scope.cache_rules_of_sheets(.author, insights, sheets, indexes,
					unpublished: true, staged_data: staged, storage: storage)
				scratch := platform.begin_thread_scratch('appended invalidation publication')
				defer { scratch.finish() }
				publish_owned_selector_invalidation(mut destination, staged, scratch)
				return
			}
		}
	}
	scope.cache_rules_of_sheets(.author, insights, sheets, indexes)
}

// Restores the cache kept by invalidate_rule_cache_for_appended_sheet() and
// adds the sheets appended since. False when a complete build is needed.
fn (mut scope StyleScope) extend_rule_cache() bool {
	saved := scope.extendable_rule_cache_
	if saved == unsafe { nil } { return false }
	scope.extendable_rule_cache_ = unsafe { nil }
	extension := scope.extension_sheets(saved) or {
		if rule_cache_extension_diagnostics {
			eprintln('VOX_RULE_CACHE_EXTENSION rejected author_sheets=${saved.author_sheets.len} reason=${err.msg()}')
		}
		return false
	}
	sheets := extension.all
	appended := extension.added
	previous := saved.cache
	scope.rule_cache_font_policy_ = saved.font_policy
	scope.selector_insights = previous.selector_insights
	scope.pseudo_class_rule_cache = previous.pseudo_class_rule_cache.clone()
	scope.style_invalidation_data = previous.style_invalidation_data
	scope.author_rule_cache = previous.author_rule_cache
	scope.user_rule_cache = previous.user_rule_cache
	scope.user_agent_rule_cache = previous.user_agent_rule_cache
	scope.has_size_container_queries = previous.has_size_container_queries
	scope.build_user_style_sheet_if_needed()
	scope.rule_cache_duplicate_groups_ = saved.duplicate_groups
	scope.extend_author_rule_cache(previous.selector_insights, appended, extension.added_indexes)
	scope.build_qualified_layer_names_cache()
	mut cache := &StyleCache{
		function_rules_by_name:         previous.function_rules_by_name.clone()
		qualified_layer_names_in_order: scope.qualified_layer_names_in_order.clone()
		selector_insights:              previous.selector_insights
		pseudo_class_rule_cache:        scope.pseudo_class_rule_cache.clone()
		style_invalidation_data:        previous.style_invalidation_data
		author_rule_cache:              previous.author_rule_cache
		user_rule_cache:                previous.user_rule_cache
		user_agent_rule_cache:          previous.user_agent_rule_cache
		has_size_container_queries:     scope.has_size_container_queries
	}
	for sheet in appended {
		context := CachedFunctionRuleContext{cache: cache, origin: .author}
		sheet.for_each_effective_rule_with_context(.preorder, voidptr(&context), cache_function_rule)
	}
	scope.rule_cache = cache
	scope.rule_cache_author_sheets_ = sheets
	scope.rule_cache_author_sheet_indexes_ = extension.indexes
	rule_cache_extensions++
	if rule_cache_extension_diagnostics {
		eprintln('VOX_RULE_CACHE_EXTENSION extended author_sheets=${saved.author_sheets.len}->${sheets.len}')
	}
	return true
}
