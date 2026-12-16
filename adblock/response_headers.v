@[has_globals]
module adblock

import os

// Same-binary control: send every response through the engine's header stage.
const check_all_adblock_responses = os.getenv('VOX_CHECK_ALL_ADBLOCK_RESPONSES') != ''

// Responses whose header stage was answered from the request stage's verdict.
__global skipped_adblock_response_checks u64

// uBO's header stage can only block a request that some headers-realm filter
// matches apart from its header conditions. The request stage records that
// for the same request, so a response without such a candidate needs neither
// its headers serialized nor the engine asked. A request whose decision is no
// longer retained keeps the complete check.
fn response_cannot_match_header_filters(request_source string) bool {
	if check_all_adblock_responses { return false }
	result := retained_filter_decision('voxAdblockCheck(${request_source})') or { return false }
	return request_decision_has_no_header_filters(result)
}

// voxAdblockCheck's JSON.stringify writes this key last. Quotes inside rule
// text are escaped, so only the real key can end the reply this way.
fn request_decision_has_no_header_filters(reply string) bool {
	return reply.ends_with(',"no_header_filters":true}')
}

// Preserve separate repeated fields. Full uBO's response-header matcher uses
// the first matching field, with case-insensitive names.
pub struct ResponseHeader {
pub:
	name  string
	value string
}

// A pending check borrows the request for the lifetime of the caller's
// response scratch arena. Only materialize the header list if a filter
// might inspect it or the diagnostic log needs the original fields.
pub struct ResponseCheck {
	request Request
	request_source string
	log_only bool
}

pub fn prepare_response_check(request Request) ?ResponseCheck {
	if !is_enabled() || request_is_on_ad_free_site(request)
		|| request_is_tracking_protection_excepted(request) {
		return none
	}
	if !(request.url.starts_with('http://') || request.url.starts_with('https://')
		|| request.url.starts_with('ws://') || request.url.starts_with('wss://')) {
		return none
	}
	request_source := encode_transport_json(request)
	log_only := response_cannot_match_header_filters(request_source)
	if log_only {
		skipped_adblock_response_checks++
		if os.getenv('VOX_ADBLOCK_LOG') == '' { return none }
	}
	return ResponseCheck{request: request, request_source: request_source, log_only: log_only}
}

// Response-header filters run before response bytes enter a consumer or cache.
// In particular, RU AdList identifies Pikabu ad payloads by a custom header.
pub fn check_response(request Request, headers []ResponseHeader) Decision {
	pending := prepare_response_check(request) or { return Decision{} }
	return pending.check_headers(headers)
}

pub fn (pending &ResponseCheck) check_headers(headers []ResponseHeader) Decision {
	request := pending.request
	request_source := pending.request_source
	if pending.log_only {
		record_response(request, headers, Decision{})
		return Decision{}
	}
	result := evaluate_filter_decision('voxAdblockCheckResponse(${request_source},${encode_transport_json(headers)})') or {
		decision := Decision{
			error: err.msg()
		}
		record_response(request, headers, decision)
		return decision
	}
	decision := decode_transport_json[Decision](result) or {
		Decision{
			error: err.msg()
		}
	}
	record_response(request, headers, decision)
	return decision
}

pub fn (mut engine Engine) check_response(request Request, headers []ResponseHeader) Decision {
	result := evaluate_custom_engine(engine.context,
		'voxAdblockCheckResponse(${encode_transport_json(request)},${encode_transport_json(headers)})') or {
		return Decision{
			error: err.msg()
		}
	}
	return decode_transport_json[Decision](result) or {
		Decision{
			error: err.msg()
		}
	}
}
