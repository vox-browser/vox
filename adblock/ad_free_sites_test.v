module adblock

import os
import time

fn test_ad_free_sites_match_exact_http_hosts() {
	for url in ['https://news.ycombinator.com/', 'http://news.ycombinator.com/item?id=1',
		'https://NEWS.YCombinator.com:443/news', 'https://user:pass@news.ycombinator.com/',
		'https://news.ycombinator.com?p=2', 'https://news.ycombinator.com#top',
		'https://lobste.rs/t/web'] {
		assert is_ad_free_site(url), url
	}
	for url in ['https://ycombinator.com/', 'https://www.news.ycombinator.com/',
		'https://news.ycombinator.com.example/', 'https://example.com/news.ycombinator.com',
		'https://example.com/?u=https://news.ycombinator.com/',
		'https://news.ycombinator.com@ads.example/', 'ws://news.ycombinator.com/',
		'file:///news.ycombinator.com/', 'about:blank', '', 'https://', 'https://[::1]:8080/'] {
		assert !is_ad_free_site(url), url
	}
	assert ad_free_site_url_host('http://[::1]:8080/x')? == '[::1]'
	assert ad_free_site_url_host('https://a@B.example:1')? == 'b.example'
}

fn test_ad_free_site_pages_skip_the_filter_engine() {
	previous := is_enabled()
	set_enabled(true)
	defer { set_enabled(previous) }
	log_path := os.join_path(os.temp_dir(), 'vox-ad-free-sites-${os.getpid()}-${time.sys_mono_now()}.jsonl')
	previous_log := os.getenv('VOX_ADBLOCK_LOG')
	os.setenv('VOX_ADBLOCK_LOG', log_path, true)
	defer {
		os.setenv('VOX_ADBLOCK_LOG', previous_log, true)
		os.rm(log_path) or {}
	}
	page := 'https://news.ycombinator.com/news'
	ad := Request{
		url:          'https://securepubads.g.doubleclick.net/tag/js/gpt.js?ad-free-site'
		source_url:   page
		request_type: 'script'
	}
	decision := check(ad)
	assert !decision.blocked && decision.error == '' && decision.rule == ''
	assert retained_filter_decision('voxAdblockCheck(${encode_transport_json(ad)})') == none
	assert !check_response(ad, [ResponseHeader{name: 'content-type', value: 'text/javascript'}]).blocked
	assert !check(Request{url: page, source_url: page, request_type: 'main_frame'}).blocked
	filters := document_filters(page, ['.ad-banner'])!
	assert filters.css == '' && filters.scriptlets == '' && filters.procedural.len == 0
		&& filters.filters.len == 0
	assert document_css(page, ['.ad-banner'])! == ''
	assert !is_enabled_for_document(page)
	warm_default_worker(page)
	assert !os.exists(log_path) || os.read_file(log_path)! == ''
	// Another site's page, a frame the page embeds, and a navigation away
	// from it are filtered as usual.
	assert is_enabled_for_document('https://www.theverge.com/')
	assert check(Request{ ...ad, source_url: 'https://www.theverge.com/' }).blocked
	assert check(Request{ ...ad, request_type: 'sub_frame' }).blocked
	assert !request_is_on_ad_free_site(Request{
		url:          'https://example.com/'
		source_url:   page
		request_type: 'main_frame'
	})
	assert request_is_on_ad_free_site(Request{
		url:          page
		source_url:   'https://example.com/'
		request_type: 'main_frame'
	})
}
