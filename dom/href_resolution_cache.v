// SPDX-License-Identifier: BSD-2-Clause
module dom

import os
import platform

const href_resolution_cache_enabled = os.getenv('VOX_LIBJS_HREF_CACHE') != '0'
const href_resolution_diagnostics = os.getenv('VOX_LIBJS_NATIVE_DIAGNOSTICS') == '1'
// A signed-out ChatGPT document alone has 124 distinct link and resource
// hrefs before script adds more; at 128 entries most later reads reparsed.
const href_resolution_cache_entries = href_resolution_cache_entry_limit()
const href_resolution_cache_bytes = 512 * 1024

// VOX_LIBJS_HREF_CACHE_ENTRIES overrides the entry limit (128 was the
// previous default).
fn href_resolution_cache_entry_limit() int {
	value := os.getenv('VOX_LIBJS_HREF_CACHE_ENTRIES')
	return if value.len > 0 && value.int() > 0 { value.int() } else { 1024 }
}
const href_resolution_cache_input_limit = 2048
const href_resolution_cache_output_limit = 4096

struct CachedHrefResolution {
	base string
	value string
}

@[heap]
struct HrefResolutionCache {
mut:
	entries map[string]CachedHrefResolution
	retained_bytes int
	hits u64
}

// Successful HTTP(S) resolutions of the same input and effective base are
// stable with the built-in UTF-8 encoder. Preserve the live base lookup even
// on a hit. Other inputs can require legacy encoders or Blob finalization.
// The caller consumes the text while the document's storage is live.
pub fn (mut d Document) encoding_parse_and_serialize_href(input string) ?string {
	encoding := d.encoding_or_default()
	base := d.base_url()
	if !href_resolution_cache_enabled || !href_resolution_is_stable(input, base.value, encoding) {
		return parse_and_serialize_document_url(input, base, encoding)
	}
	mut cache := d.href_resolution_cache_
	if cache != unsafe { nil } {
		if entry := cache.entries[input] {
			if entry.base == base.value {
				if href_resolution_diagnostics { cache.hits++ }
				return entry.value
			}
			// Keep the entry for the original base. Replacing owned strings
			// would keep growing the document's bump allocator.
			return parse_and_serialize_document_url(input, base, encoding)
		}
		if cache.entries.len >= href_resolution_cache_entries {
			return parse_and_serialize_document_url(input, base, encoding)
		}
	}
	value := parse_and_serialize_document_url(input, base, encoding) or { return none }
	if value.len <= href_resolution_cache_output_limit {
		bytes := input.len + base.value.len + value.len
		if cache == unsafe { nil } || cache.retained_bytes + bytes <= href_resolution_cache_bytes {
			d.remember_href_resolution(input, base.value, value, bytes)
		}
	}
	return value
}

// Whether resolving `input` against `base` in a document with `encoding`
// depends on nothing else, so a resolution can be reused while all three match.
pub fn href_resolution_is_stable(input string, base string, encoding string) bool {
	return !serialize_via_url_record && encoding in ['UTF-8', 'utf-8']
		&& input.len <= href_resolution_cache_input_limit && base.len <= href_resolution_cache_input_limit
		&& has_http_url_prefix(base)
		&& (input.starts_with('/') || input.starts_with('?') || input.starts_with('#') || has_http_url_prefix(input))
}

fn has_http_url_prefix(input string) bool {
	return input.starts_with('https://') || input.starts_with('http://')
}

fn (mut d Document) remember_href_resolution(input string, base string, value string, bytes int) {
	mut storage := d.native_storage_
	mut scope := if storage != unsafe { nil } { storage.enter_nested() } else { platform.RetainedArenaScope{} }
	defer { scope.finish() }
	persistent := platform.enter_persistent_if(storage == unsafe { nil })
	defer { platform.leave_persistent(persistent) }
	if d.href_resolution_cache_ == unsafe { nil } {
		d.href_resolution_cache_ = &HrefResolutionCache{}
	}
	d.href_resolution_cache_.entries[input.clone()] = CachedHrefResolution{base.clone(), value.clone()}
	d.href_resolution_cache_.retained_bytes += bytes
}

pub fn (d &Document) href_resolution_cache_hits() u64 {
	if d.href_resolution_cache_ == unsafe { nil } { return 0 }
	return d.href_resolution_cache_.hits
}
