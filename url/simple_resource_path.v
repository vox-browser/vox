module url

import os

const retain_resource_path_parser = os.getenv('VOX_RETAIN_RESOURCE_PATH_PARSER') == '1'
const retain_file_reference_records = os.getenv('VOX_RETAIN_FILE_REFERENCE_RECORDS') == '1'
const trace_resource_paths = os.getenv('VOX_TRACE_RESOURCE_PATHS') == '1'

// Unreserved ASCII path segments need no rune conversion or escaping.
// Leave authority changes, drive letters, percent escapes and dot segments
// to the state machine. A leading "./" just starts in the base directory.
fn simple_resource_path(input string, base ?&URL) ?URL {
	local := input.starts_with('file:///')
	mut start := if local { 8 } else if input.starts_with('./') { 2 } else { 0 }
	segments := simple_resource_segment_count(input, start)
	if segments == 0 { return none }
	mut record := URL{}
	if local {
		record.scheme = 'file'
		record.host = Host.from_string('')
		record.paths = []string{cap: segments}
	} else {
		parent := base or { return none }
		if parent.has_an_opaque_path || parent.scheme !in ['file', 'http', 'https'] { return none }
		record.scheme = parent.scheme
		record.host = parent.host
		if parent.scheme != 'file' {
			record.username = parent.username
			record.password = parent.password
			record.port = parent.port
		}
		record.paths = []string{cap: parent.paths.len + segments}
		record.paths << parent.paths
		parser_shorten_path(mut record)
	}
	for i in start .. input.len {
		if input[i] == `/` {
			record.paths << input[start..i]
			start = i + 1
		}
	}
	record.paths << input[start..]
	return record
}

// Zero means the URL state machine must handle this input.
fn simple_resource_segment_count(input string, start int) int {
	if start >= input.len || input[start] == `/` { return 0 }
	mut segments := 1
	mut segment := start
	for i in start .. input.len {
		c := input[i]
		if c == `/` {
			if i - segment <= 2 && input[segment..i] in ['.', '..'] { return 0 }
			segments++
			segment = i + 1
		} else if !parser_is_ascii_alphanumeric(c) && c !in [`-`, `_`, `.`, `~`] {
			return 0
		}
	}
	if input.len - segment <= 2 && input[segment..] in ['.', '..'] { return 0 }
	return segments
}

// Resource discovery needs only the serialized URL. With an empty file
// authority and unreserved segments on both sides, shortening the base
// removes exactly its final segment. Drive letters, escapes, dot segments
// and authority changes still require the parser.
pub fn resolve_simple_file_reference(input string, base string) ?string {
	if retain_resource_path_parser || retain_file_reference_records || !base.starts_with('file:///') {
		return none
	}
	start := if input.starts_with('./') { 2 } else { 0 }
	if simple_resource_segment_count(input, start) == 0
		|| simple_resource_segment_count(base, 'file:///'.len) == 0 { return none }
	slash := base.last_index('/') or { return none }
	if trace_resource_paths { eprintln('Vox resource path: serialized file reference') }
	return base.substr_unsafe(0, slash + 1) + input.substr_unsafe(start, input.len)
}
