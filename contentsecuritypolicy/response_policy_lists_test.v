module contentsecuritypolicy

import url
import http

fn test_csp_response_keeps_comma_separated_policies_independent() {
	mut headers := http.HeaderList.create()
	headers.append(http.Header{name: 'Content-Security-Policy', value: "default-src 'self', default-src 'none'"})
	headers.append(http.Header{name: 'Content-Security-Policy-Report-Only', value: " , script-src 'none', img-src https:"})
	response := Response{header_list: headers, url: url.parse('https://example.test/')?}
	list := parse_a_responses_content_security_policies(&response)
	assert list.policies.len == 4
	assert list.policies[0].disposition() == .enforce
	assert list.policies[1].disposition() == .enforce
	assert list.policies[2].disposition() == .report
	assert list.policies[3].disposition() == .report
	assert list.policies[0].directives()[0].value() == ["'self'"]
	assert list.policies[1].directives()[0].value() == ["'none'"]
}
