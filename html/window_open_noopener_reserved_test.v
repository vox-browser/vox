module html

import dom

fn test_noopener_returns_the_existing_window_for_reserved_targets() {
	mut document := dom.Document.create(dom.URL{value: 'https://example.test/'})
	document.set_origin(document.url.origin())
	mut window := WindowModel.create_top_level(document, none, 'top')!
	for target in ['_self', '_SELF', '_parent', '_PARENT', '_top', '_TOP'] {
		result := window.window_open_steps('', target, 'noopener')!
		assert result.window_proxy != none
		proxy := result.window_proxy or { panic('existing target returned null') }
		expected := window.browsing_context().window_proxy() or { panic('missing proxy') }
		assert voidptr(proxy) == voidptr(expected)
	}
}
