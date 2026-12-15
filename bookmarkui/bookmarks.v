module bookmarkui

import math
import ui

// This declaration is shared by the native and custom-rendered UI2 backends.
pub struct Item {
pub:
	title string
	url   string
	icon  string
}

pub struct State {
pub:
	width    f64
	height   f64
	top      f64
	visible  bool
	overflow bool
	dark     bool
	error    string
	items    []Item
}

// Bar surface, outline, control fill and hint text for the selected theme.
fn bookmark_colors(dark bool) (u32, u32, u32, u32) {
	if dark {
		return 0x2b2b2d, 0x3a3a3e, 0x3a3a40, 0xa4a4aa
	}
	return 0xf7f7f7, 0xd6d6d6, 0xe6e6e6, 0x555555
}

pub fn item_width(title string) f64 {
	return math.min(180.0, math.max(66.0, f64(title.runes().len) * 7 + 40))
}

pub fn visible_count(state State) int {
	mut x := 8.0
	for index, item in state.items {
		width := item_width(item.title)
		if x + width > state.width - 34 { return index }
		x += width + 4
	}
	return state.items.len
}

fn bookmark_button(index int, item Item, frame ui.Rect, dark bool) ui.Element {
	_, _, control, _ := bookmark_colors(dark)
	return ui.Element{
		...ui.button_with_image('bookmark-open:${index}', if item.icon == '' {
			// U+25CB is in the system font; U+25CE needed CoreText's fallback cascade.
			'○ ${item.title}'
		} else {
			item.title
		}, item.icon, frame,
			ui.BoxStyle{ bg: control, radius: 8, transparent: true }, ui.TextStyle{ size: 12, align: .left })
		native_style:        true
		button_image_size:   16
		key:                 'bookmark-${index}'
		tooltip:             '${item.title}\n${item.url}'
		accessibility_label: item.title
		menu:                [ui.MenuEntry{ id: 'bookmark-remove:${index}', title: 'Remove bookmark' }]
	}
}

pub fn elements(state State) []ui.Element {
	if !state.visible { return []ui.Element{} }
	bar_bg, bar_edge, control, hint := bookmark_colors(state.dark)
	mut children := []ui.Element{}
	count := visible_count(state)
	if state.error != '' || state.items.len == 0 {
		shortcut := $if macos { '⌘D' } $else { 'Ctrl+D' }
		children << ui.label('bookmarks-hint', if state.error != '' {
			state.error
		} else {
			'Save your favorite pages here with ${shortcut}'
		}, ui.rect(12, 5, math.max(0.0, state.width - 24), 18), ui.TextStyle{ size: 12, color: hint })
	} else {
		mut x := 8.0
		for index in 0 .. count {
			width := item_width(state.items[index].title)
			children << bookmark_button(index, state.items[index], ui.rect(x, 2, width, 23), state.dark)
			x += width + 4
		}
		if count < state.items.len {
			children << ui.Element{
				...ui.button('bookmarks-more', '»', ui.rect(math.max(0.0, state.width - 30), 2, 24, 23),
					ui.BoxStyle{ bg: control, radius: 8, transparent: true }, ui.TextStyle{ size: 15 })
				native_style:        true
				tooltip:             'More bookmarks'
				accessibility_label: 'More bookmarks'
			}
		}
	}
	mut result := [ui.Element{
		...ui.view('bookmarks-bar', ui.rect(0, state.top, math.max(0.0, state.width), 28),
			ui.BoxStyle{ bg: bar_bg, border_color: bar_edge, border_bottom: 1 }, children)
		accessibility_label: 'Bookmarks bar'
	}]
	if !state.overflow || count == state.items.len || state.error != '' { return result }
	// Use ordinary UI2 controls for the overflow too. Removal stays available
	// without relying on platform context-menu support.
	top := state.top + 28
	height := math.max(0.0, state.height - top - 24)
	width := math.min(320.0, math.max(0.0, state.width - 8))
	mut rows := []ui.Element{}
	for index in count .. state.items.len {
		y := f64(index - count) * 28
		rows << bookmark_button(index, state.items[index], ui.rect(4, y + 2, math.max(0.0, width - 36), 24), state.dark)
		rows << ui.Element{
			...ui.button('bookmark-remove:${index}', '×', ui.rect(math.max(0.0, width - 30), y + 2, 24, 24),
				ui.BoxStyle{ bg: control, radius: 8, transparent: true }, ui.TextStyle{ size: 15 })
			native_style:        true
			tooltip:             'Remove bookmark'
			accessibility_label: 'Remove ${state.items[index].title}'
		}
	}
	result << ui.view('bookmarks-overlay', ui.rect(0, top, state.width, height), ui.BoxStyle{ transparent: true }, [
		ui.button('bookmarks-dismiss', '', ui.rect(0, 0, state.width, height), ui.BoxStyle{ transparent: true }, ui.TextStyle{}),
		ui.scroll('bookmarks-overflow', ui.rect(state.width - width - 4, 0, width,
			math.min(height, f64(state.items.len - count) * 28 + 4)), bar_bg, rows),
	])
	return result
}
