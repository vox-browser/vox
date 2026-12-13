module main

import html
import dom
import mimesniff
import os
import platform

const disable_tokenized_navigation_preloads = os.getenv('VOX_DISABLE_TOKENIZED_NAVIGATION_PRELOADS') != ''
const retain_tokenized_preload_context_rejections = os.getenv('VOX_RETAIN_TOKENIZED_PRELOAD_CONTEXT_REJECTIONS') != ''
// Start tags that leave the tokenizer's data state or foreign content.
const tokenized_foreign_content_exits = ['script', 'style', 'title', 'textarea', 'xmp', 'noembed',
	'noframes', 'noscript', 'plaintext', 'iframe', 'template', 'foreignobject', 'desc',
	'annotation-xml', 'mi', 'mo', 'mn', 'ms', 'mtext', 'b', 'big', 'blockquote', 'body', 'br',
	'center', 'code', 'dd', 'div', 'dl', 'dt', 'em', 'embed', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6',
	'head', 'hr', 'i', 'img', 'li', 'listing', 'menu', 'meta', 'nobr', 'ol', 'p', 'pre', 'ruby',
	's', 'small', 'span', 'strong', 'strike', 'sub', 'sup', 'table', 'tt', 'u', 'ul', 'var', 'font']
const retain_navigation_data_attribute_values = os.getenv('VOX_RETAIN_NAVIGATION_DATA_ATTRIBUTE_VALUES') == '1'

struct TokenizedNavigationPreloads {
	urls []string
	types map[string]string
	classic_scripts []string
	// The serialized document URL and the sorted adblock cosmetic tokens
	// (`#id`, `.class`) of the elements the parser inserts before its first
	// parser-blocking script, as browser_adblock_tokens() surveys them then.
	document_url    string
	cosmetic_tokens []string
}

@[params]
struct NavigationPreloadOptions {
	stylesheets_only bool
	prefetch_classic_scripts bool
}

// Only the scripting-enabled path discards discovery without computed styles.
// Template, noscript, select and SVG/MathML contents are followed as the
// parser reads them; constructs whose tokenization depends on the tree
// builder, base URL changes, stylesheet set selection and document
// policy/encoding changes keep the full parser.
fn tokenized_navigation_preloads(loaded LoadedPage, options NavigationPreloadOptions) ?TokenizedNavigationPreloads {
	mut work := platform.begin_thread_scratch('tokenized navigation preloads')
	markup, document_encoding := loaded_browser_navigation_input(loaded)
	address := dom.dom_url_parse(loaded.url, dom.url_about_blank(), 'UTF-8') or {
		work.finish()
		return none
	}
	result := collect_tokenized_navigation_preloads(markup, address.serialize(), document_encoding or { '' }, options) or {
		work.finish()
		return none
	}
	work.leave()
	mut urls := []string{cap:result.urls.len}
	mut types := map[string]string{}
	mut classic_scripts := []string{cap:result.classic_scripts.len}
	mut cosmetic_tokens := []string{cap:result.cosmetic_tokens.len}
	for resource_address in result.urls { urls << resource_address.clone() }
	for resource_address, kind in result.types { types[resource_address.clone()] = kind.clone() }
	for resource_address in result.classic_scripts { classic_scripts << resource_address.clone() }
	for token in result.cosmetic_tokens { cosmetic_tokens << token.clone() }
	document_url := result.document_url.clone()
	work.finish()
	return TokenizedNavigationPreloads{urls:urls, types:types, classic_scripts:classic_scripts,
		document_url:document_url, cosmetic_tokens:cosmetic_tokens}
}

fn collect_tokenized_navigation_preloads(markup string, base_url string, document_encoding string, options NavigationPreloadOptions) ?TokenizedNavigationPreloads {
	mut tokenizer := if retain_navigation_data_attribute_values {
		html.HTMLTokenizer.new(markup)
	} else {
		html.HTMLTokenizer.new_for_navigation_resource_discovery(markup)
	}
	mut styles := []string{}
	mut scripts := []string{}
	mut script_type_urls := []string{}
	mut classic_scripts := []string{}
	mut images := []string{}
	mut stylesheet_set_title := ''
	mut cosmetic := map[string]bool{}
	mut class_values := map[string]bool{}
	mut cosmetic_open := true
	mut saw_html := false
	mut saw_head := false
	mut saw_body := false
	mut steps := 0
	mut template_depth := 0
	mut foreign_depth := 0
	mut in_select := false
	for {
		steps++
		if steps % 128 == 0 { platform.cooperative_work_checkpoint() }
		if tokenizer.skip_resource_discovery_text_run() { continue }
		token := tokenizer.next_token() or { break }
		if token.is_end_of_file() { break }
		if retain_tokenized_preload_context_rejections {
			if !token.is_start_tag() { continue }
			if token.tag_name in ['noscript', 'template', 'svg', 'math', 'select'] { return none }
		}
		if token.is_end_tag() {
			match token.tag_name {
				'template' { if template_depth > 0 && foreign_depth == 0 && !in_select { template_depth-- } }
				'svg', 'math' { if foreign_depth > 0 { foreign_depth-- } }
				'select' { in_select = false }
				// These end tags leave foreign content in the tree builder.
				'p', 'br' { if foreign_depth > 0 { return none } }
				else {}
			}
			continue
		}
		// A CDATA section is text only inside foreign content; this tokenizer
		// cannot tell, so its contents could be misread as markup.
		if token.is_comment() && token.comment().starts_with('[CDATA[') { return none }
		if !token.is_start_tag() { continue }
		name := token.tag_name
		if token.had_duplicate_attribute() || name in ['frameset','frame','iframe','object',
			'plaintext','image','feimage'] { return none }
		// Template contents are inert: tokenized like the document, but neither
		// fetched nor part of the light DOM the cosmetic survey inspects.
		inert := template_depth > 0
		if foreign_depth > 0 {
			// SVG/MathML children keep the tokenizer in its data state. Raw text
			// elements, HTML integration points and tags that break out of
			// foreign content change that; keep them on the full parser.
			if name in tokenized_foreign_content_exits { return none }
			if name in ['svg', 'math'] && !token.is_self_closing() { foreign_depth++ }
			if cosmetic_open && !inert { collect_tokenized_cosmetic_tokens(&token, mut cosmetic, mut class_values) }
			continue
		}
		if in_select {
			// Only these keep the select open without changing tokenization.
			if name !in ['option', 'optgroup', 'hr'] { return none }
			if cosmetic_open && !inert { collect_tokenized_cosmetic_tokens(&token, mut cosmetic, mut class_values) }
			continue
		}
		match name {
			'svg', 'math', 'select', 'template', 'noscript' {
				if cosmetic_open && !inert { collect_tokenized_cosmetic_tokens(&token, mut cosmetic, mut class_values) }
				if name == 'template' {
					template_depth++
				} else if name == 'select' {
					in_select = true
				} else if name == 'noscript' {
					// Discovery runs only with scripting enabled, where the parser
					// reads noscript contents as raw text in head and body.
					tokenizer.switch_to(.rawtext)
				} else if !token.is_self_closing() {
					foreign_depth++
				}
				continue
			}
			else {}
		}
		if inert {
			match name {
				'script' { tokenizer.switch_to(.script_data) }
				'style', 'xmp', 'noembed', 'noframes' { tokenizer.switch_to(.rawtext) }
				'title', 'textarea' { tokenizer.switch_to(.rcdata) }
				else {}
			}
			continue
		}
		// A base that repeats the response URL resolves exactly as the fallback
		// base, even when document policy rejects the element.
		if name == 'base' && (token.attribute('href') or { '' }) != base_url { return none }
		if cosmetic_open {
			collect_tokenized_cosmetic_tokens(&token, mut cosmetic, mut class_values)
			// The install survey runs while the parser waits at this element.
			if name == 'script' && token.has_attribute('src') && !token.has_attribute('async')
				&& !token.has_attribute('defer') && plain_classic_script_type(token.attribute('type') or { '' }) {
				cosmetic_open = false
			}
		}
		if name == 'html' { saw_html = true }
		if name == 'head' {
			if !saw_html || saw_body { return none }
			saw_head = true
		}
		if name == 'body' {
			if !saw_html || !saw_head { return none }
			saw_body = true
		}
		if name == 'meta' {
			// Pragmas without a processing state (origin-trial, for example) have
			// no effect on the document; the recognized ones keep the checks.
			pragma := token.attribute('http-equiv') or { '' }
			if token.has_attribute('http-equiv') && dom.meta_http_equiv_state(pragma) != none {
				if pragma.to_lower() != 'content-type' || document_encoding.to_lower() != 'utf-8'
					|| token.has_attribute('charset') { return none }
				mime := mimesniff.MimeType.parse(token.attribute('content') or { '' }) or { return none }
				charset := mime.parameters()['charset'] or { return none }
				if mime.essence() != 'text/html' || charset.to_lower() != 'utf-8' { return none }
			}
		}
		if name == 'style' && (token.attribute('title') or { '' }) != '' { return none }
		if name == 'link' {
			relations := (token.attribute('rel') or { '' }).to_lower().fields()
			stylesheet := 'stylesheet' in relations
			preload := 'preload' in relations && (token.attribute('as') or { '' }).to_lower() == 'style'
			if stylesheet {
				if token.has_attribute('disabled') || 'alternate' in relations
					|| !html.is_supported_style_sheet_type_attribute(token.attribute('type')) {
					return none
				}
				title := token.attribute('title') or { '' }
				if title != '' && token.has_attribute('href') {
					// The same set is selected regardless of which named link comes
					// first. Untitled sheets are persistent and also apply.
					if stylesheet_set_title != '' && title != stylesheet_set_title { return none }
					stylesheet_set_title = title
				}
			}
			valid_preload := preload && (token.attribute('type') or { '' }).split(';')[0].trim_space().to_lower() in ['', 'text/css']
			if (stylesheet || valid_preload) && token.has_attribute('href') {
				styles << resolve_document_reference(token.attribute('href') or { '' }, base_url)
			}
		} else if name == 'script' && (!options.stylesheets_only || options.prefetch_classic_scripts) {
			source := token.attribute('src') or { '' }
			if !options.stylesheets_only && token.has_attribute('src') {
				resource := resolve_document_reference(source, base_url)
				type_ := (token.attribute('type') or { '' }).trim_space().to_lower()
				script_type_urls << resource
				if type_ in ['', 'text/javascript', 'application/javascript', 'module'] { scripts << resource }
			}
			if options.prefetch_classic_scripts && classic_scripts.len < max_initial_classic_script_preloads
				&& source != '' && plain_classic_script_type(token.attribute('type') or { '' })
				&& token.tag_attributes().all(simple_classic_script_attribute(it.local_name)) {
				resource := resolve_document_reference(source, base_url)
				if resource !in classic_scripts && classic_script_preload_url(resource, base_url) {
					classic_scripts << resource
				}
			}
		} else if !options.stylesheets_only && name == 'img' && !base_url.starts_with('file://') && token.has_attribute('src') {
			images << resolve_document_reference(token.attribute('src') or { '' }, base_url)
		}
		match name {
			'script' { tokenizer.switch_to(.script_data) }
			'style', 'xmp', 'noembed', 'noframes' { tokenizer.switch_to(.rawtext) }
			'title', 'textarea' { tokenizer.switch_to(.rcdata) }
			else {}
		}
	}
	if !saw_html || !saw_head || !saw_body { return none }
	mut urls := []string{}
	mut seen := map[string]bool{}
	mut types := map[string]string{}
	// Match the full discovery classifier even when a URL also occurs in a
	// non-JavaScript script element and is selected by an image elsewhere.
	for address in styles { types[address] = 'stylesheet' }
	for address in script_type_urls {
		if address !in types { types[address] = 'script' }
	}
	// Preserve discovery order independently of the commit barrier. The live
	// parser requests scripts; only stylesheets participate in that barrier.
	for group_index, group in [styles, scripts, images] {
		for address in group {
			if group_index == 2 && urls.len >= max_preloaded_resources {
				return TokenizedNavigationPreloads{urls:urls, types:types, classic_scripts:classic_scripts,
					document_url:base_url, cosmetic_tokens:sorted_cosmetic_tokens(cosmetic)}
			}
			if !address.starts_with('http://') && !address.starts_with('https://') { continue }
			if address in seen { continue }
			seen[address] = true
			urls << address
		}
	}
	return TokenizedNavigationPreloads{urls:urls, types:types, classic_scripts:classic_scripts,
		document_url:base_url, cosmetic_tokens:sorted_cosmetic_tokens(cosmetic)}
}

// The same tokens as collect_browser_adblock_tokens() for this element.
fn collect_tokenized_cosmetic_tokens(token &html.HTMLToken, mut tokens map[string]bool, mut class_values map[string]bool) {
	id := token.attribute('id') or { '' }
	if id != '' { tokens['#${id}'] = true }
	classes := token.attribute('class') or { '' }
	if classes != '' && classes !in class_values {
		class_values[classes] = true
		for name in classes.fields() { tokens['.${name}'] = true }
	}
}

fn sorted_cosmetic_tokens(tokens map[string]bool) []string {
	mut result := tokens.keys()
	result.sort()
	return result
}

fn (mut app BrowserApp) start_tokenized_page_preload(loaded LoadedPage, add_history bool,
	discovery TokenizedNavigationPreloads) {
	if discovery.urls.len == 0 {
		app.commit_preloaded_page(loaded, add_history)
		return
	}
	mut pending := PendingPagePreload{
		loaded:loaded, add_history:add_history, generation:app.navigation_generation,
		results:chan PreloadedResource{cap:discovery.urls.len}
	}
	initial_urls := discovery.urls.filter((discovery.types[it] or { 'image' }) == 'stylesheet')
	queue_navigation_preloads(mut pending, initial_urls, discovery.types, app.resource_cache)
	if pending.remaining > 0 { prefetch_navigation_document_filters(discovery) }
	app.pending_page_preload = pending
	if pending.remaining == 0 { request_browser_frame() }
}
