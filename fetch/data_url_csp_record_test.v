module fetch

import contentsecuritypolicy as csp
import dom
import url

// A data: URL's CSP record skips its payload. Source matching and report
// stripping must agree with a record of the whole URL.
fn test_data_url_csp_records_match_like_complete_records() {
	origin := (url.parse('https://www.youtube.com/') or { panic('parse') }).origin()
	payload := 'eyJyZXNwb25zZUNvbnRleHQiOnsic2VydmljZVRy'.repeat(2048)
	for address in ['data:application/json;base64,${payload}', 'data:,', 'data:text/html,<p>x</p>',
		'DATA:text/plain;charset=utf-8,%20'] {
		short := csp_url_record(dom.URL{ value: address })
		full := url.parse(address) or { panic('parse') }
		assert short.scheme == full.scheme
		assert csp.strip_url_for_use_in_reports(short) == csp.strip_url_for_use_in_reports(full)
		for list in [['data:'], ["'self'"], ['*'], ['https:'], ['https://www.youtube.com'],
			['https://www.youtube.com/path'], ["'none'"], ['blob:', 'data:'], ['*.youtube.com'],
			["'unsafe-inline'"], ['http:'], ['DATA:']] {
			assert csp.does_url_match_source_list_in_origin_with_redirect_count(short, list, origin, 0) == csp.does_url_match_source_list_in_origin_with_redirect_count(full,
				list, origin, 0), '${address.limit(40)} ${list}'
		}
	}
	// Other schemes keep their complete records: a blob: URL's origin is its
	// inner URL's.
	blob := csp_url_record(dom.URL{ value: 'blob:https://www.youtube.com/0f1e' })
	assert blob.serialize(false) == 'blob:https://www.youtube.com/0f1e'
	assert csp.does_url_match_source_list_in_origin_with_redirect_count(blob, ["'self'"], origin, 0) == csp.does_url_match_source_list_in_origin_with_redirect_count(url.parse('blob:https://www.youtube.com/0f1e') or { panic('parse') }, ["'self'"], origin, 0)
}
