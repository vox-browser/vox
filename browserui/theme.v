module browserui

import browsertabs

// Browser chrome colors in one place. The light values are the original
// literals; dark keeps every role with inverted surfaces and softened accents.
// The settings profile selects the theme, and set_chrome_dark() publishes it to
// every surface that draws chrome.
pub struct ChromeColors {
pub:
	surface           u32 // toolbar, menus, dialogs
	surface_alt       u32 // status bar
	strip_bg          u32 // tab strip
	windows_strip_bg  u32 // Windows-style tab strip
	field             u32 // address field
	text              u32
	text_muted        u32
	text_strong       u32
	glyph             u32
	border            u32
	border_soft       u32
	hover             u32 // active menu row / suggestion
	error             u32
	button            u32
	card              u32 // settings cards
	divider           u32
	panel             u32 // floating settings panel (legacy overlay)
	text_secondary    u32
	progress          u32
	progress_track    u32
	tab_selected      u32
	tab_inactive      u32
	tab_selected_text u32
	tab_inactive_text u32
	tab_edge          u32
	tab_inactive_edge u32
	tab_glyph         u32
	tab_close_bg      u32
	tab_new_bg        u32
}

pub fn chrome_colors(dark bool) ChromeColors {
	if dark {
		return ChromeColors{
			surface:           0x2b2b2d
			surface_alt:       0x232325
			strip_bg:          0x212123
			windows_strip_bg:  0x212123
			field:             0x1e1e20
			text:              0xe6e6e8
			text_muted:        0xa4a4aa
			text_strong:       0xf4f4f6
			glyph:             0xb4b4ba
			border:            0x4a4a4e
			border_soft:       0x3d3d41
			hover:             0x2e4a6b
			error:             0xff8a80
			button:            0x3a3a3e
			card:              0x2f2f32
			divider:           0x3d3d41
			panel:             0x232325
			text_secondary:    0xa4a4aa
			progress:          0x6ea8fe
			progress_track:    0x3a3a3e
			tab_selected:      0x2b2b2d
			tab_inactive:      0x262628
			tab_selected_text: 0xf0f0f2
			tab_inactive_text: 0xa4a4aa
			tab_edge:          0x3a3a3e
			tab_inactive_edge: 0x333337
			tab_glyph:         0x9a9aa0
			tab_close_bg:      0x3a3a40
			tab_new_bg:        0x34343a
		}
	}
	return ChromeColors{
		surface:           0xf7f7f7
		surface_alt:       0xececec
		strip_bg:          0xd8d8d8
		windows_strip_bg:  0xe8edf4
		field:             0xffffff
		text:              0x222222
		text_muted:        0x555555
		text_strong:       0x1f1f1f
		glyph:             0x7d7d7d
		border:            0xadadad
		border_soft:       0xc4c4c4
		hover:             0xdbeafe
		error:             0xb42318
		button:            0xe4e4e4
		card:              0xf5f6f8
		divider:           0xe1e3e7
		panel:             0xffffff
		text_secondary:    0x525a66
		progress:          0x2563ab
		progress_track:    0xcbd5e1
		tab_selected:      0xf7f7f7
		tab_inactive:      0xe4e4e4
		tab_selected_text: 0x1f1f1f
		tab_inactive_text: 0x555555
		tab_edge:          0xadadad
		tab_inactive_edge: 0xbababa
		tab_glyph:         0x666666
		tab_close_bg:      0xd5d9df
		tab_new_bg:        0xd5dbe3
	}
}

// The dark tab fills keep each colored tab's identity while staying readable
// under light text.
fn tab_fill_dark(color browsertabs.TabColor, selected bool) u32 {
	if selected {
		return match color {
			.none { u32(0x2b2b2d) }
			.red { u32(0x5a2a2a) }
			.orange { u32(0x5a3a1e) }
			.yellow { u32(0x574a1c) }
			.green { u32(0x23402a) }
			.blue { u32(0x223a5c) }
			.purple { u32(0x3a2a52) }
			.pink { u32(0x522a3d) }
		}
	}
	return match color {
		.none { u32(0x262628) }
		.red { u32(0x452020) }
		.orange { u32(0x453020) }
		.yellow { u32(0x423a18) }
		.green { u32(0x1e3322) }
		.blue { u32(0x1d2f49) }
		.purple { u32(0x2f2342) }
		.pink { u32(0x422231) }
	}
}

__global chrome_dark_mode bool

// set_chrome_dark selects the palette every chrome surface reads. Profile
// loading and the appearance setting are its only writers.
pub fn set_chrome_dark(dark bool) {
	chrome_dark_mode = dark
}

pub fn chrome_dark() bool {
	return chrome_dark_mode
}

pub fn chrome_theme() ChromeColors {
	return chrome_colors(chrome_dark_mode)
}
