module main

import os
import time
import dom

const disable_lazy_completion_batching = os.getenv('VOX_DISABLE_LAZY_COMPLETION_BATCHING') == '1'
const lazy_completion_window = 64 * time.millisecond

// Only defer a partial batch when every outstanding response serves one
// lazy image below the viewport. Recheck on every poll so scrolling, nested
// transforms and loading-policy changes can release the batch immediately.
fn (loader &BrowserImageRequestLoader) pending_images_below_viewport() bool {
	if loader.lazy_owners.len != loader.pending.len { return false }
	mut document := unsafe { &dom.Document(loader.document) }
	if !document.layout_is_up_to_date() || document.needs_style_update_after_layout() { return false }
	height := document.viewport_rect().height
	if height <= 0 { return false }
	document.update_paint_and_hit_testing_properties_if_needed()
	for _, image in loader.lazy_owners {
		element := unsafe { &dom.Element(image) }
		if voidptr(element.document()) != voidptr(document) || !element.as_node().is_connected()
			|| !browser_image_has_lazy_loading_policy(image) { return false }
		rects := element.client_rects_assuming_layout_clean()
		if rects.len == 0 { return false }
		for rect in rects {
			if rect.y_ < height { return false }
		}
	}
	return true
}

// Keep responses in their original FIFO. Workers continue fetching while
// the main thread is free. Later arrivals must never extend the first wake.
fn (mut loader BrowserImageRequestLoader) wait_for_lazy_completions(ready int, now u64) bool {
	if ready > 0 && ready < loader.pending.len && ready < 4
		&& (loader.lazy_completion_deadline == 0 || now < loader.lazy_completion_deadline)
		&& loader.pending_images_below_viewport() {
		if loader.lazy_completion_deadline == 0 {
			loader.lazy_completion_deadline = now + lazy_completion_window
		}
		return true
	}
	loader.lazy_completion_deadline = 0
	return false
}

fn (mut loader BrowserImageRequestLoader) ready_image_completions() int {
	ready := loader.results.len
	$if macos {
		if ready == 0 || disable_lazy_completion_batching || refill_image_queue_on_main { return ready }
		first := loader.lazy_completion_deadline == 0
		if loader.wait_for_lazy_completions(ready, time.sys_mono_now()) {
			if first {
				C.native_wake_browser_after(int(lazy_completion_window / time.millisecond))
				if lazy_image_batch_diagnostics {
					eprintln('Vox lazy image wait: ready=${ready} pending=${loader.pending.len}')
				}
			}
			return 0
		}
		if !first && lazy_image_batch_diagnostics {
			eprintln('Vox lazy image release: ready=${ready} pending=${loader.pending.len}')
		}
	}
	return ready
}
