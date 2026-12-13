// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause
module fetch

import contentsecuritypolicy as csp
import dom
import mixedcontentcore
import os
import platform
import url

// EnvironmentSettingsObject implements this independently of the general
// RequestClient projection, allowing clients without a global object (browser
// UI, cache records) to retain the upstream null-client behavior.
pub interface RequestSecurityClient {
	fetch_request_client_mixed_security_context() mixedcontentcore.EnvironmentSettings
	fetch_request_client_csp_global() &csp.GlobalContext
}

// Ordinary Fetch uses its resolved policy snapshot for checks. Its reporting
// context only needs to retain the source location and dispatch target.
interface RequestCSPReportingClient {
	fetch_request_client_csp_reporting_context(&csp.PolicyList) &csp.GlobalContext
}

// Same-binary control: parse a data: URL's whole payload for CSP checks.
const retain_full_data_url_csp_records = os.getenv('VOX_RETAIN_FULL_DATA_URL_CSP_RECORDS') != ''

fn request_security_context(request &Request) mixedcontentcore.EnvironmentSettings {
	if client := request.client {
		if client is RequestSecurityClient {
			return client.fetch_request_client_mixed_security_context()
		}
	}
	return mixedcontentcore.EnvironmentSettings{}
}

fn csp_url_record(address dom.URL) url.URL {
	// HTTP(S) records already have the precise serialized URL components.
	// Keep parser-only projections for other schemes, including Blob URLs.
	scheme := address.scheme()
	if scheme in ['http', 'https'] {
		return address.parsed() or { panic('invalid Fetch request URL') }
	}
	// A data: URL has no host and an opaque origin, so no host source,
	// 'self' or path part can match it, and reports keep only its scheme.
	// YouTube fetches 82 and 350 KB data: URLs; each request and response
	// check parsed the whole payload, six times per fetch.
	if scheme == 'data' && !retain_full_data_url_csp_records {
		return url.parse('data:,') or { panic('invalid data URL record') }
	}
	return url.parse(address.serialize()) or { panic('invalid Fetch request URL') }
}

fn csp_request(request &Request) csp.Request {
	container := request.resolved_policy_container or { RequestPolicyContainer{} }
	initial := csp_url_record(request.url())
	current := csp_url_record(request.current_url())
	mut destination := ?csp.RequestDestination(none)
	if value := request.destination {
		destination = match value {
			.audio { csp.RequestDestination.audio }
			.audio_worklet { csp.RequestDestination.audio_worklet }
			.document {
				if request.target_is_nested_navigable { csp.RequestDestination.iframe }
				else { csp.RequestDestination.document }
			}
			.embed { csp.RequestDestination.embed }
			.font { csp.RequestDestination.font }
			.frame { csp.RequestDestination.frame }
			.iframe { csp.RequestDestination.iframe }
			.image { csp.RequestDestination.image }
			.json { csp.RequestDestination.json }
			.manifest { csp.RequestDestination.manifest }
			.object { csp.RequestDestination.object }
			.paint_worklet { csp.RequestDestination.paint_worklet }
			.report { csp.RequestDestination.report }
			.script { csp.RequestDestination.script }
			.service_worker { csp.RequestDestination.service_worker }
			.shared_worker { csp.RequestDestination.shared_worker }
			.style { csp.RequestDestination.style }
			.track { csp.RequestDestination.track }
			.video { csp.RequestDestination.video }
			.web_identity { csp.RequestDestination.web_identity }
			.worker { csp.RequestDestination.worker }
			.xslt { csp.RequestDestination.xslt }
			.text { csp.RequestDestination.other }
		}
	}
	return csp.Request{
		url:                          initial
		current_url:                  current
		destination:                  destination
		initiator:                    if (request.initiator or { Initiator.download }) == .prefetch {
			.prefetch
		} else {
			.other
		}
		cryptographic_nonce_metadata: request.cryptographic_nonce_metadata
		integrity_metadata:           request.integrity_metadata
		redirect_count:               request.redirect_count
		parser_metadata:              if (request.parser_metadata or {
			ParserMetadata.not_parser_inserted
		}) == .parser_inserted {
			.parser_inserted
		} else {
			.not_parser_inserted
		}
		mode:                         match request.mode {
			.cors { .cors }
			.same_origin { .same_origin }
			.navigate { .navigate }
			else { .no_cors }
		}
		is_local:                     is_local_url(request.url())
		policy_list:                  container.csp_list
		integrity_policy:             container.integrity_policy
		report_only_integrity_policy: container.report_only_integrity_policy
	}
}

pub fn csp_response(response &Response) csp.Response {
	return csp.Response{
		url:         if value := response.url() { value.parsed() } else { none }
		status:      response.status
		header_list: response.header_list
	}
}

fn request_csp_global(mut request Request) &csp.GlobalContext {
	if global := request.csp_global { return global }
	policies := (request.resolved_policy_container or { RequestPolicyContainer{} }).csp_list
	if client := request.client {
		if client is RequestSecurityClient {
			global := if client is RequestCSPReportingClient {
				client.fetch_request_client_csp_reporting_context(policies)
			} else {
				client.fetch_request_client_csp_global()
			}
			request.csp_global = global
			return global
		}
	}
	global := &csp.GlobalContext{
		url:         csp_url_record(request.client_creation_url or { request.url() })
		policy_list: policies
	}
	request.csp_global = global
	return global
}

// The CSP global context is created only once a check finds a violation.
// Creating it captures the running script's source location, which for a
// policy-carrying page resolves the position against a parse of the whole
// active script: YouTube's font requests during layout parsed its 11 MB
// application bundle that way. A violation object takes the location of the
// script executing when it is created, which is unchanged here because both
// checks run synchronously within the same fetch step.
fn report_request_csp(mut request Request) {
	// The scratch scope releases the temporary projections (prealloc only).
	work := platform.begin_thread_scratch('Fetch request CSP check')
	violates := csp_request(request).has_request_policy_violation(.report)
	work.finish()
	if !violates { return }
	mut global := request_csp_global(mut request)
	csp.report_content_security_policy_violations_for_request(mut global, csp_request(request))
}

fn request_blocked_by_enforced_csp_or_integrity(mut request Request) bool {
	work := platform.begin_thread_scratch('Fetch request CSP check')
	projected_check := csp_request(request)
	violates := projected_check.has_request_policy_violation(.enforce)
	integrity_blocked := !violates
		&& csp.should_request_be_blocked_by_integrity_policy(projected_check) == .blocked
	work.finish()
	if !violates { return integrity_blocked }
	mut global := request_csp_global(mut request)
	projected := csp_request(request)
	return csp.should_request_be_blocked_by_content_security_policy(mut global, projected) == .blocked
		|| csp.should_request_be_blocked_by_integrity_policy(projected) == .blocked
}

// Fetching.cpp main-fetch steps 4, 6 and 7, retaining the required order:
// report-only CSP observes the original URL, then eligible mixed content is
// upgraded, then bad-port, mixed-content, enforced CSP and integrity checks run.
fn apply_request_security_policies(mut request Request) bool {
	// SVG images are self-contained; block before preload/cache/transport and
	// reapply this check after filtering rewrites or HTTP redirects.
	if request.client_is_svg_image && request.current_url().scheme() != 'data' {
		return true
	}
	if request.client == none {
		// Without a client the context records only the request URL. Take it
		// before the mixed-content upgrade below can rewrite that URL.
		request_csp_global(mut request)
	}
	report_request_csp(mut request)
	context := request_security_context(request)
	destination := if value := request.destination {
		?string(request_destination_to_string(value))
	} else {
		none
	}
	request.url_list[request.url_list.len - 1] = mixedcontentcore.upgraded_request_url(request.current_url(), destination, (request.initiator or {
		Initiator.download
	}) == .image_set, context)
	return block_bad_port(request) == .blocked
		|| mixedcontentcore.should_request_be_blocked(request.current_url(), destination, context)
		|| request_blocked_by_enforced_csp_or_integrity(mut request)
}

// Fetching.cpp main-fetch step 20. This uses the internal response URL and
// headers before exposing a filtered response to callers.
fn response_blocked_by_security_policy(mut request Request, response &Response) bool {
	context := request_security_context(request)
	destination := if value := request.destination {
		?string(request_destination_to_string(value))
	} else {
		none
	}
	if mixedcontentcore.should_response_be_blocked(response.url(), destination, context) {
		return true
	}
	$if prealloc {
		// Only a violation can publish reports or tasks. Successful checks
		// release their temporary URL projections and source matching storage.
		work := platform.begin_thread_scratch('Fetch response CSP check')
		projected := csp_request(request)
		violates := projected.has_response_policy_violation(csp_response(response))
		work.finish()
		if !violates { return false }
	}
	mut global := request_csp_global(mut request)
	return csp.should_response_to_request_be_blocked_by_content_security_policy(mut global,
		csp_response(response), csp_request(request)) == .blocked
}
