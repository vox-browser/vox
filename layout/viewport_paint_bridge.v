@[has_globals]
module layout

import css
import dom
import html
import math
import os
import page
import painting
import platform
import processmetrics
import strings

const retain_flat_plane_checks = os.getenv('VOX_RETAIN_FLAT_PLANE_CHECKS') == '1'
const flat_plane_diagnostics = os.getenv('VOX_FLAT_PLANE_DIAGNOSTICS') == '1'
__global reported_flat_plane_skip bool

// Same-binary control for the former scene-local step selection allocation.
const filter_viewport_paint_steps = os.getenv('VOX_FILTER_VIEWPORT_PAINT_STEPS') != ''
const rebuild_hit_test_plan_buffers = os.getenv('VOX_REBUILD_HIT_TEST_PLAN_BUFFERS') != ''
const hit_test_plan_buffer_diagnostics = os.getenv('VOX_HIT_TEST_PLAN_BUFFER_DIAGNOSTICS') != ''
const rebuild_stacking_plan_buffers = os.getenv('VOX_REBUILD_STACKING_PLAN_BUFFERS') != ''
const stacking_plan_buffer_diagnostics = os.getenv('VOX_STACKING_PLAN_BUFFER_DIAGNOSTICS') != ''
const retain_displaced_recording_plans = os.getenv('VOX_RETAIN_DISPLACED_RECORDING_PLANS') != ''
const recording_plan_growth_diagnostics = os.getenv('VOX_RECORDING_PLAN_GROWTH_DIAGNOSTICS') != ''

// The concrete painting state owned by a committed DocumentLayoutResult is
// exposed to DOM through ViewportPaintable callbacks. This mirrors the
// upstream DOM -> Painting ownership boundary without making DOM import the
// downstream layout or painting modules.
fn install_document_painting_bridge(document &dom.Document, result &DocumentLayoutResult) {
	target := voidptr(result)
	mut paintable := &dom.ViewportPaintable{
		target: target
		document: document
		invalidate_scroll_state_callback: viewport_invalidate_scroll_state
		refresh_scroll_state_callback: viewport_refresh_scroll_state
		assign_accumulated_visual_contexts_callback: viewport_assign_accumulated_visual_contexts
		refresh_compositor_visual_contexts_callback: viewport_refresh_compositor_visual_contexts
		selection_callback: viewport_selection
		reset_selection_states_callback: viewport_reset_selection_states
		recompute_selection_states_callback: viewport_recompute_selection_states
		text_range_rects_callback: viewport_text_range_rects
		transform_client_rects_callback: viewport_transform_client_rects
		sticky_position_offset_callback: viewport_sticky_position_offset
		scroll_into_view_geometry_callback: viewport_scroll_into_view_geometry
		set_needs_repaint_callback: viewport_set_needs_repaint
		document_set_needs_repaint_callback: viewport_document_set_needs_repaint
		invalidate_all_paint_caches_callback: viewport_invalidate_all_paint_caches
		invalidate_hit_test_display_list_callback: viewport_invalidate_hit_test_display_list
		record_display_list_callback: viewport_record_display_list
		build_stacking_context_tree_callback: viewport_build_stacking_context_tree
		stacking_context_callback: viewport_stacking_context
		invalidate_stacking_context_callback: viewport_invalidate_stacking_context
		hit_test_callback: viewport_hit_test
		hit_test_all_callback: viewport_hit_test_all
		subtree_clipped_outside_viewport_callback: viewport_layout_subtree_is_clipped_outside_viewport
	}
	paintable.set_paintable_boxes_with_auto_content_visibility(collect_paintable_boxes_with_auto_content_visibility(result.root))
	mut mutable_document := unsafe { &dom.Document(document) }
	mutable_document.set_viewport_paintable(paintable)
	mutable_document.set_viewport_scroll_snap_hook(dom.DocumentViewportScrollSnapHook{
		target: target
		adjust_destination: layout_viewport_adjust_scroll_destination
	})
	if viewport := document.layout_node() {
		if root := viewport.root_layout_node() {
			mut bindings := unsafe { result.paintable_bindings }
			for index in 0 .. bindings.len { bindings[index] = unsafe { nil } }
			bindings.clear()
			install_layout_paintable_repaint_callbacks(root, result, mut bindings)
			mut mutable_result := unsafe { &DocumentLayoutResult(result) }
			mutable_result.paintable_bindings = bindings
		}
	}
	resnap_document_scroll_containers(result)
}

// Paint-only style changes do not run Layout::LayoutState::commit upstream:
// retained Paintable objects read the layout node's newly applied style when
// paint properties are rebuilt. BlockBox is this port's renderer transport
// snapshot, so refresh that snapshot from the retained typed tree without
// needlessly rebuilding layout geometry.
fn refresh_document_paint_tree(document &dom.Document, mut result DocumentLayoutResult,
	viewport_width f64, viewport_height f64) {
	result.paint_tree_needs_style_update = false
	result.paint_style_update_requires_full_refresh = false
	result.paint_style_update_handles.clear()
	result.paint_style_update_compositor_handles.clear()
	result.paint_style_update_text_handles.clear()
	// The renderer snapshot owns the concrete command vector behind Document's
	// cached DisplayList. Invalidating that vector must invalidate the outer
	// Document cache too, so record_display_list enters the actual paint path.
	mut mutable_document := unsafe { &dom.Document(document) }
	mutable_document.invalidate_display_list()
	had_valid_hit_test_display_list := result.hit_test_display_list_is_valid
	previous_storage := result.paint_tree_storage
	defer { release_paint_tree(voidptr(previous_storage)) }
	result.paint_tree = renderer_box_from_document_layout_result(result, viewport_width, viewport_height)
	finish_document_paint_tree_refresh(document, mut result, had_valid_hit_test_display_list)
}

// Everything that reads the renderer snapshot's box identities is rebuilt
// after its boxes were replaced, completely or in changed subtrees.
fn finish_document_paint_tree_refresh(document &dom.Document, mut result DocumentLayoutResult,
	had_valid_hit_test_display_list bool) {
	result.has_renderer_snapshot = true
	result.invalidate_boxes_by_layout_cache()
	result.drop_display_list_scene()
	result.needs_repaint = true
	result.scroll_state.invalidate()
	viewport_invalidate_stacking_context(voidptr(&result))
	install_document_painting_bridge(document, &result)
	viewport_assign_accumulated_visual_contexts(voidptr(&result))
	// The compatibility hit-test plan holds paint-tree pointers. A paint-only
	// style change keeps it logically valid, so remap it eagerly to the refreshed
	// renderer snapshot instead of rebuilding it inside the next input event.
	if had_valid_hit_test_display_list {
		viewport_build_stacking_context_tree(voidptr(&result))
	}
}

fn refresh_document_paint_tree_if_needed(mut result DocumentLayoutResult) bool {
	if !result.paint_tree_needs_style_update { return false }
	if !paint_style_updates_fit_projection(mut result)
		&& restore_complete_paint_projection(mut result) { return true }
	if !result.paint_style_update_requires_full_refresh
		&& !compositor_style_refresh_preserves_box_categories(&result.paint_tree,
			&result.paint_style_update_compositor_handles) {
		if paint_refresh_diagnostics { eprintln('VOX_PAINT_REFRESH reason=compositor-category') }
		result.paint_style_update_requires_full_refresh = true
	}
	if !result.paint_style_update_requires_full_refresh {
		refresh_local_paint_styles(mut result)
		return false
	}
	viewport := result.document.viewport_rect()
	if paint_refresh_diagnostics {
		eprintln('VOX_PAINT_REFRESH full handles=${result.paint_style_update_handles.len()} compositor=${result.paint_style_update_compositor_handles.len()}')
	}
	if refresh_changed_paint_subtrees(mut result) {
		viewport_refresh_scroll_state(voidptr(&result))
		return true
	}
	refresh_document_paint_tree(result.document, mut result, viewport.width, viewport.height)
	viewport_refresh_scroll_state(voidptr(&result))
	return true
}

// Document::update_layout() builds this cache after committing paintables.
// Keep the concrete PaintableBox wrappers at the DOM/Painting cycle boundary;
// the HTML event loop can then perform proximity checks without walking the
// whole retained layout tree on every rendering opportunity.
fn collect_paintable_boxes_with_auto_content_visibility(root &Node) []&dom.PaintableBox {
	mut paintable_boxes := []&dom.PaintableBox{}
	collect_paintable_boxes_with_auto_content_visibility_in_subtree(root, mut paintable_boxes)
	return paintable_boxes
}

fn collect_paintable_boxes_with_auto_content_visibility_in_subtree(node &Node, mut paintable_boxes []&dom.PaintableBox) {
	if styled := node.as_node_with_style() {
		if styled.computed_values().content_visibility() == .auto_ {
			if dom_node := node.dom_node() {
				if element := dom_node.as_element() {
					if paintable_box := element.paintable_box() {
						paintable_boxes << paintable_box
					}
				}
			}
		}
	}
	for child in node.children() {
		collect_paintable_boxes_with_auto_content_visibility_in_subtree(child, mut paintable_boxes)
	}
}

__global layout_paintable_callbacks = &dom.PaintableCallbacks{
	set_needs_repaint_callback: layout_paintable_set_needs_repaint
	image_contents_changed_callback: layout_paintable_image_contents_changed_with_geometry_check
	scroll_ancestor_to_offset_into_view_callback: layout_paintable_scroll_ancestor_to_offset_into_view
	box_type_agnostic_position_callback: layout_paintable_box_type_agnostic_position
	inverse_transform_point_callback: layout_paintable_inverse_transform_point
	adjust_scroll_destination_callback: layout_paintable_adjust_scroll_destination
}

fn install_layout_paintable_repaint_callbacks(node &dom.LayoutNode, result &DocumentLayoutResult,
	mut bindings []&dom.Paintable) {
	// Only callback fields change here; the node's paintable vector stays
	// fixed. The public getter returns a caller-owned copy for mutable callers.
	for paintable in node.paintables_ {
		mut mutable_paintable := unsafe { &dom.Paintable(paintable) }
		mutable_paintable.repaint_callback_target = voidptr(result)
		mutable_paintable.callbacks = layout_paintable_callbacks
		bindings << paintable
	}
	for child in node.children_ {
		install_layout_paintable_repaint_callbacks(child, result, mut bindings)
	}
}

// A replaced DOM paintable no longer belongs to the document's rendering
// bridge. Old geometry snapshots can retain its layout node, but must not keep
// the entire superseded renderer and all its command caches alive through a
// callback target. Reused live paintables already point at the new result.
fn take_document_paintable_bindings(document &dom.Document) []&dom.Paintable {
	mut previous := document_layout_result(document) or { return []&dom.Paintable{} }
	mut bindings := unsafe { previous.paintable_bindings }
	previous.paintable_bindings = []&dom.Paintable{}
	for index, paintable in bindings {
		if paintable != unsafe { nil } && paintable.repaint_callback_target == voidptr(previous) {
			mut retired := unsafe { &dom.Paintable(paintable) }
			retired.repaint_callback_target = unsafe { nil }
			retired.callbacks = unsafe { nil }
		}
		bindings[index] = unsafe { nil }
	}
	bindings.clear()
	return bindings
}

fn viewport_layout_result(target voidptr) &DocumentLayoutResult {
	return unsafe { &DocumentLayoutResult(target) }
}

// A box's own accumulated context contains its ancestors' clips before its own
// transform and effects. When their intersection misses the viewport, no value
// of the box's transform can make the box or its descendants visible.
fn viewport_layout_subtree_is_clipped_outside_viewport(target voidptr, layout_handle voidptr) bool {
	mut result := viewport_layout_result(target)
	if result.paint_tree_needs_style_update && result.paint_style_update_requires_full_refresh {
		return false
	}
	box := result.retained_box_for_layout(layout_handle) or { return false }
	index := box.accumulated_visual_context_index
	if index <= 0 || index >= result.visual_context_tree.nodes.len {
		return false
	}
	viewport_refresh_scroll_state(target)
	context := compatibility_visual_context_clip(&result.visual_context_tree, index,
		result.scroll_state_snapshot)
	if !context.has_clip {
		return false
	}
	// Recorded commands are viewport-relative CSS pixels with scroll offsets
	// already applied by their accumulated contexts.
	viewport := result.document.viewport_rect()
	clip := context.clip
	return clip.width <= 0 || clip.height <= 0 || clip.x >= viewport.width
		|| clip.y >= viewport.height || clip.x + clip.width <= 0 || clip.y + clip.height <= 0
}

fn viewport_invalidate_scroll_state(target voidptr) {
	mut result := viewport_layout_result(target)
	if result.paint_projection_incomplete {
		if paint_refresh_diagnostics { eprintln('VOX_PAINT_REFRESH reason=projection') }
		result.paint_tree_needs_style_update = true
		result.paint_style_update_requires_full_refresh = true
	}
	result.scroll_state.invalidate()
}

__global verify_scroll_state_setting = 0

// Read once: every frame skips most scroll-state refreshes.
fn verify_scroll_state_requested() bool {
	if verify_scroll_state_setting == 0 {
		verify_scroll_state_setting = if os.getenv('LIBWEB_VERIFY_SCROLL_STATE') == '' { 1 } else { 2 }
	}
	return verify_scroll_state_setting == 2
}

fn viewport_refresh_scroll_state(target voidptr) {
	mut result := viewport_layout_result(target)
	if refresh_document_paint_tree_if_needed(mut result) { return }
	if result.scroll_state.begin_refresh(false) {
		result.scroll_state_snapshot = viewport_rederive_scroll_state(mut result)
		return
	}
	// LIBWEB_VERIFY_SCROLL_STATE: a skipped refresh must have been skippable.
	// Re-derive through the same path and compare against the retained snapshot.
	if !verify_scroll_state_requested() {
		return
	}
	assert result.scroll_state.begin_refresh(true)
	rederived_snapshot := viewport_rederive_scroll_state(mut result)
	assert rederived_snapshot.device_offsets == result.scroll_state_snapshot.device_offsets
}

fn viewport_rederive_scroll_state(mut result DocumentLayoutResult) painting.ScrollStateSnapshot {
	// Sticky frames are refreshed before ordinary frames, in creation/tree
	// order. A nested sticky can therefore consume its parent's current offset.
	// These walks run for every scroll or animation frame. They index the frames
	// directly: the compatibility compiler never frees closures, and capturing
	// this `mut` parameter by value would pin a copy of the whole layout result
	// (its display list, visual contexts and scroll state) for every refresh.
	for index := 1; index < result.scroll_state.frames.len; index++ {
		if !result.scroll_state.frames[index].is_sticky() {
			continue
		}
		mut frame := unsafe { &result.scroll_state.frames[index] }
		nearest_scrolling_ancestor := result.scroll_state.nearest_scrolling_ancestor(index)
		if nearest_scrolling_ancestor == 0 || !frame.has_sticky_constraints() {
			continue
		}
		constraints := frame.sticky_constraints()

		parent_sticky_offset := result.scroll_state.cumulative_sticky_offset(frame.parent_index())
		sticky_position := constraints.position_relative_to_scroll_ancestor.add(parent_sticky_offset)
		mut containing_region := constraints.containing_block_region
		if constraints.needs_parent_offset_adjustment {
			containing_region = containing_region.translated(parent_sticky_offset)
		}
		minimum := painting.Point{containing_region.x, containing_region.y}
		maximum := painting.Point{
			x: containing_region.right() - constraints.border_box_size.width
			y: containing_region.bottom() - constraints.border_box_size.height
		}
		live_scroll := compatibility_live_scroll_offset(result, result.scroll_state.frame_at(nearest_scrolling_ancestor))
		scrollport := painting.Rect{
			x: live_scroll.x
			y: live_scroll.y
			width: constraints.scrollport_size.width
			height: constraints.scrollport_size.height
		}
		mut sticky_offset_x := 0.0
		mut sticky_offset_y := 0.0
		if top := constraints.insets.top {
			if scrollport.y > sticky_position.y - top {
				sticky_offset_y = math.min(scrollport.y + top, maximum.y) - sticky_position.y
			}
		}
		if left := constraints.insets.left {
			if scrollport.x > sticky_position.x - left {
				sticky_offset_x = math.min(scrollport.x + left, maximum.x) - sticky_position.x
			}
		}
		if bottom := constraints.insets.bottom {
			if scrollport.bottom() < sticky_position.y + constraints.border_box_size.height + bottom {
				sticky_offset_y = math.max(scrollport.bottom() - constraints.border_box_size.height - bottom, minimum.y) - sticky_position.y
			}
		}
		if right := constraints.insets.right {
			if scrollport.right() < sticky_position.x + constraints.border_box_size.width + right {
				sticky_offset_x = math.max(scrollport.right() - constraints.border_box_size.width - right, minimum.x) - sticky_position.x
			}
		}
		frame.set_own_offset(painting.Point{sticky_offset_x, sticky_offset_y})
	}

	// ViewportPaintable::refresh_scroll_state() then snapshots the negated live
	// PaintableBox offsets. Display-list phase commands do not change when a
	// scroller moves; replay combines them with this state instead.
	for index := 1; index < result.scroll_state.frames.len; index++ {
		if result.scroll_state.frames[index].is_sticky() {
			continue
		}
		mut frame := unsafe { &result.scroll_state.frames[index] }
		live := compatibility_live_scroll_offset(result, frame)
		frame.set_own_offset(painting.Point{-live.x, -live.y})
	}
	if result.scroll_state.snapshot_matches(result.scroll_state_snapshot, 1.0) {
		return result.scroll_state_snapshot
	}
	return result.scroll_state.snapshot(1.0)
}

fn compatibility_live_scroll_offset(result &DocumentLayoutResult, frame &painting.ScrollFrame) painting.Point {
	paintable_box := frame.paintable_box()
	if paintable_box == 'viewport' {
		viewport := result.document.layout_viewport_rect()
		return painting.Point{viewport.x, viewport.y}
	}
	node_id := paintable_box.i64()
	if node_id != 0 {
		if node := dom.Node.from_unique_id(dom.UniqueNodeID(node_id)) {
			if paintable := node.paintable_box() {
				live := paintable.scroll_offset()
				return painting.Point{live.x() * result.document.layout_coordinate_scale(),
					live.y() * result.document.layout_coordinate_scale()}
			}
		}
	}
	return painting.Point{}
}

const full_first_box_index = os.getenv('VOX_FULL_FIRST_BOX_INDEX') == '1'
const trace_first_box_index = os.getenv('VOX_TRACE_FIRST_BOX_INDEX') == '1'

// A single transport box is both the first and last. The viewport
// alias in last is synthetic and must never supply client geometry.
fn (result &DocumentLayoutResult) first_transport_box(key u64) ?&BlockBox {
	index := result.box_index
	if index.first.len != 0 {
		if first := index.first[key] { return first }
	}
	if full_first_box_index || key == u64(voidptr(result.root)) { return none }
	return index.last[key] or { return none }
}

fn (mut result DocumentLayoutResult) ensure_boxes_by_layout_cache() {
	if result.box_index != unsafe { nil } { return }
	// The index refers to the current projection and has its own rebuild
	// boundary. The document can replace it many times during its lifetime.
	if result.box_index_arena == unsafe { nil } && result.paint_tree_storage != unsafe { nil } {
		persistent := platform.enter_persistent()
		result.box_index_arena = platform.new_arena('paint box indices')
		platform.leave_persistent(persistent)
	}
	mut arena := result.box_index_arena
	mut entry := platform.ArenaEntry{}
	if arena != unsafe { nil } { entry = arena.enter() }
	defer { if arena != unsafe { nil } { arena.leave(entry) } }
	mut index := &PaintBoxIndex{}
	collect_compatibility_box_indices(mut result.paint_tree, mut index.last, mut index.first)
	// The renderer transport omits the typed Viewport itself and puts its
	// mandatory scroll frame on the root box. Keep its real layout identity in
	// the lookup too: absolute descendants can have that Viewport, rather than
	// the document element, as their containing block.
	root_key := u64(voidptr(result.root))
	if existing := index.last[root_key] {
		if root_key !in index.first { index.first[root_key] = existing }
	}
	index.last[root_key] = unsafe { &result.paint_tree }
	if trace_first_box_index {
		eprintln('Vox paint box index last=${index.last.len} first=${index.first.len}')
	}
	result.box_index = index
}

fn (mut result DocumentLayoutResult) invalidate_boxes_by_layout_cache() {
	if result.box_index == unsafe { nil } { return }
	result.box_index = unsafe { nil }
	if result.box_index_arena != unsafe { nil } {
		result.box_index_arena.reset()
	}
}

fn (mut result DocumentLayoutResult) take_box_index_arena() &platform.Arena {
	arena := result.box_index_arena
	if arena != unsafe { nil } {
		result.box_index_arena = unsafe { nil }
		result.invalidate_boxes_by_layout_cache()
	}
	return arena
}

fn collect_compatibility_box_indices(mut box BlockBox, mut last map[u64]&BlockBox,
	mut first map[u64]&BlockBox) {
	if box.layout_handle != unsafe { nil } {
		key := u64(box.layout_handle)
		if full_first_box_index {
			if key !in first { first[key] = unsafe { &box } }
		} else if previous := last[key] {
			// Save the original box before the second occurrence overwrites it.
			if key !in first { first[key] = previous }
		}
		last[key] = unsafe { &box }
	}
	for index in 0 .. box.children.len {
		collect_compatibility_box_indices(mut box.children[index], mut last, mut first)
	}
}

// Retained paint box for a box-generating layout node. The Viewport has no box
// of its own here; only visual-context assignment maps it to the root box.
fn (mut result DocumentLayoutResult) retained_box_for_layout(layout_handle voidptr) ?&BlockBox {
	if layout_handle == unsafe { nil } || layout_handle == voidptr(result.root) { return none }
	result.ensure_boxes_by_layout_cache()
	return result.box_index.last[u64(layout_handle)] or { return none }
}

fn collect_compatibility_boxes(mut box BlockBox, mut boxes_by_layout map[u64]&BlockBox) {
	if box.layout_handle != unsafe { nil } {
		boxes_by_layout[u64(box.layout_handle)] = unsafe { &box }
	}
	for child_index := 0; child_index < box.children.len; child_index++ {
		mut child := unsafe { &box.children[child_index] }
		collect_compatibility_boxes(mut child, mut boxes_by_layout)
	}
}

// Direct translation of PaintableBox::nearest_scroll_frame_index(). The zero
// index is ScrollFrameIndex{} in the V scroll-state representation.
fn paintable_box_nearest_scroll_frame_index(box &BlockBox, boxes_by_layout map[u64]&BlockBox) int {
	if box.layout_handle == unsafe { nil } {
		return 0
	}
	node := unsafe { &Node(box.layout_handle) }
	if node.is_fixed_position() {
		return 0
	}
	mut containing_block := node.containing_block()
	for containing_block != none {
		ancestor := containing_block or { break }
		if ancestor_box := boxes_by_layout[u64(voidptr(ancestor))] {
			if ancestor_box.own_scroll_frame_index > 0 {
				return ancestor_box.own_scroll_frame_index
			}
		}
		// Sticky boxes still need the outside scrollport to resolve their
		// constraints, even when a fixed-position ancestor intervenes.
		if ancestor.is_fixed_position() && !node.is_sticky_position() {
			return 0
		}
		containing_block = ancestor.containing_block()
	}
	return 0
}

fn paintable_box_could_be_scrolled_by_wheel_event(box &BlockBox) bool {
	if box.layout_handle == unsafe { nil } {
		return false
	}
	overflow_rect := box.scrollable_overflow or { return false }
	node := unsafe { &Node(box.layout_handle) }
	styled := node.as_node_with_style() or { return false }
	computed := styled.computed_values()
	is_viewport := box.is_viewport_scroller || node.is_viewport()
	padding_width := if is_viewport {
		box.canvas().viewport_width
	} else {
		box.width + box.padding.left + box.padding.right
	}
	padding_height := if is_viewport {
		box.canvas().viewport_height
	} else {
		box.height + box.padding.top + box.padding.bottom
	}
	return (compatibility_overflow_allows_scrolling(computed.overflow_x(), is_viewport)
		&& overflow_rect.width > padding_width)
		|| (compatibility_overflow_allows_scrolling(computed.overflow_y(), is_viewport)
			&& overflow_rect.height > padding_height)
}

// Direct translation of PaintableBox::nearest_scrollable_ancestor(). This is
// deliberately not the nearest scroll frame: overflow:hidden creates a frame
// for programmatic scrolling, but could_be_scrolled_by_wheel_event() rejects it.
fn paintable_box_nearest_scrollable_ancestor(box &BlockBox, boxes_by_layout map[u64]&BlockBox) ?&BlockBox {
	if box.layout_handle == unsafe { nil } {
		return none
	}
	node := unsafe { &Node(box.layout_handle) }
	mut containing_block := node.containing_block()
	for containing_block != none {
		ancestor := containing_block or { break }
		if ancestor_box := boxes_by_layout[u64(voidptr(ancestor))] {
			if paintable_box_could_be_scrolled_by_wheel_event(ancestor_box) {
				return ancestor_box
			}
		}
		if ancestor.is_fixed_position() {
			return none
		}
		containing_block = ancestor.containing_block()
	}
	return none
}

fn compatibility_sticky_insets(box &BlockBox, scrollport_size painting.Size) painting.StickyInsets {
	if box.layout_handle == unsafe { nil } {
		return painting.StickyInsets{}
	}
	node := unsafe { &Node(box.layout_handle) }
	styled := node.as_node_with_style() or { return painting.StickyInsets{} }
	computed := styled.computed_values()
	inset := computed.inset()
	context := computed.length_resolution_context()
	mut top := ?f64(none)
	mut right := ?f64(none)
	mut bottom := ?f64(none)
	mut left := ?f64(none)
	if !inset.top().is_auto() {
		top = inset.top().to_px_or_zero(context, css.CSSPixels.nearest_value_for(scrollport_size.height)).to_double()
	}
	if !inset.right().is_auto() {
		right = inset.right().to_px_or_zero(context, css.CSSPixels.nearest_value_for(scrollport_size.width)).to_double()
	}
	if !inset.bottom().is_auto() {
		bottom = inset.bottom().to_px_or_zero(context, css.CSSPixels.nearest_value_for(scrollport_size.height)).to_double()
	}
	if !inset.left().is_auto() {
		left = inset.left().to_px_or_zero(context, css.CSSPixels.nearest_value_for(scrollport_size.width)).to_double()
	}
	return painting.StickyInsets{top, right, bottom, left}
}

fn compatibility_scrollport_rect(box &BlockBox) LayoutRect {
	if box.is_viewport_scroller {
		return LayoutRect{
			width: box.canvas().viewport_width
			height: box.canvas().viewport_height
		}
	}
	return LayoutRect{
		x: box.x
		y: box.y
		width: box.width
		height: box.height
	}
}

fn precompute_compatibility_sticky_constraints(mut box BlockBox, sticky_frame_index int, boxes_by_layout map[u64]&BlockBox, boxes_by_scroll_frame []&BlockBox, mut state painting.ScrollState) {
	nearest_scrolling_ancestor := state.nearest_scrolling_ancestor(sticky_frame_index)
	if nearest_scrolling_ancestor <= 0 || nearest_scrolling_ancestor >= boxes_by_scroll_frame.len {
		return
	}
	scroll_ancestor := boxes_by_scroll_frame[nearest_scrolling_ancestor]
	scrollport_rect := compatibility_scrollport_rect(scroll_ancestor)
	sticky_border_box := box.border_box()
	scrollport_size := painting.Size{scrollport_rect.width, scrollport_rect.height}
	mut inset_percentage_basis := painting.Size{}
	if nearest_scrollable := paintable_box_nearest_scrollable_ancestor(box, boxes_by_layout) {
		nearest_scrollport := compatibility_scrollport_rect(nearest_scrollable)
		inset_percentage_basis = painting.Size{nearest_scrollport.width, nearest_scrollport.height}
	}
	mut containing_region := LayoutRect{}
	mut margins := box.margin
	mut needs_parent_offset_adjustment := false
	if box.layout_handle != unsafe { nil } {
		node := unsafe { &Node(box.layout_handle) }
		if containing_block := node.containing_block() {
			if containing_box := boxes_by_layout[u64(voidptr(containing_block))] {
				basis := if containing_block.computed_values().writing_mode() == .horizontal_tb { containing_box.width } else { containing_box.height }
				edges := node.computed_values().resolved_box_model_edges(basis)
				margins = BoxEdges{
					...margins
					left:if property_is_auto(node.computed_values(),.margin_left) { margins.left } else { edges.margin_left.to_double() }
					right:if property_is_auto(node.computed_values(),.margin_right) { margins.right } else { edges.margin_right.to_double() }
				}
				if voidptr(containing_box) == voidptr(scroll_ancestor) {
					overflow := scroll_ancestor.scrollable_overflow or {
						LayoutRect{ width: scroll_ancestor.width, height: scroll_ancestor.height }
					}
					containing_region = LayoutRect{ width: overflow.width, height: overflow.height }
				} else {
					containing_border_box := containing_box.border_box()
					containing_region = LayoutRect{
						x: containing_border_box.x - scrollport_rect.x
						y: containing_border_box.y - scrollport_rect.y
						width: containing_border_box.width
						height: containing_border_box.height
					}
					needs_parent_offset_adjustment = true
				}
			}
		}
	}
	// The position box includes margins, limited to the distance available to
	// the containing block edge when a margin already extends outside it.
	position := painting.Point{sticky_border_box.x-scrollport_rect.x,sticky_border_box.y-scrollport_rect.y}
	left_margin := math.min(margins.left,math.max(0.0,position.x-containing_region.x))
	right_margin := math.min(margins.right,math.max(0.0,containing_region.x+containing_region.width-position.x-sticky_border_box.width))
	top_margin := math.min(margins.top,math.max(0.0,position.y-containing_region.y))
	bottom_margin := math.min(margins.bottom,math.max(0.0,containing_region.y+containing_region.height-position.y-sticky_border_box.height))
	containing_region = LayoutRect{
		x:containing_region.x+left_margin
		y:containing_region.y+top_margin
		width:containing_region.width-left_margin-right_margin
		height:containing_region.height-top_margin-bottom_margin
	}
	insets := compatibility_sticky_view_rectangle_insets(box,compatibility_sticky_insets(box,inset_percentage_basis),scrollport_size,painting.Size{sticky_border_box.width,sticky_border_box.height})
	mut sticky_frame := state.frame_at(sticky_frame_index)
	sticky_frame.set_sticky_constraints(painting.StickyConstraints{
		position_relative_to_scroll_ancestor: painting.Point{
			x: sticky_border_box.x - scrollport_rect.x
			y: sticky_border_box.y - scrollport_rect.y
		}
		border_box_size: painting.Size{sticky_border_box.width, sticky_border_box.height}
		scrollport_size: scrollport_size
		containing_block_region: painting.Rect{
			x: containing_region.x
			y: containing_region.y
			width: containing_region.width
			height: containing_region.height
		}
		needs_parent_offset_adjustment: needs_parent_offset_adjustment
		insets: insets
	})
}

fn compatibility_sticky_view_rectangle_insets(box &BlockBox,insets painting.StickyInsets,scrollport painting.Size,border_box painting.Size) painting.StickyInsets {
 if box.layout_handle==unsafe { nil } { return insets }
 node := unsafe { &Node(box.layout_handle) }
 mut left,mut right := insets.left,insets.right
 mut top,mut bottom := insets.top,insets.bottom
 width := scrollport.width-(left or { 0 })-(right or { 0 })
 height := scrollport.height-(top or { 0 })-(bottom or { 0 })
 // A negative end inset enlarges an undersized sticky view rectangle to
 // contain the border box. End follows the sticky box's writing direction.
 if width<border_box.width {
  if absolute_axis_starts_low(node,true) { if value := right { right=value-(border_box.width-width) } }
  else { if value := left { left=value-(border_box.width-width) } }
 }
 if height<border_box.height {
  if absolute_axis_starts_low(node,false) { if value := bottom { bottom=value-(border_box.height-height) } }
  else { if value := top { top=value-(border_box.height-height) } }
 }
 return painting.StickyInsets{top,right,bottom,left}
}

fn assign_compatibility_scroll_frames(mut box BlockBox, boxes_by_layout map[u64]&BlockBox, mut boxes_by_scroll_frame []&BlockBox, mut state painting.ScrollState) {
	box.own_scroll_frame_index = 0
	box.sticky_scroll_frame_index = 0
	// Only frame owners use the parent index. Ordinary boxes still recurse so
	// nested scrollers and sticky descendants find their containing-block frame.
	parent_index := if box.sticky_position || compatibility_box_establishes_scroll_frame(box) {
		paintable_box_nearest_scroll_frame_index(box, boxes_by_layout)
	} else {
		0
	}
	if box.sticky_position {
		sticky_frame_index := state.create_sticky_frame_for(box.node_id.str(), parent_index)
		box.sticky_scroll_frame_index = sticky_frame_index
		box.own_scroll_frame_index = sticky_frame_index
		boxes_by_scroll_frame << unsafe { &box }
		precompute_compatibility_sticky_constraints(mut box, sticky_frame_index, boxes_by_layout, boxes_by_scroll_frame, mut state)
	}
	if compatibility_box_establishes_scroll_frame(box) {
		scroll_parent_index := if box.sticky_scroll_frame_index > 0 {
			box.sticky_scroll_frame_index
		} else {
			parent_index
		}
		paintable_id := if box.is_viewport_scroller { 'viewport' } else { box.node_id.str() }
		box.own_scroll_frame_index = state.create_scroll_frame_for(paintable_id, scroll_parent_index)
		boxes_by_scroll_frame << unsafe { &box }
	}
	for child_index := 0; child_index < box.children.len; child_index++ {
		mut child := unsafe { &box.children[child_index] }
		assign_compatibility_scroll_frames(mut child, boxes_by_layout, mut boxes_by_scroll_frame, mut state)
	}
}

fn compatibility_painting_affine(matrix [6]f64) painting.Affine {
	resolved := normalized_affine(matrix)
	return painting.Affine{
		a: resolved[0]
		b: resolved[1]
		c: resolved[2]
		d: resolved[3]
		e: resolved[4]
		f: resolved[5]
	}
}

fn compatibility_enclosing_int_rect(rect LayoutRect) painting.IntRect {
	left := int(math.floor(rect.x))
	top := int(math.floor(rect.y))
	right := int(math.ceil(rect.x + rect.width))
	bottom := int(math.ceil(rect.y + rect.height))
	return painting.IntRect{left, top, right - left, bottom - top}
}

fn compatibility_rounded_int_rect(rect LayoutRect) painting.IntRect {
	// DevicePixelConverter::rounded_device_rect() rounds the four edges, rather
	// than flooring the origin and ceiling the far edge.
	left := int(math.round(rect.x))
	top := int(math.round(rect.y))
	right := int(math.round(rect.x + rect.width))
	bottom := int(math.round(rect.y + rect.height))
	return painting.IntRect{left, top, right - left, bottom - top}
}

fn compatibility_corner_radii(radii BoxRadii) painting.CornerRadii {
	return painting.CornerRadii{
		top_left: painting.CornerRadius{int(math.floor(radii.top_left.x)), int(math.floor(radii.top_left.y))}
		top_right: painting.CornerRadius{int(math.floor(radii.top_right.x)), int(math.floor(radii.top_right.y))}
		bottom_right: painting.CornerRadius{int(math.floor(radii.bottom_right.x)), int(math.floor(radii.bottom_right.y))}
		bottom_left: painting.CornerRadius{int(math.floor(radii.bottom_left.x)), int(math.floor(radii.bottom_left.y))}
	}
}

fn compatibility_perspective_visual_data(box &BlockBox,
	computed &css.ComputedValues) ?painting.PerspectiveVisualData {
	if box.layout_handle != unsafe { nil }
		&& !unsafe { &Node(box.layout_handle) }.is_transformable() {
		return none
	}
	distance := computed.perspective() or { return none }
	if distance.to_double() == 0 {
		return none
	}
	border_box := box.border_box()
	origin := computed.perspective_origin().resolved(computed.length_resolution_context(), css.CSSPixelRect.new(border_box.x, border_box.y, border_box.width, border_box.height))
	perspective := css.FloatMatrix4x4.from_values(1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, -1.0 / distance.to_double(), 1)
	matrix := css.translation_matrix_4x4(origin.x().to_double(), origin.y().to_double(), 0).multiply(perspective).multiply(css.translation_matrix_4x4(-origin.x().to_double(), -origin.y().to_double(), 0))
	return painting.PerspectiveVisualData{
		matrix_4x4: matrix
		uses_matrix_4x4: true
	}
}

fn compatibility_box_has_own_transform_context(box &BlockBox) bool {
	return box.uses_own_paint_transform_4x4 || !affine_is_compact_identity(box.own_paint_transform)
}

// Compositor samples change only the opacity and transform values that
// assign_compatibility_visual_contexts() copied from these boxes. When every
// box keeps the same node set, rewrite those values in place: the tree's shape,
// its indices and the scroll frames stay valid. Returns false when a sample
// would add or remove a node, so the caller rebuilds the tree.
fn patch_compositor_visual_contexts(mut tree painting.AccumulatedVisualContextTree,
	boxes []&BlockBox) bool {
	mut changes_transform := false
	for box in boxes {
		needs_effects := box.opacity < 1.0 || box.mix_blend_mode != .normal
			|| box.filters().filter.to_gfx_filter(1.0) != none || box.chromium_compositor_surface
		if needs_effects != (box.own_effects_visual_context_idx > 0)
			|| compatibility_box_has_own_transform_context(box) != (box.own_transform_visual_context_idx > 0) {
			return false
		}
		if box.own_effects_visual_context_idx >= tree.nodes.len
			|| box.own_transform_visual_context_idx >= tree.nodes.len {
			return false
		}
		if box.own_effects_visual_context_idx > 0
			&& tree.node_at(box.own_effects_visual_context_idx).data !is painting.EffectsVisualData {
			return false
		}
		if box.own_transform_visual_context_idx > 0
			&& tree.node_at(box.own_transform_visual_context_idx).data !is painting.TransformVisualData {
			return false
		}
		if box.own_transform_visual_context_idx > 0 {
			old := tree.node_at(box.own_transform_visual_context_idx).data as painting.TransformVisualData
			changes_transform = changes_transform || old.matrix != compatibility_painting_affine(box.own_paint_transform)
				|| old.matrix_4x4 != box.own_paint_transform_4x4
				|| old.uses_matrix_4x4 != box.uses_own_paint_transform_4x4
		}
	}
	if changes_transform {
		// Spatial filter payloads include the target's accumulated transform.
		// A changed ancestor can move that space without appearing in the
		// filtered box's own animation list. Rebuild those dependent payloads.
		for node in tree.nodes {
			if node.data is painting.EffectsVisualData {
				if filter := node.data.filter {
					if filter.operations.any(it.kind in ['blur','drop-shadow']) { return false }
				}
			}
		}
	}
	for box in boxes {
		if box.own_effects_visual_context_idx > 0 {
			tree.set_compositor_opacity(box.own_effects_visual_context_idx, box.opacity)
		}
		if box.own_transform_visual_context_idx > 0 {
			tree.set_compositor_transform(box.own_transform_visual_context_idx,
				compatibility_painting_affine(box.own_paint_transform), box.own_paint_transform_4x4,
				box.uses_own_paint_transform_4x4)
		}
	}
	return true
}

$if test {
	fn assign_compatibility_visual_contexts(mut box BlockBox, visual_parent ?&BlockBox,
		boxes_by_layout map[u64]&BlockBox, mut tree painting.AccumulatedVisualContextTree) {
		assign_compatibility_visual_contexts_with_coordinate_root(mut box, visual_parent, boxes_by_layout, 0, mut tree)
	}
}

fn assign_compatibility_visual_contexts_with_coordinate_root(mut box BlockBox, visual_parent ?&BlockBox, boxes_by_layout map[u64]&BlockBox, coordinate_root int, mut tree painting.AccumulatedVisualContextTree) {
	box.fixed_background_visual_context = none
	box.canvas_background_scroll_context = none
	mut inherited_state := coordinate_root
	mut inherited_plane_root := coordinate_root
	mut fixed_to_viewport := false
	if box.layout_handle != unsafe { nil } {
		node := unsafe { &Node(box.layout_handle) }
		if node.is_fixed_position() {
			if containing_block := node.containing_block() {
				containing_node := unsafe { &Node(containing_block) }
				if !containing_node.is_viewport() {
					if containing_box := boxes_by_layout[u64(voidptr(containing_block))] {
						inherited_state = containing_box.accumulated_visual_context_for_descendants_idx
						inherited_plane_root = containing_box.plane_root_for_descendants_idx
						fixed_to_viewport = containing_box.fixed_to_viewport
					}
				} else {
					fixed_to_viewport = true
				}
			} else {
				fixed_to_viewport = true
			}
		} else if node.is_absolutely_positioned() {
			if containing_block := node.containing_block() {
				if containing_box := boxes_by_layout[u64(voidptr(containing_block))] {
					inherited_state = containing_box.accumulated_visual_context_for_descendants_idx
					inherited_plane_root = containing_box.plane_root_for_descendants_idx
					fixed_to_viewport = containing_box.fixed_to_viewport
				}
			}
		} else if parent := visual_parent {
			inherited_state = parent.accumulated_visual_context_for_descendants_idx
			inherited_plane_root = parent.plane_root_for_descendants_idx
			fixed_to_viewport = parent.fixed_to_viewport
		}
	} else if parent := visual_parent {
		inherited_state = parent.accumulated_visual_context_for_descendants_idx
		inherited_plane_root = parent.plane_root_for_descendants_idx
		fixed_to_viewport = parent.fixed_to_viewport
	}
	box.fixed_to_viewport = fixed_to_viewport

	mut own_state := inherited_state
	// The parent decides this clip in layout space. The float's own sticky
	// displacement, effect and transform must remain inside it.
	if clip := box.clips().clip_decided_by_parent {
		own_state = tree.append(compatibility_clip_visual_data(box, *clip, BoxRadii{}), own_state)
	}
	has_transform := compatibility_box_has_own_transform_context(box)
	mut enters_3d_sorting_plane := false
	mut establishes_sorting_context := false
	mut extends_context := false
	if box.layout_handle != unsafe { nil } {
		node := unsafe { &Node(box.layout_handle) }
		// Participation affects a transform node only. A flat box with no
		// transform cannot create one, even inside a preserve-3d parent.
		if retain_flat_plane_checks || has_transform || node.computed_values().transform_style() != .flat {
			extends_context = node.establishes_or_extends_a_3d_rendering_context()
			participates := node.participates_in_a_3d_rendering_context()
			enters_3d_sorting_plane = participates || extends_context
			establishes_sorting_context = extends_context && !participates
		} else if flat_plane_diagnostics && platform.is_main_thread() && !reported_flat_plane_skip {
			reported_flat_plane_skip = true
			eprintln('VOX_FLAT_PLANE skipped ordinary box')
		}
	}
	if box.sticky_scroll_frame_index > 0 {
		own_state = tree.append(painting.ScrollVisualData{
			scroll_frame_index: box.sticky_scroll_frame_index
			is_sticky: true
			sticky_snap_scale: if box.snaps_background_rect { chromium_paint_pixel_scale(box.layout_handle) } else { 0 }
		}, own_state)
	}
	box.own_effects_visual_context_idx = 0
	box.own_transform_visual_context_idx = 0
	mut gfx_filter := box.filters().filter.to_gfx_filter(1.0)
	if filter := gfx_filter {
		// Replay filters an already transformed source. Use the target box's
		// CSS space, before any descendant SVG viewport or transform.
		gfx_filter = compatibility_transformed_css_filter(filter, box.paint_transform)
	}
	isolated_surface := box.chromium_compositor_surface
	has_effects := box.opacity < 1.0 || box.mix_blend_mode != .normal || gfx_filter != none || isolated_surface
	// Filter the source before applying the element's clips and masks. Final
	// opacity/blending/isolation must remain outside those clips so blending
	// still sees the element's real backdrop instead of a mask's transparent
	// intermediate surface.
	effects_inside_clips := gfx_filter != none && (box.clips().css_clip != none
		|| box.clips().clip_path != none || box.clips().svg_mask != none || box.clips().svg_clip != none)
	effects_data := painting.EffectsVisualData{
		opacity: box.opacity
		blend_mode: box.mix_blend_mode
		filter: gfx_filter
		isolated: isolated_surface
		backdrop_passthrough: isolated_surface && chromium_surface_passes_backdrop(box)
		svg_graphics_opacity: box.layout_handle != unsafe { nil }
			&& unsafe { &Node(box.layout_handle) }.is_svg_box()
	}
	if effects_inside_clips {
		// Keep a stable outer effect node even when its current opacity is 1 so
		// compositor opacity samples never get patched onto the inner filter.
		own_state = tree.append(painting.EffectsVisualData{
			opacity: effects_data.opacity
			blend_mode: effects_data.blend_mode
			isolated: effects_data.isolated
			svg_graphics_opacity: effects_data.svg_graphics_opacity
		}, own_state)
		box.own_effects_visual_context_idx = own_state
	} else if has_effects {
		own_state = tree.append(effects_data, own_state)
		box.own_effects_visual_context_idx = own_state
	}
	if has_transform {
		own_state = tree.append(painting.TransformVisualData{
			matrix: compatibility_painting_affine(box.own_paint_transform)
			matrix_4x4: box.own_paint_transform_4x4
			uses_matrix_4x4: box.uses_own_paint_transform_4x4
			establishes_sorting_context: establishes_sorting_context
			resets_backface_culling: enters_3d_sorting_plane
		}, own_state)
		box.own_transform_visual_context_idx = own_state
	} else if extends_context {
		// Preserve-3d needs an explicit plane even without a transform. A new
		// context keeps the cull state of the plane it is flattened into;
		// a participant only resets to that context's inherited state.
		own_state = tree.append(painting.TransformVisualData{
			establishes_sorting_context: establishes_sorting_context
			resets_backface_culling: true
		}, own_state)
	}
	mut plane_root_for_descendants := own_state
	if box.layout_handle != unsafe { nil } {
		node := unsafe { &Node(box.layout_handle) }
		computed := node.computed_values()
		if computed.backface_visibility() == .hidden && node.is_transformable() {
			own_state = tree.append(painting.BackfaceVisibilityVisualData{
				plane_root_index: inherited_plane_root
			}, own_state)
		}
		plane_root_for_descendants = if extends_context {
			inherited_plane_root
		} else {
			own_state
		}
	}
	if css_clip := box.clips().css_clip {
		own_state = tree.append(compatibility_clip_visual_data(box, *css_clip, BoxRadii{}), own_state)
	}
	if clip_path := box.clips().clip_path {
		own_state = tree.append(*clip_path, own_state)
	}
	if svg_mask := box.clips().svg_mask {
		own_state = tree.append(*svg_mask, own_state)
	}
	if svg_clip := box.clips().svg_clip {
		own_state = tree.append(*svg_clip, own_state)
	}
	if effects_inside_clips {
		own_state = tree.append(painting.EffectsVisualData{
			filter: gfx_filter
		}, own_state)
	}
	box.accumulated_visual_context_index = own_state
	if box.canvas().paints_canvas_background && box.own_scroll_frame_index > 0 {
		// The root paints the propagated body background outside its content
		// subtree. Scroll image layers with that subtree without moving the
		// canvas color or fixed backgrounds.
		box.canvas_background_scroll_context = tree.append(painting.ScrollVisualData{
			scroll_frame_index: box.own_scroll_frame_index
		}, own_state)
	}

	if box.decorations().background_images.any(it.attachment == 'fixed') {
		// CSS Transforms makes fixed backgrounds on transformed non-root boxes
		// behave as scroll backgrounds. Inspect the typed layout ancestors so SVG
		// transforms do not accidentally change the CSS rule.
		mut is_root_element := box.is_viewport_scroller
		mut has_transform_ancestor := false
		if box.layout_handle != unsafe { nil } {
			layout_node := unsafe { &Node(box.layout_handle) }
			is_root_element = layout_node.is_root_element()
			if !is_root_element {
				mut current := ?&Node(layout_node)
				for current != none {
					node := current or { break }
					if node.is_viewport() {
						break
					}
					if node.has_css_transform() {
						has_transform_ancestor = true
						break
					}
					current = node.parent()
				}
			}
		} else if !is_root_element {
			mut context_index := own_state
			for context_index > 0 {
				context_node := tree.node_at(context_index)
				if context_node.data is painting.TransformVisualData {
					has_transform_ancestor = true
					break
				}
				context_index = context_node.parent_index
			}
		}

		if !has_transform_ancestor {
			// Negate every scroll frame in the accumulated ancestor chain. The
			// resulting context is evaluated against the live scroll snapshot.
			mut fixed_context := own_state
			mut context_index := own_state
			for context_index > 0 {
				context_node := tree.node_at(context_index)
				if context_node.data is painting.ScrollVisualData {
					fixed_context = tree.append(painting.ScrollCompensationVisualData{
						scroll_frame_index: context_node.data.scroll_frame_index
					}, fixed_context)
				}
				context_index = context_node.parent_index
			}
			box.fixed_background_visual_context = fixed_context
		}
	}

	mut descendants_state := own_state
	if box.layout_handle != unsafe { nil } {
		node := unsafe { &Node(box.layout_handle) }
		computed := node.computed_values()
		if retain_flat_plane_checks || computed.perspective() != none {
			if perspective := compatibility_perspective_visual_data(box, computed) {
				descendants_state = tree.append(perspective, descendants_state)
			}
		}
	}
	if clip := box.overflow_clip {
		descendants_state = tree.append(compatibility_clip_visual_data(box, clip.rect,
			clip.corner_radii), descendants_state)
	}
	if box.own_scroll_frame_index > 0
		&& box.own_scroll_frame_index != box.sticky_scroll_frame_index {
		descendants_state = tree.append(painting.ScrollVisualData{
			scroll_frame_index: box.own_scroll_frame_index
		}, descendants_state)
	}
	box.accumulated_visual_context_for_descendants_idx = descendants_state
	box.plane_root_for_descendants_idx = plane_root_for_descendants

	for child_index := 0; child_index < box.children.len; child_index++ {
		mut child := unsafe { &box.children[child_index] }
		assign_compatibility_visual_contexts_with_coordinate_root(mut child, unsafe { box }, boxes_by_layout, coordinate_root, mut tree)
	}
}

fn paintable_box_point_to_device_pixels(point painting.Point, device_pixels_per_css_pixel f64) painting.Point {
	scale := f32(device_pixels_per_css_pixel)
	return painting.Point{
		x: f64(f32(point.x) * scale)
		y: f64(f32(point.y) * scale)
	}
}

fn paintable_box_point_to_css_pixels(point painting.Point, device_pixels_per_css_pixel f64) painting.Point {
	scale := f32(device_pixels_per_css_pixel)
	return painting.Point{
		x: css.CSSPixels.nearest_value_for(f64(f32(point.x) / scale)).to_double()
		y: css.CSSPixels.nearest_value_for(f64(f32(point.y) / scale)).to_double()
	}
}

// Coordinate and hit-test queries borrow the retained tree for the duration of
// the call. Passing its descriptor by value heap-promotes it when invoking the
// tree's reference-receiver methods, retaining a copy for every tested box.
// Direct translation of PaintableBox::transform_point_to_local(). The active
// bridge currently records its accumulated visual tree at one device pixel per
// CSS pixel, but retaining the scale conversion here preserves the source API
// and prevents callers from growing their own affine/scroll/clip shortcuts.
fn paintable_box_transform_point_to_local(box &BlockBox, screen_position painting.Point,
	device_pixels_per_css_pixel f64, tree &painting.AccumulatedVisualContextTree,
	snapshot painting.ScrollStateSnapshot) ?painting.Point {
	if box.accumulated_visual_context_index == 0 {
		return screen_position
	}
	device_position := paintable_box_point_to_device_pixels(screen_position, device_pixels_per_css_pixel)
	result := tree.transform_point_for_hit_test(box.accumulated_visual_context_index, device_position, snapshot) or { return none }
	return paintable_box_point_to_css_pixels(result, device_pixels_per_css_pixel)
}

// Direct translation of
// PaintableBox::transform_point_to_local_for_descendants(). Overflow clips and
// the box's own scroll frame are deliberately included only in this variant.
fn paintable_box_transform_point_to_local_for_descendants(box &BlockBox,
	screen_position painting.Point, device_pixels_per_css_pixel f64,
	tree &painting.AccumulatedVisualContextTree,
	snapshot painting.ScrollStateSnapshot) ?painting.Point {
	if box.accumulated_visual_context_for_descendants_idx == 0 {
		return screen_position
	}
	device_position := paintable_box_point_to_device_pixels(screen_position, device_pixels_per_css_pixel)
	result := tree.transform_point_for_hit_test(box.accumulated_visual_context_for_descendants_idx, device_position, snapshot) or {
		return none
	}
	return paintable_box_point_to_css_pixels(result, device_pixels_per_css_pixel)
}

// Direct translation of PaintableBox::transform_rect_to_viewport().
fn paintable_box_transform_rect_to_viewport(box &BlockBox, rect LayoutRect,
	device_pixels_per_css_pixel f64, tree &painting.AccumulatedVisualContextTree,
	snapshot painting.ScrollStateSnapshot) LayoutRect {
	return transform_rect_to_viewport_in_layout_coordinates(box.accumulated_visual_context_index,
		rect, device_pixels_per_css_pixel, box_layout_coordinate_scale(box), tree, snapshot)
}

fn transform_rect_to_viewport_in_layout_coordinates(context_index int, rect LayoutRect,
	device_pixels_per_css_pixel f64, layout_coordinate_scale f64,
	tree &painting.AccumulatedVisualContextTree, snapshot painting.ScrollStateSnapshot) LayoutRect {
	if context_index == 0 {
		return rect
	}
	scale := f32(device_pixels_per_css_pixel)
	device_rect := painting.Rect{
		x: f64(f32(rect.x) * scale)
		y: f64(f32(rect.y) * scale)
		width: f64(f32(rect.width) * scale)
		height: f64(f32(rect.height) * scale)
	}
	result := tree.transform_rect_to_viewport(context_index, device_rect, snapshot)
	inverse_scale := f32(1) / scale
	if layout_coordinate_scale != 1 {
		// Layout is already quantized in physical pixels. Keep the inverse
		// viewport transform's CSS precision (and fractional author transforms).
		return LayoutRect{
			x: f64(f32(result.x) * inverse_scale)
			y: f64(f32(result.y) * inverse_scale)
			width: f64(f32(result.width) * inverse_scale)
			height: f64(f32(result.height) * inverse_scale)
		}
	}
	return LayoutRect{
		x: css.CSSPixels.nearest_value_for(f64(f32(result.x) * inverse_scale)).to_double()
		y: css.CSSPixels.nearest_value_for(f64(f32(result.y) * inverse_scale)).to_double()
		width: css.CSSPixels.nearest_value_for(f64(f32(result.width) * inverse_scale)).to_double()
		height: css.CSSPixels.nearest_value_for(f64(f32(result.height) * inverse_scale)).to_double()
	}
}

// Direct translation of PaintableBox::inverse_transform_point(). Scroll and
// clip nodes are ignored by AccumulatedVisualContextTree, as they are upstream.
fn paintable_box_inverse_transform_point(box &BlockBox, screen_position painting.Point,
	device_pixels_per_css_pixel f64, tree &painting.AccumulatedVisualContextTree) painting.Point {
	if box.accumulated_visual_context_index == 0 {
		return screen_position
	}
	device_position := paintable_box_point_to_device_pixels(screen_position, device_pixels_per_css_pixel)
	result := tree.inverse_transform_point(box.accumulated_visual_context_index, device_position)
	return paintable_box_point_to_css_pixels(result, device_pixels_per_css_pixel)
}

// Direct translation of PaintableBox::transform_to_local_coordinates().
fn paintable_box_transform_to_local_coordinates(box &BlockBox,
	screen_position painting.Point, device_pixels_per_css_pixel f64,
	tree &painting.AccumulatedVisualContextTree,
	snapshot painting.ScrollStateSnapshot) painting.Point {
	return paintable_box_transform_point_to_local(box, screen_position, device_pixels_per_css_pixel, tree, snapshot) or { screen_position }
}

fn viewport_assign_accumulated_visual_contexts(target voidptr) {
	mut result := viewport_layout_result(target)
	// Refreshing the snapshot also assigns its new visual contexts.
	if refresh_document_paint_tree_if_needed(mut result) { return }
	rebuild_compatibility_visual_contexts(mut result)
}

// Compositor-only samples ask Document for this narrower update. Applying the
// pending paint-style refresh patches the sampled values into the existing
// tree, or rebuilds it if a sample changed the tree's shape.
fn viewport_refresh_compositor_visual_contexts(target voidptr) {
	mut result := viewport_layout_result(target)
	refresh_document_paint_tree_if_needed(mut result)
}

fn rebuild_compatibility_visual_contexts(mut result DocumentLayoutResult) {
	result.ensure_boxes_by_layout_cache()
	mut storage := result.paint_tree_storage
	if storage != unsafe { nil } {
		// Recordings can borrow filter and clip data from these contexts.
		// The scene already retains this exact paint tree until its last reader.
		entry := storage.arena.enter()
		defer { storage.arena.leave(entry) }
		if storage.arena.contains(result.visual_context_tree.nodes.data) {
			result.scroll_state.clear()
			result.visual_context_tree.nodes.trim(1)
		} else {
			result.scroll_state = painting.ScrollState{}
			result.visual_context_tree = painting.new_accumulated_visual_context_tree()
		}
		build_compatibility_visual_contexts(mut result, mut storage.scroll_frame_boxes)
		return
	}
	result.scroll_state = painting.ScrollState{}
	result.visual_context_tree = painting.new_accumulated_visual_context_tree()
	mut boxes_by_scroll_frame := []&BlockBox{}
	build_compatibility_visual_contexts(mut result, mut boxes_by_scroll_frame)
}

fn build_compatibility_visual_contexts(mut result DocumentLayoutResult,
	mut boxes_by_scroll_frame []&BlockBox) {
	// ScrollState appends indices in traversal order, starting after its sentinel.
	boxes_by_scroll_frame.clear()
	boxes_by_scroll_frame << unsafe { &BlockBox(nil) }
	assign_compatibility_scroll_frames(mut result.paint_tree, result.box_index.last, mut boxes_by_scroll_frame, mut result.scroll_state)
	mut coordinate_root := 0
	if result.document.layout_coordinate_scale() != 1 {
		coordinate_root = result.visual_context_tree.append(painting.TransformVisualData{
			matrix: compatibility_painting_affine(layout_to_css_transform(result.document))
		}, 0)
	}
	stage := processmetrics.begin_thread_instruction_substage('visual_context_assignment')
	assign_compatibility_visual_contexts_with_coordinate_root(mut result.paint_tree, none, result.box_index.last, coordinate_root, mut result.visual_context_tree)
	stage.finish()
	result.needs_accumulated_visual_contexts = false
}

fn viewport_selection(target voidptr) ?&dom.Selection {
	return viewport_layout_result(target).document.get_selection()
}

fn reset_layout_selection_states(node &dom.LayoutNode) {
	for paintable in node.paintables() {
		mut mutable_paintable := unsafe { &dom.Paintable(paintable) }
		mutable_paintable.set_selection_state(.none)
	}
	for child in node.children_ {
		reset_layout_selection_states(child)
	}
}

fn viewport_reset_selection_states(target voidptr) {
	result := viewport_layout_result(target)
	viewport := result.document.layout_node() or { return }
	root := viewport.root_layout_node() or { return }
	reset_layout_selection_states(root)
}

fn set_node_selection_state(node &dom.Node, state dom.SelectionState) {
	if paintable := node.unsafe_paintable() {
		mut mutable_paintable := unsafe { &dom.Paintable(paintable) }
		mutable_paintable.set_selection_state(state)
	}
}

// Painting::ViewportPaintable::recompute_selection_states(), translated in
// source order. The DOM paintable handles point at the paintables committed by
// LayoutState, including the exact text-node endpoints used by Range.
fn viewport_recompute_selection_states(target voidptr, range &dom.Range) {
	result := viewport_layout_result(target)
	viewport := result.document.layout_node() or { return }
	root := viewport.root_layout_node() or { return }
	reset_layout_selection_states(root)

	start_container := range.start_container()
	end_container := range.end_container()
	if start_container == end_container {
		if range.start_offset() == range.end_offset() {
			return
		}
		if start_container.is_text() && !start_container.is_inert() {
			set_node_selection_state(start_container, .start_and_end)
			return
		}
	}

	if !start_container.is_inert() {
		set_node_selection_state(start_container, if start_container.is_text() {
			.start
		} else {
			.full
		})
	}

	mut start_at := start_container.child_at_index(range.start_offset())
	if start_at == none {
		if last_child := start_container.last_child() {
			start_at = last_child.next_in_pre_order(none)
		} else {
			start_at = start_container.next_in_pre_order(none)
		}
	}
	stop_at := end_container.child_at_index(range.end_offset())
	mut current := start_at
	for current != none {
		node := current or { break }
		if stop_node := stop_at {
			if node == stop_node {
				break
			}
		}
		if node == end_container && !end_container.has_children() {
			break
		}
		if !node.is_inert() {
			set_node_selection_state(node, .full)
		}
		current = node.next_in_pre_order(end_container)
	}

	if !end_container.is_inert() && end_container.is_text() {
		set_node_selection_state(end_container, .end)
	}
}

// Range::get_client_rects() asks the retained line fragments for precisely the
// selected glyph span, then maps each fragment through its containing block's
// accumulated visual context. This keeps DOM independent of Layout/Painting
// while sharing the same transforms and live scroll offsets as display replay.
fn viewport_text_range_rects(target voidptr, text_node &dom.Node, state dom.SelectionState,
	start_offset int, end_offset int) []dom.DOMRect {
	mut result := viewport_layout_result(target)
	restore_complete_paint_projection(mut result)
	mut rects := []dom.DOMRect{}
	collect_text_range_rects(result.paint_tree, text_node, dom_selection_state_to_painting(state),
		start_offset, end_offset, result.document.device_pixels_per_css_pixel(),
		result.visual_context_tree, result.scroll_state_snapshot, mut rects)
	return rects
}

fn collect_text_range_rects(box &BlockBox, text_node &dom.Node,
	state painting.SelectionState, start_offset int, end_offset int,
	device_pixels_per_css_pixel f64, tree &painting.AccumulatedVisualContextTree,
	snapshot painting.ScrollStateSnapshot, mut rects []dom.DOMRect) {
	for line in box.lines {
		for fragment in line.fragments {
			if fragment.layout_handle == unsafe { nil } {
				continue
			}
			layout_node := unsafe { &Node(fragment.layout_handle) }
			fragment_dom_node := layout_node.dom_node() or { continue }
			if voidptr(fragment_dom_node) != voidptr(text_node) {
				continue
			}
			_ := fragment.paintable_fragment.compute_selection_offsets(state, start_offset,
				end_offset) or { continue }
			range_rect := fragment.paintable_fragment.range_rect(state, start_offset, end_offset)
			transformed := paintable_box_transform_rect_to_viewport(box, LayoutRect{
				x: range_rect.x
				y: range_rect.y
				width: range_rect.width
				height: range_rect.height
			}, device_pixels_per_css_pixel, tree, snapshot)
			rects << dom.DOMRect.construct_impl(transformed.x, transformed.y, transformed.width,
				transformed.height)
		}
	}
	for child in box.children {
		collect_text_range_rects(child, text_node, state, start_offset, end_offset,
			device_pixels_per_css_pixel, tree, snapshot, mut rects)
	}
}

fn visual_context_index_for_layout_handle(box &BlockBox, layout_handle voidptr) ?int {
	if box.layout_handle == layout_handle {
		return box.accumulated_visual_context_index
	}
	for index in 0 .. box.children.len {
		if found := visual_context_index_for_layout_handle(&box.children[index], layout_handle) {
			return found
		}
	}
	return none
}

fn (mut result DocumentLayoutResult) indexed_visual_context_for_layout_handle(layout_handle voidptr) ?int {
	if os.getenv('VOX_DISABLE_VISUAL_CONTEXT_INDEX') != '' {
		return visual_context_index_for_layout_handle(result.paint_tree, layout_handle)
	}
	result.ensure_boxes_by_layout_cache()
	box := result.first_transport_box(u64(layout_handle)) or { return none }
	if os.getenv('VOX_VISUAL_CONTEXT_INDEX_DIAGNOSTICS') != '' {
		eprintln('Vox client geometry: indexed visual context')
	}
	return box.accumulated_visual_context_index
}

// Inline boxes and text have no retained box of their own. Upstream assigns such
// paintables their containing paintable box's descendants context
// (ViewportPaintable::assign_accumulated_visual_contexts), which carries that
// box's scroll offset and, in device-pixel layout, the viewport's CSS scale.
fn (mut result DocumentLayoutResult) client_rect_visual_context(layout_handle voidptr) ?int {
	if index := result.indexed_visual_context_for_layout_handle(layout_handle) {
		return index
	}
	result.ensure_boxes_by_layout_cache()
	mut current := unsafe { &Node(layout_handle) }.parent()
	for {
		ancestor := current or { break }
		if box := result.first_transport_box(u64(voidptr(ancestor))) {
			return box.accumulated_visual_context_for_descendants_idx
		}
		current = ancestor.parent()
	}
	return none
}

fn layout_rects_in_css_pixels(rects []dom.CSSPixelRect_, scale f64) []dom.CSSPixelRect_ {
	if scale == 1 { return rects.clone() }
	return rects.map(dom.CSSPixelRect_{
		x_: it.x_ / scale
		y_: it.y_ / scale
		width_: it.width_ / scale
		height_: it.height_ / scale
	})
}

fn viewport_transform_client_rects(target voidptr, node &dom.Node,
	rects []dom.CSSPixelRect_) []dom.CSSPixelRect_ {
	mut result := viewport_layout_result(target)
	// Without any visual context, still report CSS pixels rather than the
	// device-pixel layout coordinates of a scaled document.
	scale := result.document.layout_coordinate_scale()
	layout_node := node.layout_node() or { return layout_rects_in_css_pixels(rects, scale) }
	layout_handle := layout_node.real_layout_handle()
	if layout_handle == unsafe { nil } {
		return layout_rects_in_css_pixels(rects, scale)
	}
	if result.paint_projection_incomplete && result.retained_box_for_layout(layout_handle) == none {
		restore_complete_paint_projection(mut result)
	}
	// SVG geometry is stored in user units, not the HTML layout coordinate
	// space. Apply its viewport/element CTM before the shared visual contexts
	// map the result back to CSS pixels (including native display scaling).
	mut source_rects := unsafe { rects }
 source := unsafe { &Node(layout_handle) }
 if source.is_inline_node() && !source.is_atomic_inline() {
  pieces := inline_client_piece_rects(source,result.state)
  if pieces.len > 0 { source_rects = pieces.clone() }
 }
	if box := result.retained_box_for_layout(layout_handle) {
		if box.has_svg_path() {
			bounds := svg_transformed_hit_bounds(box.svg_data.bounding_box,
				normalized_affine(box.svg_path().path_transform))
			source_rects = [dom.CSSPixelRect_{
				x_: bounds.x
				y_: bounds.y
				width_: bounds.width
				height_: bounds.height
			}]
		}
	}
	context_index := result.client_rect_visual_context(layout_handle) or {
		return layout_rects_in_css_pixels(source_rects, scale)
	}
	mut transformed_rects := []dom.CSSPixelRect_{cap: source_rects.len}
	for rect in source_rects {
		transformed := transform_rect_to_viewport_in_layout_coordinates(context_index, LayoutRect{
			x: rect.x_
			y: rect.y_
			width: rect.width()
			height: rect.height()
		}, result.document.device_pixels_per_css_pixel(), result.document.layout_coordinate_scale(), result.visual_context_tree,
			result.scroll_state_snapshot)
		transformed_rects << dom.CSSPixelRect_{
			x_: transformed.x
			y_: transformed.y
			width_: transformed.width
			height_: transformed.height
		}
	}
	return transformed_rects
}

fn viewport_set_needs_repaint(target voidptr) {
	mut result := viewport_layout_result(target)
	result.needs_repaint = true
	// ViewportPaintable inherits PaintableBox upstream. Its repaint override
	// invalidates its own phase vectors (and anonymous paintable children) before
	// forwarding to Document. Keep document-level repaint separate: that path
	// preserves every PaintableBox cache.
	viewport_invalidate_box_paint_cache(mut result, result.paint_tree)
	mut document := unsafe { &dom.Document(result.document) }
	document.invalidate_display_list()
}

fn viewport_document_set_needs_repaint(target voidptr) {
	mut result := viewport_layout_result(target)
	result.needs_repaint = true
}

// Paintable::set_needs_repaint() forwards through Document, while the
// PaintableBox override first clears its own phase cache and those of direct
// anonymous paintable children. DOM's wrapper retains the source Layout::Node
// identity so this downstream callback can perform the same targeted work.
fn layout_paintable_set_needs_repaint(target voidptr, layout_handle voidptr, should_invalidate_display_list dom.InvalidateDisplayList) {
	mut result := viewport_layout_result(target)
	result.needs_repaint = true
	if should_invalidate_display_list != .no {
		viewport_invalidate_layout_paint_cache(mut result, layout_handle)
	}
	// Scroll snapshots are lowered into this port's paint-command list, so `No`
	// still discards that list while retaining the independent hit-test plan.
	mut document := unsafe { &dom.Document(result.document) }
	document.needs_repaint = true
	document.invalidate_display_list()
	if should_invalidate_display_list == .paint_commands_and_hit_test_list {
		viewport_invalidate_hit_test_display_list(target)
	}
}

// Painting::push_replaced_image_paint_facts() and set_needs_repaint(PaintCommands)
// for an image box whose new contents cannot change its used size. Its retained
// paint box keeps the source URL and natural size recorded at layout; refresh
// them in place. The checked form also permits a new source when committed
// positioned geometry depends only on an unchanged natural aspect ratio.
fn layout_paintable_image_contents_changed(target voidptr, layout_handle voidptr) bool {
	return layout_paintable_image_contents_changed_with_geometry_check(target, layout_handle, false)
}

fn layout_paintable_image_contents_changed_with_geometry_check(target voidptr, layout_handle voidptr, check_geometry bool) bool {
	if layout_handle == unsafe { nil } {
		return false
	}
	mut result := viewport_layout_result(target)
	source_node := unsafe { &Node(layout_handle) }
	image_box := source_node.as_image_box() or { return false }
	mut box := result.retained_box_for_layout(layout_handle) or { return false }
	paintable := box.media().replaced_image_paintable or { return false }
	if paintable.is_svg_image || box.media().is_svg_image || image_box.svg_image_document() != none {
		return false
	}
	independent_size := check_geometry
		&& (positioned_image_geometry_is_independent_of_natural_size(source_node, result.state)
		|| image_geometry_is_fixed_by_style(source_node))
	if check_geometry {
		if !independent_size
			&& !positioned_image_geometry_is_independent_of_natural_width(source_node, result.state) {
			return false
		}
		dom_node := source_node.dom_node() or { return false }
		element := dom_node.as_element() or { return false }
		if available_html_svg_image_document(element) != none { return false }
		new_size := available_html_image_natural_size(element) or { return false }
		if !independent_size {
			previous_size := paintable.intrinsic_size or { return false }
			if !positioned_image_natural_ratios_match(previous_size, new_size) { return false }
		}
	}
	mut mutable_image_box := unsafe { &ImageBox(image_box) }
	if check_geometry { mutable_image_box.reset_cached_intrinsic_sizes() }
	mutable_image_box.reset_for_relayout()
	if mutable_image_box.svg_image_document() != none {
		return false
	}
	source := mutable_image_box.source()
	source_url := source_node.document().encoding_parse_and_serialize_url(source) or { source }
	if check_geometry && !independent_size {
		previous_size := paintable.intrinsic_size or { return false }
		if !positioned_image_natural_ratios_match(previous_size, mutable_image_box.natural_size()) {
			return false
		}
	} else if !check_geometry && source_url != box.media().replaced_image_url {
		return false
	}
	box.media_data = retained_block_box_media(BlockBoxMediaData{
		...*box.media()
		replaced_image_url: source_url
		replaced_image_bitmap: mutable_image_box.replaced_image_bitmap()
		replaced_image_paintable: &painting.ImagePaintable{
			...*paintable
			intrinsic_size: mutable_image_box.natural_size()
			broken_image_fallback_scale: chromium_broken_image_fallback_scale(source_node)
		}
	})
	note_fixed_image_repaint(result.state, source_node)
	layout_paintable_set_needs_repaint(target, layout_handle, .paint_commands)
	if independent_size {
		if css_ratio_image_diagnostics && source_node.computed_values().height().is_auto() {
			eprintln('Vox CSS ratio image repaint')
		}
		report_positioned_definite_image_reuse()
	} else if check_geometry { report_positioned_image_ratio_reuse() }
	return true
}

fn compatibility_cursor_rect_for_layout_handle(box &BlockBox, layout_handle voidptr,
	offset int) ?painting.Rect {
	for line in box.lines {
		for fragment in line.fragments {
			if fragment.layout_handle != layout_handle {
				continue
			}
			start := fragment.paintable_fragment.start_offset
			end := fragment.paintable_fragment.source_end_offset()
			if offset >= start && offset <= end {
				return fragment.paintable_fragment.range_rect(.start_and_end, offset, offset)
			}
		}
	}
	for child in box.children {
		if rect := compatibility_cursor_rect_for_layout_handle(child, layout_handle, offset) {
			return rect
		}
	}
	return none
}

fn compatibility_cursor_rect_in_box(box &BlockBox, offset int) ?painting.Rect {
	for line in box.lines {
		for fragment in line.fragments {
			start := fragment.paintable_fragment.start_offset
			end := fragment.paintable_fragment.source_end_offset()
			if offset >= start && offset <= end {
				return fragment.paintable_fragment.range_rect(.start_and_end, offset, offset)
			}
		}
	}
	for child in box.children {
		if rect := compatibility_cursor_rect_in_box(child, offset) {
			return rect
		}
	}
	return none
}

fn compatibility_absolute_padding_box_rect(box &BlockBox) LayoutRect {
	if box.is_viewport_scroller {
		return LayoutRect{ width: box.canvas().viewport_width, height: box.canvas().viewport_height }
	}
	return LayoutRect{
		x: box.x - box.padding.left
		y: box.y - box.padding.top
		width: box.width + box.padding.left + box.padding.right
		height: box.height + box.padding.top + box.padding.bottom
	}
}

fn compatibility_scroll_box_to_rect(mut result DocumentLayoutResult, box &BlockBox,
	rect painting.Rect, scroll_block_direction bool, writing_mode css.WritingMode,
	synthetic_scroll_container bool) {
	scrollport := compatibility_absolute_padding_box_rect(box)
	mut current_x := 0.0
	mut current_y := 0.0
	mut paintable_box := ?&dom.PaintableBox(none)
	if box.is_viewport_scroller {
		viewport := result.document.layout_viewport_rect()
		current_x = viewport.x
		current_y = viewport.y
	} else if box.layout_handle != unsafe { nil } {
		layout_node := unsafe { &Node(box.layout_handle) }
		if dom_node := layout_node.dom_node() {
			paintable_box = dom_node.paintable_box()
			if value := paintable_box {
				current := value.scroll_offset()
				current_x = current.x() * result.document.layout_coordinate_scale()
				current_y = current.y() * result.document.layout_coordinate_scale()
			}
		}
	}
	cursor_rect := if !scroll_block_direction {
		if writing_mode == .horizontal_tb {
			painting.Rect{
				x: rect.x
				y: scrollport.y + current_y
				width: rect.width
				height: scrollport.height
			}
		} else {
			painting.Rect{
				x: scrollport.x + current_x
				y: rect.y
				width: scrollport.width
				height: rect.height
			}
		}
	} else {
		rect
	}
	mut target_x := current_x
	mut target_y := current_y
	content_left := cursor_rect.x - scrollport.x
	content_top := cursor_rect.y - scrollport.y
	content_right := content_left + cursor_rect.width
	content_bottom := content_top + cursor_rect.height
	if content_right > current_x + scrollport.width {
		target_x = content_right - scrollport.width
	} else if content_left < current_x {
		target_x = content_left
	}
	if content_bottom > current_y + scrollport.height {
		target_y = content_bottom - scrollport.height
	} else if content_top < current_y {
		target_y = content_top
	}
	requested := dom.CSSPixelPoint_{ x_: target_x / result.document.layout_coordinate_scale(), y_: target_y / result.document.layout_coordinate_scale() }
	if box.is_viewport_scroller {
		if navigable := result.document.navigable() {
			navigable.perform_scroll_of_viewport_scrolling_box(requested)
		}
	} else if synthetic_scroll_container && box.layout_handle != unsafe { nil } {
		layout_node := unsafe { &Node(box.layout_handle) }
		if dom_node := layout_node.dom_node() {
			if mut element := dom_node.as_element() {
				element.set_scroll_offset(none, requested)
			}
		}
	} else if mut value := paintable_box {
		value.set_scroll_offset(requested)
	}
}

// Paintable::scroll_ancestor_to_offset_into_view(). The retained text fragment
// supplies the cursor rectangle; the typed containing-block chain selects the
// first box with scrollable overflow, including overflow:hidden containers.
fn layout_paintable_scroll_ancestor_to_offset_into_view(target voidptr, layout_handle voidptr,
	offset int) {
	if layout_handle == unsafe { nil } {
		return
	}
	mut result := viewport_layout_result(target)
	source_node := unsafe { &Node(layout_handle) }
	mut form_text_control := false
	mut input_text_control := false
	if dom_node := source_node.dom_node() {
		if element := dom_node.as_element() {
			form_text_control = element.is_html_element()
				&& element.local_name() in ['input', 'textarea']
			input_text_control = element.is_html_element() && element.local_name() == 'input'
		}
	}
	cursor_rect := if form_text_control {
		source_box := result.retained_box_for_layout(layout_handle) or { return }
		compatibility_cursor_rect_in_box(source_box, offset) or { return }
	} else {
		compatibility_cursor_rect_for_layout_handle(result.paint_tree, layout_handle, offset) or {
			return
		}
	}
	mut containing_block := if form_text_control {
		source_node.as_box()
	} else {
		source_node.containing_block()
	}
	for containing_block != none {
		ancestor := containing_block or { break }
		mut ancestor_box := ?&BlockBox(none)
		if ancestor.is_viewport() {
			ancestor_box = &result.paint_tree
		} else if box := result.retained_box_for_layout(voidptr(ancestor)) {
			ancestor_box = box
		}
		if box := ancestor_box {
			// The compact bridge exposes a text input's anonymous editor through
			// the host paintable, so the host is its scroll container even though
			// `overflow: auto` belongs to the internal editor in the DOM tree.
			input_editor_scroll_container := input_text_control
				&& voidptr(ancestor) == voidptr(source_node)
			if box.has_scrollable_overflow || ancestor.is_viewport() || input_editor_scroll_container {
				compatibility_scroll_box_to_rect(mut result, box, cursor_rect,
					!input_text_control, source_node.computed_values().writing_mode(),
					input_editor_scroll_container)
				return
			}
		}
		containing_block = ancestor.containing_block()
	}
}

// Paintable::box_type_agnostic_position(). Boxes report their content origin;
// inline paintables fall back to the first fragment in their line container.
fn layout_paintable_box_type_agnostic_position(target voidptr,
	layout_handle voidptr) dom.CSSPixelPoint_ {
	if layout_handle == unsafe { nil } {
		return dom.CSSPixelPoint_{}
	}
	mut result := viewport_layout_result(target)
	if box := result.retained_box_for_layout(layout_handle) {
		return dom.CSSPixelPoint_{ x_: box.x, y_: box.y }
	}
	source_node := unsafe { &Node(layout_handle) }
	containing_block := source_node.containing_block() or { return dom.CSSPixelPoint_{} }
	box := result.retained_box_for_layout(voidptr(containing_block)) or { return dom.CSSPixelPoint_{} }
	for line in box.lines {
		if line.fragments.len > 0 {
			rect := line.fragments[0].paintable_fragment.absolute_rect()
			return dom.CSSPixelPoint_{ x_: rect.x, y_: rect.y }
		}
	}
	// An empty inline has no fragment of its own. Its containing block's
	// content origin is the only committed position until adjacent fragments
	// supply a more specific inline coordinate.
	return dom.CSSPixelPoint_{ x_: box.x, y_: box.y }
}

fn layout_paintable_inverse_transform_point(target voidptr, layout_handle voidptr,
	point dom.CSSPixelPoint_) dom.CSSPixelPoint_ {
	if layout_handle == unsafe { nil } { return point }
	mut result := viewport_layout_result(target)
	mut node := unsafe { &Node(layout_handle) }
	for {
		if box := result.retained_box_for_layout(voidptr(node)) {
			transformed := paintable_box_inverse_transform_point(box, painting.Point{point.x(), point.y()},
				result.document.device_pixels_per_css_pixel(), result.visual_context_tree)
			return dom.CSSPixelPoint_{x_: transformed.x, y_: transformed.y}
		}
		containing_block := node.containing_block() or { return point }
		node = unsafe { &Node(containing_block) }
	}
	return point
}

fn viewport_invalidate_layout_paint_cache(mut result DocumentLayoutResult, layout_handle voidptr) {
	if layout_handle == unsafe { nil } {
		return
	}
	source_node := unsafe { &Node(layout_handle) }
	mut invalid_layout_handles := map[u64]bool{}
	if source_node.is_box() {
		invalid_layout_handles[u64(layout_handle)] = true
	}
	if containing_block := source_node.containing_block() {
		invalid_layout_handles[u64(voidptr(unsafe { &Node(containing_block) }))] = true
	}
	// The root records the body's propagated background. A root style change
	// can also change whether the body paints its own background, so keep both
	// retained phase caches in step with that relationship.
	if styled := source_node.as_node_with_style() {
		if source_node.is_body() && styled.body_background_is_propagated_to_root() {
			if root := source_node.document().document_element() {
				if layout_node := root.as_node().unsafe_layout_node() {
					invalid_layout_handles[u64(layout_node.real_layout_handle())] = true
				}
			}
		} else if source_node.is_root_element() {
			if body := source_node.document().body() {
				if layout_node := unsafe { &dom.Element(body) }.as_node().unsafe_layout_node() {
					invalid_layout_handles[u64(layout_node.real_layout_handle())] = true
				}
			}
		}
	}
	for entry in result.paint_order {
		if u64(entry.box.layout_handle) in invalid_layout_handles {
			viewport_invalidate_box_paint_cache(mut result, entry.box)
		}
	}
}

fn viewport_sync_cursor_paint_cache(mut result DocumentLayoutResult) {
	mut layout_handle := unsafe { nil }
	mut offset := 0
	mut visible := false
	if position := result.document.cursor_position() {
		if node := position.node() {
			if paintable := node.unsafe_paintable() {
				layout_handle = paintable.layout_handle
				offset = position.offset()
				if navigable := result.document.navigable() {
					visible = navigable.is_focused() && result.document.shows_focus_state()
						&& result.document.get_cursor_blink_state()
				}
			}
		}
	}

	if !result.cursor_cache_initialized {
		result.cursor_cache_layout_handle = layout_handle
		result.cursor_cache_offset = offset
		result.cursor_cache_visible = visible
		result.cursor_cache_initialized = true
		return
	}
	if result.cursor_cache_layout_handle == layout_handle
		&& result.cursor_cache_offset == offset && result.cursor_cache_visible == visible {
		return
	}

	viewport_invalidate_layout_paint_cache(mut result, result.cursor_cache_layout_handle)
	if layout_handle != result.cursor_cache_layout_handle {
		viewport_invalidate_layout_paint_cache(mut result, layout_handle)
	}
	result.cursor_cache_layout_handle = layout_handle
	result.cursor_cache_offset = offset
	result.cursor_cache_visible = visible
}

fn collect_box_and_anonymous_descendants(box &BlockBox, mut targets map[u64]bool) {
	targets[u64(voidptr(box))] = true
	for child_index := 0; child_index < box.children.len; child_index++ {
		child := unsafe { &box.children[child_index] }
		if child.node_id == 0 {
			collect_box_and_anonymous_descendants(child, mut targets)
		}
	}
}

// StackingContext::paint_node() deliberately skips its retained phase cache
// for a box with a fixed background context. Context indices and the initial
// containing-block positioning area can change independently of that box's
// own repaint bit when an ancestor transform changes.
fn viewport_invalidate_fixed_background_paint_caches(mut result DocumentLayoutResult) {
	if !result.paint_phase_cache_valid || result.paint_phase_entry_valid.len != result.paint_order.len {
		return
	}
	if !disable_viewport_entry_candidates {
		candidates := viewport_entry_candidates(mut result)
		for index in candidates.fixed_backgrounds {
			viewport_invalidate_fixed_background_entry(mut result, index)
		}
		return
	}
	for index, entry in result.paint_order {
		if !entry.box.decorations().background_images.any(it.attachment == 'fixed') {
			continue
		}
		viewport_invalidate_fixed_background_entry(mut result, index)
	}
}

fn viewport_invalidate_fixed_background_entry(mut result DocumentLayoutResult, index int) {
	if !result.paint_phase_entry_valid[index] { return }
	for phase in 0 .. compatibility_paint_phase_count {
		bucket := index * compatibility_paint_phase_count + phase
		result.paint_phase_command_count -= result.paint_phase_commands[bucket].len
		clear_paint_phase_bucket(mut result.paint_phase_commands[bucket])
	}
	result.paint_phase_entry_valid[index] = false
}

fn viewport_invalidate_box_paint_cache(mut result DocumentLayoutResult, box &BlockBox) {
	if !result.paint_phase_cache_valid || result.paint_phase_entry_valid.len != result.paint_order.len {
		return
	}
	mut targets := map[u64]bool{}
	collect_box_and_anonymous_descendants(box, mut targets)
	for index, entry in result.paint_order {
		if u64(voidptr(entry.box)) !in targets || !result.paint_phase_entry_valid[index] {
			continue
		}
		for phase in 0 .. compatibility_paint_phase_count {
			bucket := index * compatibility_paint_phase_count + phase
			result.paint_phase_command_count -= result.paint_phase_commands[bucket].len
			clear_paint_phase_bucket(mut result.paint_phase_commands[bucket])
		}
		result.paint_phase_entry_valid[index] = false
	}
}

fn viewport_invalidate_all_paint_caches(target voidptr) {
	mut result := viewport_layout_result(target)
	result.drop_display_list_scene()
	clear_phase_command_storage(mut result.paint_phase_commands)
	result.paint_phase_command_count = 0
	result.paint_phase_cache_valid = false
	result.paint_phase_entry_valid.clear()
	result.needs_repaint = true
}

struct CompatibilityFlattenedVisualContext {
mut:
	sticky_y        f64
	sticky_scale    f64
	transform       [6]f64 = [f64(1), 0, 0, 1, 0, 0]!
	matrix_4x4      css.FloatMatrix4x4
	backface_culled bool
	backface_culled_outside_sorting_context bool
	has_clip        bool
	clip            LayoutRect
	clips           []PaintClip
	clip_list       &PaintClipList = unsafe { nil }
	layers          []PaintVisualLayer
	layer_list      &PaintVisualLayerList = unsafe { nil }
	group_opacity   f64 = 1.0
}

fn compatibility_affine_map_rect(matrix [6]f64, rect LayoutRect) LayoutRect {
	resolved := normalized_affine(matrix)
	// Corner order and min/max folding match the original point list exactly;
	// fixed arrays keep this per-clip helper off the collector.
	xs := [resolved[0] * rect.x + resolved[2] * rect.y + resolved[4],
		resolved[0] * (rect.x + rect.width) + resolved[2] * rect.y + resolved[4],
		resolved[0] * (rect.x + rect.width) + resolved[2] * (rect.y + rect.height) + resolved[4],
		resolved[0] * rect.x + resolved[2] * (rect.y + rect.height) + resolved[4]]!
	ys := [resolved[1] * rect.x + resolved[3] * rect.y + resolved[5],
		resolved[1] * (rect.x + rect.width) + resolved[3] * rect.y + resolved[5],
		resolved[1] * (rect.x + rect.width) + resolved[3] * (rect.y + rect.height) + resolved[5],
		resolved[1] * rect.x + resolved[3] * (rect.y + rect.height) + resolved[5]]!
	mut left := xs[0]
	mut top := ys[0]
	mut right := left
	mut bottom := top
	for index in 1 .. 4 {
		left = math.min(left, xs[index])
		top = math.min(top, ys[index])
		right = math.max(right, xs[index])
		bottom = math.max(bottom, ys[index])
	}
	return LayoutRect{left, top, right - left, bottom - top}
}

fn compatibility_intersect_rects(first LayoutRect, second LayoutRect) LayoutRect {
	left := math.max(first.x, second.x)
	top := math.max(first.y, second.y)
	right := math.min(first.x + first.width, second.x + second.width)
	bottom := math.min(first.y + first.height, second.y + second.height)
	if right <= left || bottom <= top {
		return LayoutRect{}
	}
	return LayoutRect{left, top, right - left, bottom - top}
}

fn compatibility_box_radii(radii painting.CornerRadii) BoxRadii {
	return BoxRadii{
		top_left: CornerRadius{f64(radii.top_left.horizontal), f64(radii.top_left.vertical)}
		top_right: CornerRadius{f64(radii.top_right.horizontal), f64(radii.top_right.vertical)}
		bottom_right: CornerRadius{f64(radii.bottom_right.horizontal), f64(radii.bottom_right.vertical)}
		bottom_left: CornerRadius{f64(radii.bottom_left.horizontal), f64(radii.bottom_left.vertical)}
	}
}

pub const compatibility_clip_path_segment_stride = 12

fn compatibility_clip_path_kind(kind painting.ClipPathSegmentKind) f32 {
	return match kind {
		.move_to { 0 }
		.line_to { 1 }
		.quadratic_bezier_curve_to { 2 }
		.cubic_bezier_curve_to { 3 }
		.elliptical_arc_to { 4 }
		.close_path { 5 }
	}
}

// Use the same tangent points as rounded masks when replay needs the
// individual straight edges of an overflow clip.
pub fn compatibility_rounded_clip_path(rect painting.Rect, radii BoxRadii) []f32 {
	mut segments := []painting.ClipPathSegment{cap: 10}
	append_rounded_mask_rect(mut segments, rect, rect, normalize_box_radii(radii, rect.width, rect.height))
	return compatibility_pack_clip_path_segments(painting.ClipPathVisualData{segments: segments})
}

pub fn compatibility_pack_clip_path_segments(clip painting.ClipPathVisualData) []f32 {
	mut segments := clip.segments.clone()
	if segments.len == 0 {
		contours := if clip.polygons.len > 0 {
			clip.polygons
		} else if clip.polygon.len > 0 {
			[clip.polygon]
		} else {
			[][]painting.Point{}
		}
		for contour in contours {
			if contour.len == 0 {
				continue
			}
			segments << painting.ClipPathSegment{
				kind: painting.ClipPathSegmentKind.move_to
				point: contour[0]
			}
			for point in contour[1..] {
				segments << painting.ClipPathSegment{
					kind: painting.ClipPathSegmentKind.line_to
					point: point
				}
			}
			segments << painting.ClipPathSegment{
				kind: painting.ClipPathSegmentKind.close_path
			}
		}
	}
	mut packed := []f32{cap: segments.len * compatibility_clip_path_segment_stride}
	for segment in segments {
		packed << compatibility_clip_path_kind(segment.kind)
		packed << f32(segment.point.x)
		packed << f32(segment.point.y)
		packed << f32(segment.control_point_0.x)
		packed << f32(segment.control_point_0.y)
		packed << f32(segment.control_point_1.x)
		packed << f32(segment.control_point_1.y)
		packed << f32(segment.radii.width)
		packed << f32(segment.radii.height)
		packed << f32(segment.rotation)
		packed << if segment.large_arc { f32(1) } else { f32(0) }
		packed << if segment.sweep { f32(1) } else { f32(0) }
	}
	return packed
}

// DisplayListPlayer::execute_impl() recursively walks from the common ancestor
// towards its target. Preserve that source ordering for the immediate-mode
// native bridge without allocating an ancestor array for each distinct context.
fn apply_compatibility_visual_context_chain(tree &painting.AccumulatedVisualContextTree,
	index int, snapshot painting.ScrollStateSnapshot,
	mut flattened CompatibilityFlattenedVisualContext, mut matrices map[int]css.FloatMatrix4x4) {
	if index <= 0 || index >= tree.nodes.len {
		return
	}
	node := tree.node_at(index)
	apply_compatibility_visual_context_chain(tree, node.parent_index, snapshot, mut flattened, mut
		matrices)
	apply_compatibility_visual_context_node(tree, index, snapshot, mut flattened, unsafe { nil }, mut
		matrices)
}

// Apply one retained node on top of its parent's flattened state. A chain walk
// records the matrix after each processed node in `matrices`; a memo instead
// supplies the already-flattened ancestor matrices.
fn apply_compatibility_visual_context_node(tree &painting.AccumulatedVisualContextTree,
	index int, snapshot painting.ScrollStateSnapshot,
	mut flattened CompatibilityFlattenedVisualContext, memo &CompatibilityVisualContextMemo,
	mut matrices map[int]css.FloatMatrix4x4) {
	node := tree.node_at(index)
	match node.data {
		painting.TransformVisualData {
			matrix := [node.data.matrix.a, node.data.matrix.b, node.data.matrix.c,
				node.data.matrix.d, node.data.matrix.e, node.data.matrix.f]!
			around_origin := affine_around_origin(matrix, node.data.origin.x, node.data.origin.y)
			flattened.transform = multiply_affine(flattened.transform, around_origin)
			flattened.matrix_4x4 = flattened.matrix_4x4.multiply(node.data.matrix_including_origin_4x4())
			if node.data.establishes_sorting_context {
				flattened.backface_culled_outside_sorting_context = flattened.backface_culled
			} else if node.data.resets_backface_culling {
				flattened.backface_culled = flattened.backface_culled_outside_sorting_context
			}
		}
		painting.PerspectiveVisualData {
			matrix := [node.data.matrix.a, node.data.matrix.b, node.data.matrix.c,
				node.data.matrix.d, node.data.matrix.e, node.data.matrix.f]!
			flattened.transform = multiply_affine(flattened.transform, matrix)
			resolved := if node.data.uses_matrix_4x4 {
				node.data.matrix_4x4
			} else {
				css.FloatMatrix4x4.from_values(node.data.matrix.a, node.data.matrix.c, 0, node.data.matrix.e, node.data.matrix.b, node.data.matrix.d, 0, node.data.matrix.f, 0, 0, 1, 0, 0, 0, 0, 1)
			}
			flattened.matrix_4x4 = flattened.matrix_4x4.multiply(resolved)
		}
		painting.BackfaceVisibilityVisualData {
			plane_root := if memo != unsafe { nil } {
				memo.ancestor_matrix_4x4(index, node.data.plane_root_index)
			} else {
				matrices[node.data.plane_root_index] or { css.FloatMatrix4x4.identity() }
			}
			if !flattened.backface_culled
				&& painting.should_cull_back_face(flattened.matrix_4x4, plane_root) {
				flattened.backface_culled = true
			}
		}
		painting.ScrollVisualData {
			offset := snapshot.device_offset_for_index(node.data.scroll_frame_index)
			if node.data.is_sticky {
				flattened.sticky_y += offset.y
				flattened.sticky_scale = node.data.sticky_snap_scale
			}
			flattened.transform = multiply_affine(flattened.transform, translated_affine(offset.x, offset.y))
			flattened.matrix_4x4 = flattened.matrix_4x4.multiply(css.translation_matrix_4x4(offset.x, offset.y, 0))
		}
		painting.ScrollCompensationVisualData {
			offset := snapshot.device_offset_for_index(node.data.scroll_frame_index)
			flattened.transform = multiply_affine(flattened.transform, translated_affine(-offset.x, -offset.y))
			flattened.matrix_4x4 = flattened.matrix_4x4.multiply(css.translation_matrix_4x4(-offset.x, -offset.y, 0))
		}
		painting.ClipVisualData {
			local_clip := sticky_clip_rect(node.data, flattened)
			flattened.clips << PaintClip{
				rect: local_clip
				corner_radii: compatibility_clip_layout_radii(node.data)
				transform: flattened.transform
			}
			clip := compatibility_affine_map_rect(flattened.transform, local_clip)
			if flattened.has_clip {
				flattened.clip = compatibility_intersect_rects(flattened.clip, clip)
			} else {
				flattened.has_clip = true
				flattened.clip = clip
			}
			if node.data.snaps_svg_origin && flattened.sticky_y != 0 {
				// The root CTM already contains the snapped viewport origin.
				// Move its entire user space with the clip, once.
				shift := local_clip.y - compatibility_clip_layout_rect(node.data).y
				flattened.transform[5] += shift
				flattened.sticky_y = 0
			}
		}
		painting.ClipPathVisualData {
			local_clip := LayoutRect{
				x: node.data.bounding_rect.x
				y: node.data.bounding_rect.y
				width: node.data.bounding_rect.width
				height: node.data.bounding_rect.height
			}
			flattened.clips << PaintClip{
				rect: local_clip
				is_path: true
				path_data: compatibility_pack_clip_path_segments(node.data)
				path_even_odd: node.data.fill_rule == .even_odd
				transform: flattened.transform
			}
			clip := compatibility_affine_map_rect(flattened.transform, local_clip)
			if flattened.has_clip {
				flattened.clip = compatibility_intersect_rects(flattened.clip, clip)
			} else {
				flattened.has_clip = true
				flattened.clip = clip
			}
		}
		painting.SVGClipVisualData {
			local_clip := LayoutRect{
				x: node.data.bounding_rect.x
				y: node.data.bounding_rect.y
				width: node.data.bounding_rect.width
				height: node.data.bounding_rect.height
			}
			mut components := []PaintPath{cap: node.data.components.len}
			for component in node.data.components {
				component_transform := multiply_affine(flattened.transform, [
					component.transform.a,
					component.transform.b,
					component.transform.c,
					component.transform.d,
					component.transform.e,
					component.transform.f,
				]!)
				components << PaintPath{
					path_data: compatibility_pack_clip_path_segments(component.path)
					path_even_odd: component.path.fill_rule == .even_odd
					transform: component_transform
				}
			}
			mut cache_key := node.data.cache_key
			for value in flattened.transform {
				cache_key = svg_clip_hash_mix(cache_key, math.f64_bits(value))
			}
			resolved_clip := PaintClip{
				rect: local_clip
				is_svg_mask: true
				path_components: components
				cache_key: cache_key
				scope_id: node.data.scope_id
				transform: flattened.transform
			}
			flattened.clips << resolved_clip
			flattened.layers << PaintVisualLayer{
				kind: .svg_mask
				scope_id: node.data.scope_id
				mask_clip: resolved_clip
			}
			clip := compatibility_affine_map_rect(flattened.transform, local_clip)
			if flattened.has_clip {
				flattened.clip = compatibility_intersect_rects(flattened.clip, clip)
			} else {
				flattened.has_clip = true
				flattened.clip = clip
			}
		}
		painting.SVGMaskVisualData {
			local_clip := LayoutRect{
				x: node.data.bounding_rect.x
				y: node.data.bounding_rect.y
				width: node.data.bounding_rect.width
				height: node.data.bounding_rect.height
			}
			operations := compatibility_lower_svg_mask_operations(node.data.operations,
				flattened.transform, none) or { []PaintMaskOperation{} }
			mut cache_key := node.data.cache_key
			for value in flattened.transform {
				cache_key = svg_clip_hash_mix(cache_key, math.f64_bits(value))
			}
			resolved_clip := PaintClip{
				rect: local_clip
				is_svg_content_mask: true
				corner_radii: BoxRadii{
					top_left: CornerRadius{node.data.border_radii.top_left.horizontal, node.data.border_radii.top_left.vertical}
					top_right: CornerRadius{node.data.border_radii.top_right.horizontal, node.data.border_radii.top_right.vertical}
					bottom_right: CornerRadius{node.data.border_radii.bottom_right.horizontal, node.data.border_radii.bottom_right.vertical}
					bottom_left: CornerRadius{node.data.border_radii.bottom_left.horizontal, node.data.border_radii.bottom_left.vertical}
				}
				mask_operations: operations
				cache_key: cache_key
				mask_raster_key: node.data.cache_key
				scope_id: node.data.scope_id
				mask_luminance: node.data.mask_type == .luminance
				transform: flattened.transform
			}
			flattened.clips << resolved_clip
			flattened.layers << PaintVisualLayer{
				kind: .svg_mask
				scope_id: node.data.scope_id
				mask_clip: resolved_clip
			}
			clip := compatibility_affine_map_rect(flattened.transform, local_clip)
			if flattened.has_clip {
				flattened.clip = compatibility_intersect_rects(flattened.clip, clip)
			} else {
				flattened.has_clip = true
				flattened.clip = clip
			}
		}
		painting.EffectsVisualData {
			if node.data.isolated || node.data.opacity < 1.0 || node.data.blend_mode != .normal {
				flattened.layers << PaintVisualLayer{
					kind: .css_effect
					scope_id: u64(index)
					opacity: node.data.opacity
					blend_mode: node.data.blend_mode
					clip_rect: if flattened.has_clip { flattened.clip } else { none }
					svg_graphics_opacity: node.data.svg_graphics_opacity
					backdrop_passthrough: node.data.backdrop_passthrough
				}
				flattened.group_opacity *= node.data.opacity
			}
			if filter := node.data.filter {
				mut output_clips := unsafe { &PaintClipList(nil) }
				$if macos {
					if filter.nodes.len == 0 && filter.operations.len == 1
						&& filter.operations[0].kind == 'blur' && flattened.clips.len > 0
						&& flattened.clips.all(!it.is_path && !it.is_svg_mask && !it.is_svg_content_mask) {
						// Ancestor overflow clips constrain the filtered image. The
						// blur still samples child pixels on both sides of the clip.
						output_clips = &PaintClipList{items: flattened.clips}
						flattened.clips = []PaintClip{}
						flattened.has_clip = false
					}
				}
				flattened.layers << PaintVisualLayer{
					kind: .css_filter
					scope_id: u64(index)
					filter: filter
					filter_output_clips: output_clips
				}
			}
		}
	}
	if memo == unsafe { nil } {
		matrices[index] = flattened.matrix_4x4
	}
}

// The final output clip for `index`, including clips that replay applies after
// a filter. Resolve it without building clip/layer lists or 4x4 matrices.
struct CompatibilityVisualContextClip {
mut:
	transform [6]f64 = [f64(1), 0, 0, 1, 0, 0]!
	has_clip  bool
	clip      LayoutRect
}

fn compatibility_visual_context_clip(tree &painting.AccumulatedVisualContextTree, index int,
	snapshot painting.ScrollStateSnapshot) CompatibilityVisualContextClip {
	if index <= 0 || index >= tree.nodes.len {
		return CompatibilityVisualContextClip{}
	}
	node := tree.node_at(index)
	mut state := compatibility_visual_context_clip(tree, node.parent_index, snapshot)
	mut local_clip := ?LayoutRect(none)
	match node.data {
		painting.TransformVisualData {
			matrix := [node.data.matrix.a, node.data.matrix.b, node.data.matrix.c,
				node.data.matrix.d, node.data.matrix.e, node.data.matrix.f]!
			state.transform = multiply_affine(state.transform, affine_around_origin(matrix,
				node.data.origin.x, node.data.origin.y))
		}
		painting.PerspectiveVisualData {
			state.transform = multiply_affine(state.transform, [node.data.matrix.a,
				node.data.matrix.b, node.data.matrix.c, node.data.matrix.d, node.data.matrix.e,
				node.data.matrix.f]!)
		}
		painting.ScrollVisualData {
			offset := snapshot.device_offset_for_index(node.data.scroll_frame_index)
			state.transform = multiply_affine(state.transform, translated_affine(offset.x, offset.y))
		}
		painting.ScrollCompensationVisualData {
			offset := snapshot.device_offset_for_index(node.data.scroll_frame_index)
			state.transform = multiply_affine(state.transform, translated_affine(-offset.x,
				-offset.y))
		}
		painting.ClipVisualData {
			local_clip = compatibility_clip_layout_rect(node.data)
		}
		painting.ClipPathVisualData {
			local_clip = LayoutRect{node.data.bounding_rect.x, node.data.bounding_rect.y, node.data.bounding_rect.width, node.data.bounding_rect.height}
		}
		painting.SVGClipVisualData {
			local_clip = LayoutRect{node.data.bounding_rect.x, node.data.bounding_rect.y, node.data.bounding_rect.width, node.data.bounding_rect.height}
		}
		painting.SVGMaskVisualData {
			local_clip = LayoutRect{node.data.bounding_rect.x, node.data.bounding_rect.y, node.data.bounding_rect.width, node.data.bounding_rect.height}
		}
		else {}
	}
	if rect := local_clip {
		clip := compatibility_affine_map_rect(state.transform, rect)
		if state.has_clip {
			state.clip = compatibility_intersect_rects(state.clip, clip)
		} else {
			state.has_clip = true
			state.clip = clip
		}
	}
	return state
}

// Every flattened context is its parent's flattened state plus one node.
// Resolve each retained node once per recording instead of re-walking the full
// ancestor chain (and allocating a matrix map) for every distinct context.
struct CompatibilityVisualContextMemo {
	tree     &painting.AccumulatedVisualContextTree = unsafe { nil }
	snapshot painting.ScrollStateSnapshot
mut:
	slots    []int
	contexts []CompatibilityFlattenedVisualContext
	// Unused by memoized application; ancestors come from `contexts`.
	no_matrices map[int]css.FloatMatrix4x4
}

fn new_compatibility_visual_context_memo(tree &painting.AccumulatedVisualContextTree,
	snapshot painting.ScrollStateSnapshot) CompatibilityVisualContextMemo {
	mut scratch := CompatibilityRecordScratch{}
	return new_compatibility_visual_context_memo_with_scratch(tree, snapshot, mut scratch)
}

// The memo lives only for the recording call that owns `tree`. Its slot and
// context arrays are private scratch, so a retained record reuses their storage.
fn new_compatibility_visual_context_memo_with_scratch(tree &painting.AccumulatedVisualContextTree,
	snapshot painting.ScrollStateSnapshot, mut scratch CompatibilityRecordScratch) CompatibilityVisualContextMemo {
	mut slots := unsafe { scratch.memo_slots }
	mut contexts := unsafe { scratch.memo_contexts }
	scratch.memo_slots = []int{}
	scratch.memo_contexts = []CompatibilityFlattenedVisualContext{}
	if slots.cap >= tree.nodes.len {
		slots.clear()
		for _ in 0 .. tree.nodes.len {
			slots << -1
		}
	} else {
		slots = []int{len: tree.nodes.len, init: -1}
	}
	if contexts.cap >= tree.nodes.len + 1 {
		contexts.clear()
	} else {
		// Each node gets at most one slot, so one reservation avoids regrowth.
		contexts = []CompatibilityFlattenedVisualContext{cap: tree.nodes.len + 1}
	}
	mut memo := CompatibilityVisualContextMemo{
		tree: unsafe { tree }
		snapshot: snapshot
		slots: slots
		contexts: contexts
	}
	memo.contexts << CompatibilityFlattenedVisualContext{}
	return memo
}

// Slot of the flattened context for `index`; slot 0 is the empty root state.
fn (mut memo CompatibilityVisualContextMemo) resolve(index int) int {
	if index <= 0 || index >= memo.tree.nodes.len {
		return 0
	}
	if memo.slots[index] >= 0 {
		return memo.slots[index]
	}
	node := memo.tree.node_at(index)
	parent_slot := memo.resolve(node.parent_index)
	mut flattened := memo.contexts[parent_slot]
	extends_lists := match node.data {
		painting.ClipVisualData, painting.ClipPathVisualData, painting.SVGClipVisualData,
		painting.SVGMaskVisualData, painting.EffectsVisualData {
			true
		}
		else {
			false
		}
	}
	if extends_lists {
		// The parent's arrays are shared retained state; append to copies.
		flattened.clips = flattened.clips.clone()
		flattened.layers = flattened.layers.clone()
	}
	apply_compatibility_visual_context_node(memo.tree, index, memo.snapshot, mut flattened,
		&memo, mut memo.no_matrices)
	if extends_lists {
		flattened.clip_list = if flattened.clips.len > 0 {
			&PaintClipList{
				items: flattened.clips
			}
		} else {
			unsafe { &PaintClipList(nil) }
		}
		flattened.layer_list = if flattened.layers.len > 0 {
			&PaintVisualLayerList{
				items: flattened.layers
			}
		} else {
			unsafe { &PaintVisualLayerList(nil) }
		}
	}
	slot := memo.contexts.len
	memo.contexts << flattened
	memo.slots[index] = slot
	return slot
}

// The chain walk records the matrix after each processed ancestor (and the
// identity for index 0); any other plane root falls back to the identity.
fn (memo &CompatibilityVisualContextMemo) ancestor_matrix_4x4(index int, plane_root_index int) css.FloatMatrix4x4 {
	mut ancestor := memo.tree.node_at(index).parent_index
	for ancestor > 0 && ancestor < memo.tree.nodes.len {
		if ancestor == plane_root_index {
			return memo.contexts[memo.slots[ancestor]].matrix_4x4
		}
		ancestor = memo.tree.node_at(ancestor).parent_index
	}
	return css.FloatMatrix4x4.identity()
}

// Flatten the translated AccumulatedVisualContext tree for the immediate-mode
// native shell. Context nodes remain retained and shared; only the compact
// affine and effective clip are copied onto a replayed command.
fn flatten_compatibility_visual_context(tree painting.AccumulatedVisualContextTree, index int, snapshot painting.ScrollStateSnapshot) CompatibilityFlattenedVisualContext {
	mut flattened := CompatibilityFlattenedVisualContext{}
	mut matrices := map[int]css.FloatMatrix4x4{}
	matrices[0] = css.FloatMatrix4x4.identity()
	apply_compatibility_visual_context_chain(&tree, index, snapshot, mut flattened, mut matrices)
	if flattened.clips.len > 0 {
		flattened.clip_list = &PaintClipList{
			items: flattened.clips
		}
	}
	if flattened.layers.len > 0 {
		flattened.layer_list = &PaintVisualLayerList{
			items: flattened.layers
		}
	}
	return flattened
}

fn paint_clip_is_svg_layer_mask(clip PaintClip) bool {
	return clip.is_svg_mask || clip.is_svg_content_mask
}

fn compatibility_begin_visual_layer_kind(layer PaintVisualLayer) string {
	return match layer.kind {
		.css_effect { 'begin_css_effect_layer' }
		.css_filter { 'begin_css_filter_layer' }
		.svg_mask { 'begin_svg_mask_layer' }
	}
}

fn compatibility_end_visual_layer_kind(layer PaintVisualLayer) string {
	return match layer.kind {
		.css_effect { 'end_css_effect_layer' }
		.css_filter { 'end_css_filter_layer' }
		.svg_mask { 'end_svg_mask_layer' }
	}
}

// DisplayListRecorder group effects and masks bracket the complete target
// paint. Convert retained visual-context membership into one balanced command
// stream, preserving the ancestor order when filters and SVG masks are nested.
struct CompatibilityVisualReplayStep {
	command_index     int = -1
	layer_list        &PaintVisualLayerList = unsafe { nil }
	transform         [6]f64
	fixed_to_viewport bool
}

$if test {
	fn lower_visual_layers(commands []PaintCommand) []PaintCommand {
		mut steps := []CompatibilityVisualReplayStep{cap: commands.len}
		for index in 0 .. commands.len {
			command := unsafe { &commands[index] }
			steps << CompatibilityVisualReplayStep{
				command_index: index
				layer_list: command.visual_layer_list
				transform: command.transform
				fixed_to_viewport: command.fixed_to_viewport
			}
		}
		return lower_visual_replay_steps(commands, steps)
	}
}

fn visual_replay_layer_command_count(steps []CompatibilityVisualReplayStep) int {
	mut count := 0
	mut previous := unsafe { &PaintVisualLayerList(nil) }
	for step in steps {
		desired := step.layer_list
		previous_count := if previous != unsafe { nil } { previous.items.len } else { 0 }
		desired_count := if desired != unsafe { nil } { desired.items.len } else { 0 }
		mut common := 0
		for common < previous_count && common < desired_count
			&& previous.items[common].kind == desired.items[common].kind
			&& previous.items[common].scope_id == desired.items[common].scope_id {
			common++
		}
		count += previous_count + desired_count - common * 2
		previous = desired
	}
	return count + if previous != unsafe { nil } { previous.items.len } else { 0 }
}

// Hidden guides still participate in layer transitions, which retain the
// original layer payload and first-command transform. Their compact steps
// preserve those transitions without copying the discarded wide commands.
fn lower_visual_replay_steps(commands []PaintCommand, steps []CompatibilityVisualReplayStep) []PaintCommand {
	mut result := []PaintCommand{cap: commands.len + visual_replay_layer_command_count(steps)}
	mut active := []PaintVisualLayer{}
	for step in steps {
		desired := if step.layer_list != unsafe { nil } {
			step.layer_list.items
		} else {
			[]PaintVisualLayer{}
		}
		mut common := 0
		for common < active.len && common < desired.len
			&& active[common].kind == desired[common].kind
			&& active[common].scope_id == desired[common].scope_id {
			common++
		}
		for index := active.len - 1; index >= common; index-- {
			result << PaintCommand{
				kind: compatibility_end_visual_layer_kind(active[index])
				visual_layer_data: &PaintVisualLayer{ ...active[index] }
			}
		}
		// Desired paths are immutable retained input. Reuse our private active
		// stack's capacity while preserving the payload of each open prefix.
		active.trim(common)
		for index := common; index < desired.len; index++ {
			layer_clip := desired[index].clip_rect or { LayoutRect{} }
			result << PaintCommand{
				kind: compatibility_begin_visual_layer_kind(desired[index])
				visual_layer_data: &PaintVisualLayer{ ...desired[index] }
				clip_list: desired[index].filter_output_clips
				has_clip: desired[index].clip_rect != none
				clip_x: layer_clip.x
				clip_y: layer_clip.y
				clip_width: layer_clip.width
				clip_height: layer_clip.height
				// Filter bounds are in document coordinates. Preserve the first
				// enclosed command's accumulated transform so the native graph can
				// map them through scrolling and CSS transforms exactly once.
				transform: step.transform
				fixed_to_viewport: step.fixed_to_viewport
			}
			active << desired[index]
		}

		if step.command_index < 0 { continue }
		mut command := commands[step.command_index]
		if command.clip_list != unsafe { nil }
			&& desired.any(it.kind == .svg_mask) {
			mut ordinary_clips := []PaintClip{}
			for clip in command.clip_list.items {
				if !paint_clip_is_svg_layer_mask(clip) {
					ordinary_clips << clip
				}
			}
			if ordinary_clips.len > 0 {
				command.clip_list = &PaintClipList{ items: ordinary_clips }
			} else {
				command.clip_list = unsafe { nil }
			}
		}
		command.visual_layer_list = unsafe { nil }
		result << command
	}
	for index := active.len - 1; index >= 0; index-- {
		result << PaintCommand{
			kind: compatibility_end_visual_layer_kind(active[index])
			visual_layer_data: &PaintVisualLayer{ ...active[index] }
		}
	}
	bound_visual_effect_contents(mut result)
	return result
}

// Match DisplayList::append for the compact phase recorder as well. Dropping
// a clipped leaf before flattening keeps its path and resources out of native
// replay, while the surrounding visible commands retain their layer scopes.
fn compatibility_context_is_fully_clipped(tree &painting.AccumulatedVisualContextTree, index int) bool {
	return index > 0 && index < tree.nodes.len && tree.has_empty_effective_clip(index)
}

$if test {
	fn replay_cached_paint_commands_with_visual_context(steps []CompatibilityPaintStep,
		phase_commands [][]PaintCommand, command_count int, tree painting.AccumulatedVisualContextTree,
		snapshot painting.ScrollStateSnapshot, show_line_box_borders bool) ([]PaintCommand, []CompatibilityVisualReplayStep) {
		// A box contributes several paint phases, and many descendants inherit the
		// same accumulated context. Resolve each retained context once per replay,
		// matching DisplayListPlayer's state switching instead of walking its full
		// ancestor chain for every phase bucket.
		mut flattened_contexts := map[int]CompatibilityFlattenedVisualContext{}
		mut count := 0
		for step in steps {
			if step.entry_index < 0 { continue }
			default_context_index := if step.phase == .foreground && step.box.paintable_with_lines {
				step.box.accumulated_visual_context_for_descendants_idx
			} else {
				step.box.accumulated_visual_context_index
			}
			bucket := step.entry_index * compatibility_paint_phase_count + int(step.phase)
			for index in 0 .. phase_commands[bucket].len {
				command := unsafe { &phase_commands[bucket][index] }
				if command.line_box_debug && !show_line_box_borders { continue }
				context_index := command.visual_context_index or { default_context_index }
				if compatibility_context_is_fully_clipped(&tree, context_index) { continue }
				context := if cached_context := flattened_contexts[context_index] {
					cached_context
				} else {
					flattened := flatten_compatibility_visual_context(tree, context_index, snapshot)
					flattened_contexts[context_index] = flattened
					flattened
				}
				if !context.backface_culled { count++ }
			}
		}
		mut commands := []PaintCommand{cap: count}
		mut layer_steps := []CompatibilityVisualReplayStep{cap: command_count + steps.len}
		for step in steps {
			if step.entry_index < 0 {
				continue
			}
			default_context_index := if step.phase == .foreground && step.box.paintable_with_lines {
				step.box.accumulated_visual_context_for_descendants_idx
			} else {
				step.box.accumulated_visual_context_index
			}
			bucket := step.entry_index * compatibility_paint_phase_count + int(step.phase)
			// A transparent compositor surface still separates overlapping sibling
			// pictures. Retain its property transition even when it has no paint.
			if step.phase == .background && step.box.chromium_compositor_surface
				&& phase_commands[bucket].len == 0 {
				context := flatten_compatibility_visual_context(tree, default_context_index, snapshot)
				if !context.backface_culled {
					layer_steps << CompatibilityVisualReplayStep{
						layer_list: context.layer_list
						transform: context.transform
						fixed_to_viewport: step.box.fixed_to_viewport
					}
				}
			}
			for index in 0 .. phase_commands[bucket].len {
				cached_command := unsafe { &phase_commands[bucket][index] }
				context_index := cached_command.visual_context_index or { default_context_index }
				if compatibility_context_is_fully_clipped(&tree, context_index) { continue }
				context := if cached_context := flattened_contexts[context_index] {
					cached_context
				} else {
					flattened := flatten_compatibility_visual_context(tree, context_index, snapshot)
					flattened_contexts[context_index] = flattened
					flattened
				}
				if context.backface_culled {
					continue
				}
				hidden_guide := cached_command.line_box_debug && !show_line_box_borders
				layer_steps << CompatibilityVisualReplayStep{
					command_index: if hidden_guide { -1 } else { commands.len }
					layer_list: context.layer_list
					transform: context.transform
					fixed_to_viewport: step.box.fixed_to_viewport
				}
				if hidden_guide { continue }
				mut command := *cached_command
				command.transform = chromium_border_replay_transform(cached_command, context.transform, &tree)
				apply_sticky_paint_origin(mut command, step.box, context)
				command.fixed_to_viewport = step.box.fixed_to_viewport
				if recording_clip := command.recording_clip {
					mapped_recording_clip := compatibility_affine_map_rect(context.transform, recording_clip)
					mut clips := []PaintClip{}
					if context.clip_list != unsafe { nil } {
						clips << context.clip_list.items
					}
					clips << PaintClip{
						rect: recording_clip
						transform: context.transform
					}
					command.has_clip = true
					command.clip_list = &PaintClipList{ items: clips }
					combined_clip := if context.has_clip {
						compatibility_intersect_rects(context.clip, mapped_recording_clip)
					} else {
						mapped_recording_clip
					}
					command.clip_x = combined_clip.x
					command.clip_y = combined_clip.y
					command.clip_width = combined_clip.width
					command.clip_height = combined_clip.height
				} else {
					command.has_clip = context.has_clip
					command.clip_list = context.clip_list
					if context.has_clip {
						command.clip_x = context.clip.x
						command.clip_y = context.clip.y
						command.clip_width = context.clip.width
						command.clip_height = context.clip.height
					}
				}
				command.visual_layer_list = context.layer_list
				command.group_opacity = context.group_opacity
				apply_live_scrollbar_offset(mut command, step.box)
				apply_live_background_offsets(mut command, step.box)
				commands << command
			}
		}
		return commands, layer_steps
	}
}

// Source commands stay in their retained phase buckets until the final display
// list is materialized. Keeping this plan compact avoids a second full-width
// command vector on every animation or scroll repaint.
struct CompatibilityCachedVisualReplayStep {
	command       &PaintCommand = unsafe { nil }
	box           &BlockBox = unsafe { nil }
	context_slot  int
	layer_list    &PaintVisualLayerList = unsafe { nil }
	opacity_scale f64 = 1.0
mut:
	output_index int = -1
}

fn cached_visual_replay_command_count(steps []CompatibilityCachedVisualReplayStep) int {
	mut count := 0
	mut previous := unsafe { &PaintVisualLayerList(nil) }
	for step in steps {
		desired := step.layer_list
		previous_count := if previous != unsafe { nil } { previous.items.len } else { 0 }
		desired_count := if desired != unsafe { nil } { desired.items.len } else { 0 }
		mut common := 0
		for common < previous_count && common < desired_count
			&& previous.items[common].kind == desired.items[common].kind
			&& previous.items[common].scope_id == desired.items[common].scope_id {
			common++
		}
		count += previous_count + desired_count - common * 2
		if step.command != unsafe { nil } { count++ }
		previous = desired
	}
	return count + if previous != unsafe { nil } { previous.items.len } else { 0 }
}

// Storage retained between recordings of one document. Only the memo and plan
// are private; a command vector enters `recycled_commands` solely when its
// consumer returned it after adopting a newer list (recycle_display_list_commands).
// A published vector which may still be read is therefore never overwritten.
struct CompatibilityRecordScratch {
mut:
	recycled_commands []PaintCommand
	memo_slots        []int
	memo_contexts     []CompatibilityFlattenedVisualContext
	plan              []CompatibilityCachedVisualReplayStep
	plan_storage      &platform.Arena = unsafe { nil }
	phase_workspace   PaintPhaseCommandWorkspace
	// Per paint-order entry, whether a viewport recording paints it.
	visible_entries []bool
	// Local ink survives viewport translation; transforms are resolved afresh.
	viewport_ink_cache ViewportEntryInkCache
	// Per paint-order entry, current over recorded cumulative opacity; empty
	// when no entry's opacity changed since its commands were recorded.
	entry_opacity_scales []f64
}

// Grow the retained buffers before recording enters its scene arena, so the
// recording itself only fills them.
fn (mut scratch CompatibilityRecordScratch) reserve(context_count int, command_count int, native_storage bool) {
	if scratch.memo_slots.cap < context_count {
		scratch.memo_slots = []int{cap: context_count}
	}
	if scratch.memo_contexts.cap < context_count + 1 {
		scratch.memo_contexts = []CompatibilityFlattenedVisualContext{cap: context_count + 1}
	}
	if scratch.plan.cap < command_count {
		scratch.grow_plan(command_count, native_storage)
	}
}

fn (mut scratch CompatibilityRecordScratch) grow_plan(capacity int, native_storage bool) {
	previous_capacity := scratch.plan.cap
	defer {
		if recording_plan_growth_diagnostics {
			eprintln('[recording-plan-growth] previous=${previous_capacity} capacity=${capacity} recycled=${scratch.plan_storage != unsafe { nil }}')
		}
	}
	$if prealloc {
		// Small plans often never grow. Once a native plan needs replacing,
		// keep its backing array in a workspace that can retire each generation.
		if native_storage && previous_capacity > 0 && !retain_displaced_recording_plans {
			if scratch.plan_storage == unsafe { nil } {
				persistent := platform.enter_persistent()
				scratch.plan_storage = platform.new_arena('paint recording plan')
				platform.leave_persistent(persistent)
			} else {
				scratch.plan = []CompatibilityCachedVisualReplayStep{}
				scratch.plan_storage.reset()
			}
			entry := scratch.plan_storage.enter()
			scratch.plan = []CompatibilityCachedVisualReplayStep{cap: capacity}
			scratch.plan_storage.leave(entry)
			return
		}
	}
	scratch.plan = []CompatibilityCachedVisualReplayStep{cap: capacity}
}

fn (mut scratch CompatibilityRecordScratch) retire_plan_storage() {
	if scratch.plan_storage == unsafe { nil } { return }
	scratch.plan = []CompatibilityCachedVisualReplayStep{}
	scratch.plan_storage.release()
	scratch.plan_storage = unsafe { nil }
}

$if test {
	fn record_cached_paint_commands_with_visual_context(steps []CompatibilityPaintStep,
		phase_commands [][]PaintCommand, command_count int, tree painting.AccumulatedVisualContextTree,
		snapshot painting.ScrollStateSnapshot, show_line_box_borders bool) []PaintCommand {
		mut scratch := CompatibilityRecordScratch{}
		mut geometry := RecordedPaintGeometry{}
		return record_cached_paint_commands_with_visual_context_into(steps, []bool{}, phase_commands,
			command_count, &tree, snapshot, show_line_box_borders, mut scratch, mut geometry)
	}
}

fn record_cached_paint_commands_with_visual_context_into(steps []CompatibilityPaintStep, selected []bool,
	phase_commands [][]PaintCommand, command_count int, tree &painting.AccumulatedVisualContextTree,
	snapshot painting.ScrollStateSnapshot, show_line_box_borders bool, mut scratch CompatibilityRecordScratch,
	mut geometry RecordedPaintGeometry) []PaintCommand {
	mut contexts := new_compatibility_visual_context_memo_with_scratch(tree, snapshot, mut
		scratch)
	mut plan := unsafe { scratch.plan }
	scratch.plan = []CompatibilityCachedVisualReplayStep{}
	plan_capacity := command_count + steps.len
	if plan.cap >= plan_capacity {
		plan.clear()
	} else {
		plan = []CompatibilityCachedVisualReplayStep{cap: plan_capacity}
	}
	for step in steps {
		if step.entry_index < 0 { continue }
		if selected.len > 0 && !selected[step.entry_index] { continue }
		default_context_index := if step.phase == .foreground && step.box.paintable_with_lines {
			step.box.accumulated_visual_context_for_descendants_idx
		} else {
			step.box.accumulated_visual_context_index
		}
		bucket := step.entry_index * compatibility_paint_phase_count + int(step.phase)
		if step.phase == .background && step.box.chromium_compositor_surface
			&& phase_commands[bucket].len == 0 {
			context_slot := contexts.resolve(default_context_index)
			context := unsafe { &contexts.contexts[context_slot] }
			if !context.backface_culled {
				plan << CompatibilityCachedVisualReplayStep{
					box: step.box
					context_slot: context_slot
					layer_list: context.layer_list
				}
			}
		}
		opacity_scale := if step.entry_index < scratch.entry_opacity_scales.len {
			scratch.entry_opacity_scales[step.entry_index]
		} else {
			1.0
		}
		for index in 0 .. phase_commands[bucket].len {
			cached := unsafe { &phase_commands[bucket][index] }
			context_index := cached.visual_context_index or { default_context_index }
			if compatibility_context_is_fully_clipped(tree, context_index) { continue }
			context_slot := contexts.resolve(context_index)
			context := unsafe { &contexts.contexts[context_slot] }
			if context.backface_culled { continue }
			plan << CompatibilityCachedVisualReplayStep{
				command: if cached.line_box_debug && !show_line_box_borders { unsafe { &PaintCommand(nil) } } else { cached }
				box: step.box
				context_slot: context_slot
				layer_list: context.layer_list
				opacity_scale: opacity_scale
			}
		}
	}

	// The only wide vector is the output: fresh and exact-sized, or a returned
	// one with enough capacity. Published display lists and cached phase
	// commands remain immutable, including their shared clips.
	output_count := cached_visual_replay_command_count(plan)
	mut result := unsafe { scratch.recycled_commands }
	scratch.recycled_commands = []PaintCommand{}
	if result.cap >= output_count && result.cap <= output_count * 2 {
		result.clear()
	} else {
		result = []PaintCommand{cap: output_count}
	}
	parallel_leaves := cached_visual_replay_can_defer_leaves(output_count)
	if parallel_leaves && output_count >= raster_chunk_bounds_min_commands
		&& output_count <= raster_chunk_bounds_max_commands {
		if geometry.raster_bounds.stacking_context != unsafe { nil } {
			geometry.raster_bounds.slots = []RecordedRasterBound{len: output_count}
		}
		if geometry.prepare_canvas_ink {
			geometry.canvas_ink = []RecordedCanvasInk{len: output_count}
		}
		if geometry.prepare_glyphs {
			geometry.glyphs = []RetainedGlyphReplayGeometry{len: output_count}
			geometry.glyph_coordinates = []f32{len: output_count * recorded_glyph_coordinates_per_command}
		}
	}
	mut deferred_leaves := 0
	mut prefix := unsafe { &CachedVisualLeafPrefix(nil) }
	mut active := []PaintVisualLayer{}
	for step_index in 0 .. plan.len {
		mut step := unsafe { &plan[step_index] }
		context := unsafe { &contexts.contexts[step.context_slot] }
		desired := if step.layer_list != unsafe { nil } {
			step.layer_list.items
		} else {
			[]PaintVisualLayer{}
		}
		mut common := 0
		for common < active.len && common < desired.len
			&& active[common].kind == desired[common].kind
			&& active[common].scope_id == desired[common].scope_id {
			common++
		}
		for index := active.len - 1; index >= common; index-- {
			result << PaintCommand{
				kind: compatibility_end_visual_layer_kind(active[index])
				visual_layer_data: &PaintVisualLayer{ ...active[index] }
			}
		}
		active.trim(common)
		for index := common; index < desired.len; index++ {
			layer_clip := desired[index].clip_rect or { LayoutRect{} }
			result << PaintCommand{
				kind: compatibility_begin_visual_layer_kind(desired[index])
				visual_layer_data: &PaintVisualLayer{ ...desired[index] }
				clip_list: desired[index].filter_output_clips
				has_clip: desired[index].clip_rect != none
				clip_x: layer_clip.x
				clip_y: layer_clip.y
				clip_width: layer_clip.width
				clip_height: layer_clip.height
				transform: context.transform
				fixed_to_viewport: step.box.fixed_to_viewport
			}
			active << desired[index]
		}
		if step.command == unsafe { nil } { continue }
		if parallel_leaves && result.len < result.cap && step.can_project_on_worker() {
			// The plan holds the output index. Keep the slot private until the
			// workers have filled it and joined.
			step.output_index = result.len
			unsafe { result.len++ }
			deferred_leaves++
			if pipeline_display_list_replay && deferred_leaves == display_list_replay_prefix_leaves
				&& step_index + 1 < plan.len && plan.len <= max_i32 {
				prefix = submit_cached_visual_leaf_prefix(unsafe { plan[..step_index + 1] },
					contexts.contexts, result, &geometry)
			}
			continue
		}
		result << *step.command
		mut command := unsafe { &result[result.len - 1] }
		if canvas := command.canvas_paintable {
			if canvas.element != unsafe { nil } {
				command.canvas_bitmap = html.html_canvas_element_present_existing_surface(canvas.element)
			}
		}
		apply_cached_visual_leaf_state(mut command, step.box, step.opacity_scale, context,
			chromium_border_replay_transform(step.command, context.transform, tree))
		if recording_clip := command.recording_clip {
			mapped_recording_clip := compatibility_affine_map_rect(context.transform, recording_clip)
			mut clips := []PaintClip{}
			if context.clip_list != unsafe { nil } { clips << context.clip_list.items }
			clips << PaintClip{rect: recording_clip, transform: context.transform}
			command.has_clip = true
			command.clip_list = &PaintClipList{items: clips}
			combined_clip := if context.has_clip {
				compatibility_intersect_rects(context.clip, mapped_recording_clip)
			} else {
				mapped_recording_clip
			}
			command.clip_x = combined_clip.x
			command.clip_y = combined_clip.y
			command.clip_width = combined_clip.width
			command.clip_height = combined_clip.height
		} else {
			apply_cached_visual_context_clip(mut command, context)
		}
		apply_live_scrollbar_offset(mut command, step.box)
		apply_live_background_offsets(mut command, step.box)
		if command.clip_list != unsafe { nil } && desired.any(it.kind == .svg_mask) {
			mut ordinary_clips := []PaintClip{}
			for clip in command.clip_list.items {
				if !paint_clip_is_svg_layer_mask(clip) { ordinary_clips << clip }
			}
			command.clip_list = if ordinary_clips.len > 0 {
				&PaintClipList{items: ordinary_clips}
			} else {
				unsafe { &PaintClipList(nil) }
			}
		}
	}
	for index := active.len - 1; index >= 0; index-- {
		result << PaintCommand{
			kind: compatibility_end_visual_layer_kind(active[index])
			visual_layer_data: &PaintVisualLayer{ ...active[index] }
		}
	}
	if deferred_leaves > 0 {
		materialize_cached_visual_leaves(plan, contexts.contexts, mut result, deferred_leaves,
			prefix: prefix, geometry: geometry)
	}
	scratch.memo_slots = contexts.slots
	scratch.memo_contexts = contexts.contexts
	scratch.plan = plan
	bound_visual_effect_contents(mut result)
	return result
}

// Return an unleased command vector from this document after adopting its
// current list. The next recording may reuse it only when no live scene still
// owns it, including scenes retained by another consumer or an older layout.
pub fn recycle_display_list_commands(display_list &dom.DisplayList, commands []PaintCommand) {
	// Under -prealloc the vector belongs to its scene, which is reused whole.
	$if prealloc {
		return
	}
	if commands.cap == 0 { return }
	mut result := current_display_list_layout_result(display_list) or { return }
	pool := result.scene_pool
	if pool == unsafe { nil } { return }
	for scene in pool.live {
		if commands.data == scene.commands_data { return }
	}
	result.record_scratch.recycled_commands = unsafe { commands }
}

// Entries (re)recorded by this recording carry the paint order's current
// cumulative opacity. Valid entries keep the opacity they were recorded with.
fn note_recorded_entry_opacities(mut result DocumentLayoutResult) {
	count := result.paint_order.len
	if result.paint_phase_entry_opacity.len != count {
		result.paint_phase_entry_opacity = []f64{len: count}
		for index in 0 .. count {
			result.paint_phase_entry_opacity[index] = result.paint_order[index].opacity
		}
		return
	}
	for index in 0 .. count {
		if !result.paint_phase_cache_valid || index >= result.paint_phase_entry_valid.len
			|| !result.paint_phase_entry_valid[index] {
			result.paint_phase_entry_opacity[index] = result.paint_order[index].opacity
		}
	}
}

// An opacity sample that leaves paint-step membership alone updates the
// paint order's cumulative opacities in place (refresh_paint_order_opacities)
// instead of re-recording every command below the animated box. Replay
// scales those commands by current over recorded opacity, so their cached
// payloads are reused on every frame.
fn viewport_entry_opacity_scales(mut result DocumentLayoutResult) {
	mut scales := unsafe { result.record_scratch.entry_opacity_scales }
	result.record_scratch.entry_opacity_scales = []f64{}
	scales.clear()
	count := result.paint_order.len
	mut changed := false
	if result.paint_phase_entry_opacity.len == count {
		for index in 0 .. count {
			if result.paint_order[index].opacity != result.paint_phase_entry_opacity[index] {
				changed = true
				break
			}
		}
	}
	if changed {
		if scales.cap < count {
			scales = []f64{cap: count}
		}
		for index in 0 .. count {
			recorded := result.paint_phase_entry_opacity[index]
			current := result.paint_order[index].opacity
			scales << if recorded > 0 && current != recorded { current / recorded } else { 1.0 }
		}
	}
	result.record_scratch.entry_opacity_scales = scales
}

fn viewport_record_display_list(target voidptr) &dom.DisplayList {
	mut result := viewport_layout_result(target)
	viewport_only := result.document.recording_viewport_only()
	if !viewport_only { restore_complete_paint_projection(mut result) }
	mut show_line_box_borders := false
	if model := html.NavigableModel.navigable_with_active_document(result.document) {
		show_line_box_borders = model.should_show_line_box_borders()
	}
	if result.display_list != unsafe { nil } && !result.needs_repaint
		&& result.paint_recording_viewport_only == viewport_only
		&& result.paint_phase_line_box_debug == show_line_box_borders {
		return result.display_list
	}
	callback_stage := processmetrics.begin_thread_instruction_substage('paint_record_callback')
	defer { callback_stage.finish() }
	stacking_stage := processmetrics.begin_thread_instruction_substage('paint_record_stacking_context')
	viewport_build_stacking_context_tree(target)
	viewport_sync_cursor_paint_cache(mut result)
	viewport_invalidate_fixed_background_paint_caches(mut result)
	stacking_stage.finish()
	visible_stage := processmetrics.begin_thread_instruction_substage('paint_record_visible_entries')
	selected := if viewport_only { viewport_visible_paint_entries(mut result) } else { []bool{} }
	visible_stage.finish()
	phase_stage := processmetrics.begin_thread_instruction_substage('paint_record_phase_cache')
	if result.paint_phase_line_box_debug != show_line_box_borders {
		// Inspector guides are paint output. Rebuild them only when enabled,
		// retaining ordinary bucket storage while dropping obsolete GC edges.
		clear_phase_command_storage(mut result.paint_phase_commands)
		result.paint_phase_cache_valid = false
		result.paint_phase_entry_valid = []bool{len: result.paint_order.len}
		result.paint_phase_command_count = 0
		result.paint_phase_line_box_debug = show_line_box_borders
	}
	note_recorded_entry_opacities(mut result)
	if !result.paint_phase_cache_valid {
		result.paint_phase_commands, result.paint_phase_command_count = result.paint_tree.build_selected_paint_phase_command_cache_with_debug(result.paint_order, result.paint_phase_commands, selected, show_line_box_borders, mut result.record_scratch.phase_workspace)
		if paint_phase_refresh_diagnostics {
			eprintln('VOX_PAINT_PHASE_REFRESH full-build entries=${result.paint_order.len} selected=${selected.count(it)} commands=${result.paint_phase_command_count}')
		}
		result.paint_phase_entry_valid = if selected.len > 0 { selected.clone() } else { []bool{len: result.paint_order.len, init: true} }
		result.paint_phase_cache_valid = true
	} else {
		result.paint_phase_command_count += result.paint_tree.refresh_selected_paint_phase_command_cache_with_debug(result.paint_order, selected, mut result.paint_phase_commands, mut result.paint_phase_entry_valid, show_line_box_borders, mut result.record_scratch.phase_workspace)
	}
	viewport_entry_opacity_scales(mut result)
	phase_stage.finish()
	commands_stage := processmetrics.begin_thread_instruction_substage('paint_record_commands')
	defer { commands_stage.finish() }
	snapshot := result.scroll_state_snapshot
	mut force_dark := ?painting.ForceDarkSettings(none)
	if model := html.NavigableModel.navigable_with_active_document(result.document) {
		if model.force_dark_applies_to_active_document() {
			force_dark = painting.ForceDarkSettings{
				foreground_brightness_threshold: model.force_dark_foreground_threshold()
				background_brightness_threshold: model.force_dark_background_threshold()
			}
		}
	}
	// Retained recording buffers grow in ordinary storage; everything the
	// commands themselves need is allocated in the new scene.
	result.record_scratch.reserve(result.visual_context_tree.nodes.len,
		result.paint_phase_command_count + result.paint_steps.len,
		result.paint_tree_storage != unsafe { nil })
	mut pool := result.scene_pool_()
	mut scene := pool.acquire()
	scene.paint_tree_storage = result.paint_tree_storage
	if scene.paint_tree_storage != unsafe { nil } { scene.paint_tree_storage.retain() }
	scene_entry := scene.arena.enter()
	// Read the visibility mask while walking the retained plan. Filtering first
	// allocated capacity for every step in the document inside each scene, even
	// when only a few hundred commands were visible. No temporary step vector or
	// scratch pointer into a reset scene is needed.
	steps := if filter_viewport_paint_steps && selected.len > 0 {
		result.paint_steps.filter(it.entry_index < 0 || selected[it.entry_index])
	} else { unsafe { result.paint_steps } }
	mut geometry := RecordedPaintGeometry{
		prepare_canvas_ink: record_canvas_ink_bounds && viewport_only && force_dark == none
		prepare_glyphs: record_glyph_replay_geometry && viewport_only && force_dark == none
	}
	if record_raster_chunk_bounds && force_dark == none
		&& result.document.font_rendering_policy() == .chromium {
		geometry.raster_bounds = RecordedRasterBounds{
			stacking_context: voidptr(result.stacking_context)
			revision: result.document.paint_content_revision()
		}
	}
	mut commands := record_cached_paint_commands_with_visual_context_into(steps, selected,
		result.paint_phase_commands, result.paint_phase_command_count, &result.visual_context_tree,
		snapshot, show_line_box_borders, mut result.record_scratch, mut geometry)
	commands << result.paint_tree.paint_inspector_overlay(result.document, result.visual_context_tree,
		snapshot)
	if settings := force_dark {
		commands = resolve_force_dark_paint_commands(commands, settings)
	}
	scene.retain_nested_scenes(commands)
	recording := &DisplayListRecording{
		commands: commands
		generation: scene.generation
		scene: scene
		visual_context_tree: snapshot_display_list_visual_context_tree(&result.visual_context_tree)
		geometry: geometry
		document: result.document
	}
	display_list := &dom.DisplayList{
		concrete_handle: voidptr(recording)
		command_count_: recording.commands.len
		generation_: recording.generation
		dump_callback: viewport_display_list_dump
	}
	scene.commands_data = commands.data
	scene.arena.leave(scene_entry)
	result.drop_display_list_scene()
	result.scene = scene
	result.display_list = display_list
	result.needs_repaint = false
	result.paint_recording_viewport_only = viewport_only
	return result.display_list
}

struct CompatibilityInspectorBoxRects {
mut:
	found         bool
	content       LayoutRect
	padding       LayoutRect
	border        LayoutRect
	margin        LayoutRect
	context_index int
	fixed         bool
}

fn compatibility_inspector_rects_for_box(box &BlockBox) CompatibilityInspectorBoxRects {
	content := LayoutRect{box.x, box.y, box.width, box.height}
	padding := LayoutRect{
		x: box.x - box.padding.left
		y: box.y - box.padding.top
		width: box.width + box.padding.left + box.padding.right
		height: box.height + box.padding.top + box.padding.bottom
	}
	border := LayoutRect{
		x: padding.x - box.border.left
		y: padding.y - box.border.top
		width: padding.width + box.border.left + box.border.right
		height: padding.height + box.border.top + box.border.bottom
	}
	margin := LayoutRect{
		x: border.x - box.margin.left
		y: border.y - box.margin.top
		width: border.width + box.margin.left + box.margin.right
		height: border.height + box.margin.top + box.margin.bottom
	}
	return CompatibilityInspectorBoxRects{
		found: true
		content: content
		padding: padding
		border: border
		margin: margin
		context_index: box.accumulated_visual_context_index
		fixed: box.fixed_to_viewport
	}
}

fn compatibility_collect_inspector_box_rects(box &BlockBox, layout_handle voidptr,
	mut result CompatibilityInspectorBoxRects) {
	if box.layout_handle == layout_handle {
		current := compatibility_inspector_rects_for_box(box)
		if result.found {
			result.content = rect_union(result.content, current.content)
			result.padding = rect_union(result.padding, current.padding)
			result.border = rect_union(result.border, current.border)
			result.margin = rect_union(result.margin, current.margin)
		} else {
			result = current
		}
	}
	for index in 0 .. box.children.len {
		compatibility_collect_inspector_box_rects(&box.children[index], layout_handle, mut result)
	}
}

fn compatibility_apply_inspector_context(mut commands []PaintCommand,
	context CompatibilityFlattenedVisualContext, fixed bool) {
	for mut command in commands {
		command.force_dark_role = .none_
		command.force_dark_role_set = true
		command.transform = context.transform
		command.fixed_to_viewport = fixed
		// Paintable::paint_inspector_overlay() keeps scroll, transform, and
		// perspective nodes but deliberately excludes clips and effects.
		command.has_clip = false
		command.clip_list = unsafe { nil }
		command.visual_layer_list = unsafe { nil }
	}
}

fn compatibility_inspector_rect_commands(rect LayoutRect, fill string,
	outline string) []PaintCommand {
	return [
		PaintCommand{
			kind: 'fill_rect'
			x: rect.x
			y: rect.y
			width: rect.width
			height: rect.height
			color: fill
		},
		PaintCommand{
			kind: 'stroke_rounded_rect'
			x: rect.x
			y: rect.y
			width: rect.width
			height: rect.height
			color: outline
			stroke_width: 1
		},
	]
}

// PaintableBox::paint_inspector_overlay_internal(). The palette-backed tooltip
// roles cross the compatibility boundary as their conventional UI colors.
fn compatibility_paint_box_inspector_overlay(layout_node &Node,
	rects CompatibilityInspectorBoxRects) []PaintCommand {
	mut commands := []PaintCommand{}
	commands << compatibility_inspector_rect_commands(rects.margin, '#ffff0064', '#ffff00')
	commands << compatibility_inspector_rect_commands(rects.padding, '#00ffff64', '#00ffff')
	commands << compatibility_inspector_rect_commands(rects.border, '#00800064', '#008000')
	commands << compatibility_inspector_rect_commands(rects.content, '#ff00ff64', '#ff00ff')
	// The compatibility renderer has a built-in SerenitySans fallback even when
	// an embedder has not installed FontPlugin (as in focused Layout tests).
	// That is the deterministic equivalent of Gfx::FontDatabase's 12px default
	// font used by the upstream inspector tooltip.
	font := platform.Font{
		family: 'sans-serif'
		point_size: 12
	}
	label := '${layout_node.debug_description()} ${rects.border.width}x${rects.border.height} @ ${rects.border.x},${rects.border.y}'
	run := platform.shape_text(0, 0, label, &font, .ltr)
	metrics := font.pixel_metrics()
	label_rect := LayoutRect{
		x: rects.border.x
		y: rects.border.y + rects.border.height
		width: css.CSSPixels.nearest_value_for(f64(run.width())).to_double() + 4
		height: f64(metrics.size) + 4
	}
	commands << PaintCommand{
		kind: 'fill_rect'
		x: label_rect.x
		y: label_rect.y
		width: label_rect.width
		height: label_rect.height
		color: '#ffffe1'
	}
	commands << PaintCommand{
		kind: 'stroke_rounded_rect'
		x: label_rect.x
		y: label_rect.y
		width: label_rect.width
		height: label_rect.height
		color: '#808080'
		stroke_width: 1
	}
	commands << PaintCommand{
		kind: 'draw_text'
		x: label_rect.x + 2
		y: label_rect.y
		width: f64(run.width())
		height: label_rect.height
		color: '#000000'
		text: label
		font_size: 12
		glyph_run: run
		glyph_translation_x: label_rect.x + 2
		glyph_translation_y: label_rect.y + 2 + f64(metrics.ascent)
		glyph_orientation: .horizontal
	}
	return commands
}

// PaintableWithLines::paint_text_fragment_debug_highlight().
fn paint_text_fragment_debug_highlight(fragment painting.PaintableFragment) []PaintCommand {
	rect := fragment.absolute_rect()
	baseline_y := rect.y + fragment.baseline
	return [
		PaintCommand{
			kind: 'stroke_rounded_rect'
			x: rect.x
			y: rect.y
			width: rect.width
			height: rect.height
			color: '#008000'
			stroke_width: 1
		},
		PaintCommand{
			kind: 'draw_line'
			color: '#ff0000'
			stroke_width: 1
			points: [rect.x, baseline_y, rect.x + rect.width - 1, baseline_y]
		},
	]
}

fn compatibility_collect_text_inspector_overlay(box &BlockBox, layout_handle voidptr,
	tree painting.AccumulatedVisualContextTree, snapshot painting.ScrollStateSnapshot,
	mut commands []PaintCommand) {
	for line in box.lines {
		for fragment in line.fragments {
			if fragment.layout_handle != layout_handle {
				continue
			}
			mut fragment_commands := paint_text_fragment_debug_highlight(fragment.paintable_fragment)
			context := flatten_compatibility_visual_context(tree, box.accumulated_visual_context_index, snapshot)
			compatibility_apply_inspector_context(mut fragment_commands, context, box.fixed_to_viewport)
			commands << fragment_commands
		}
	}
	for child in box.children {
		compatibility_collect_text_inspector_overlay(child, layout_handle, tree, snapshot, mut commands)
	}
}

// Paintable::paint_inspector_overlay().
fn (root &BlockBox) paint_inspector_overlay(document &dom.Document,
	tree painting.AccumulatedVisualContextTree,
	snapshot painting.ScrollStateSnapshot) []PaintCommand {
	layout_node := document.highlighted_layout_node() or { return []PaintCommand{} }
	layout_handle := layout_node.real_layout_handle()
	if layout_handle == unsafe { nil } {
		return []PaintCommand{}
	}
	mut rects := CompatibilityInspectorBoxRects{}
	compatibility_collect_inspector_box_rects(root, layout_handle, mut rects)
	if rects.found {
		source_node := unsafe { &Node(layout_handle) }
		mut commands := compatibility_paint_box_inspector_overlay(source_node, rects)
		context := flatten_compatibility_visual_context(tree, rects.context_index, snapshot)
		compatibility_apply_inspector_context(mut commands, context, rects.fixed)
		return commands
	}
	mut commands := []PaintCommand{}
	compatibility_collect_text_inspector_overlay(root, layout_handle, tree, snapshot, mut commands)
	return commands
}

fn display_list_command_nesting_change(kind string) int {
	return match kind {
		'begin_background_blend_group', 'begin_background_text_clip', 'begin_css_effect_layer', 'begin_css_filter_layer', 'begin_svg_mask_layer' {
			1
		}
		'end_background_blend_group', 'end_background_text_clip', 'end_css_effect_layer', 'end_css_filter_layer', 'end_svg_mask_layer' {
			-1
		}
		else { 0 }
	}
}

fn append_display_list_command_dump(command PaintCommand, mut builder strings.Builder) {
	builder.write_string(command.kind)
	if command.x != 0 || command.y != 0 || command.width != 0 || command.height != 0 {
		builder.write_string(' rect=[${command.x},${command.y} ${command.width}x${command.height}]')
	}
	if command.color != '' {
		builder.write_string(' color=${command.color}')
	}
	if command.text != '' {
		builder.write_string(' text=${command.text}')
	}
	if command.image_url() != '' {
		builder.write_string(' image=${command.image_url()}')
	}
}

fn viewport_display_list_dump(target voidptr) string {
	recording := unsafe { &DisplayListRecording(target) }
	mut builder := strings.new_builder(256 + recording.commands.len * 48)
	builder.write_string('AccumulatedVisualContext Tree:\n')
	for index := 1; index < recording.visual_context_tree.nodes.len; index++ {
		node := recording.visual_context_tree.nodes[index]
		for _ in 0 .. node.depth {
			builder.write_string('  ')
		}
		builder.writeln('[${index}] ${recording.visual_context_tree.dump(index)}')
	}

	builder.write_string('\nDisplayList:\n')
	mut indent := 0
	for command in recording.commands {
		nesting_change := display_list_command_nesting_change(command.kind)
		if nesting_change < 0 && indent > 0 {
			indent--
		}
		for _ in 0 .. indent {
			builder.write_string('  ')
		}
		append_display_list_command_dump(command, mut builder)
		builder.write_u8(`\n`)
		if nesting_change > 0 {
			indent++
		}
	}
	return builder.str()
}

fn viewport_build_stacking_context_tree(target voidptr) {
	mut result := viewport_layout_result(target)
	refresh_document_paint_tree_if_needed(mut result)
	if result.stacking_context_tree_is_valid {
		viewport_build_hit_test_display_list(target)
		return
	}
	// The compatibility paint tree preserves the stacking-context flags and
	// computes Ladybird's negative/block/float/inline/foreground/zero/positive
	// phase ordering. Retain a concrete context handle for DOM callers.
	result.stacking_context = &dom.StackingContext{
		concrete_handle: target
		dump_callback: viewport_stacking_context_dump
	}
	scratch := platform.begin_thread_scratch('compatibility paint plan')
	paint_order, paint_steps := result.paint_tree.collect_compatibility_paint_plan()
	viewport_reconcile_retained_paint_cache(mut result, paint_order)
	scratch.leave()
	previous_order := result.paint_order.data
	previous_steps := result.paint_steps.data
	if rebuild_stacking_plan_buffers || result.paint_order.cap < paint_order.len {
		result.paint_order = []PaintOrderEntry{cap: paint_order.len}
	} else {
		result.paint_order.delete_many(0, result.paint_order.len)
	}
	if rebuild_stacking_plan_buffers || result.paint_steps.cap < paint_steps.len {
		result.paint_steps = []CompatibilityPaintStep{cap: paint_steps.len}
	} else {
		result.paint_steps.delete_many(0, result.paint_steps.len)
	}
	result.paint_order << paint_order
	result.paint_steps << paint_steps
	scratch.finish()
	if stacking_plan_buffer_diagnostics {
		reused_order := result.paint_order.len > 0 && result.paint_order.data == previous_order
		reused_steps := result.paint_steps.len > 0 && result.paint_steps.data == previous_steps
		eprintln('VOX_STACKING_PLAN reused_order=${reused_order} reused_steps=${reused_steps} order=${result.paint_order.len} steps=${result.paint_steps.len}')
	}
	// Pointer identity can survive plan replacement when these buffers are
	// reused. Candidate indices still refer to the previous plan.
	result.entry_candidates.valid = false
	result.record_scratch.viewport_ink_cache.valid = false
	result.stacking_context_tree_is_valid = true
	viewport_build_hit_test_display_list(target)
}

fn viewport_build_hit_test_display_list(target voidptr) {
	mut result := viewport_layout_result(target)
	refresh_document_paint_tree_if_needed(mut result)
	if result.hit_test_display_list_is_valid {
		return
	}
	if !result.stacking_context_tree_is_valid {
		viewport_build_stacking_context_tree(target)
		return
	}
	if rebuild_hit_test_plan_buffers { result.hit_test_steps = []CompatibilityPaintStep{} }
	previous_storage := result.hit_test_steps.data
	result.hit_test_steps = result.paint_tree.compatibility_hit_test_steps(result.paint_order.len,
		result.hit_test_steps)
	if hit_test_plan_buffer_diagnostics {
		reused := result.hit_test_steps.len > 0 && result.hit_test_steps.data == previous_storage
		eprintln('VOX_HIT_TEST_PLAN reused=${reused} slots=${result.hit_test_steps.len} capacity=${result.hit_test_steps.cap}')
	}
	result.chrome_widget_boxes.clear()
	for step in result.hit_test_steps {
		if step.box.overlay != none && step.box.node_id != 0 {
			result.chrome_widget_boxes[u64(step.box.node_id)] = voidptr(step.box)
		}
	}
	result.hit_test_display_list_is_valid = true
}

fn viewport_invalidate_hit_test_display_list(target voidptr) {
	mut result := viewport_layout_result(target)
	// Discard borrowed box pointers before the renderer snapshot is retired.
	if result.hit_test_steps.len > 0 {
		unsafe { vmemset(result.hit_test_steps.data, 0, result.hit_test_steps.len * int(sizeof(CompatibilityPaintStep))) }
	}
	result.hit_test_steps.clear()
	result.chrome_widget_boxes.clear()
	result.hit_test_display_list_is_valid = false
}

fn take_document_hit_test_plan_storage(document &dom.Document) []CompatibilityPaintStep {
	mut previous := document_layout_result(document) or { return []CompatibilityPaintStep{} }
	viewport_invalidate_hit_test_display_list(voidptr(previous))
	storage := unsafe { previous.hit_test_steps }
	previous.hit_test_steps = []CompatibilityPaintStep{}
	return storage
}

fn (mut result DocumentLayoutResult) take_stacking_plan_storage() ([]PaintOrderEntry, []CompatibilityPaintStep) {
	if rebuild_stacking_plan_buffers { return []PaintOrderEntry{}, []CompatibilityPaintStep{} }
	mut order := unsafe { result.paint_order }
	mut steps := unsafe { result.paint_steps }
	order.delete_many(0, order.len)
	steps.delete_many(0, steps.len)
	result.paint_order = []PaintOrderEntry{}
	result.paint_steps = []CompatibilityPaintStep{}
	return order, steps
}

fn direct_child_stacking_contexts(box &BlockBox) []&BlockBox {
	mut contexts := []&BlockBox{}
	for child_index := 0; child_index < box.children.len; child_index++ {
		child := unsafe { &box.children[child_index] }
		if child.stacking_context {
			contexts << child
		} else {
			contexts << direct_child_stacking_contexts(child)
		}
	}
	contexts.sort_with_compare(fn (first &&BlockBox, second &&BlockBox) int {
		if first.z_index != second.z_index {
			return first.z_index - second.z_index
		}
		return 0
	})
	return contexts
}

fn dump_stacking_context(box &BlockBox, indent int, mut builder strings.Builder) {
	for _ in 0 .. indent {
		builder.write_string(' ')
	}
	rect := box.border_box()
	mut description := if box.tag_name.len > 0 { box.tag_name } else { 'anonymous' }
	if box.node_id != 0 {
		if node := dom.Node.from_unique_id(dom.UniqueNodeID(box.node_id)) {
			description = node.debug_description()
		}
	}
	z_index := if box.z_index_auto { 'auto' } else { box.z_index.str() }
	builder.write_string('SC for ${description} [${rect.x},${rect.y} ${rect.width}x${rect.height}] (z-index: ${z_index})')
	if box.paint_transform != [6]f64{} {
		builder.write_string(', has_transform')
	}
	builder.write_string('\n')
	children := direct_child_stacking_contexts(box)
	for child in children {
		dump_stacking_context(child, indent + 1, mut builder)
	}
}

fn viewport_stacking_context_dump(target voidptr) string {
	mut result := viewport_layout_result(target)
	restore_complete_paint_projection(mut result)
	mut builder := strings.new_builder(256)
	dump_stacking_context(&result.paint_tree, 0, mut builder)
	return builder.str()
}

fn viewport_stacking_context(target voidptr) &dom.StackingContext {
	viewport_build_stacking_context_tree(target)
	return viewport_layout_result(target).stacking_context
}

fn viewport_invalidate_stacking_context(target voidptr) {
	mut result := viewport_layout_result(target)
	if paint_phase_refresh_diagnostics && result.paint_phase_cache_valid {
		eprintln('VOX_PAINT_PHASE_INVALIDATE stacking-context entries=${result.paint_order.len}')
		print_backtrace()
	}
	result.stacking_context_tree_is_valid = false
	result.stacking_context = unsafe { nil }
	result.paint_order.delete_many(0, result.paint_order.len)
	result.paint_steps.delete_many(0, result.paint_steps.len)
	viewport_invalidate_hit_test_display_list(target)
	// The cache is indexed by the retained paint order. A rebuilt stacking tree
	// may assign different indices even when individual box commands are stable.
	clear_phase_command_storage(mut result.paint_phase_commands)
	result.paint_phase_command_count = 0
	result.paint_phase_cache_valid = false
	result.paint_phase_entry_valid.clear()
}

// Compositor samples keep the same retained boxes and stacking categories.
// Rebuild step membership for opacity zero and singular transforms, but keep
// each box's phase commands until the rebuilt order proves they still match.
fn viewport_invalidate_compositor_stacking_context(target voidptr) {
	mut result := viewport_layout_result(target)
	result.stacking_context_tree_is_valid = false
	result.stacking_context = unsafe { nil }
	result.paint_steps.delete_many(0, result.paint_steps.len)
	viewport_invalidate_hit_test_display_list(target)
}

fn viewport_reconcile_retained_paint_cache(mut result DocumentLayoutResult,
	paint_order []PaintOrderEntry) {
	if !result.paint_phase_cache_valid { return }
	mut same_order := result.paint_order.len == paint_order.len
		&& result.paint_phase_entry_valid.len == paint_order.len
		&& result.paint_phase_commands.len == paint_order.len * compatibility_paint_phase_count
	if same_order {
		for index, entry in paint_order {
			if voidptr(entry.box) != voidptr(result.paint_order[index].box) {
				same_order = false
				break
			}
		}
	}
	if !same_order {
		if paint_phase_refresh_diagnostics {
			report_paint_order_mismatch(result.paint_order, paint_order)
		}
		clear_phase_command_storage(mut result.paint_phase_commands)
		result.paint_phase_command_count = 0
		result.paint_phase_cache_valid = false
		result.paint_phase_entry_valid.clear()
		return
	}
	// Cached commands include both inherited opacity and text placement.
	for index, entry in paint_order {
		if !result.paint_phase_entry_valid[index] || (entry.opacity == result.paint_order[index].opacity
			&& entry.text_offset == result.paint_order[index].text_offset) { continue }
		for phase in 0 .. compatibility_paint_phase_count {
			bucket := index * compatibility_paint_phase_count + phase
			result.paint_phase_command_count -= result.paint_phase_commands[bucket].len
			clear_paint_phase_bucket(mut result.paint_phase_commands[bucket])
		}
		result.paint_phase_entry_valid[index] = false
	}
}

fn viewport_hit_test(target voidptr, x f64, y f64, type_ dom.HitTestType) ?dom.HitTestResult {
	return viewport_hit_test_with_culling(target, x, y, type_, !disable_hit_test_culling)
}

fn viewport_hit_test_with_culling(target voidptr, x f64, y f64, type_ dom.HitTestType,
	allow_culling bool) ?dom.HitTestResult {
	mut result := viewport_layout_result(target)
	viewport_build_hit_test_display_list(target)
	snapshot := result.scroll_state_snapshot
	metrics := painting.new_chrome_metrics(1.0) or { return none }
	mut hit_test_state := CompatibilityHitTestState{}
	mut memo := new_compatibility_hit_point_memo(&result.visual_context_tree, snapshot, x, y)
	// Exact queries skip runs and steps whose cached bounds miss the mapped
	// point; those steps cannot produce a candidate (see hit_test_step_bounds).
	culling := type_ == .exact && allow_culling && refresh_hit_test_culling(mut result)
	last := result.hit_test_steps.len - 1
	// StackingContext paints chrome in the overlay phase, fragments in the
	// foreground phase, and the box itself behind its descendants. Reversing
	// that retained source-shaped plan preserves the recursive hit-test order
	// without rebuilding or resorting the tree for every pointer event.
	for index := last; index >= 0; index-- {
		if culling {
			if index == last || index % hit_test_culling_block == hit_test_culling_block - 1 {
				block := index / hit_test_culling_block
				if !result.hit_test_culling.block_may_hit(block, mut memo) {
					index = block * hit_test_culling_block
					continue
				}
			}
			if !result.hit_test_culling.step_may_hit(index, mut memo) { continue }
		}
		step := result.hit_test_steps[index]
		box := step.box
		match step.phase {
			.overlay {
				// Child stacking-context roots are entered through
				// StackingContext::hit_test(), which does not run the ordinary
				// PaintableBox chrome/empty-host preamble. The viewport itself is
				// initially entered through PaintableBox::hit_test() and does.
				if box.stacking_context && voidptr(box) != voidptr(&result.paint_tree) {
					continue
				}
				// PaintableWithLines tests an empty editable host before chrome.
				if empty_editable_result := compatibility_empty_editable_hit_test_at(box, type_, mut memo) {
					if hit_test_state.consider_hit_test_result(empty_editable_result, type_) {
						return hit_test_state.result
					}
				}
				if chrome_result := compatibility_hit_test_chrome_at(box, mut memo, metrics) {
					if hit_test_state.consider_hit_test_result(chrome_result, type_) {
						return hit_test_state.result
					}
				}
			}
			.foreground {
				if compatibility_hit_test_fragments_at(result.document, box, type_, mut memo, mut hit_test_state) {
					return hit_test_state.result
				}
			}
			.border {
				candidate_node_id := box.node_id_for_hit_test()
				if candidate_node_id == 0 || !box.visible_for_pointer_events()
					|| !compatibility_box_contains_hit_test_point_at(box, box.stacking_context, mut memo) {
					continue
				}
				if type_ == .text_cursor {
					if caret := compatibility_caret_in_box_lines(box, mut memo) {
						return caret
					}
				}
				if element := element_for_paint_node_id(candidate_node_id) {
					candidate := dom.HitTestResult{
						element: element
						node: element.as_node()
					}
					if hit_test_state.consider_hit_test_result(candidate, type_) {
						return hit_test_state.result
					}
				}
			}
			else {}
		}
	}
	return hit_test_state.result
}

enum CompatibilityChromeWidgetKind {
	resize_handle
	horizontal_scrollbar
	vertical_scrollbar
}

struct CompatibilityChromeWidgetTarget {
	kind     CompatibilityChromeWidgetKind
	identity u64
}

fn compatibility_chrome_widget_target(id string) ?CompatibilityChromeWidgetTarget {
	parts := id.split(':')
	if parts.len != 2 {
		return none
	}
	kind := match parts[0] {
		'resize-handle' { CompatibilityChromeWidgetKind.resize_handle }
		'scrollbar-horizontal' { CompatibilityChromeWidgetKind.horizontal_scrollbar }
		'scrollbar-vertical' { CompatibilityChromeWidgetKind.vertical_scrollbar }
		else {
			return none
		}
	}
	identity := parts[1].u64()
	if identity == 0 {
		return none
	}
	return CompatibilityChromeWidgetTarget{kind, identity}
}

fn compatibility_request_box_repaint(box &BlockBox) {
	if box.node_id == 0 {
		return
	}
	if node := dom.Node.from_unique_id(dom.UniqueNodeID(box.node_id)) {
		if mut paintable := node.paintable_box() {
			paintable.set_needs_repaint(.paint_commands)
		}
	}
}

fn compatibility_apply_scrollbar_hover(mut box BlockBox,
	kind CompatibilityChromeWidgetKind, hovered bool) {
	match kind {
		.horizontal_scrollbar {
			if hovered {
				box.horizontal_scrollbar.mouse_enter()
			} else {
				box.horizontal_scrollbar.mouse_leave()
			}
			if box.horizontal_scrollbar.take_repaint_request() {
				compatibility_request_box_repaint(box)
			}
		}
		.vertical_scrollbar {
			if hovered {
				box.vertical_scrollbar.mouse_enter()
			} else {
				box.vertical_scrollbar.mouse_leave()
			}
			if box.vertical_scrollbar.take_repaint_request() {
				compatibility_request_box_repaint(box)
			}
		}
		.resize_handle {
			// ResizeHandle's source hover methods are no-ops.
		}
	}
}

// These methods expose the retained ChromeWidget objects across the compact
// layout boundary. EventHandler calls leave/enter in this order whenever the
// hit-tested widget changes, exactly like the C++ owner.
pub fn (mut result DocumentLayoutResult) chrome_widget_mouse_enter(id string) {
	target := compatibility_chrome_widget_target(id) or { return }
	viewport_build_stacking_context_tree(voidptr(result))
	box_pointer := result.chrome_widget_boxes[target.identity] or { return }
	mut box := unsafe { &BlockBox(box_pointer) }
	compatibility_apply_scrollbar_hover(mut box, target.kind, true)
}

pub fn (mut result DocumentLayoutResult) chrome_widget_mouse_leave(id string) {
	target := compatibility_chrome_widget_target(id) or { return }
	viewport_build_stacking_context_tree(voidptr(result))
	box_pointer := result.chrome_widget_boxes[target.identity] or { return }
	mut box := unsafe { &BlockBox(box_pointer) }
	compatibility_apply_scrollbar_hover(mut box, target.kind, false)
}

// EventHandler::update_cursor() gives a ChromeWidget's cursor precedence over
// the owning paintable's CSS cursor. Scrollbars inherit that cursor, while a
// ResizeHandle derives its physical cursor from resize, writing-mode and the
// mirrored chrome edge.
pub fn (mut result DocumentLayoutResult) chrome_widget_cursor(id string) ?painting.ResizeCursor {
	target := compatibility_chrome_widget_target(id) or { return none }
	if target.kind != .resize_handle {
		return none
	}
	viewport_build_stacking_context_tree(voidptr(result))
	box_pointer := result.chrome_widget_boxes[target.identity] or { return none }
	box := unsafe { &BlockBox(box_pointer) }
	if box.layout_handle == unsafe { nil } {
		return none
	}
	node := unsafe { &Node(box.layout_handle) }
	styled := node.as_node_with_style() or { return none }
	overlay := box.overlay or { return none }
	return painting.ResizeHandle.create().cursor(paintable_box_physical_resize_axes(node, styled.computed_values()), overlay.chrome_mirrored)
}

struct CompatibilityResizeHandleState {
mut:
	handle painting.ResizeHandle = painting.ResizeHandle.create()
	action ?page.ElementResizeAction
}

fn compatibility_resize_mode(value css.Resize) page.ResizeMode {
	return match value {
		.none_ { .none }
		.both { .both }
		.horizontal { .horizontal }
		.vertical { .vertical }
		.inline_ { .inline }
		.block { .block }
	}
}

fn compatibility_resize_writing_mode(value css.WritingMode) page.WritingMode {
	return match value {
		.horizontal_tb { .horizontal_tb }
		.vertical_rl { .vertical_rl }
		.vertical_lr { .vertical_lr }
		.sideways_rl { .sideways_rl }
		.sideways_lr { .sideways_lr }
	}
}

// ElementResizeAction::handle_pointer_move() resolves min/max percentages
// against the containing block's padding box, not the resized box itself.
fn compatibility_resize_reference_size(mut result DocumentLayoutResult,
	box &BlockBox) ?painting.Size {
	if box.layout_handle == unsafe { nil } {
		return none
	}
	node := unsafe { &Node(box.layout_handle) }
	containing_block := node.containing_block() or { return none }
	containing_box := result.retained_box_for_layout(voidptr(containing_block)) or { return none }
	padding_rect := containing_box.compatibility_absolute_padding_rect()
	return painting.Size{padding_rect.width, padding_rect.height}
}

fn compatibility_resize_constraints(mut result DocumentLayoutResult,
	box &BlockBox, layout_node &dom.LayoutNode, computed &css.ComputedValues) page.ResizeConstraints {
	mut min_width := ?f64(none)
	mut max_width := ?f64(none)
	mut min_height := ?f64(none)
	mut max_height := ?f64(none)
	if reference := compatibility_resize_reference_size(mut result, box) {
		if !computed.min_width().is_auto() {
			min_width = computed.min_width().to_px_for_layout_node(layout_node, css.CSSPixels.nearest_value_for(reference.width)).to_double()
		}
		if !computed.max_width().is_none() {
			max_width = computed.max_width().to_px_for_layout_node(layout_node, css.CSSPixels.nearest_value_for(reference.width)).to_double()
		}
		if !computed.min_height().is_auto() {
			min_height = computed.min_height().to_px_for_layout_node(layout_node, css.CSSPixels.nearest_value_for(reference.height)).to_double()
		}
		if !computed.max_height().is_none() {
			max_height = computed.max_height().to_px_for_layout_node(layout_node, css.CSSPixels.nearest_value_for(reference.height)).to_double()
		}
	}
	return page.ResizeConstraints{
		mode: compatibility_resize_mode(computed.resize())
		writing_mode: compatibility_resize_writing_mode(computed.writing_mode())
		rtl: computed.direction() == .rtl
		min_width: min_width
		max_width: max_width
		min_height: min_height
		max_height: max_height
		content_box: computed.box_sizing() == .content_box
		horizontal_noncontent: box.padding.left + box.padding.right + box.border.left + box.border.right
		vertical_noncontent: box.padding.top + box.padding.bottom + box.border.top + box.border.bottom
	}
}

// ResizeHandle::handle_pointer_event() owns the capture state while
// ElementResizeAction applies each accepted position to element.style.
fn compatibility_dispatch_resize_handle_pointer_event(mut result DocumentLayoutResult,
	box &BlockBox, event_type string, button int,
	visual_viewport_position painting.Point) painting.MouseAction {
	if box.node_id == 0 || box.layout_handle == unsafe { nil } {
		return .none
	}
	node := unsafe { &Node(box.layout_handle) }
	dom_node := node.dom_node() or { return .none }
	element := dom_node.as_element() or { return .none }
	dom_layout_node := dom_node.layout_node() or { return .none }
	mut state := result.resize_handle_states[box.node_id] or {
		CompatibilityResizeHandleState{}
	}
	was_resizing := state.handle.is_resizing
	event_is_accepted := if event_type == 'pointermove' {
		was_resizing
	} else {
		button == 0
	}
	action_result := state.handle.handle_pointer_event(event_type, button, visual_viewport_position)
	if !was_resizing && state.handle.is_resizing {
		border_box := box.border_box()
		state.action = page.ElementResizeAction{
			pointer_down_origin: page.PixelPoint{
				x: visual_viewport_position.x
				y: visual_viewport_position.y
			}
			initial_border_size: page.PixelSize{
				width: border_box.width
				height: border_box.height
			}
		}
	} else if was_resizing && event_is_accepted {
		if action := state.action {
			constraints := compatibility_resize_constraints(mut result, box, dom_layout_node, node.computed_values())
			if size := action.handle_pointer_move(page.PixelPoint{
				x: visual_viewport_position.x
				y: visual_viewport_position.y
			}, constraints) {
				style := css.inline_style(element)
				style.set_property('width', '${size.width:.2f}px')
				style.set_property('height', '${size.height:.2f}px')
			}
		}
	}
	if !state.handle.is_resizing {
		state.action = none
		result.resize_handle_states.delete(box.node_id)
	} else {
		result.resize_handle_states[box.node_id] = state
	}
	return action_result
}

fn compatibility_dispatch_scrollbar_pointer_event(mut result DocumentLayoutResult,
	mut box BlockBox,
	kind CompatibilityChromeWidgetKind, event_type string, button int,
	visual_viewport_position painting.Point, tree &painting.AccumulatedVisualContextTree,
	snapshot painting.ScrollStateSnapshot, metrics painting.ChromeMetrics) painting.MouseAction {
	if kind == .resize_handle {
		return compatibility_dispatch_resize_handle_pointer_event(mut result, &box, event_type, button, visual_viewport_position)
	}
	overlay := box.overlay or { return .none }
	direction := if kind == .horizontal_scrollbar {
		painting.ScrollDirection.horizontal
	} else {
		painting.ScrollDirection.vertical
	}
	local_position := paintable_box_transform_to_local_coordinates(box, visual_viewport_position, 1.0, tree, snapshot)
	geometry := box.compatibility_scrollbar_geometry_input(overlay, direction, metrics, if direction == .horizontal {
		box.horizontal_scrollbar.is_enlarged()
	} else {
		box.vertical_scrollbar.is_enlarged()
	})
	interaction := painting.ScrollbarInteractionInput{
		geometry: geometry
	}
	mut action := painting.MouseAction.none
	mut requested_offset := ?painting.Point(none)
	mut repaint_requested := false
	if direction == .horizontal {
		action = box.horizontal_scrollbar.handle_pointer_event(event_type, button, local_position, interaction)
		requested_offset = box.horizontal_scrollbar.take_requested_scroll_offset()
		repaint_requested = box.horizontal_scrollbar.take_repaint_request()
	} else {
		action = box.vertical_scrollbar.handle_pointer_event(event_type, button, local_position, interaction)
		requested_offset = box.vertical_scrollbar.take_requested_scroll_offset()
		repaint_requested = box.vertical_scrollbar.take_repaint_request()
	}
	if offset := requested_offset {
		if box.node_id != 0 {
			if node := dom.Node.from_unique_id(dom.UniqueNodeID(box.node_id)) {
				if mut paintable := node.paintable_box() {
					paintable.set_scroll_offset(dom.CSSPixelPoint_{
						x_: offset.x
						y_: offset.y
					})
				}
			}
		}
	}
	if repaint_requested {
		compatibility_request_box_repaint(box)
	}
	return action
}

pub fn (mut result DocumentLayoutResult) handle_scrollbar_pointer_event(id string,
	event_type string, button int, x f64, y f64) painting.MouseAction {
	target := compatibility_chrome_widget_target(id) or { return .none }
	mut document := unsafe { &dom.Document(result.document) }
	document.update_paint_and_hit_testing_properties_if_needed()
	viewport_build_stacking_context_tree(voidptr(result))
	box_pointer := result.chrome_widget_boxes[target.identity] or { return .none }
	mut box := unsafe { &BlockBox(box_pointer) }
	snapshot := result.scroll_state_snapshot
	metrics := painting.new_chrome_metrics(1.0) or { return .none }
	return compatibility_dispatch_scrollbar_pointer_event(mut result, mut box, target.kind, event_type, button, painting.Point{x, y}, result.visual_context_tree, snapshot, metrics)
}

struct CompatibilityHitTestState {
mut:
	result ?dom.HitTestResult
}

// One hit-test query maps the same viewport point into the visual context of
// every candidate step. Long documents share a handful of contexts across
// thousands of boxes, so resolve each context's ancestor chain once per query.
// Results equal paintable_box_transform_point_to_local() at one device pixel
// per CSS pixel, including clip rejection.
const disable_hit_point_memo = os.getenv('VOX_DISABLE_HIT_POINT_MEMO') != ''

// Entries live in storage shared by every main-thread query, stamped with the
// query's generation (`generation << 1 | rejected`). Allocating tree-sized
// vectors per query leaked about 33 KB per wheel event on a 1,000-comment
// page under -prealloc, which never frees them. A unique generation per memo
// keeps nested or interleaved queries independent: an entry another query
// overwrote no longer carries this one's stamp and is resolved again.
struct HitPointMemoStorage {
mut:
	generation u64
	stamps     []u64
	points     []painting.Point
}

__global hit_point_memo_main_storage &HitPointMemoStorage

struct CompatibilityHitPointMemo {
	tree     &painting.AccumulatedVisualContextTree = unsafe { nil }
	snapshot painting.ScrollStateSnapshot
	point    painting.Point
mut:
	storage    &HitPointMemoStorage = unsafe { nil }
	generation u64
	on_main    bool
}

fn new_compatibility_hit_point_memo(tree &painting.AccumulatedVisualContextTree,
	snapshot painting.ScrollStateSnapshot, x f64, y f64) CompatibilityHitPointMemo {
	on_main := platform.is_main_thread()
	mut storage := &HitPointMemoStorage(unsafe { nil })
	if on_main {
		if isnil(hit_point_memo_main_storage) {
			persistent := platform.enter_persistent()
			hit_point_memo_main_storage = &HitPointMemoStorage{}
			platform.leave_persistent(persistent)
		}
		storage = hit_point_memo_main_storage
	} else {
		// Worker queries keep private storage in their own allocation scope.
		storage = &HitPointMemoStorage{}
	}
	storage.generation++
	return CompatibilityHitPointMemo{
		tree:       unsafe { tree }
		snapshot:   snapshot
		point:      painting.Point{x, y}
		storage:    storage
		generation: storage.generation
		on_main:    on_main
	}
}

fn (mut memo CompatibilityHitPointMemo) local(index int) ?painting.Point {
	if index == 0 {
		return memo.point
	}
	if index < 0 || index >= memo.tree.nodes.len {
		return none
	}
	mut storage := memo.storage
	if storage.stamps.len < memo.tree.nodes.len {
		// Grow geometrically to the largest tree seen. Fresh zero stamps
		// match no live query, so other memos only resolve entries again.
		length := memo.tree.nodes.len + memo.tree.nodes.len / 2
		persistent := platform.enter_persistent_if(memo.on_main)
		storage.stamps = []u64{len: length}
		storage.points = []painting.Point{len: length}
		platform.leave_persistent(persistent)
	}
	if !disable_hit_point_memo {
		stamp := storage.stamps[index]
		if stamp >> 1 == memo.generation {
			if stamp & 1 == 1 {
				return none
			}
			return storage.points[index]
		}
	}
	device_position := paintable_box_point_to_device_pixels(memo.point, 1.0)
	mapped := memo.tree.transform_point_for_hit_test(index, device_position, memo.snapshot) or {
		storage.stamps[index] = memo.generation << 1 | 1
		return none
	}
	local := paintable_box_point_to_css_pixels(mapped, 1.0)
	storage.stamps[index] = memo.generation << 1
	storage.points[index] = local
	return local
}

fn compatibility_hit_test_distance(distance ?f64) f64 {
	// CSSPixels::max_integer_value is the fallback in PaintableBox.cpp. The
	// fixed-point maximum itself still contains its 63/64 fractional tail.
	return distance or { math.floor(css.CSSPixels.max().to_double()) }
}

// PaintableBox::hit_test() retains the candidate with either a smaller
// vertical or horizontal distance. This deliberately mirrors its non-
// lexicographic comparison rather than replacing it with an invented metric.
fn compatibility_hit_test_result_is_better(candidate dom.HitTestResult, current ?dom.HitTestResult) bool {
	result := current or { return true }
	return compatibility_hit_test_distance(candidate.vertical_distance) < compatibility_hit_test_distance(result.vertical_distance)
		|| compatibility_hit_test_distance(candidate.horizontal_distance) < compatibility_hit_test_distance(result.horizontal_distance)
}

fn compatibility_hit_test_result_has_zero_distances(result dom.HitTestResult) bool {
	vertical_distance := result.vertical_distance or { return false }
	horizontal_distance := result.horizontal_distance or { return false }
	return vertical_distance == 0 && horizontal_distance == 0
}

fn (mut state CompatibilityHitTestState) consider_hit_test_result(candidate dom.HitTestResult,
	type_ dom.HitTestType) bool {
	mut result := state.result or { candidate }
	if compatibility_hit_test_result_is_better(candidate, state.result) {
		result = candidate
	}
	state.result = result
	return type_ == .exact || compatibility_hit_test_result_has_zero_distances(result)
}

fn compatibility_element_for_hit_node(node &dom.Node) &dom.Element {
	if element := node.as_element() {
		return element
	}
	if element := node.parent_element() {
		return element
	}
	return unsafe { platform.null_reference[dom.Element]() }
}

fn compatibility_hit_test_result_for_node(node &dom.Node, index_in_node int,
	vertical_distance ?f64, horizontal_distance ?f64,
	caret_rect ?dom.CSSPixelRect_) dom.HitTestResult {
	return dom.HitTestResult{
		element: compatibility_element_for_hit_node(node)
		node: node
		index_in_node: index_in_node
		caret_rect: caret_rect
		vertical_distance: vertical_distance
		horizontal_distance: horizontal_distance
	}
}

fn compatibility_caret_rect_for_fragment(box &BlockBox,
	fragment painting.PaintableFragment, index_in_node int,
	tree &painting.AccumulatedVisualContextTree,
	snapshot painting.ScrollStateSnapshot) dom.CSSPixelRect_ {
	mut rect := fragment.range_rect(.start_and_end, index_in_node, index_in_node)
	context_index := box.accumulated_visual_context_for_descendants_idx
	if context_index != 0 {
		rect = tree.transform_rect_to_viewport(context_index, rect, snapshot)
	}
	return dom.CSSPixelRect_{
		x_: rect.x
		y_: rect.y
		width_: rect.width
		height_: rect.height
	}
}

fn compatibility_hit_test_result_for_chrome(box &BlockBox, chrome_widget_id string) dom.HitTestResult {
	mut dom_node := unsafe { &dom.Node(nil) }
	if box.layout_handle != unsafe { nil } {
		layout_node := unsafe { &Node(box.layout_handle) }
		if node := layout_node.dom_node() {
			dom_node = node
		}
	}
	if dom_node == unsafe { nil } {
		node_id := box.node_id_for_hit_test()
		if node_id != 0 {
			if node := dom.Node.from_unique_id(dom.UniqueNodeID(node_id)) {
				dom_node = node
			}
		}
	}
	return dom.HitTestResult{
		element: if dom_node == unsafe { nil } {
			unsafe { &dom.Element(nil) }
		} else {
			compatibility_element_for_hit_node(dom_node)
		}
		node: dom_node
		chrome_widget_id: chrome_widget_id
	}
}

fn compatibility_uses_paintable_with_lines_hit_test(box &BlockBox) bool {
	if !box.paintable_with_lines {
		return false
	}
	if box.layout_handle == unsafe { nil } {
		return true
	}
	layout_node := unsafe { &Node(box.layout_handle) }
	return layout_node.children_are_inline()
}

// Direct translation of PaintableBox::hit_test_chrome(). Resize chrome wins
// over horizontal and then vertical scrollbars in their overlapping corners.
fn compatibility_hit_test_chrome(box &BlockBox, x f64, y f64,
	tree &painting.AccumulatedVisualContextTree, snapshot painting.ScrollStateSnapshot,
	metrics painting.ChromeMetrics) ?dom.HitTestResult {
	mut memo := new_compatibility_hit_point_memo(tree, snapshot, x, y)
	return compatibility_hit_test_chrome_at(box, mut memo, metrics)
}

fn compatibility_hit_test_chrome_at(box &BlockBox, mut memo CompatibilityHitPointMemo,
	metrics painting.ChromeMetrics) ?dom.HitTestResult {
	// Every result below requires retained chrome. Test it before resolving
	// the layout node for each box of a long document.
	overlay := box.overlay or { return none }
	uses_lines_hit_test := compatibility_uses_paintable_with_lines_hit_test(box)
	if !box.visible || (!uses_lines_hit_test && !box.pointer_events_enabled) {
		return none
	}
	has_resizer := overlay.has_resizer
	can_scroll_horizontally := overlay.scrollbar_width != .none_
		&& overlay.can_scroll_horizontally
	can_scroll_vertically := overlay.scrollbar_width != .none_ && overlay.can_scroll_vertically
	if !has_resizer && !can_scroll_horizontally && !can_scroll_vertically {
		return none
	}
	// PaintableBox::transform_to_local_coordinates() keeps the screen point
	// when the context rejects it.
	position := if uses_lines_hit_test {
		memo.point
	} else {
		memo.local(box.accumulated_visual_context_index) or { memo.point }
	}
	if box.node_id == 0 {
		return none
	}
	identity := u64(box.node_id)
	if has_resizer && box.compatibility_resizer_contains(position, overlay, metrics) {
		return compatibility_hit_test_result_for_chrome(box, 'resize-handle:${identity}')
	}
	if overlay.scrollbar_width == .none_ {
		return none
	}
	for direction in [painting.ScrollDirection.horizontal, .vertical] {
		can_scroll := if direction == .horizontal {
			can_scroll_horizontally
		} else {
			can_scroll_vertically
		}
		if !can_scroll {
			continue
		}
		scrollbar := if direction == .horizontal {
			&box.horizontal_scrollbar
		} else {
			&box.vertical_scrollbar
		}
		input := box.compatibility_scrollbar_geometry_input(overlay, direction, metrics, scrollbar.is_enlarged())
		if scrollbar.contains(position, input) {
			name := if direction == .horizontal { 'horizontal' } else { 'vertical' }
			return compatibility_hit_test_result_for_chrome(box, 'scrollbar-${name}:${identity}')
		}
	}
	return none
}

// PaintableWithLines::hit_test()'s empty-editable fast path. It precedes the
// ordinary child/fragment walk and gives an empty editing host an exact cursor
// position at DOM offset zero.
fn compatibility_empty_editable_hit_test(box &BlockBox, x f64, y f64,
	type_ dom.HitTestType, tree &painting.AccumulatedVisualContextTree,
	snapshot painting.ScrollStateSnapshot) ?dom.HitTestResult {
	mut memo := new_compatibility_hit_point_memo(tree, snapshot, x, y)
	return compatibility_empty_editable_hit_test_at(box, type_, mut memo)
}

fn compatibility_empty_editable_hit_test_at(box &BlockBox, type_ dom.HitTestType,
	mut memo CompatibilityHitPointMemo) ?dom.HitTestResult {
	if type_ != .text_cursor || !box.paintable_with_lines || box.children.len > 0
		|| box.lines.any(it.fragments.len > 0) || !box.visible || !box.pointer_events_enabled
		|| box.layout_handle == unsafe { nil } {
		return none
	}
	layout_node := unsafe { &Node(box.layout_handle) }
	dom_node := layout_node.dom_node() or { return none }
	if !dom_node.is_editable_or_editing_host() {
		return none
	}
	local_position := memo.local(box.accumulated_visual_context_index) or { return none }
	if !box.border_box_contains_hit_test_point(local_position) {
		return none
	}
	return compatibility_hit_test_result_for_node(dom_node, 0, f64(0), f64(0), none)
}

fn compatibility_text_cursor_common_ancestor_parent(document &dom.Document) ?&dom.Node {
	selection := document.get_selection() or { return none }
	range := selection.range() or { return none }
	common_ancestor := range.common_ancestor_container()
	return common_ancestor.parent() or { common_ancestor }
}

// Direct translation of PaintableWithLines::hit_test_fragments(). Fragment
// geometry is already absolute in the containing block's descendant visual
// space, including its scroll offset.
fn compatibility_hit_test_fragments(document &dom.Document, box &BlockBox, x f64,
	y f64, type_ dom.HitTestType, tree &painting.AccumulatedVisualContextTree,
	snapshot painting.ScrollStateSnapshot, mut hit_test_state CompatibilityHitTestState) bool {
	mut memo := new_compatibility_hit_point_memo(tree, snapshot, x, y)
	return compatibility_hit_test_fragments_at(document, box, type_, mut memo, mut hit_test_state)
}

fn compatibility_hit_test_fragments_at(document &dom.Document, box &BlockBox,
	type_ dom.HitTestType, mut memo CompatibilityHitPointMemo,
	mut hit_test_state CompatibilityHitTestState) bool {
	if !compatibility_uses_paintable_with_lines_hit_test(box) || !box.visible
		|| !box.pointer_events_enabled {
		return false
	}
	tree := memo.tree
	snapshot := memo.snapshot
	local_position := if box.stacking_context {
		memo.local(box.accumulated_visual_context_index) or { return false }
	} else {
		memo.local(box.accumulated_visual_context_for_descendants_idx) or { return false }
	}
	common_ancestor_parent := if type_ == .text_cursor {
		compatibility_text_cursor_common_ancestor_parent(document)
	} else {
		?&dom.Node(none)
	}
	for line_index in 0 .. box.lines.len {
		line := unsafe { &box.lines[line_index] }
  if type_ == .exact {
   for region_index := line.inline_hit_regions.len-1; region_index >= 0; region_index-- {
    region := line.inline_hit_regions[region_index]
    if !region.radii.contains(local_position,region.rect) { continue }
    node := unsafe { &Node(region.layout_handle) }.dom_node() or { continue }
    candidate := compatibility_hit_test_result_for_node(node,0,0,0,none)
    if hit_test_state.consider_hit_test_result(candidate,type_) { return true }
   }
  }
		for fragment_index in 0 .. line.fragments.len {
			// Borrow each fragment: this scan visits every fragment of every
			// box with lines, and a by-value TextFragment copies its wide record.
			fragment := unsafe { &line.fragments[fragment_index] }
			paintable_fragment := unsafe { &fragment.paintable_fragment }
			// PaintableFragment::absolute_rect(), without copying the fragment.
			fragment_rect := painting.Rect{paintable_fragment.offset.x + paintable_fragment.containing_block_offset.x,
				paintable_fragment.offset.y + paintable_fragment.containing_block_offset.y,
				paintable_fragment.size.width, paintable_fragment.size.height}
			// Exact pointer hits cannot use an out-of-bounds fragment. Avoid
			// querying its style and DOM ancestry while scanning long documents.
			// Cursor hit testing still considers nearby fragment edges.
			if type_ == .exact && !fragment_rect.contains(local_position) { continue }
			if fragment.layout_handle == unsafe { nil } {
				continue
			}
			layout_node := unsafe { &Node(fragment.layout_handle) }
			computed := layout_node.computed_values()
			if layout_node.establishes_stacking_context() || computed.visibility() != .visible
				|| !paintable_visible_for_hit_testing(layout_node, computed) {
				continue
			}
			dom_node := layout_node.dom_node() or { continue }
			if fragment_rect.contains(local_position) {
				index_in_node := if layout_node.is_text_node() {
					fragment.paintable_fragment.index_in_node_for_point(local_position)
				} else {
					0
				}
				caret_rect := compatibility_caret_rect_for_fragment(box,
					fragment.paintable_fragment, index_in_node, tree, snapshot)
				candidate := compatibility_hit_test_result_for_node(dom_node, index_in_node,
					f64(0), f64(0), caret_rect)
				if hit_test_state.consider_hit_test_result(candidate, type_) {
					return true
				}
				continue
			}
			if type_ != .text_cursor || layout_node.user_select_used_value() == .none_ {
				continue
			}
			ancestor := common_ancestor_parent or { continue }
			if !ancestor.is_ancestor_of(dom_node) {
				continue
			}

			mut candidate := ?dom.HitTestResult(none)
			if fragment_rect.bottom() - 1 <= local_position.y {
				index_in_node := fragment.paintable_fragment.source_end_offset()
				caret_rect := compatibility_caret_rect_for_fragment(box,
					fragment.paintable_fragment, index_in_node, tree, snapshot)
				hit := compatibility_hit_test_result_for_node(dom_node, index_in_node,
					local_position.y - fragment_rect.bottom(), none, caret_rect)
				candidate = hit
			} else if local_position.y < fragment_rect.top() {
				index_in_node := fragment.paintable_fragment.start_offset
				caret_rect := compatibility_caret_rect_for_fragment(box,
					fragment.paintable_fragment, index_in_node, tree, snapshot)
				hit := compatibility_hit_test_result_for_node(dom_node, index_in_node,
					fragment_rect.top() - local_position.y, none, caret_rect)
				candidate = hit
			} else if fragment_rect.top() <= local_position.y {
				if local_position.x < fragment_rect.left() {
					index_in_node := fragment.paintable_fragment.start_offset
					caret_rect := compatibility_caret_rect_for_fragment(box,
						fragment.paintable_fragment, index_in_node, tree, snapshot)
					hit := compatibility_hit_test_result_for_node(dom_node, index_in_node,
						f64(0), fragment_rect.left() - local_position.x, caret_rect)
					candidate = hit
				} else if local_position.x > fragment_rect.right() {
					index_in_node := fragment.paintable_fragment.source_end_offset()
					caret_rect := compatibility_caret_rect_for_fragment(box,
						fragment.paintable_fragment, index_in_node, tree, snapshot)
					hit := compatibility_hit_test_result_for_node(dom_node, index_in_node,
						f64(0), local_position.x - fragment_rect.right(), caret_rect)
					candidate = hit
				}
			}
			if value := candidate {
				if hit_test_state.consider_hit_test_result(value, type_) {
					return true
				}
			}
		}
	}
	return false
}

fn viewport_hit_test_all(target voidptr, x f64, y f64) []&dom.Element {
	mut result := viewport_layout_result(target)
	viewport_build_hit_test_display_list(target)
	snapshot := result.scroll_state_snapshot
	metrics := painting.new_chrome_metrics(1.0) or { return []&dom.Element{} }
	mut elements := []&dom.Element{}
	mut memo := new_compatibility_hit_point_memo(&result.visual_context_tree, snapshot, x, y)
	for index := result.hit_test_steps.len - 1; index >= 0; index-- {
		step := result.hit_test_steps[index]
		box := step.box
		match step.phase {
			.overlay {
				if box.stacking_context && voidptr(box) != voidptr(&result.paint_tree) {
					continue
				}
				if chrome_result := compatibility_hit_test_chrome_at(box, mut memo, metrics) {
					if chrome_result.element != unsafe { nil } {
						elements << chrome_result.element
					}
				}
			}
			.border {
				node_id := box.node_id_for_hit_test()
				if node_id == 0 || !box.visible_for_pointer_events()
					|| !compatibility_box_contains_hit_test_point_at(box, box.stacking_context, mut memo) {
					continue
				}
				if element := element_for_paint_node_id(node_id) {
					elements << element
				}
			}
			else {}
		}
	}
	return elements
}

fn compatibility_box_contains_hit_test_point(box &BlockBox, x f64, y f64,
	stacking_context_root bool, tree &painting.AccumulatedVisualContextTree,
	snapshot painting.ScrollStateSnapshot) bool {
	mut memo := new_compatibility_hit_point_memo(tree, snapshot, x, y)
	return compatibility_box_contains_hit_test_point_at(box, stacking_context_root, mut memo)
}

fn compatibility_box_contains_hit_test_point_at(box &BlockBox, stacking_context_root bool,
	mut memo CompatibilityHitPointMemo) bool {
	local_point := memo.local(box.accumulated_visual_context_index) or { return false }
	if box.has_svg_hit_geometry() {
		return box.svg_contains_hit_test_point(local_point)
	}
	if !box.svg_path_bounding_box_contains_hit_test_point(local_point) {
		return false
	}
	if stacking_context_root {
		// StackingContext::hit_test() intentionally performs only the final
		// absolute-border-box containment check here.
		border_box := box.border_box()
		return border_box.contains(local_point.x, local_point.y)
	}
	// PaintableBox::hit_test() applies the normalized border radii after mapping
	// the viewport point into the box's local coordinate space.
	return box.border_box_contains_hit_test_point(local_point)
}

// Lower retained mask and pattern tile operations into the renderer's paint transport.
// The device-pixel tile bounds enable lowering of isolated pattern filters.
struct SVGPatternFilterPlacement {
	depth int
	x     f64
	y     f64
}

pub fn compatibility_lower_svg_mask_operations(source []painting.SVGMaskPaintOperation,
	transform [6]f64, pattern_tile ?painting.Rect) ?[]PaintMaskOperation {
	mut operations := []PaintMaskOperation{cap: source.len}
	mut placement := unsafe { transform }
	mut filter_depth := 0
	mut offsets := []SVGPatternFilterPlacement{}
	for index := 0; index < source.len; index++ {
		operation := &source[index]
		mut operation_kind := PaintMaskOperationKind.path
		match operation.kind {
			.begin_filter {
				if tile := pattern_tile {
					filter := operation.filter?
					filter_depth++
					if opacity := filter.opacity_filter_amount() {
						if painting.svg_pattern_opacity_is_transparent(opacity) {
							index = painting.svg_pattern_scope_end(source, index)?
							filter_depth--
							continue
						}
						operations << PaintMaskOperation{kind: .begin_opacity, opacity: opacity}
					} else if offset := filter.source_pattern_offset() {
						affine := painting.Affine{placement[0], placement[1], placement[2],
							placement[3], placement[4], placement[5]}
						projected := offset.transformed(affine)?
						// Edges outside the tile cannot affect its raster.
						crop := projected.region.intersection(tile)
						if crop.is_empty() {
							// This isolated result is transparent, including any nested filters.
							depth := filter_depth
							for index + 1 < source.len && filter_depth >= depth {
								index++
								match source[index].kind {
									.begin_filter { filter_depth++ }
									.end_filter { filter_depth-- }
									else {}
								}
							}
							if filter_depth >= depth { return none }
							continue
						}
						delta := projected.delta
						// Rasterize the translated source directly on the destination grid.
						if math.floor(delta.x) != delta.x || math.floor(delta.y) != delta.y {
							return none
						}
						// Keep every raster pixel covered by the output subregion.
						left := math.floor(crop.x)
						top := math.floor(crop.y)
						pixel_crop := painting.Rect{left, top, math.ceil(crop.right()) - left,
							math.ceil(crop.bottom()) - top}
						offsets << SVGPatternFilterPlacement{filter_depth, placement[4], placement[5]}
						placement[4] += delta.x
						placement[5] += delta.y
						if !math.is_finite(placement[4]) || !math.is_finite(placement[5]) { return none }
						operations << PaintMaskOperation{
							kind: .begin_opacity
							filter: &PaintSVGMaskFilter{
								bounds: pixel_crop
								source_alpha: projected.source_alpha
							}
						}
					} else {
						effect := filter.source_color_filter()?
						bounds := if rect := filter.bounds {
							affine := painting.Affine{placement[0], placement[1], placement[2],
								placement[3], placement[4], placement[5]}
							?painting.Rect(affine.map_rect(rect))
						} else {
							?painting.Rect(none)
						}
						operations << PaintMaskOperation{
							kind: .begin_opacity
							filter: &PaintSVGMaskFilter{effect: effect, bounds: bounds}
						}
					}
				}
				continue
			}
			.end_filter {
				if pattern_tile != none {
					if filter_depth == 0 { return none }
					if offsets.len != 0 && offsets.last().depth == filter_depth {
						saved := offsets.pop()
						placement[4] = saved.x
						placement[5] = saved.y
					}
					filter_depth--
					operations << PaintMaskOperation{kind: .end_opacity}
				}
				continue
			}
			.begin_opacity {
				if pattern_tile != none && painting.svg_pattern_opacity_is_transparent(operation.opacity) {
					index = painting.svg_pattern_scope_end(source, index)?
					continue
				}
				operation_kind = .begin_opacity
			}
			.end_opacity { operation_kind = .end_opacity }
			.image { operation_kind = .image }
			.path { operation_kind = .path }
		}
		operation_transform := multiply_affine(placement, [
			operation.transform.a,
			operation.transform.b,
			operation.transform.c,
			operation.transform.d,
			operation.transform.e,
			operation.transform.f,
		]!)
		operations << PaintMaskOperation{
			kind: operation_kind
			opacity: operation.opacity
			image_url: operation.image_url
			image_rect: LayoutRect{
				x: operation.image_rect.x
				y: operation.image_rect.y
				width: operation.image_rect.width
				height: operation.image_rect.height
			}
			image_position_x: operation.image_position_x
			image_position_y: operation.image_position_y
			image_rendering: operation.image_rendering
			image_paintable: operation.image_paintable
			path_data: compatibility_pack_clip_path_segments(operation.path)
			path_even_odd: operation.path.fill_rule == .even_odd
			transform: operation_transform
			fill_color: painting_color_string(operation.fill_color)
			stroke_color: painting_color_string(operation.stroke_color)
			fill_linear_gradient: operation.fill_linear_gradient
			stroke_linear_gradient: operation.stroke_linear_gradient
			fill_radial_gradient: operation.fill_radial_gradient
			stroke_radial_gradient: operation.stroke_radial_gradient
			fill_pattern: operation.fill_pattern
			stroke_pattern: operation.stroke_pattern
			has_fill: operation.has_fill
			has_stroke: operation.has_stroke
			fill_opacity: operation.fill_opacity
			stroke_opacity: operation.stroke_opacity
			stroke_width: operation.stroke_width
			stroke_dasharray: operation.stroke_dasharray
			stroke_dashoffset: operation.stroke_dashoffset
			non_scaling_stroke: operation.non_scaling_stroke
			stroke_linecap: int(operation.stroke_linecap)
			stroke_linejoin: int(operation.stroke_linejoin)
			stroke_miterlimit: operation.stroke_miter_limit
			stroke_first: operation.stroke_first
		}
	}
	if filter_depth != 0 { return none }
	return operations
}

// Recover the concrete renderer commands retained by a DOM DisplayList. Like
// upstream's RefPtr<DisplayList>, the returned array shares immutable command
// storage with the display list instead of cloning every command at the native
// boundary.
pub fn display_list_commands(display_list &dom.DisplayList) []PaintCommand {
	recording := display_list_recording(display_list) or { return []PaintCommand{} }
	return recording.commands
}
