// Copyright (c) 2026-present, the Ladybird developers
// SPDX-License-Identifier: BSD-2-Clause

// Translation of Loader/SiteCompatibility.{h,cpp}.
module loader

import dom
import math
import os
import platform
import urlpattern
import x.json2

pub enum UserAgentTransformation {
	hide_ladybird
}

fn parse_patterns(object map[string]json2.Any) ![]string {
	value := object['matches'] or {
		return error("Site-compatibility rule must contain a non-empty 'matches' array")
	}
	if value !is []json2.Any {
		return error("Site-compatibility rule must contain a non-empty 'matches' array")
	}
	items := value as []json2.Any
	if items.len == 0 {
		return error("Site-compatibility rule must contain a non-empty 'matches' array")
	}
	mut result := []string{cap: items.len}
	for pattern in items {
		if pattern !is string {
			return error('Site-compatibility rule patterns must be non-empty strings')
		}
		text := pattern as string
		if text == '' {
			return error('Site-compatibility rule patterns must be non-empty strings')
		}
		result << text
	}
	return result
}

fn parse_user_agent_transformations(object map[string]json2.Any) ![]UserAgentTransformation {
	value := object['user_agent'] or { return []UserAgentTransformation{} }
	if value !is []json2.Any {
		return error("Site-compatibility rule 'user_agent' must be a non-empty array")
	}
	items := value as []json2.Any
	if items.len == 0 {
		return error("Site-compatibility rule 'user_agent' must be a non-empty array")
	}
	mut result := []UserAgentTransformation{cap: items.len}
	for transformation in items {
		if transformation !is string {
			return error('User-Agent transformations must be strings')
		}
		name := transformation as string
		if name != 'hide_Ladybird' {
			return error('Unknown User-Agent transformation')
		}
		result << .hide_ladybird
	}
	return result
}

fn parse_exposed_interfaces(object map[string]json2.Any) ![]string {
	value := object['expose_experimental_interfaces'] or { return []string{} }
	if value !is []json2.Any {
		return error("Site-compatibility rule 'expose_experimental_interfaces' must be a non-empty array")
	}
	items := value as []json2.Any
	if items.len == 0 {
		return error("Site-compatibility rule 'expose_experimental_interfaces' must be a non-empty array")
	}
	mut result := []string{cap: items.len}
	for name in items {
		if name !is string {
			return error("Site-compatibility rule 'expose_experimental_interfaces' entries must be non-empty strings")
		}
		text := name as string
		if text == '' {
			return error("Site-compatibility rule 'expose_experimental_interfaces' entries must be non-empty strings")
		}
		result << text
	}
	return result
}

pub struct SiteCompatibilityRule {
mut:
	patterns_                   []string
	required_host_suffix_       string
	origins_                    []dom.Origin
	max_chromium_major_version_  ?u32
	compiled_patterns_          []&urlpattern.URLPattern
	user_agent_transformations_ []UserAgentTransformation
	exposed_interfaces_         []string
}

pub fn SiteCompatibilityRule.from_json(value json2.Any) !SiteCompatibilityRule {
	if value !is map[string]json2.Any {
		return error('Site-compatibility rule must be a JSON object')
	}
	object := value as map[string]json2.Any
	transformations := parse_user_agent_transformations(object)!
	exposed_interfaces := parse_exposed_interfaces(object)!
	mut maximum := ?u32(none)
	if cap_value := object['max_chromium_major_version'] {
		number := match cap_value {
			f64, f32, i64, int, i32, i16, i8, u64, u32, u16, u8 { cap_value.f64() }
			else { return error('Maximum Chromium major version must be a positive integer') }
		}
		if number <= 0 || number > 4294967295 || math.floor(number) != number {
			return error('Maximum Chromium major version must be a positive integer')
		}
		maximum = u32(number)
	}
	if transformations.len == 0 && exposed_interfaces.len == 0 && maximum == none {
		return error("Site-compatibility rule must contain a 'user_agent' or an 'expose_experimental_interfaces' array")
	}
	if origins := object['origins'] {
		if 'matches' in object || 'sites' in object || origins !is []json2.Any {
			return error('Site-compatibility rule must specify origins or matches')
		}
		items := origins as []json2.Any
		if items.len == 0 { return error('Site-compatibility origins must not be empty') }
		mut parsed := []dom.Origin{}
		for item in items {
			if item !is string { return error('Site-compatibility origins must be strings') }
			text := item as string
			url := dom.dom_url_parse(text, dom.url_about_blank(), 'utf-8') or { return error('Invalid site-compatibility origin') }
			origin := url.origin()
			if origin.is_opaque() || origin.serialize() != text {
				return error('Site-compatibility origins must be serialized tuple origins')
			}
			parsed << origin
		}
		return SiteCompatibilityRule{origins_: parsed, max_chromium_major_version_: maximum,
			user_agent_transformations_: transformations, exposed_interfaces_: exposed_interfaces}
	}
	mut rule := SiteCompatibilityRule.create(parse_patterns(object)!, transformations, exposed_interfaces)!
	rule.max_chromium_major_version_ = maximum
	return rule
}

// Only literal DNS names and a leading wildcard are eligible. Use the
// compiled hostname so case normalization and IDNA agree with URLPattern.
// A matching suffix is never sufficient to accept a rule.
fn compatibility_host_suffix(patterns []&urlpattern.URLPattern) string {
	mut suffix := ''
	for pattern in patterns {
		host := pattern.hostname()
		literal := if host.starts_with('*.') { host[2..] } else { host }
		if literal == '' || (suffix != '' && literal != suffix) { return '' }
		for ch in literal {
			if !(ch.is_alnum() || ch == `.` || ch == `-`) { return '' }
		}
		suffix = literal
	}
	return suffix
}

pub fn SiteCompatibilityRule.create(patterns []string, transformations []UserAgentTransformation, exposed_interfaces []string) !SiteCompatibilityRule {
	mut compiled_patterns := []&urlpattern.URLPattern{cap: patterns.len}
	for pattern in patterns {
		compiled := urlpattern.URLPattern.create(pattern, none, urlpattern.URLPatternOptions{}) or {
			return error('Site-compatibility rule contains an invalid URL pattern')
		}
		compiled_patterns << compiled
	}
	return SiteCompatibilityRule{
		patterns_:                   patterns.clone()
		compiled_patterns_:          compiled_patterns
		required_host_suffix_:       compatibility_host_suffix(compiled_patterns)
		user_agent_transformations_: transformations.clone()
		exposed_interfaces_:         exposed_interfaces.clone()
	}
}

pub fn (rule &SiteCompatibilityRule) patterns() []string {
	return rule.patterns_.clone()
}

pub fn (rule &SiteCompatibilityRule) user_agent_transformations() []UserAgentTransformation {
	return rule.user_agent_transformations_.clone()
}

pub fn (rule &SiteCompatibilityRule) exposed_interfaces() []string {
	return rule.exposed_interfaces_.clone()
}

pub fn (rule &SiteCompatibilityRule) exposes_experimental_interface(name string) bool {
	return name in rule.exposed_interfaces_
}

pub fn (rule &SiteCompatibilityRule) matches(url dom.URL) bool {
	for origin in rule.origins_ {
		if origin.is_same_origin(url.origin()) { return true }
	}
	// Each URLPattern component allocates a regex VM stack and captures.
	// Header and feature policy lookups keep only the match decision.
	scratch := platform.begin_thread_scratch('site compatibility match')
	defer { scratch.finish() }
	serialized := url.serialize()
	for pattern in rule.compiled_patterns_ {
		if pattern.test(serialized, none) or { false } {
			return true
		}
	}
	return false
}

fn remove_ladybird_product(user_agent string) string {
	mut products := []string{}
	for product in user_agent.split(' ') {
		if product.starts_with('Ladybird/') {
			continue
		}
		products << product
	}
	return products.join(' ')
}

pub fn (rule &SiteCompatibilityRule) apply_user_agent_transformations(user_agent string) string {
	mut transformed := user_agent
	for transformation in rule.user_agent_transformations_ {
		match transformation {
			.hide_ladybird { transformed = remove_ladybird_product(transformed) }
		}
	}
	if maximum := rule.max_chromium_major_version_ {
		return cap_chromium_version(transformed, maximum)
	}
	return transformed
}

fn cap_chromium_version(user_agent string, maximum u32) string {
	mut start := 0
	for start < user_agent.len {
		mut end := start
		for end < user_agent.len && user_agent[end] != ` ` { end++ }
		product := user_agent[start .. end]
		if product.starts_with('Chrome/') {
			major := product[7..].all_before('.')
			if major.len > 0 && major.bytes().all(it >= `0` && it <= `9`) && major.u64() > u64(maximum) {
				return user_agent[..start] + 'Chrome/${maximum}.0.0.0' + user_agent[end..]
			}
		}
		start = end + 1
	}
	return user_agent
}

pub struct SiteCompatibilityData {
mut:
	rules_ []SiteCompatibilityRule
}

// Built-in WebCompat rules retain their upstream HTTPS URLPattern scopes and
// remove only the Ladybird product token from the configured User-Agent.
pub fn default_site_compatibility_data() SiteCompatibilityData {
	mut data := SiteCompatibilityData{}
	data.add_rule(SiteCompatibilityRule.create([
		'https://twitch.tv/*',
		'https://*.twitch.tv/*',
	], [.hide_ladybird], []) or { panic('Invalid built-in Twitch compatibility rule: ${err}') })
	data.add_rule(SiteCompatibilityRule.create([
		'https://www.nytimes.com/*',
	], [.hide_ladybird], []) or { panic('Invalid built-in New York Times compatibility rule: ${err}') })
	data.add_rule(SiteCompatibilityRule.create([
		'https://cnn.com/*',
		'https://*.cnn.com/*',
	], [.hide_ladybird], []) or { panic('Invalid built-in CNN compatibility rule: ${err}') })
	// Select Meet's main-thread effects for its current origin only.
	mut meet := SiteCompatibilityRule.create(['https://meet.google.com/*'], [], []) or { panic(err) }
	meet.max_chromium_major_version_ = u32(121)
	data.add_rule(meet)
	return data
}

pub fn SiteCompatibilityData.from_json(value json2.Any) !SiteCompatibilityData {
	if value !is []json2.Any {
		return error('Site-compatibility data must be a JSON array')
	}
	mut data := SiteCompatibilityData{}
	for rule in value as []json2.Any {
		data.add_rule(SiteCompatibilityRule.from_json(rule)!)
	}
	return data
}

pub fn (mut data SiteCompatibilityData) add_rule(rule SiteCompatibilityRule) {
	data.rules_ << rule
}

pub fn (data &SiteCompatibilityData) rules() []SiteCompatibilityRule {
	return data.rules_.clone()
}

const retain_compat_pattern_scan = os.getenv('VOX_RETAIN_COMPAT_PATTERN_SCAN') == '1'
const trace_compat_host = os.getenv('VOX_TRACE_COMPAT_HOST') == '1'

pub fn (data &SiteCompatibilityData) user_agent_for_url(url dom.URL, default_user_agent string) string {
	mut user_agent := default_user_agent
	mut host := ?string(none)
	for rule in data.rules_ {
		if !retain_compat_pattern_scan && rule.required_host_suffix_ != '' {
			if host == none { host = url.serialized_host() }
			if name := host {
				if name != '' && !name.ends_with(rule.required_host_suffix_) {
					if trace_compat_host { eprintln('Vox compatibility host skipped: ${name}') }
					continue
				}
			}
		}
		if rule.matches(url) {
			user_agent = rule.apply_user_agent_transformations(user_agent)
		}
	}
	return user_agent
}

pub fn (data &SiteCompatibilityData) user_agent_for_websocket_url(url dom.URL, default_user_agent string) string {
	http_url := match url.scheme() {
		'ws' { url.with_protocol('http') }
		'wss' { url.with_protocol('https') }
		else { url }
	}
	return data.user_agent_for_url(http_url, default_user_agent)
}

pub fn (data &SiteCompatibilityData) exposes_experimental_interface(url dom.URL, name string) bool {
	for rule in data.rules_ {
		if rule.exposes_experimental_interface(name) && rule.matches(url) {
			return true
		}
	}
	return false
}
