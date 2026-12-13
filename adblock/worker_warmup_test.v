module adblock

import os
import time

fn test_warming_records_no_decision_document_filter_or_log() {
	previous := is_enabled()
	set_enabled(true)
	defer { set_enabled(previous) }
	log_path := os.join_path(os.temp_dir(), 'vox-filter-warmup-${os.getpid()}-${time.sys_mono_now()}.jsonl')
	previous_log := os.getenv('VOX_ADBLOCK_LOG')
	os.setenv('VOX_ADBLOCK_LOG', log_path, true)
	defer {
		os.setenv('VOX_ADBLOCK_LOG', previous_log, true)
		os.rm(log_path) or {}
	}
	url := 'https://www.theverge.com/2026/12/09/story'
	probe := Request{
		url:          'https://www.theverge.com/vox-filter-warmup'
		source_url:   url
		request_type: 'script'
	}
	document_source := 'JSON.stringify(voxDocumentFilters(${encode_transport_json(url)}, ${encode_transport_json(['#vox-filter-warmup',
		'.vox-filter-warmup'])}))'
	warm_default_worker(url)
	assert retained_filter_decision('voxAdblockCheck(${encode_transport_json(probe)})') == none
	assert retained_document_filters(document_source) == none
	assert !os.exists(log_path) || os.read_file(log_path)! == ''
	// Real requests and documents still receive their own results.
	blocked := Request{
		url:          'https://securepubads.g.doubleclick.net/tag/js/gpt.js?warmup'
		source_url:   url
		request_type: 'script'
	}
	assert check(blocked).blocked
	assert document_filters('https://www.theverge.com/', ['.ad-banner'])!.css.contains('div[data-concert]')
}

fn test_warming_skips_disabled_filtering_other_schemes_and_the_control() {
	previous := is_enabled()
	defer { set_enabled(previous) }
	set_enabled(false)
	warm_default_worker('https://www.bbc.com/')
	set_enabled(true)
	for url in ['file:///fixture.html', 'about:blank', 'https://', 'not a url'] {
		warm_default_worker(url)
	}
	warm_default_worker('https://www.bbc.com/news')
	assert !check(Request{
		url:          'https://www.bbc.com/news/styles.css'
		source_url:   'https://www.bbc.com/news'
		request_type: 'stylesheet'
	}).blocked
}
