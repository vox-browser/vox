module browserui

import ui

pub fn address_field(frame ui.Rect, address string) ui.Element {
	// Native rounded clipping contains AppKit's focus ring. Keep the custom
	// renderer's outline square so its trailing edge stays inside the field.
	radius := $if macos && !ui_custom_rendering ? { 4.0 } $else { 0.0 }
	theme := chrome_theme()
	return ui.text_input(
		id:           'address'
		action_id:    'address-change'
		submit_id:    'address-submit'
		text:         address
		hint_text:    tr('address.hint')
		multiline:    false
		autocorrect:  false
		frame:        frame
		padding_left: 4
		// Explicit edges replace AppKit's bezel. Matching the fill also covers
		// the custom renderer's two-pixel focus outline.
		box:          ui.BoxStyle{
			bg:            theme.field
			radius:        radius
			border_color:  theme.field
			border_left:   2
			border_top:    2
			border_right:  2
			border_bottom: 2
		}
		text_style:   ui.TextStyle{ size: 12, color: theme.text }
	) or { panic(err) }
}
