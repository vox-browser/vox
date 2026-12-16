@[has_globals]
module main

import dom
import adblock
import os
import platform

const disable_adblock_token_reuse = os.getenv('VOX_DISABLE_ADBLOCK_TOKEN_REUSE') == '1'
const adblock_token_diagnostics = os.getenv('VOX_ADBLOCK_TOKEN_DIAGNOSTICS') == '1'

__global adblock_token_reuse_reported bool

// Browser policy owns this survey. Keep scalar document identity and token
// strings, so a closed document is never retained by the cache. Callers borrow
// the tokens only until the next survey/release; the filter bridge serializes
// them synchronously and retains its independent request text.
struct BrowserAdblockTokenCache {
mut:
	document voidptr
	tree_version u64
	attribute_version u64
	global_attribute_version u64
	global_tree_version u64
	id_class_attributes_only bool
	valid bool
	tokens []string
	storage &platform.Arena = unsafe { nil }
	css_valid bool
	css_enabled bool
	css_url string
	css_source string
	css_storage &platform.Arena = unsafe { nil }
	cookie_survey BrowserCookieSurveyCache
}

fn (mut cache BrowserAdblockTokenCache) survey(document &dom.Document) []string {
	stamp := site_cosmetic_token_attribute_stamp(document)
	tree_version := stamp.tree_version
	attribute_version := stamp.version
	if !disable_adblock_token_reuse && cache.valid && cache.document == voidptr(document)
		&& cache.tree_version == tree_version && cache.attribute_version == attribute_version
		&& cache.id_class_attributes_only == stamp.id_class_only {
		report_site_cosmetic_token_reuse(stamp.id_class_only,
			cache.global_attribute_version != document.attribute_version()
				|| cache.global_tree_version != document.dom_tree_version())
		if adblock_token_diagnostics && !adblock_token_reuse_reported {
			adblock_token_reuse_reported = true
			eprintln('Vox adblock tokens: reused unchanged light-DOM survey')
		}
		return cache.tokens
	}
	// A separate reusable arena bounds this browser-owned payload even while
	// surveys run inside disposable frame/document storage. The maps and split
	// tokens still use browser_adblock_tokens' temporary survey workspace.
	cache.css_valid = false
	$if prealloc {
		if cache.storage == unsafe { nil } {
			persistent := platform.enter_persistent()
			cache.storage = platform.new_arena('adblock token cache')
			platform.leave_persistent(persistent)
		}
		cache.tokens = []string{}
		cache.storage.reset()
		entry := cache.storage.enter()
		cache.tokens = browser_adblock_tokens(document)
		cache.storage.leave(entry)
	} $else {
		cache.tokens = browser_adblock_tokens(document)
	}
	cache.document = voidptr(document)
	cache.tree_version = tree_version
	cache.attribute_version = attribute_version
	cache.global_attribute_version = document.attribute_version()
	cache.global_tree_version = document.dom_tree_version()
	cache.id_class_attributes_only = stamp.id_class_only
	cache.valid = true
	return cache.tokens
}

// A listed ad-free site has no cosmetic filters, so its document's IDs and
// classes need no survey and its scripts no procedural filter calls.
fn browser_document_is_ad_free(document &dom.Document) bool {
	work := platform.begin_thread_scratch('ad-free site check')
	defer { work.finish() }
	return adblock.is_ad_free_site(document.url.serialize())
}

// The full per-document filter policy: globally enabled, not an ad-free
// optimization target, and not excepted by the user's tracking-protection list.
fn browser_document_filters_enabled(document &dom.Document) bool {
	work := platform.begin_thread_scratch('adblock document policy')
	defer { work.finish() }
	return adblock.is_enabled_for_document(document.url.serialize())
}

// The bundled filter set is immutable. Keep its CSS alongside the exact token
// survey so an unchanged document need not serialize every token just to hit
// the filter bridge's string-keyed memo. Procedural actions still run live.
fn (mut cache BrowserAdblockTokenCache) document_css(document &dom.Document) !string {
	if browser_document_is_ad_free(document) { return '' }
	tokens := cache.survey(document)
	work := platform.begin_thread_scratch('adblock CSS lookup')
	defer { work.finish() }
	address := document.url.serialize()
	enabled := adblock.is_enabled()
	memo := os.getenv('VOX_DISABLE_DOCUMENT_FILTER_MEMO') != '1' && !disable_adblock_token_reuse
	if memo && cache.css_valid && cache.css_enabled == enabled && cache.css_url == address {
		return cache.css_source
	}
	source := adblock.document_css(address, tokens) or {
		work.leave()
		return error(err.msg().clone())
	}
	if cache.css_storage == unsafe { nil } {
		persistent := platform.enter_persistent()
		cache.css_storage = platform.new_arena('adblock CSS cache')
		platform.leave_persistent(persistent)
	}
	cache.css_valid = false
	cache.css_url = ''
	cache.css_source = ''
	cache.css_storage.reset()
	entry := cache.css_storage.enter()
	cache.css_url = address.clone()
	cache.css_source = source.clone()
	cache.css_storage.leave(entry)
	cache.css_enabled = enabled
	cache.css_valid = memo
	return cache.css_source
}

fn (mut cache BrowserAdblockTokenCache) release() {
	cache.tokens = []string{}
	cache.document = unsafe { nil }
	cache.valid = false
	cache.css_valid = false
	cache.css_url = ''
	cache.css_source = ''
	cache.cookie_survey = BrowserCookieSurveyCache{}
	if cache.css_storage != unsafe { nil } {
		cache.css_storage.release()
		cache.css_storage = unsafe { nil }
	}
	if cache.storage != unsafe { nil } {
		cache.storage.release()
		cache.storage = unsafe { nil }
	}
}

fn (mut app BrowserApp) refresh_browser_adblock() {
	refresh_browser_adblock_with_tokens(app.document, app.js_runtime, mut app.js_messages,
		mut app.adblock_tokens)
}
