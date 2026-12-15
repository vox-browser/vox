module main

import browserui
import math

// Geometry for the browser chrome at one window width. A classic-width
// window keeps the original desktop constants exactly; a compact window
// enlarges the touch targets and lets the address field take the space the
// hidden labels free.
struct BrowserChromeLayout {
	compact           bool
	tab_height        f64
	button_left       f64
	button_size       f64
	button_top        f64
	address_left      f64
	address_top       f64
	address_height    f64
	address_width     f64
	history_x         f64
	bar_height        f64
	show_address_info bool
}

fn browser_chrome_layout(width int) BrowserChromeLayout {
	width_f := f64(width)
	// Zero means no window has been laid out yet (tests, headless startup);
	// keep the classic geometry there rather than reading it as a 0px window.
	compact := width > 0 && browserui.is_compact_width(width_f)
	tab_height := if compact { browserui.compact_tab_strip_height } else { tab_strip_height }
	if !compact {
		return BrowserChromeLayout{
			tab_height:        tab_height
			button_left:       5
			button_size:       22
			button_top:        tab_height + 4
			address_left:      address_field_left
			address_top:       tab_height + address_field_top
			address_height:    address_field_height
			address_width:     if width_f > 162 { width_f - 138 } else { 24 }
			history_x:         width_f - 32
			bar_height:        toolbar_height
			show_address_info: true
		}
	}
	// Three 34px buttons from x=2 end exactly where the address field starts.
	size := 34.0
	left := 2.0 + 3 * size
	return BrowserChromeLayout{
		compact:        true
		tab_height:     tab_height
		button_left:    2
		button_size:    size
		button_top:     tab_height + 3
		address_left:   left
		address_top:    tab_height + 6
		address_height: 28
		address_width:  math.max(24, width_f - left - 42)
		history_x:      width_f - size - 4
		bar_height:     40
	}
}

// The bookmark bar keeps its user setting but steps aside while the window is
// too narrow to show a useful row of bookmarks; it returns when it widens.
fn bookmark_bar_shown(visible bool, width int) bool {
	return visible && !browserui.is_compact_width(f64(width))
}
