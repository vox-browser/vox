@[has_globals]
module css

import dom
import os
import platform

const retain_ancestor_arenas = os.getenv('VOX_RETAIN_ANCESTOR_ARENAS') == '1'
const trace_ancestor_capacity = os.getenv('VOX_TRACE_ANCESTOR_CAPACITY') == '1'
const retain_ancestor_rehash = os.getenv('VOX_RETAIN_ANCESTOR_REHASH') != ''
const ancestor_visit_diagnostics = os.getenv('VOX_ANCESTOR_VISIT_DIAGNOSTICS') != ''

__global ancestor_visit_reported_document dom.UniqueNodeID

// Store only scalar hashes for active visits. Pop order is not necessarily
// LIFO: synchronous CSSOM queries seed and remove ancestors in the same order.
struct AncestorFilterVisit {
	identity dom.UniqueNodeID
	start    int
	end      int
mut:
	active bool = true
}

fn (mut computer StyleComputer) push_ancestor_with_saved_hashes(element &dom.Element) {
	if retain_ancestor_rehash || computer.document_ == unsafe { nil } {
		computer.ancestor_filter_.update_element_hashes(element, true)
		return
	}
	// Cache address tokens only for this live owner. A foreign document can
	// retire and later reuse addresses without changing this owner's epoch.
	computer.ancestor_filter_.ancestor_hash_cache_document_ = computer.document_.as_node().unique_id()
	classes := element.get_attribute('class') or { '' }
	if !retain_ancestor_arenas && computer.ancestor_filter_.visit_fits(element, classes.len) {
		computer.ancestor_filter_.record_visit(element, classes)
		if trace_ancestor_capacity { eprintln('Vox ancestor visit reused capacity') }
		return
	}
	// These reused arrays belong to the style computer's document, including
	// when a synchronous query enters from a temporary paint/layout scope.
	persistent := platform.enter_persistent_if(computer.document_.native_storage() == unsafe { nil }
		&& platform.transient_arena_entered())
	defer { platform.leave_persistent(persistent) }
	mut allocations := computer.document_.enter_native_storage()
	defer { allocations.finish() }
	mut retained := platform.enter_retained_allocations()
	defer { retained.finish() }
	computer.ancestor_filter_.record_visit(element, classes)
}

// Longer class attributes may allocate a cache entry. For shorter ones,
// each token needs at least one byte plus a separator between tokens.
// Allow one hash each for the tag, ID and every qualified attribute.
fn (filter &CountingBloomFilter) visit_fits(element &dom.Element, class_bytes int) bool {
	if class_bytes >= ancestor_hash_cache_min_class_bytes
		|| filter.ancestor_visits.len >= filter.ancestor_visits.cap { return false }
	attributes := if list := element.attribute_list() { list.length() } else { 0 }
	return filter.ancestor_hashes.cap - filter.ancestor_hashes.len >= 2 + attributes + (class_bytes + 1) / 2
}

fn (mut filter CountingBloomFilter) record_visit(element &dom.Element, classes string) {
	start := filter.ancestor_hashes.len
	filter.record_ancestor_hashes = true
	filter.update_element_hashes_with_classes(element, classes, true)
	filter.record_ancestor_hashes = false
	filter.ancestor_visits << AncestorFilterVisit{
		identity: u64(element.as_node().unique_id())
		start:    start
		end:      filter.ancestor_hashes.len
	}
}

fn (mut computer StyleComputer) pop_ancestor_with_saved_hashes(element &dom.Element) {
	if !retain_ancestor_rehash {
		identity := u64(element.as_node().unique_id())
		for index := computer.ancestor_filter_.ancestor_visits.len - 1; index >= 0; index-- {
			visit := computer.ancestor_filter_.ancestor_visits[index]
			if !visit.active || visit.identity != identity { continue }
			// A slice would publish an alias of this mutable buffer and force
			// copy-on-write when trimming it. Read the checked span in place.
			for hash_index in visit.start .. visit.end {
				computer.ancestor_filter_.decrement(computer.ancestor_filter_.ancestor_hashes[hash_index])
			}
			computer.ancestor_filter_.ancestor_visits[index].active = false
			// Reclaim only a retired suffix: earlier seeded ancestors may be
			// removed before later visits that still need their hash spans.
			for computer.ancestor_filter_.ancestor_visits.len > 0 {
				last := computer.ancestor_filter_.ancestor_visits.last()
				if last.active { break }
				computer.ancestor_filter_.ancestor_hashes.trim(last.start)
				computer.ancestor_filter_.ancestor_visits.delete_last()
			}
			if ancestor_visit_diagnostics && computer.document_ != unsafe { nil } {
				document_id := u64(computer.document_.as_node().unique_id())
				if ancestor_visit_reported_document != document_id {
					ancestor_visit_reported_document = document_id
					eprintln('Vox ancestor visit: removed original hashes without rereading attributes; document=${computer.document_.url.serialize()}')
				}
			}
			return
		}
	}
	computer.ancestor_filter_.update_element_hashes(element, false)
}
