@[has_globals]
module adblock

import hash
import net.urllib
import os
import platform
import strings

// The default engine's decisions depend only on the check text and the filter
// snapshot and engine that a build bundles. A profile keeps them across
// browser processes, so a repeat visit does not ask the filter worker again.
// Each line holds a 128-bit hash of the check text, never the URL itself.
// VOX_ADBLOCK_DECISION_CACHE=0 disables the file; another value selects its
// directory.
const persistent_decision_magic = u64(0x766f78616462636b)
const persistent_decision_limit = 16384
const persistent_decision_header = 'vox-adblock-decisions-v1'

struct PersistentDecisions {
mut:
	path     string
	identity string
	loaded   bool
	failed   bool
	entries  map[string]string
	file     ?os.File
}

__global persistent_decisions_ = PersistentDecisions{}

// Enables the file in `directory`. Call once at startup, before filtering.
pub fn enable_persistent_decisions(directory string) {
	choice := os.getenv('VOX_ADBLOCK_DECISION_CACHE')
	if choice in ['0', 'off'] { return }
	selected := if choice != '' && choice != '1' { choice } else { directory }
	if selected == '' { return }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	filter_decision_memo_mutex_.@lock()
	defer { filter_decision_memo_mutex_.unlock() }
	persistent_decisions_ = PersistentDecisions{
		path: os.join_path(selected, 'decisions.txt')
	}
}

// The executable's path, size, modification time and inode identify the
// bundled snapshot and engine; an explicit asset directory is part of it too.
fn persistent_decision_identity() ?string {
	executable := current_executable_path() or { return none }
	info := os.stat(executable) or { return none }
	text := '${executable}:${info.size}:${info.mtime}:${info.inode}:${engine_version}:${os.getenv('VOX_ADBLOCK_ENGINE_ASSETS')}'
	return hash.sum64_string(text, persistent_decision_magic).hex_full()
}

fn persistent_decision_key(source string) string {
	first := hash.sum64_string(source, persistent_decision_magic)
	second := hash.sum64_string(source, ~persistent_decision_magic)
	return first.hex_full() + second.hex_full()
}

// Called with filter_decision_memo_mutex_ held and the persistent scope entered.
fn (mut decisions PersistentDecisions) load_locked() {
	decisions.loaded = true
	identity := persistent_decision_identity() or {
		decisions.failed = true
		return
	}
	decisions.identity = identity
	header := '${persistent_decision_header} ${identity}'
	mut current := false
	if lines := os.read_lines(decisions.path) {
		if lines.len > 0 && lines[0] == header && lines.len <= persistent_decision_limit {
			current = true
			for line in lines[1..] {
				// A concurrent writer can leave a partial last line.
				if line.len < 34 || line[32] != `\t` { continue }
				decisions.entries[line[..32]] = line[33..]
			}
		}
	}
	os.mkdir_all(os.dir(decisions.path)) or {
		decisions.failed = true
		return
	}
	if !current {
		os.write_file(decisions.path, header + '\n') or {
			decisions.failed = true
			return
		}
		decisions.entries = map[string]string{}
	}
	decisions.file = os.open_append(decisions.path) or {
		decisions.failed = true
		return
	}
}

fn persistent_filter_decision(source string) ?string {
	if persistent_decisions_.path == '' { return none }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	filter_decision_memo_mutex_.@lock()
	defer { filter_decision_memo_mutex_.unlock() }
	if !persistent_decisions_.loaded { persistent_decisions_.load_locked() }
	if persistent_decisions_.failed { return none }
	return persistent_decisions_.entries[persistent_decision_key(source)] or { return none }
}

fn persist_filter_decision(source string, result string) {
	if persistent_decisions_.path == '' || result.contains_any('\n\r') { return }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	filter_decision_memo_mutex_.@lock()
	defer { filter_decision_memo_mutex_.unlock() }
	if !persistent_decisions_.loaded { persistent_decisions_.load_locked() }
	if persistent_decisions_.failed || persistent_decisions_.entries.len >= persistent_decision_limit - 1 { return }
	key := persistent_decision_key(source)
	if key in persistent_decisions_.entries { return }
	persistent_decisions_.entries[key] = result.clone()
	mut file := persistent_decisions_.file or { return }
	mut line := strings.new_builder(key.len + result.len + 2)
	line.write_string(key)
	line.write_u8(`\t`)
	line.write_string(result)
	line.write_u8(`\n`)
	// One write per line: concurrent browser processes append whole lines.
	file.write(line) or { persistent_decisions_.failed = true }
	file.flush()
}

// The scheme and host of a document whose cosmetic filters the profile holds.
fn persistent_origin_marker(document_url string) ?string {
	parsed := urllib.parse(document_url) or { return none }
	if parsed.host == '' { return none }
	return 'vox-origin:${parsed.scheme}://${parsed.host}'
}

// Whether an earlier process stored decisions for this document's origin.
pub fn has_persistent_origin(document_url string) bool {
	marker := persistent_origin_marker(document_url) or { return false }
	return persistent_filter_decision(marker) != none
}

// Cosmetic filters for a document are kept like request decisions, and mark
// the document's origin as known to the profile.
fn persistent_document_filters(source string) ?string {
	return persistent_filter_decision(source)
}

fn persist_document_filters(document_url string, source string, result string) {
	persist_filter_decision(source, result)
	if marker := persistent_origin_marker(document_url) {
		persist_filter_decision(marker, '1')
	}
}
