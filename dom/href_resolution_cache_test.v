// SPDX-License-Identifier: BSD-2-Clause
module dom

import os
import platform
import url as liburl

fn test_href_resolution_uses_the_live_base_and_encoding() {
	mut document := Document.create(URL{value: 'https://first.example/path/'})
	defer { document.finalize() }
	input := '/search?q=é'
	assert document.encoding_parse_and_serialize_href(input)? == 'https://first.example/search?q=%C3%A9'
	document.set_base_url_override(URL{value: 'https://second.example/new/'})
	assert document.encoding_parse_and_serialize_href(input)? == 'https://second.example/search?q=%C3%A9'
	document.set_base_url_override(none)
	liburl.register_query_encoder('test-href-cache-legacy', fn (code_point u32) ?[]u8 {
		return if code_point == 0xe9 { [u8(0x82)] } else { [u8(code_point)] }
	})
	document.set_encoding('test-href-cache-legacy')
	assert document.encoding_parse_and_serialize_href(input)? == 'https://first.example/search?q=%82'
	document.set_encoding('utf-8')
	assert document.encoding_parse_and_serialize_href(input)? == 'https://first.example/search?q=%C3%A9'
	assert document.encoding_parse_and_serialize_href('https://[invalid]/') == none
}

fn test_href_cache_owns_admitted_text_and_limits_storage() {
	if !href_resolution_cache_enabled || serialize_via_url_record { return }
	mut document := Document.create(URL{value: 'https://cache.example/path/'})
	document.enable_transient_native_storage()
	defer { document.finalize() }
	workspace := platform.begin_thread_scratch('test href cache inputs')
	assert document.encoding_parse_and_serialize_href('/cloned'.clone())? == 'https://cache.example/cloned'
	workspace.finish()
	workspace_reuse := platform.begin_thread_scratch('test href cache workspace reuse')
	_ := 'x'.repeat(4096)
	workspace_reuse.finish()
	assert document.encoding_parse_and_serialize_href('/cloned')? == 'https://cache.example/cloned'
	assert document.encoding_parse_and_serialize_href(' BLOB:https://cache.example/a ')? == 'blob:https://cache.example/a'
	assert document.href_resolution_cache_.entries.len == 1
	for i in 0 .. href_resolution_cache_entries + 1 {
		assert document.encoding_parse_and_serialize_href('/link/${i}')? == 'https://cache.example/link/${i}'
	}
	assert document.href_resolution_cache_.entries.len == href_resolution_cache_entries
	assert document.href_resolution_cache_.retained_bytes <= href_resolution_cache_bytes
	assert document.encoding_parse_and_serialize_href('/cloned')? == 'https://cache.example/cloned'
	document.release_native_storage()
	assert document.href_resolution_cache_ == unsafe { nil }
}

fn test_href_cache_holds_the_links_of_a_large_page() {
	if os.getenv('VOX_LIBJS_HREF_CACHE_ENTRIES') != '' { return }
	assert href_resolution_cache_entries == 1024
	assert href_resolution_cache_bytes == 512 * 1024
}
