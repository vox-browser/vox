@[has_globals]
module main

import animations
import css
import dom
import html
import math
import os
import time

// A benchmark can wait for asynchronous application content before starting
// the existing screenshot settle timer. Empty preserves the normal boundary.
const capture_ready_selector = os.getenv('VOX_CAPTURE_READY_SELECTOR')
// Pixel-only scripts can signal readiness without changing document layout.
const capture_ready_console_message = os.getenv('VOX_CAPTURE_READY_CONSOLE_MESSAGE')
// The capture checks the selector on every frame until it matches. A
// document whose tree and attributes are unchanged since the last check gives
// the same answer; check again at least this often regardless.
const capture_ready_selector_recheck_ns = u64(50 * time.millisecond)
// VOX_CAPTURE_SETTLE_ANIMATIONS=1: once the page is otherwise ready, also run
// two rendering updates (and so any animation frame callbacks pending then)
// and wait for running animations and transitions with a finite end, as the
// Brave side of tools/measure_load_against_brave.py --settle-animations does
// in the page. YouTube's consent backdrop is opened from an animation frame
// callback and fades in over 0.2 s; Brave's endpoint included it, Vox's
// usually did not. Infinite animations are ignored and the wait is capped.
__global capture_settle_animations = os.getenv('VOX_CAPTURE_SETTLE_ANIMATIONS') != ''
const capture_settle_rendering_updates = u64(2)
const capture_settle_limit_ns = u64(3 * time.second)

struct CaptureAnimationSettle {
mut:
	document   voidptr
	started_ns u64
	updates    u64
}

__global capture_animation_settle CaptureAnimationSettle

struct CaptureReadySelectorAnswer {
mut:
	document   voidptr
	selector   string
	tree       u64
	attributes u64
	checked_ns u64
	matches    bool
}

__global capture_ready_selector_answer CaptureReadySelectorAnswer

fn capture_ready_selector_matches(document &dom.Document, selector string) bool {
	if selector == '' { return true }
	if document == unsafe { nil } { return false }
	now := time.sys_mono_now()
	tree := document.dom_tree_version()
	attributes := document.attribute_version()
	answer := capture_ready_selector_answer
	if answer.document == voidptr(document) && answer.selector == selector && answer.tree == tree
		&& answer.attributes == attributes && now - answer.checked_ns < capture_ready_selector_recheck_ns {
		return answer.matches
	}
	matches := css.query_selector(document.as_node(), selector) != none
	capture_ready_selector_answer = CaptureReadySelectorAnswer{
		document:   voidptr(document)
		selector:   selector
		tree:       tree
		attributes: attributes
		checked_ns: now
		matches:    matches
	}
	return matches
}

fn (app &BrowserApp) capture_page_wait_reason() string {
	if !capture_ready_selector_matches(app.document, capture_ready_selector) {
		return 'waiting for capture selector'
	}
	if capture_ready_console_message != '' && capture_ready_console_message !in app.js_messages {
		return 'waiting for capture console message'
	}
	return capture_animation_settle_reason(app.document)
}

// Empty once the document has settled its animation frames and finite
// animations, or when settling is off or has reached its limit.
fn capture_animation_settle_reason(document &dom.Document) string {
	if !capture_settle_animations || document == unsafe { nil } { return '' }
	settings := document.relevant_settings_object()
	if settings == unsafe { nil } { return '' }
	event_loop := unsafe { &html.EnvironmentSettingsObject(settings) }.responsible_event_loop()
	counters := event_loop.rendering_scheduler_counters()
	// An opportunity with nothing to render also has no frame callbacks left.
	updates := counters.updates_run + counters.updates_skipped_as_unnecessary
	now := time.sys_mono_now()
	if capture_animation_settle.document != voidptr(document) {
		capture_animation_settle = CaptureAnimationSettle{
			document:   voidptr(document)
			started_ns: now
			updates:    updates
		}
	}
	if now - capture_animation_settle.started_ns >= capture_settle_limit_ns { return '' }
	// Modular difference: the count only grows while this document is current.
	if updates - capture_animation_settle.updates < capture_settle_rendering_updates {
		return 'settling animation frames'
	}
	list := document.get_animations() or { return '' }
	for entry in list {
		if entry.concrete_handle_ == unsafe { nil } { continue }
		if capture_animation_holds_capture(unsafe { &animations.Animation(entry.concrete_handle_) }) {
			return 'settling finite animations'
		}
	}
	return ''
}

// A running animation or transition that will end; infinite ones never do.
fn capture_animation_holds_capture(animation &animations.Animation) bool {
	if animation.play_state() != .running { return false }
	effect := animation.effect_ or { return false }
	end := effect.end_time().value
	return !math.is_nan(end) && !math.is_inf(end, 0)
}

// Whether the capture waits for animation settling, which needs frames.
fn capture_settles_animations(document &dom.Document) bool {
	reason := capture_animation_settle_reason(document)
	return reason.starts_with('settling ')
}
