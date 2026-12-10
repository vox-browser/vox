module browserjs

import hash
import os

// See javascript_core_preparse.h. Fetch workers parse large classic scripts
// into the main thread's JavaScriptCore VM; evaluating one then skips most of
// its parse on the main thread. VOX_DISABLE_JSC_PREPARSE=1 is the same-binary
// control, VOX_JSC_PREPARSE_DIAGNOSTICS=1 prints the counts at each capture.
$if darwin {
	#include "@DIR/javascript_core_preparse.h"
}

fn C.vox_jsc_preparse_enable(group voidptr) int
fn C.vox_jsc_preparse_enabled() int
fn C.vox_jsc_preparse_offer(bytes &u8, length u64, url &u8, url_length u64, h1 u64, h2 u64, url_hash u64) int
fn C.vox_jsc_preparse_take(group voidptr, h1 u64, h2 u64, length u64, url_hash u64, wait_ms int) voidptr
fn C.vox_jsc_preparse_evaluate_script(context voidptr, script voidptr, exception &voidptr) voidptr
fn C.vox_jsc_preparse_release_script(script voidptr)
fn C.vox_jsc_preparse_count(index int) u64
fn C.vox_jsc_preparse_parsing(h1 u64, h2 u64, length u64, url_hash u64) int
fn C.vox_jsc_preparse_reserve(length u64, h1 u64, h2 u64, url_hash u64) int
fn C.vox_jsc_preparse_parse(reservation int, bytes &u8, length u64, url &u8, url_length u64) int
fn C.vox_jsc_preparse_cancel(reservation int)

const disable_javascript_core_preparse = os.getenv('VOX_DISABLE_JSC_PREPARSE') != ''
const javascript_core_preparse_diagnostics = os.getenv('VOX_JSC_PREPARSE_DIAGNOSTICS') != ''
// Smaller scripts parse in well under a millisecond on the main thread.
const javascript_core_preparse_minimum_bytes = 32 * 1024
// A worker parse in progress finishes long before this; a longer stall means
// its API lock is held elsewhere, and the main thread parses the text itself.
const javascript_core_preparse_wait_ms = 750
const javascript_core_preparse_seed = u64(0x9e3779b97f4a7c15)

pub struct JavaScriptCorePreparseKey {
	h1     u64
	h2     u64
	length u64
	url    u64
}

// One full pass over the text: the main thread computes the key when a
// script arrives and again when it runs (two passes took ~5 ms per load on
// YouTube's 11 MB bundle). The second word mixes a stride sample.
fn javascript_core_preparse_key(code string, url string) JavaScriptCorePreparseKey {
	return JavaScriptCorePreparseKey{
		h1:     hash.sum64_string(code, javascript_core_preparse_seed)
		h2:     javascript_core_preparse_sample_hash(code)
		length: u64(code.len)
		url:    hash.sum64_string(url, javascript_core_preparse_seed)
	}
}

fn javascript_core_preparse_sample_hash(code string) u64 {
	mut value := u64(0xcbf29ce484222325)
	for index := 0; index < code.len; index += 61 {
		value = (value ^ u64(unsafe { code.str[index] })) * u64(0x100000001b3)
	}
	return value ^ u64(code.len)
}

// The key of an external classic script whose evaluation a worker may have
// parsed, or none for scripts the main thread always parses itself.
pub fn javascript_core_preparse_key_for(code string, url string) ?JavaScriptCorePreparseKey {
	if code.len < javascript_core_preparse_minimum_bytes || url == '' { return none }
	$if darwin {
		$if !vox_v8 ? {
			if C.vox_jsc_preparse_enabled() == 0 { return none }
			return javascript_core_preparse_key(code, url)
		}
	}
	return none
}

// Whether a worker is still parsing the text with this key.
pub fn (key JavaScriptCorePreparseKey) parsing() bool {
	$if darwin {
		$if !vox_v8 ? {
			return C.vox_jsc_preparse_parsing(key.h1, key.h2, key.length, key.url) != 0
		}
	}
	return false
}

// Lets fetch workers parse scripts into the calling thread's agent group.
// Call it on the thread that runs the document runtimes.
pub fn enable_javascript_core_preparse() bool {
	if disable_javascript_core_preparse { return false }
	$if darwin {
		$if !vox_v8 ? {
			group := C.vox_browserjs_retain_agent_group()
			if group == unsafe { nil } { return false }
			return C.vox_jsc_preparse_enable(group) != 0
		}
	}
	return false
}

// A worker's claim on parsing one text, taken before it publishes the
// response so the main thread sees the parse in progress.
pub struct JavaScriptCorePreparseReservation {
	slot int
}

// Reserves the parse of `code` from `url`, or none when it is small, parsed,
// being parsed or already evaluated. Complete or cancel a reservation.
pub fn reserve_javascript_core_preparse(code string, url string) ?JavaScriptCorePreparseReservation {
	key := javascript_core_preparse_key_for(code, url) or { return none }
	$if darwin {
		$if !vox_v8 ? {
			slot := C.vox_jsc_preparse_reserve(key.length, key.h1, key.h2, key.url)
			if slot > 0 { return JavaScriptCorePreparseReservation{slot} }
		}
	}
	return none
}

// Parses the reserved text on the calling thread. Returns whether the main
// thread can use the result.
pub fn (reservation JavaScriptCorePreparseReservation) parse(code string, url string) bool {
	$if darwin {
		$if !vox_v8 ? {
			return C.vox_jsc_preparse_parse(reservation.slot, code.str, u64(code.len), url.str,
				u64(url.len)) != 0
		}
	}
	return false
}

pub fn (reservation JavaScriptCorePreparseReservation) cancel() {
	$if darwin {
		$if !vox_v8 ? { C.vox_jsc_preparse_cancel(reservation.slot) }
	}
}

// Parses a fetched classic script on the calling worker for a later
// evaluation of the same text from `url` at line 1. Returns whether it parsed.
pub fn preparse_javascript_core_script(code string, url string) bool {
	if code.len < javascript_core_preparse_minimum_bytes || url == '' { return false }
	$if darwin {
		$if !vox_v8 ? {
			if C.vox_jsc_preparse_enabled() == 0 { return false }
			key := javascript_core_preparse_key(code, url)
			return C.vox_jsc_preparse_offer(code.str, u64(code.len), url.str, u64(url.len),
				key.h1, key.h2, key.url) != 0
		}
	}
	return false
}

// The worker's script for this evaluation, or nil.
fn take_javascript_core_preparse(context voidptr, source ScriptSource) voidptr {
	if source.code.len < javascript_core_preparse_minimum_bytes || source.url == ''
		|| source.starting_line != 1 {
		return unsafe { nil }
	}
	$if darwin {
		$if !vox_v8 ? {
			if C.vox_jsc_preparse_enabled() == 0 { return unsafe { nil } }
			key := javascript_core_preparse_key(source.code, source.url)
			return C.vox_jsc_preparse_take(C.JSContextGetGroup(context), key.h1, key.h2,
				key.length, key.url, javascript_core_preparse_wait_ms)
		}
	}
	return unsafe { nil }
}

fn evaluate_javascript_core_preparse(context voidptr, script voidptr, exception &voidptr) voidptr {
	$if darwin {
		$if !vox_v8 ? {
			defer { C.vox_jsc_preparse_release_script(script) }
			return C.vox_jsc_preparse_evaluate_script(context, script, exception)
		}
	}
	return unsafe { nil }
}

// Worker parses and how the main thread used them, for diagnostics and tests.
pub struct JavaScriptCorePreparseCounts {
pub:
	parsed   u64
	failed   u64
	waited   u64
	used     u64
	missed   u64
	unusable u64
}

pub fn javascript_core_preparse_counts() JavaScriptCorePreparseCounts {
	$if darwin {
		$if !vox_v8 ? {
			return JavaScriptCorePreparseCounts{
				parsed:   C.vox_jsc_preparse_count(0)
				failed:   C.vox_jsc_preparse_count(1)
				waited:   C.vox_jsc_preparse_count(2)
				used:     C.vox_jsc_preparse_count(3)
				missed:   C.vox_jsc_preparse_count(4)
				unusable: C.vox_jsc_preparse_count(5)
			}
		}
	}
	return JavaScriptCorePreparseCounts{}
}

pub fn report_javascript_core_preparse(label string) {
	if !javascript_core_preparse_diagnostics { return }
	counts := javascript_core_preparse_counts()
	eprintln('VOX_JSC_PREPARSE ${label} parsed=${counts.parsed} failed=${counts.failed} waited=${counts.waited} used=${counts.used} missed=${counts.missed} unusable=${counts.unusable}')
}
