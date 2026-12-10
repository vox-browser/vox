module adblock

import net.urllib
import os

// Leave the filter engine's request and cosmetic paths cold until a page
// needs them (VOX_RETAIN_COLD_FILTER_WORKER=1).
const retain_cold_filter_worker = os.getenv('VOX_RETAIN_COLD_FILTER_WORKER') != ''
// Warm the worker even for an origin the profile already knows.
const warm_known_filter_origins = os.getenv('VOX_WARM_KNOWN_FILTER_ORIGINS') != ''

// warm_default_worker exercises the engine's first request check of each
// common subresource type and its cosmetic lookup for `document_url`, as a
// page's first requests and its document stylesheet will. Their first calls
// compile and restore engine code and tables: 8-22 million worker
// instructions each, which the browser's main thread otherwise waits for
// while it installs the document. The probe URL and tokens are placeholders;
// the results are discarded and no browser memo or log records them, so a
// later real request or document still receives its own decision.
pub fn warm_default_worker(document_url string) {
	if retain_cold_filter_worker || !is_enabled_for_document(document_url) { return }
	if !document_url.starts_with('https://') && !document_url.starts_with('http://') { return }
	// A revisited origin's decisions and cosmetic filters come from the
	// profile; a later miss compiles its own path on first use.
	if !warm_known_filter_origins && has_persistent_origin(document_url) { return }
	parsed := urllib.parse(document_url) or { return }
	if parsed.host == '' { return }
	probe := '${parsed.scheme}://${parsed.host}/vox-filter-warmup'
	mut calls := []string{cap: 4}
	for request_type in ['stylesheet', 'script', 'image'] {
		calls << 'voxAdblockCheck(${encode_transport_json(Request{
			url:          probe
			source_url:   document_url
			request_type: request_type
		})})'
	}
	calls << 'voxDocumentFilters(${encode_transport_json(document_url)},${encode_transport_json([
		'#vox-filter-warmup',
		'.vox-filter-warmup',
	])})'
	evaluate_engine('(()=>{${calls.join(';')};return ""})()') or {}
}
