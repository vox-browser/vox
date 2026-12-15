// Copyright (c) 2023-2026, Ladybird contributors
//
// SPDX-License-Identifier: BSD-2-Clause

// Translation of LibURL's public-suffix matching semantics. The portable
// lookup retains Vox's committed PSL snapshot in a sorted reversed-label
// table, including the snapshot's Unicode, wildcard, and exception rules.
module url

import encoding.punycode
import os
import platform

const public_suffix_list_reversed = platform.embedded_text($embed_file('public_suffix_list_reversed.dat'))

const trace_suffix_index = os.getenv('VOX_TRACE_SUFFIX_INDEX') == '1'
const public_suffix_index = build_suffix_index(public_suffix_list_reversed,
	os.getenv('VOX_BINARY_SEARCH_SUFFIXES') == '1')

// Immutable after module initialization. Store byte offsets plus one so
// the first line is distinguishable from an empty slot. A load factor
// below two thirds leaves a terminating empty slot even as the list grows.
fn build_suffix_index(table string, disabled bool) []u32 {
	if disabled { return []u32{} }
	lines := table.count('\n') + 1
	mut size := 1
	for size <= lines + lines / 2 { size *= 2 }
	mut offsets := []u32{len: size}
	mut start := 0
	for start < table.len {
		mut end := start
		for end < table.len && table[end] != `\n` { end++ }
		if end > start {
			mut slot := table.substr_unsafe(start, end).hash() & (size - 1)
			for offsets[slot] != 0 { slot = (slot + 1) & (size - 1) }
			offsets[slot] = u32(start + 1)
		}
		start = end + 1
	}
	return offsets
}

fn indexed_suffix_contains(table string, offsets []u32, value string) bool {
	mask := offsets.len - 1
	mut slot := value.hash() & mask
	for offsets[slot] != 0 {
		start := int(offsets[slot]) - 1
		end := start + value.len
		if (end == table.len || (end < table.len && table[end] == `\n`))
			&& table.substr_unsafe(start, end) == value {
			return true
		}
		slot = (slot + 1) & mask
	}
	return false
}

fn is_reversed_public_suffix(value string) bool {
	if value == '' || value.contains('\n') || value.contains('\r') { return false }
	if public_suffix_index.len == 0 { return binary_search_reversed_suffix(value) }
	if trace_suffix_index { eprintln('Vox indexed suffix probe') }
	return indexed_suffix_contains(public_suffix_list_reversed, public_suffix_index, value)
}

fn binary_search_reversed_suffix(value string) bool {
	// The generated C++ uses binary_search over this same sorted sequence.
	// Search the embedded newline-delimited form without constructing a 10k
	// element V array at process startup.
	mut lower := 0
	mut upper := public_suffix_list_reversed.len
	for lower < upper {
		midpoint := lower + (upper - lower) / 2
		mut line_start := midpoint
		if line_start > lower {
			for line_start > 0 && public_suffix_list_reversed[line_start - 1] != `\n` {
				line_start--
			}
		}
		mut line_end := line_start
		for line_end < public_suffix_list_reversed.len
			&& public_suffix_list_reversed[line_end] != `\n` {
			line_end++
		}
		candidate := public_suffix_list_reversed.substr_unsafe(line_start, line_end)
		if candidate == value {
			return true
		}
		if candidate < value {
			lower = if line_end < public_suffix_list_reversed.len { line_end + 1 } else { line_end }
		} else {
			upper = line_start
		}
	}
	return false
}

struct NormalizedPublicSuffixDomain {
	host         string
	trailing_dot string
}

// PublicSuffixData accepts canonical URL domains and preserves one root dot
// in returned values. IP addresses and opaque hosts have no matching PSL rule.
fn normalize_public_suffix_domain(input string) ?NormalizedPublicSuffixDomain {
	parsed := parse_host(input, false) or { return none }
	if !parsed.is_domain() {
		return none
	}
	mut host := (parsed as string).trim_left('.')
	if host == '' {
		return none
	}
	trailing_dot := if host.ends_with('.') { '.' } else { '' }
	if trailing_dot != '' {
		host = host[..host.len - 1]
		if host == '' {
			return none
		}
	}
	return NormalizedPublicSuffixDomain{
		host: host
		trailing_dot: trailing_dot
	}
}

// The committed reversed table contains lowercase NFC Unicode labels. Decode
// canonical A-labels only at this lookup boundary; returned domains retain
// their canonical ASCII form.
fn public_suffix_lookup_label(label string) string {
	if label.starts_with('xn--') {
		return punycode.decode(label[4..]) or { label }
	}
	return label
}

// Match explicit PSL rules, including wildcard and exception entries. Keep
// scanning when an intermediate prefix is absent: private rules can have more
// labels than any shorter rule. Unknown TLDs do not acquire an implicit '*';
// Host.public_suffix() owns the URL Standard's fallback.
fn matching_public_suffix(host string) ?string {
	labels := host.split('.')
	mut reversed_prefix := ''
	mut matched_labels := 0
	for index := labels.len - 1; index >= 0; index-- {
		label := public_suffix_lookup_label(labels[index])
		if is_reversed_public_suffix(reversed_prefix + '!' + label) {
			return labels[index + 1..].join('.')
		}
		if is_reversed_public_suffix(reversed_prefix + label)
			|| is_reversed_public_suffix(reversed_prefix + '*') {
			matched_labels = labels.len - index
		}
		reversed_prefix += label + '.'
	}
	if matched_labels == 0 {
		return none
	}
	return labels[labels.len - matched_labels..].join('.')
}

// PublicSuffixData::find_matching_public_suffix().
pub fn get_public_suffix(input string) ?string {
	domain := normalize_public_suffix_domain(input) or { return none }
	suffix := matching_public_suffix(domain.host) or { return none }
	return suffix + domain.trailing_dot
}

// PublicSuffixData::is_matching_public_suffix(). Callers supply ordinary host
// order; the private matcher reverses labels for the embedded table.
pub fn is_public_suffix(input string) bool {
	domain := normalize_public_suffix_domain(input) or { return false }
	suffix := matching_public_suffix(domain.host) or { return false }
	return suffix == domain.host
}

// PublicSuffixData::find_matching_registrable_domain().
pub fn get_registrable_domain(input string) ?string {
	rule := lookup_public_suffix(input) or { return none }
	return rule.registrable_domain()
}

struct PublicSuffixMatch {
	domain NormalizedPublicSuffixDomain
	suffix string
}

fn lookup_public_suffix(input string) ?PublicSuffixMatch {
	domain := normalize_public_suffix_domain(input) or { return none }
	suffix := matching_public_suffix(domain.host) or { return none }
	return PublicSuffixMatch{domain: domain, suffix: suffix}
}

fn (rule PublicSuffixMatch) registrable_domain() ?string {
	host := rule.domain.host
	if host == rule.suffix {
		return none
	}
	subhost := host[..host.len - rule.suffix.len].trim_right('.')
	if subhost == '' {
		return none
	}
	start_index := subhost.last_index('.') or { -1 }
	return host[start_index + 1..] + rule.domain.trailing_dot
}
