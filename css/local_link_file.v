module css

import dom
import os

#include "local_link_file.h"

fn C.vox_local_sheet_stamp(path &char, stamp &u64) int

const disable_local_sheet_reuse = os.getenv('VOX_DISABLE_LOCAL_SHEET_REUSE') != ''
const trace_local_sheet_reuse = os.getenv('VOX_TRACE_LOCAL_SHEET_REUSE') != ''

struct LocalLinkFile {
	href string
	base_url string
	path string
	stamp [7]u64
	source LinkStyleSourceKey
}

fn local_sheet_stamp(path string) ?[7]u64 {
	mut stamp := [7]u64{}
	if C.vox_local_sheet_stamp(&char(path.str), &stamp[0]) == 0 { return none }
	return stamp
}

// Only the previous synchronization's local responses are eligible. Validate
// the live link policy even when the owner, URL and file have not changed.
fn (holder &DocumentAuthorStyleSheets) fallback_link_source(element &dom.Element, href string,
	base_url string, mut files map[dom.UniqueNodeID]LocalLinkFile) ?LinkStyleSourceKey {
	id := element.as_node().unique_id()
	if previous := holder.local_files[id] {
		if previous.href == href && previous.base_url == base_url {
			if !link_accepts_stylesheet(element, previous.source.location) { return none }
			if stamp := local_sheet_stamp(previous.path) {
				if stamp == previous.stamp {
					if trace_local_sheet_reuse { eprintln('Vox CSS: reused local link response') }
					files[id] = previous
					return previous.source
				}
			}
		}
	}
	location := resolve_stylesheet_url(href, base_url) or { return none }
	if !link_accepts_stylesheet(element, location) { return none }
	if path := local_path_for_stylesheet_url(location) {
		// A file changed during the read must not seed the next pass.
		before := if disable_local_sheet_reuse { ?[7]u64(none) } else { local_sheet_stamp(path) }
		text := os.read_file(path) or { return none }
		source := LinkStyleSourceKey{id, location, location, text}
		if stamp := before {
			if after := local_sheet_stamp(path) {
				if stamp == after && stamp[2] == u64(text.len) {
					files[id] = LocalLinkFile{href.clone(), base_url.clone(), path, stamp, source}
				}
			}
		}
		return source
	}
	text, response_url := read_remote_link_stylesheet(element, location) or { return none }
	return LinkStyleSourceKey{id, location, response_url, text}
}
