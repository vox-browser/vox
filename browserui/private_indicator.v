module browserui

import ui

// private_indicator marks a private-browsing window in the browser chrome.
// The window's tabs otherwise look ordinary, so the marker stays visible next
// to the address field with the meaning available to pointer and screen-reader
// users through its tooltip and accessibility label.
pub fn private_indicator(frame ui.Rect) ui.Element {
	label := tr('window.private')
	return ui.Element{
		...ui.view('private-indicator', frame, ui.BoxStyle{ bg: 0x7c3aed, radius: frame.height / 2 }, [
			ui.label('private-indicator-label', 'P', ui.rect(0, 0, frame.width, frame.height),
				ui.TextStyle{
					size:  11
					color: 0xffffff
					bold:  true
					align: .center
				}),
		])
		tooltip:             label
		accessibility_label: label
	}
}
