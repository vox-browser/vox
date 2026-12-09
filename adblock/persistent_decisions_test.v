module adblock

import os
import time

fn persistent_decision_test_directory() string {
	return os.join_path(os.temp_dir(), 'vox-adblock-decisions-${os.getpid()}-${time.sys_mono_now()}')
}

// A new browser process starts with an empty in-process memo.
fn persistent_decision_test_new_process(directory string) {
	filter_decision_memo_mutex_.@lock()
	filter_decision_memo_.clear()
	filter_decision_memo_mutex_.unlock()
	enable_persistent_decisions(directory)
}

fn persistent_decision_test_disable() {
	filter_decision_memo_mutex_.@lock()
	filter_decision_memo_.clear()
	persistent_decisions_ = PersistentDecisions{}
	filter_decision_memo_mutex_.unlock()
}

// A decision reaches the profile file under a hash of its check, and a later
// process reads it from there instead of asking the engine.
fn test_decisions_persist_across_processes_without_urls() {
	directory := persistent_decision_test_directory()
	defer {
		persistent_decision_test_disable()
		os.rmdir_all(directory) or {}
	}
	previous := os.getenv('VOX_ADBLOCK_DECISION_CACHE')
	os.unsetenv('VOX_ADBLOCK_DECISION_CACHE')
	defer { os.setenv('VOX_ADBLOCK_DECISION_CACHE', previous, true) }
	persistent_decision_test_new_process(directory)
	request := Request{
		url:          'https://securepubads.g.doubleclick.net/tag/js/gpt.js?persistent-${time.sys_mono_now()}'
		source_url:   'https://www.theverge.com/'
		request_type: 'script'
	}
	first := check(request)
	assert first.error == '', first.error
	assert first.blocked
	path := os.join_path(directory, 'decisions.txt')
	lines := os.read_lines(path)!
	assert lines.len == 2
	assert lines[0].starts_with(persistent_decision_header + ' ')
	assert lines[1].len > 33 && lines[1][32] == `\t`
	contents := os.read_file(path)!
	// Results may name the matching filter rule; the request and page URLs
	// themselves are not stored.
	assert !contents.contains(request.url) && !contents.contains('theverge'), contents
	// A different stored result shows that the next process reads the file.
	source := 'voxAdblockCheck(${encode_transport_json(request)})'
	os.write_file(path, lines[0] + '\n' + persistent_decision_key(source)
		+ '\t{"blocked":false,"exception":true,"rule":"persisted","redirect_url":"","error":""}\n')!
	persistent_decision_test_new_process(directory)
	second := check(request)
	assert !second.blocked && second.exception && second.rule == 'persisted'
	// The same check is not appended again.
	assert os.read_lines(path)!.len == 2
}

// A file written for another build identity, or a damaged one, starts over.
fn test_decisions_from_another_build_are_discarded() {
	directory := persistent_decision_test_directory()
	defer {
		persistent_decision_test_disable()
		os.rmdir_all(directory) or {}
	}
	previous := os.getenv('VOX_ADBLOCK_DECISION_CACHE')
	os.unsetenv('VOX_ADBLOCK_DECISION_CACHE')
	defer { os.setenv('VOX_ADBLOCK_DECISION_CACHE', previous, true) }
	request := Request{
		url:          'https://securepubads.g.doubleclick.net/tag/js/gpt.js?identity-${time.sys_mono_now()}'
		source_url:   'https://www.theverge.com/'
		request_type: 'script'
	}
	source := 'voxAdblockCheck(${encode_transport_json(request)})'
	os.mkdir_all(directory)!
	path := os.join_path(directory, 'decisions.txt')
	stale := '\t{"blocked":false,"exception":true,"rule":"stale","redirect_url":"","error":""}\n'
	for header in ['${persistent_decision_header} 0000000000000000', 'damaged'] {
		os.write_file(path, header + '\n' + persistent_decision_key(source) + stale)!
		persistent_decision_test_new_process(directory)
		decision := check(request)
		assert decision.blocked && decision.rule != 'stale', header
		lines := os.read_lines(path)!
		assert lines[0] != header && lines.len == 2, header
	}
}

// VOX_ADBLOCK_DECISION_CACHE=0 keeps decisions in memory only.
fn test_decision_cache_can_be_disabled() {
	directory := persistent_decision_test_directory()
	defer {
		persistent_decision_test_disable()
		os.rmdir_all(directory) or {}
	}
	previous := os.getenv('VOX_ADBLOCK_DECISION_CACHE')
	os.setenv('VOX_ADBLOCK_DECISION_CACHE', '0', true)
	defer { os.setenv('VOX_ADBLOCK_DECISION_CACHE', previous, true) }
	persistent_decision_test_new_process(directory)
	assert check(Request{
		url:          'https://securepubads.g.doubleclick.net/tag/js/gpt.js?disabled'
		source_url:   'https://www.theverge.com/'
		request_type: 'script'
	}).error == ''
	assert !os.exists(directory)
}

// A document's cosmetic filters are kept like request decisions, and its
// origin becomes known to the profile, so a revisit skips the worker warm-up.
fn test_document_filters_persist_and_mark_their_origin() {
	directory := persistent_decision_test_directory()
	defer {
		persistent_decision_test_disable()
		os.rmdir_all(directory) or {}
	}
	previous := os.getenv('VOX_ADBLOCK_DECISION_CACHE')
	os.unsetenv('VOX_ADBLOCK_DECISION_CACHE')
	defer { os.setenv('VOX_ADBLOCK_DECISION_CACHE', previous, true) }
	persistent_decision_test_new_process(directory)
	document_url := 'https://www.theverge.com/persistent-${time.sys_mono_now()}'
	assert !has_persistent_origin(document_url)
	tokens := ['.ad-slot', '#top']
	first := document_filters(document_url, tokens)!
	assert has_persistent_origin(document_url)
	assert has_persistent_origin('https://www.theverge.com/another-page')
	assert !has_persistent_origin('https://www.example.com/')
	// A new process reads the stored result instead of asking the engine.
	document_filter_memo_mutex_.@lock()
	document_filter_memo_.clear()
	document_filter_memo_bytes_ = 0
	document_filter_memo_mutex_.unlock()
	persistent_decision_test_new_process(directory)
	again := document_filters(document_url, tokens)!
	assert again.css == first.css && again.filters == first.filters && again.procedural == first.procedural
	source := 'JSON.stringify(voxDocumentFilters(${encode_transport_json(document_url)}, ${encode_transport_json(tokens)}))'
	assert persistent_document_filters(source) != none
}
