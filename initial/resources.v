module main

import css
import processmetrics

fn (mut app BrowserApp) preload_initial_document_resources(base_url string) map[string]PreloadedResource {
	load_instruction_stage := processmetrics.begin_instruction_stage('initial_resource_preload')
	defer { load_instruction_stage.finish() }
	app.prepare_initial_resource_viewport()
	mut cached := app.resource_cache.clone()
	for resource_url, resource in app.navigation_preloaded_resources {
		cached[resource_url] = resource
	}
	// A synchronous parser may already have completed non-cacheable sprites.
	// Share those responses with this installation's resource barrier.
	if scripts := app.script_request_loader {
		if host := scripts.parser_host {
			for address, resource in host.svg_resources { cached[address] = resource }
		}
	}
	// Script-enabled documents retain the existing capacity hint; HTML/CSS-only
	// documents let their managed heap grow with actual live state.
	_ = prepare_document_render_heap(app.document)
	urls := document_preload_resource_urls(app.document, base_url)
	if app.can_load_images_asynchronously() || app.document.as_node().is_scripting_enabled() || is_browser_new_tab_url(app.document.url_string()) {
		types := preload_types_for_candidates(app.document, base_url, urls.len + cached.len)
		svg_images := if urls.len == 0 && !retain_empty_preload_scans {
			map[string]bool{}
		} else {
			document_initial_svg_preload_urls(app.document, base_url)
		}
		// Images do not block the first document frame, including when scripting
		// is disabled. Their native request models consume cached bytes or
		// complete on the owning thread. Tree-only and standalone callers retain
		// their preload path without a Page to own asynchronous requests.
		// Script elements own their requests through the live parser. Waiting
		// for them here would turn async/deferred sources back into a page barrier.
		blocking := urls.filter((types[it] or { 'image' }) == 'stylesheet' || it in svg_images)
		mut loaded := if retain_empty_preload_scans {
			preload_document_resource_urls(app.document, base_url, blocking, cached)
		} else {
			preload_classified_resource_urls(app.document, blocking, cached, types)
		}
		for resource_url, resource in cached {
			if (types[resource_url] or { 'image' }) == 'image' { loaded[resource_url] = resource }
		}
		app.js_messages << install_parser_external_styles(app.document, base_url, loaded)
		return loaded
	}
	types := preload_types_for_candidates(app.document, base_url, urls.len)
	mut style_urls := []string{}
	mut image_urls := []string{}
	for resource_url in urls {
		if (types[resource_url] or { 'image' }) == 'image' {
			image_urls << resource_url
		} else {
			style_urls << resource_url
		}
	}
	mut loaded := preload_classified_resource_urls(app.document, style_urls, cached, types)
	app.js_messages << install_external_styles(app.document, base_url, loaded)
	// Media queries and author overrides must participate in the same cascade
	// used by layout before deciding whether an image has a display box.
	css.sync_document_style_elements(app.document)
	foreground, background := partition_nonrendered_image_preloads(app.document, base_url, image_urls)
	mut jobs := []ResourceFetchJob{}
	for resource_url in background {
		if resource := app.navigation_preloaded_resources[resource_url] {
			loaded[resource_url] = resource
			continue
		}
		app.enqueue_background_resource(resource_url, mut jobs)
		if resource_url in app.background_resource_pending {
			app.nonrendered_image_preloads[resource_url] = true
		}
	}
	app.start_background_resource_batch(jobs)
	for resource_url, resource in preload_document_resource_urls(app.document, base_url, foreground, cached) {
		loaded[resource_url] = resource
	}
	return loaded
}
