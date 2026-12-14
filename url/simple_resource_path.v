module url

import os

const retain_resource_path_parser = os.getenv('VOX_RETAIN_RESOURCE_PATH_PARSER') == '1'
const trace_resource_paths = os.getenv('VOX_TRACE_RESOURCE_PATHS') == '1'

// Unreserved ASCII path segments need no rune conversion or escaping.
// Leave authority changes, drive letters, percent escapes and dot segments
// to the state machine. A leading "./" just starts in the base directory.
fn simple_resource_path(input string, base ?&URL) ?URL {
	local := input.starts_with('file:///')
	mut start := if local { 8 } else if input.starts_with('./') { 2 } else { 0 }
	if start >= input.len || input[start] == `/` { return none }
	mut segments := 1
	mut segment := start
	for i in start .. input.len {
		c := input[i]
		if c == `/` {
			if i - segment <= 2 && input[segment..i] in ['.', '..'] { return none }
			segments++
			segment = i + 1
		} else if !parser_is_ascii_alphanumeric(c) && c !in [`-`, `_`, `.`, `~`] {
			return none
		}
	}
	if input.len - segment <= 2 && input[segment..] in ['.', '..'] { return none }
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
