module layout

import dom
import os
import platform

// TreeBuilder already assigns dense preorder ranges, including text nodes.
// The pointer table and cached inline pieces are private to one traversal.
// Published DOM mirrors and their geometry continue to use document storage.
struct DOMLayoutAttachmentWorkspace {
	order &LayoutTreeOrder = unsafe { nil }
	start u32
mut:
	arena &platform.Arena = unsafe { nil }
	slots []&dom.LayoutNode
	other map[u64]&dom.LayoutNode
	inline_pieces map[u64][]InlineBoxPiece
}

fn DOMLayoutAttachmentWorkspace.new(root &Node) DOMLayoutAttachmentWorkspace {
	mut arena := unsafe { &platform.Arena(nil) }
	mut entry := platform.ArenaEntry{}
	$if prealloc {
		if platform.current_retained_arena() != unsafe { nil } {
			arena = platform.new_arena('DOM layout attachment')
			entry = arena.enter()
		}
	}
	defer { if arena != unsafe { nil } { arena.leave(entry) } }
	if root.tree_order_ != unsafe { nil } && root.tree_order_.valid
		&& root.tree_order_owner_ == voidptr(root) {
		return DOMLayoutAttachmentWorkspace{
			order: root.tree_order_
			start: root.tree_order_start_
			arena: arena
			slots: []&dom.LayoutNode{len:int(root.tree_order_end_ - root.tree_order_start_), init:unsafe { nil }}
		}
	}
	return DOMLayoutAttachmentWorkspace{arena: arena}
}

fn (mut index DOMLayoutAttachmentWorkspace) finish() {
	if index.arena != unsafe { nil } {
		if incremental_layout_diagnostics {
			usage := index.arena.usage()
			eprintln('VOX_DOM_ATTACHMENT_WORKSPACE used=${usage.used} slots=${index.slots.len} inline_containers=${index.inline_pieces.len}')
		}
		index.arena.release()
		index.arena = unsafe { nil }
	}
}

fn (index &DOMLayoutAttachmentWorkspace) slot(node &Node) ?int {
	if index.order != unsafe { nil } && voidptr(index.order) == voidptr(node.tree_order_)
		&& node.tree_order_owner_ == voidptr(node) && node.tree_order_start_ >= index.start {
		position := node.tree_order_start_ - index.start
		if position < u32(index.slots.len) { return int(position) }
	}
	return none
}

fn (mut index DOMLayoutAttachmentWorkspace) set(node &Node, mirror &dom.LayoutNode) {
	if position := index.slot(node) {
		index.slots[position] = mirror
		return
	}
	mut entry := platform.ArenaEntry{}
	if index.arena != unsafe { nil } { entry = index.arena.enter() }
	index.other[u64(voidptr(node))] = mirror
	if index.arena != unsafe { nil } { index.arena.leave(entry) }
}

fn (index &DOMLayoutAttachmentWorkspace) get(node &Node) ?&dom.LayoutNode {
	if position := index.slot(node) {
		mirror := index.slots[position]
		if mirror != unsafe { nil } && mirror.layout_handle == voidptr(node) { return mirror }
		return none
	}
	if mirror := index.other[u64(voidptr(node))] { return mirror }
	// Public attachment helpers also accept unindexed trees and value copies.
	// If a callback reindexes an already visited node, its old slot still owns
	// the recorded association, just as an address map would.
	for mirror in index.slots {
		if mirror != unsafe { nil } && mirror.layout_handle == voidptr(node) { return mirror }
	}
	return none
}

// The inline box pieces a committed attachment computed for each block
// container, handed to the paint projection that follows it for the same
// LayoutState. The projection needs every container's pieces for its inline
// hit regions and computed them all again. The record and the pieces live in
// the attachment's arena, released after that projection or at the next
// committed attachment.
@[heap]
struct AttachedInlinePieces {
	state  voidptr
	pieces map[u64][]InlineBoxPiece
	arena  &platform.Arena = unsafe { nil }
}

__global attached_inline_pieces &AttachedInlinePieces

// Same-binary control: the projection computes its own inline box pieces.
const disable_attached_inline_pieces = os.getenv('VOX_DISABLE_ATTACHED_INLINE_PIECES') != ''

fn release_attached_inline_pieces() {
	handoff := attached_inline_pieces
	if handoff == unsafe { nil } { return }
	attached_inline_pieces = unsafe { nil }
	if handoff.arena != unsafe { nil } {
		mut arena := unsafe { &platform.Arena(handoff.arena) }
		arena.release()
	}
}

// Keep the workspace's pieces, and the arena holding them, for the
// projection of `state`.
fn (mut index DOMLayoutAttachmentWorkspace) hand_off_inline_pieces(state &LayoutState) {
	release_attached_inline_pieces()
	if disable_attached_inline_pieces || index.inline_pieces.len == 0 { return }
	mut entry := platform.ArenaEntry{}
	if index.arena != unsafe { nil } { entry = index.arena.enter() }
	handoff := &AttachedInlinePieces{
		state:  voidptr(state)
		pieces: index.inline_pieces
		arena:  index.arena
	}
	if index.arena != unsafe { nil } { index.arena.leave(entry) }
	attached_inline_pieces = handoff
	// The handoff now owns the arena.
	index.arena = unsafe { nil }
}

// A container's inline box pieces for the projection of `state`: those its
// committed attachment computed, or computed now.
fn container_inline_box_pieces(container &Node, used &UsedValues, state &LayoutState) []InlineBoxPiece {
	handoff := attached_inline_pieces
	if handoff != unsafe { nil } && handoff.state == voidptr(state) {
		if pieces := handoff.pieces[u64(voidptr(container))] { return pieces }
	}
	return compute_inline_box_pieces(container, used, state)
}
