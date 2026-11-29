// Copyright (c) 2026, Ladybird contributors
//
// SPDX-License-Identifier: BSD-2-Clause

// Translation of SecureContexts/AbstractOperations.{h,cpp}.
module securecontexts

import dom

pub enum Trustworthiness {
	potentially_trustworthy
	not_trustworthy
}

pub fn is_origin_potentially_trustworthy(origin dom.Origin) Trustworthiness {
	if origin.is_opaque_file_origin() {
		return .potentially_trustworthy
	}
	if origin.is_opaque() {
		return .not_trustworthy
	}
	url := dom.URL{value: origin.serialize()}
	scheme := url.scheme()
	if scheme == 'https' || scheme == 'wss' {
		return .potentially_trustworthy
	}
	if record := url.parsed() {
		if host := record.host {
			if host.is_loopback_or_localhost() {
				return .potentially_trustworthy
			}
		}
	}
	if scheme == 'file' || scheme == 'resource' {
		return .potentially_trustworthy
	}
	return .not_trustworthy
}

pub fn is_url_potentially_trustworthy(url dom.URL) Trustworthiness {
	if url.value == 'about:blank' || url.value == 'about:srcdoc' || url.scheme() == 'data' {
		return .potentially_trustworthy
	}
	// Preserve the URL record's IPv6 host before converting through the compact
	// Origin serializer, whose urllib bridge cannot round-trip bracketed hosts.
	if url.serialized_host() == '::1' || url.serialized_host() == '[::1]' {
		return .potentially_trustworthy
	}
	return is_origin_potentially_trustworthy(url.origin())
}
