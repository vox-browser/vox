module browserui

import browsertabs
import math

fn channel(value u32) f64 {
	c := f64(value) / 255.0
	return if c <= 0.03928 { c / 12.92 } else { math.pow((c + 0.055) / 1.055, 2.4) }
}

// WCAG relative luminance of a 0xRRGGBB color.
fn luminance(color u32) f64 {
	return 0.2126 * channel((color >> 16) & 0xff) + 0.7152 * channel((color >> 8) & 0xff) +
		0.0722 * channel(color & 0xff)
}

fn contrast(a u32, b u32) f64 {
	la, lb := luminance(a), luminance(b)
	high, low := if la > lb { la, lb } else { lb, la }
	return (high + 0.05) / (low + 0.05)
}

fn test_light_theme_keeps_the_original_chrome_colors() {
	colors := chrome_colors(false)
	assert colors.surface == 0xf7f7f7
	assert colors.surface_alt == 0xececec
	assert colors.strip_bg == 0xd8d8d8
	assert colors.tab_selected_text == 0x1f1f1f
	assert colors.text_muted == 0x555555
}

fn test_dark_theme_inverts_surfaces_and_keeps_text_readable() {
	light := chrome_colors(false)
	dark := chrome_colors(true)
	assert luminance(dark.surface) < luminance(light.surface)
	assert luminance(dark.text) > luminance(light.text)
	assert luminance(dark.strip_bg) < luminance(light.strip_bg)
	// WCAG AA for body text on every surface that carries text.
	assert contrast(dark.text, dark.surface) >= 4.5
	assert contrast(dark.text_muted, dark.surface_alt) >= 4.5
	assert contrast(dark.tab_inactive_text, dark.tab_inactive) >= 4.5
	assert contrast(dark.tab_selected_text, dark.tab_selected) >= 4.5
	assert contrast(light.text, light.surface) >= 4.5
	assert contrast(light.text_muted, light.surface_alt) >= 4.5
}

fn test_colored_tabs_stay_readable_in_dark_mode() {
	dark := chrome_colors(true)
	for color in [browsertabs.TabColor.none, .red, .orange, .yellow, .green, .blue, .purple, .pink] {
		assert contrast(tab_fill(color, true), dark.tab_selected_text) >= 4.5
		assert contrast(tab_fill(color, false), dark.tab_inactive_text) >= 4.5
	}
}

fn test_setting_the_theme_reaches_tab_fills_and_restores() {
	defer { set_chrome_dark(false) }
	set_chrome_dark(false)
	light := tab_fill(.none, true)
	set_chrome_dark(true)
	assert chrome_dark()
	assert chrome_theme().surface == chrome_colors(true).surface
	assert tab_fill(.none, true) != light
	assert tab_fill(.blue, true) != tab_fill(.blue, false)
	set_chrome_dark(false)
	assert !chrome_dark()
	assert tab_fill(.none, true) == light
}
