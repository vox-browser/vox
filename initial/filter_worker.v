module main

import adblock
import os
import time

// Prepare the filter helper at launch even for an origin whose decisions and
// cosmetic filters the profile already holds.
const prepare_known_filter_origins = os.getenv('VOX_PREPARE_KNOWN_FILTER_ORIGINS') != ''

// The filter helper has its own process and JavaScriptCore VM. Restoring it
// does not enter the browser's DOM, GUI, or document allocation arena. Its
// request and cosmetic paths are then warmed for the navigation's origin
// while the main thread starts AppKit. A revisited origin's decisions and
// cosmetic filters come from the profile: the helper starts on the first
// check the profile cannot answer, instead of restoring an unused engine.
// A listed ad-free site never asks the helper.
fn prepare_initial_navigation_filter_worker(url string) {
	if adblock.is_ad_free_site(url) { return }
	if !prepare_known_filter_origins && adblock.has_persistent_origin(url) { return }
	started := time.sys_mono_now()
	if adblock.prepare_default_worker() or { return } {
		debug_timing_checkpoint('startup_filter_worker', started)
		adblock.warm_default_worker(url)
	}
}
