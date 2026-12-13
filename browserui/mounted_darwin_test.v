module browserui

$if vox_ui2 ? {
	import macos
	import ui
	#include "@DIR/../native/include/native_browser_tabs_test_darwin.h"
	fn C.native_test_address_window() voidptr
	fn C.native_test_address_parent(window voidptr) voidptr
	fn C.native_test_address_close(window voidptr)
	fn C.native_test_tabs_drag(control voidptr, x f64, y f64)
	fn C.native_test_address_selection(field voidptr) u64
	fn C.native_test_tabs_accessibility(control voidptr) int
	fn C.native_test_tabs_middle(control voidptr)
	fn C.native_test_tabs_click(control voidptr)
	fn C.native_test_address_shortcut(field voidptr, owner voidptr, callback fn (voidptr, int), key u16, shift int) int
}

$if vox_ui2 ? {
	fn record_minimize(_self voidptr, _cmd voidptr, _sender voidptr) {
		record_mounted_ui_event('miniaturize:')
	}

	fn record_fullscreen(_self voidptr, _cmd voidptr, _sender voidptr) {
		record_mounted_ui_event('toggleFullScreen:')
	}
}

fn test_embedded_actions_target_the_mounted_borderless_host() {
	$if vox_ui2 ? {
		pool := macos.autorelease_pool_new()
		defer { macos.release(pool) }
		macos.msg_id(macos.get_class('NSApplication'), 'sharedApplication')
		cls := macos.allocate_class_pair(macos.get_class('NSWindow'), 'VoxEmbeddedCaptionTest')
		macos.add_method(cls, 'miniaturize:', voidptr(record_minimize), 'v@:@')
		macos.add_method(cls, 'toggleFullScreen:', voidptr(record_fullscreen), 'v@:@')
		macos.register_class_pair(cls)
		// Miniaturizable and resizable, without a title bar or standard buttons.
		window := macos.msg_id_rect_u64_u64_bool(macos.msg_id(cls, 'alloc'),
			'initWithContentRect:styleMask:backing:defer:', macos.rect(0, 0, 800, 600), 4 | 8, 2, false)
		macos.msg_void_bool(window, 'setReleasedWhenClosed:', false)
		defer {
			ui.unmount_embedded_browser()
			macos.msg_void(window, 'close')
			macos.release(window)
		}
		mut log := unsafe { mounted_ui_events }
		log.events.clear()
		ui.mount_embedded_browser(macos.msg_id(window, 'contentView'), [], record_mounted_ui_event)!
		ui.embedded_host_action('minimize')
		ui.embedded_host_action('fullscreen')
		assert log.events == ['miniaturize:', 'toggleFullScreen:']
	}
}

struct MountedUIEvents {
mut:
	events []string
}

const mounted_ui_events = &MountedUIEvents{}

fn record_mounted_ui_event(event string) {
	mut state := unsafe { mounted_ui_events }
	state.events << event
}

fn test_mounted_tabs_deliver_normalized_pointer_actions_and_typed_shortcuts() {
	$if vox_ui2 ? {
		window := C.native_test_address_window()
		defer {
			ui.unmount_embedded_browser()
			C.native_test_address_close(window)
		}
		mut log := unsafe { mounted_ui_events }
		log.events.clear()
		elements := [
			tab_strip(800, [Tab{ index: 0, title: 'Saved', x: 62, width: 184 }], 258),
			ui.text_input(
				multiline: false
				id:        'address'
				text:      'https://example.com'
				frame:     ui.rect(98, 34, 600, 20)
			)!,
		]
		ui.mount_embedded_browser(C.native_test_address_parent(window), elements, record_mounted_ui_event)!
		for action in ['window-close', 'window-minimize', 'window-fullscreen'] {
			control := ui.embedded_browser_control(action)
			assert control != unsafe { nil }
			C.native_test_tabs_click(control)
			assert log.events.last() == action
		}
		log.events.clear()
		assert C.native_test_tabs_accessibility(ui.embedded_browser_control('tab-0')) == 1
		C.native_test_tabs_drag(ui.embedded_browser_control('tab-0'), 200, 0)
		assert log.events.len == 3
		assert log.events[0].starts_with('pointer:down:tabdrag-0:97.0:15.0'), log.events.str()
		assert log.events[1].starts_with('pointer:drag:tabdrag-0:297.0:15.0')
		assert log.events[2].starts_with('pointer:up:tabdrag-0:297.0:15.0')
		C.native_test_tabs_click(ui.embedded_browser_control('tab-close:0'))
		assert log.events.last() == 'tab-close:0'
		C.native_test_tabs_middle(ui.embedded_browser_control('tab-0'))
		assert log.events.last().starts_with('pointer:middle:tabdrag-0:97.0:15.0'), log.events.str()
		ui.install_embedded_keys(fn (event ui.KeyEvent) {
			action := shortcut(event, false, true)
			if action != '' {
				record_mounted_ui_event(action)
				ui.consume_key()
			}
		})
		assert C.native_test_address_shortcut(ui.embedded_browser_control('address'), unsafe { nil }, fn (_ voidptr, _ int) {}, 2, 0) != 0
		assert log.events.last() == 'bookmark-add'
		ui.select_embedded_textbox('address')
		assert C.native_test_address_shortcut(ui.embedded_browser_control('address'), unsafe { nil }, fn (_ voidptr, _ int) {}, 0, 0) != 0
		assert C.native_test_address_selection(ui.embedded_browser_control('address')) == u64('https://example.com'.len)
		ui.update_embedded_browser([tab_strip(800, [Tab{ index: 3, title: 'Other', x: 62, width: 80 }], 154)])
		assert ui.embedded_browser_control('tab-0') == unsafe { nil }
		assert ui.embedded_browser_control('tab-3') != unsafe { nil }
        popup := Popup{token: 77, x: 100, y: 100, rows: [MenuRow{id: 'off', text: 'Disabled', enabled: false}, MenuRow{id: 'choice', text: 'Choose'}]}
        ui.update_embedded_browser(popup.elements(800,600))
        before_disabled := log.events.len
        C.native_test_tabs_click(ui.embedded_browser_control('menu-row-0'))
        assert log.events.len == before_disabled
        C.native_test_tabs_click(ui.embedded_browser_control('menu-row-1'))
        assert log.events.last() == 'browser-menu:77:choice'
        C.native_test_tabs_click(ui.embedded_browser_control('browser-menu-dismiss'))
        assert log.events.last() == 'browser-menu:77:dismiss'
		ui.update_embedded_browser([ui.button('former-id', 'Former', ui.rect(0, 0, 50, 24), ui.BoxStyle{}, ui.TextStyle{})])
		ui.update_embedded_browser([ui.button('current-id', 'Current', ui.rect(0, 0, 50, 24), ui.BoxStyle{}, ui.TextStyle{})])
		assert ui.embedded_browser_control('former-id') == unsafe { nil }
		assert ui.embedded_browser_control('current-id') != unsafe { nil }
		ui.update_embedded_browser([]ui.Element{})
		assert ui.embedded_browser_control('tab-0') == unsafe { nil }
	}
}
