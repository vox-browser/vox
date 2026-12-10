module fetch

import contentsecuritypolicy as csp
import dom
import mixedcontentcore

struct PolicyContainerTestClient {
	referrer_policy string
	policies &csp.PolicyList = unsafe { nil }
	contexts &ReportingContextCount = unsafe { nil }
}

struct ReportingContextCount {
mut:
	created int
}

fn (_ &PolicyContainerTestClient) fetch_request_client_api_base_url() dom.URL {
	return dom.URL{value: 'https://client.test/page'}
}

fn (client &PolicyContainerTestClient) fetch_request_client_policy_container() RequestPolicyContainer {
	return RequestPolicyContainer{
		referrer_policy: client.referrer_policy
		csp_list: client.policies
	}
}

fn (_ &PolicyContainerTestClient) fetch_request_client_mixed_security_context() mixedcontentcore.EnvironmentSettings {
	return mixedcontentcore.EnvironmentSettings{}
}

fn (_ &PolicyContainerTestClient) fetch_request_client_csp_global() &csp.GlobalContext {
	panic('The request already has a policy snapshot')
}

fn (client &PolicyContainerTestClient) fetch_request_client_csp_reporting_context(policies &csp.PolicyList) &csp.GlobalContext {
	if client.contexts != unsafe { nil } {
		mut count := unsafe { client.contexts }
		count.created++
	}
	return &csp.GlobalContext{ policy_list: policies }
}

fn (_ &PolicyContainerTestClient) fetch_request_client_is_window() bool {
	return true
}

fn (_ &PolicyContainerTestClient) fetch_request_client_is_top_level_window() bool {
	return true
}

fn (_ &PolicyContainerTestClient) fetch_request_client_origin() dom.Origin {
	return dom.Origin{
		value: 'https://client.test'
	}
}

fn (_ &PolicyContainerTestClient) fetch_request_client_document_url() ?dom.URL {
	return dom.URL{value: 'https://client.test/page'}
}

fn (_ &PolicyContainerTestClient) fetch_request_client_creation_url() dom.URL {
	return dom.URL{value: 'https://client.test/page'}
}

fn (_ &PolicyContainerTestClient) fetch_request_client_embedder_policy_credentialless() bool {
	return false
}

fn (_ &PolicyContainerTestClient) fetch_request_client_top_level_origin() ?dom.Origin {
	return none
}

fn (_ &PolicyContainerTestClient) fetch_request_client_top_level_creation_url() ?dom.URL {
	return none
}

fn (_ &PolicyContainerTestClient) fetch_request_client_cross_origin_isolated_capability() bool {
	return false
}

fn policy_container_test_host(request &Request) !&Response {
	mut response := Response.create()
	response.url_list = request.url_list.clone()
	return response
}

fn test_an_empty_request_referrer_policy_takes_the_client_policy_container_policy() {
	mut request := Request.create()
	request.set_client(&PolicyContainerTestClient{
		referrer_policy: 'no-referrer'
	})
	request.set_url(dom.URL{value: 'https://client.test/resource'})
	populate_request_from_client(mut request)
	resolved := request.resolved_policy_container or { panic('policy container was not resolved') }
	assert resolved.referrer_policy == 'no-referrer'

	_ := main_fetch(FetchParams.create(request, FetchTimingInfo.create()), FetchHost{
		perform: policy_container_test_host
	})
	assert request.referrer_policy == 'no-referrer'
}

fn test_a_request_without_a_client_gets_a_new_policy_container() {
	mut request := Request.create()
	request.set_url(dom.URL{value: 'https://client.test/resource'})
	request.origin = RequestOrigin{
		is_client: false
		origin: dom.Origin{
			value: 'https://client.test'
		}
	}
	populate_request_from_client(mut request)
	resolved := request.resolved_policy_container or { panic('policy container was not resolved') }
	assert resolved.referrer_policy == 'strict-origin-when-cross-origin'
}

fn test_request_reporting_context_shares_its_resolved_policy_snapshot() {
	policies := csp.PolicyList.create([csp.parse_a_serialized_csp("default-src 'none'", .header, .enforce)])
	mut request := Request.create()
	request.set_client(&PolicyContainerTestClient{ policies: policies })
	request.set_url(dom.URL{value: 'https://client.test/resource'})
	populate_request_from_client(mut request)
	global := request_csp_global(mut request)
	assert voidptr(global.policy_list) == voidptr(policies)
	assert voidptr(request_csp_global(mut request)) == voidptr(global)
}

// Creating the reporting context captures the running script's source
// location, which can parse the whole active script. A request the policy
// allows must not create it; a blocked one creates it for its violation.
fn test_allowed_requests_create_no_csp_reporting_context() {
	policies := csp.PolicyList.create([csp.parse_a_serialized_csp("img-src https://client.test", .header, .enforce)])
	mut count := &ReportingContextCount{}
	mut allowed := Request.create()
	allowed.set_client(&PolicyContainerTestClient{ policies: policies, contexts: count })
	allowed.set_url(dom.URL{value: 'https://client.test/font.png'})
	allowed.destination = .image
	populate_request_from_client(mut allowed)
	assert !apply_request_security_policies(mut allowed)
	assert count.created == 0
	assert allowed.csp_global == none

	mut blocked := Request.create()
	blocked.set_client(&PolicyContainerTestClient{ policies: policies, contexts: count })
	blocked.set_url(dom.URL{value: 'https://elsewhere.test/font.png'})
	blocked.destination = .image
	populate_request_from_client(mut blocked)
	assert apply_request_security_policies(mut blocked)
	assert count.created == 1
	assert blocked.csp_global != none
}
