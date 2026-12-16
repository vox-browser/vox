module browsersettings

import url

// The user-facing tracking-protection policy applied on top of the bundled
// ad filter lists. Standard and Custom honor per-site exceptions; Strict keeps
// every site protected. Selecting different filter lists per mode is a
// follow-up: the engine currently bundles one list set.
pub enum TrackingProtectionMode {
	standard
	strict
	custom
}

pub fn tracking_protection_modes() []TrackingProtectionMode {
	return [TrackingProtectionMode.standard, .strict, .custom]
}

pub fn parse_tracking_protection_mode(value string) TrackingProtectionMode {
	return match value.trim_space().to_lower() {
		'strict' { .strict }
		'custom' { .custom }
		else { .standard }
	}
}

pub fn (mode TrackingProtectionMode) honors_site_exceptions() bool {
	return mode != .strict
}

// Hosts behave like proxy site rules: an entry matches itself and its
// subdomains at a label boundary, never a lookalike suffix.
pub fn normalize_exception_sites(input string) !string {
	if input.trim_space() == '' { return '' }
	mut sites := []string{}
	for entry in input.split_any(', \t\r\n') {
		if entry == '' { continue }
		authority := if entry.contains(':') && !entry.starts_with('[') {
			'[${entry}]'
		} else {
			entry
		}
		host := url.parse_host(authority, false) or {
			return error('Enter site hostnames without schemes, paths, ports or wildcards.')
		}
		site := host.serialize().trim_string_right('.')
		if site == '' || entry.contains_any('*%') || (host.is_domain()
			&& site.split('.').any(it == '' || !it.bytes().all((it >= `a` && it <= `z`) || (it >= `0` && it <= `9`) || it == `-` || it == `_`))) {
			return error('Enter site hostnames without schemes, paths, ports or wildcards.')
		}
		if site !in sites { sites << site }
	}
	if sites.len == 0 {
		return error('Enter at least one site, or leave the field empty.')
	}
	return sites.join(', ')
}

// The host a tracking-protection exception applies to, or '' for internal
// pages and local files.
pub fn tracking_protection_host(address string) string {
	parsed := url.parse(address) or { return '' }
	if parsed.scheme !in ['http', 'https'] { return '' }
	host := parsed.host or { return '' }
	return host.serialize().trim_string_right('.')
}

pub fn site_is_excepted(exceptions string, address string) bool {
	host := tracking_protection_host(address)
	if host == '' { return false }
	domain := tracking_host_is_domain(host)
	for site in exceptions.split(', ') {
		if site == '' { continue }
		if host == site { return true }
		if domain && host.ends_with('.' + site) { return true }
	}
	return false
}

// IP literals never gain subdomains from a hostname rule.
fn tracking_host_is_domain(host string) bool {
	parsed := url.parse_host(host, false) or { return false }
	return parsed.is_domain()
}

// Toggling an exception for the current site adds its host, or removes every
// entry that already covers it so unchecking always disables the exception.
pub fn set_exception_site(exceptions string, address string, enabled bool) !string {
	host := tracking_protection_host(address)
	if host == '' { return error('The current page has no site address.') }
	mut sites := []string{}
	for site in exceptions.split(', ') {
		if site != '' { sites << site }
	}
	if enabled {
		if !site_is_excepted(exceptions, address) { sites << host }
	} else {
		domain := tracking_host_is_domain(host)
		mut kept := []string{}
		for site in sites {
			if site == host || (domain && host.ends_with('.' + site)) { continue }
			kept << site
		}
		sites = kept.clone()
	}
	sites.sort()
	return sites.join(', ')
}
