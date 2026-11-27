module layout

import dom
import css
$if prealloc {
	import os
	import platform
}

$if prealloc {
	const keep_idle_layout_arena_tails = os.getenv('VOX_KEEP_IDLE_LAYOUT_ARENA_TAILS') != ''
}

// The published vector owns every command needed to replay the current frame.
// Between recordings, phase buckets and the returned vector are only reusable
// storage. Release their backing arrays at the embedder's static idle boundary.
pub fn release_unused_display_list_caches(display_list &dom.DisplayList) {
	mut visited := map[u64]bool{}
	release_idle_display_list_caches(display_list, mut visited)
	trim_empty_inline_item_pages()
}

fn trim_empty_inline_item_pages() {
	$if prealloc {
		if platform.arena_thread_is_current() && inline_item_buffer_pool_ != unsafe { nil } && inline_item_buffer_pool_.depth == 0 {
			for arena in inline_item_buffer_pool_.arenas { arena.trim_empty_pages() }
		}
	}
}

// Arena maintenance must keep published caches: dropping their pointers would
// orphan the allocations. Reset scratch, unreferenced spares, and complete
// never-allocated suffix pages of retained arenas can be discarded here.
pub fn trim_unused_layout_pages(display_list &dom.DisplayList) {
	$if prealloc {
		if !platform.arena_thread_is_current() { return }
		storage := platform.begin_thread_scratch('idle arena page scan')
		mut visited := map[u64]bool{}
		trim_layout_pages_in_list(display_list, mut visited)
		storage.finish()
		trim_empty_inline_item_pages()
	}
}

fn trim_spare_paint_pages(result &DocumentLayoutResult) {
	if result.scene_pool != unsafe { nil } {
		for scene in result.scene_pool.live {
			assert scene.references > 0
			scene.arena.trim_unused_pages()
		}
		for scene in result.scene_pool.free {
			assert scene.references == 0
			scene.arena.trim_empty_pages()
		}
	}
	if result.paint_tree_pool != unsafe { nil } {
		for tree in result.paint_tree_pool.live {
			assert tree.references > 0
			tree.arena.trim_unused_pages()
		}
		for tree in result.paint_tree_pool.free {
			assert tree.references == 0
			tree.arena.trim_empty_pages()
		}
	}
	$if prealloc {
		if !keep_idle_layout_arena_tails {
			owner := result.document.native_storage()
			if owner != unsafe { nil } { owner.arena.trim_unused_pages() }
			if result.box_index_arena != unsafe { nil } { result.box_index_arena.trim_unused_pages() }
			if result.record_scratch.plan_storage != unsafe { nil } {
				result.record_scratch.plan_storage.trim_unused_pages()
			}
			if result.state != unsafe { nil } {
				pass := result.state.used_values_store.layout_pass_arena
				if pass != unsafe { nil } { pass.trim_unused_pages() }
				snapshots := result.state.block_snapshot_storage_
				if snapshots != unsafe { nil } { snapshots.arena.trim_unused_pages() }
				for storage in result.state.block_snapshot_dependencies_ {
					storage.arena.trim_unused_pages()
				}
			}
		}
	}
}

fn trim_layout_pages_in_list(display_list &dom.DisplayList, mut visited map[u64]bool) {
	result := current_display_list_layout_result(display_list) or { return }
	identity := u64(voidptr(result))
	if visited[identity] { return }
	visited[identity] = true
	trim_spare_paint_pages(result)
	document := result.document
	css.trim_unused_computation_pages(document)
	if viewport := result.root.as_viewport() {
		for _, image in viewport.svg_image_documents_ {
			if list := image.document.cached_display_list() { trim_layout_pages_in_list(list, mut visited) }
		}
		$if prealloc {
			if !keep_idle_layout_arena_tails {
				for _, resource in viewport.static_svg_backgrounds_ {
					if image := resource.fallback_document {
						if list := image.cached_display_list() { trim_layout_pages_in_list(list, mut visited) }
					}
				}
			}
		}
	}
}

fn release_idle_display_list_caches(display_list &dom.DisplayList, mut visited map[u64]bool) {
	mut result := current_display_list_layout_result(display_list) or { return }
	identity := u64(voidptr(result))
	if visited[identity] { return }
	if result.needs_repaint {
		return
	}
	visited[identity] = true
	// The replay plan holds pointers into phase buckets. Drop the complete
	// scratch generation together; clear() would retain scanned backing storage.
	result.record_scratch.retire_plan_storage()
	result.record_scratch = CompatibilityRecordScratch{}
	clear_phase_command_storage(mut result.paint_phase_commands)
	result.paint_phase_commands = [][]PaintCommand{}
	result.paint_phase_entry_valid = []bool{}
	result.paint_phase_command_count = 0
	result.paint_phase_cache_valid = false
	// UsedValues and the published paint tree own their committed geometry.
	// These snapshots only accelerate a later layout or tree projection.
	mut state := unsafe { &LayoutState(result.state) }
	state.release_block_snapshot_storage()
	state.inline_layouts_ = map[u64]&RetainedInlineLayout{}
	result.root.for_each_in_inclusive_subtree(release_idle_node_projection)
	mut styles := []&css.ComputedProperties{}
	collect_idle_layout_styles(result.root, mut styles)
	_ = css.share_idle_layout_snapshots(styles)
	css.trim_unused_computation_pages(result.root.document())
	// Image documents record their own phase buckets. Releasing only the
	// embedding page leaves the complete scratch generation of each SVG alive.
	if viewport := result.root.as_viewport() {
		for _, image in viewport.svg_image_documents_ {
			if list := image.document.cached_display_list() {
				release_idle_display_list_caches(list, mut visited)
			}
		}
	}
}

fn collect_idle_layout_styles(node &Node, mut styles []&css.ComputedProperties) {
	if styled := node.as_node_with_style() { styles << styled.computed_values() }
	for child in node.children() { collect_idle_layout_styles(child, mut styles) }
}

fn release_idle_node_projection(node &Node) dom.TraversalDecision {
	mut mutable_node := unsafe { &Node(node) }
	mutable_node.ordinary_paint_box_ = unsafe { nil }
	mutable_node.flow_validation_cache_ = unsafe { nil }
	return .@continue
}
