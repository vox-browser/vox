@[has_globals]
module adblock

import platform
import sync

// Per-site tracking-protection exceptions are pushed by the browser from its
// settings. A host covers itself and its subdomains; subresource requests are
// judged by the page they belong to, like ad-free sites.
__global (
	tracking_protection_exception_hosts = []string{}
	tracking_protection_exception_mutex = sync.new_mutex()
)

pub fn set_tracking_protection_exception_hosts(hosts []string) {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut normalized := []string{}
	for host in hosts {
		site := host.trim_space().to_lower().trim_string_right('.')
		if site != '' && site !in normalized {
			normalized << site
		}
	}
	tracking_protection_exception_mutex.@lock()
	tracking_protection_exception_hosts = normalized.clone()
	tracking_protection_exception_mutex.unlock()
}

pub fn tracking_protection_exception_hosts_snapshot() []string {
	tracking_protection_exception_mutex.@lock()
	defer { tracking_protection_exception_mutex.unlock() }
	return tracking_protection_exception_hosts.clone()
}

pub fn is_tracking_protection_excepted(address string) bool {
	host := ad_free_site_url_host(address) or { return false }
	domain := tracking_exception_host_is_domain(host)
	tracking_protection_exception_mutex.@lock()
	defer { tracking_protection_exception_mutex.unlock() }
	for site in tracking_protection_exception_hosts {
		if host == site { return true }
		if domain && host.ends_with('.' + site) { return true }
	}
	return false
}

// IPv4 and IPv6 literals never gain subdomains from a hostname rule.
fn tracking_exception_host_is_domain(host string) bool {
	if host.starts_with('[') || host.contains(':') { return false }
	return !host.bytes().all((it >= `0` && it <= `9`) || it == `.`)
}

fn request_is_tracking_protection_excepted(request Request) bool {
	if request.request_type == 'main_frame' || request.request_type == 'sub_frame' {
		return is_tracking_protection_excepted(request.url)
	}
	return is_tracking_protection_excepted(request.source_url)
}
