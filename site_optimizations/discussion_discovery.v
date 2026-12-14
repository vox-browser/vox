module main

import math
import os
import platform

const retain_discussion_work = os.getenv('VOX_RETAIN_DISCUSSION_WORK') == '1'

fn is_hn_discussion(address string) bool {
	return address.starts_with('https://news.ycombinator.com/item?')
}

// Only stylesheets participate in the navigation commit barrier. A long HN
// discussion normally puts all of them in the head. Avoid tokenizing thousands
// of comment rows twice, but keep the regular scan if a later tag could change
// stylesheet selection, the base URL or document policy.
fn discussion_stylesheet_preloads(loaded LoadedPage) ?TokenizedNavigationPreloads {
	if retain_discussion_work || !is_hn_discussion(loaded.url)
		|| loaded.markup.len <= max_early_stylesheet_markup_bytes
		|| loaded.content_type.all_before(';').trim_space().to_lower() != 'text/html' {
		return none
	}
	mut work := platform.begin_thread_scratch('discussion stylesheet discovery')
	defer { work.finish() }
	markup, encoding := loaded_browser_navigation_input(loaded)
	end := discussion_head_end(markup) or { return none }
	discovery := collect_tokenized_navigation_preloads(markup[..end], loaded.url,
		encoding or { '' },
		stylesheets_only: true
	) or { return none }
	if discovery.urls.len == 0 { return none }
	// The prefix is not a cosmetic token survey. Leave document_url empty
	// so the normal live DOM filter lookup runs without a partial prefetch.
	work.leave()
	mut urls := []string{cap: discovery.urls.len}
	mut types := map[string]string{}
	for url in discovery.urls {
		address := url.clone()
		urls << address
		types[address] = 'stylesheet'
	}
	return TokenizedNavigationPreloads{ urls: urls, types: types }
}

fn discussion_head_end(markup string) ?int {
	marker := '</head><body>'
	end := (markup[..math.min(markup.len, 8192)].index(marker) or { return none }) + marker.len
	for i := end; i + 1 < markup.len; i++ {
		if markup[i] != `<` { continue }
		match markup[i + 1] {
			`L`, `l`, `M`, `m` { return none }
			`B`, `b` {
				if i + 2 < markup.len && markup[i + 2] in [`a`, `A`] { return none }
			}
			`S`, `s` {
				if i + 3 < markup.len && markup[i + 2] in [`t`, `T`] && markup[i + 3] in [
					`y`,
					`Y`,
				] {
					return none
				}
			}
			else {}
		}
	}
	return end
}
