module browserui

import math
import ui

// TabSwitcherEntry is one open tab as the switcher lists it. index is the
// tab's position in the strip, which the select action routes back to.
pub struct TabSwitcherEntry {
pub:
	index    int
	title    string
	url      string
	pinned   bool
	selected bool
}

// TabSwitcher filters the open tabs by typed text and selects one on Enter.
// It is a chrome overlay like FindBar, owned by one browser process, while
// entries may describe tabs owned by other processes.
pub struct TabSwitcher {
pub:
	token   u64
	entries []TabSwitcherEntry
pub mut:
	query   string
	matches []int
	active  int
}

pub fn new_tab_switcher(token u64, entries []TabSwitcherEntry) TabSwitcher {
	mut switcher := TabSwitcher{ token: token, entries: entries }
	switcher.apply_query()
	// Start on the tab the user is viewing so Enter is a no-op until they move.
	for position, index in switcher.matches {
		if switcher.entries[index].selected {
			switcher.active = position
			break
		}
	}
	return switcher
}

pub fn (switcher TabSwitcher) input_id() string {
	return 'tab-switcher-input-${switcher.token}'
}

pub fn (switcher TabSwitcher) action(name string) string {
	return 'tab-switcher:${switcher.token}:${name}'
}

// apply_query keeps the entries whose title or address contains the query,
// ignoring case, and clamps the active row into the new list.
pub fn (mut switcher TabSwitcher) apply_query() {
	query := switcher.query.to_lower()
	mut matches := []int{cap: switcher.entries.len}
	for index, entry in switcher.entries {
		if query == '' || entry.title.to_lower().contains(query) || entry.url.to_lower().contains(query) {
			matches << index
		}
	}
	switcher.matches = matches
	if switcher.active >= switcher.matches.len { switcher.active = switcher.matches.len - 1 }
	if switcher.active < 0 { switcher.active = 0 }
}

// key_action moves the active row and returns the action for Enter or Escape.
pub fn (mut switcher TabSwitcher) key_action(key string) string {
	if key == 'escape' { return switcher.action('close') }
	if key in ['up', 'down', 'home', 'end'] {
		if switcher.matches.len == 0 { return '' }
		step := if key in ['up', 'end'] { -1 } else { 1 }
		mut position := if key == 'home' {
			-1
		} else if key == 'end' {
			switcher.matches.len
		} else {
			switcher.active
		}
		position = (position + step + switcher.matches.len) % switcher.matches.len
		switcher.active = position
		return ''
	}
	if key == 'enter' {
		if switcher.matches.len == 0 { return '' }
		entry := switcher.entries[switcher.matches[switcher.active]]
		return switcher.action('select-${entry.index}')
	}
	return ''
}

pub fn (switcher TabSwitcher) elements(width f64, height f64) []ui.Element {
	panel_width := math.min(560.0, math.max(200.0, width - 48))
	rows := math.min(switcher.matches.len, 8)
	panel_height := 44.0 + f64(rows) * 30.0 + if switcher.matches.len == 0 { 30.0 } else { 0.0 }
	x := math.max(0.0, (width - panel_width) / 2)
	y := math.max(8.0, (height - panel_height) / 3)
	mut children := []ui.Element{cap: rows + 2}
	children << ui.Element{
		...ui.text_input(id: switcher.input_id(), action_id: switcher.action('change'), submit_id: switcher.action('select'),
			text: switcher.query, hint_text: tr('tab.switcher.hint'), multiline: false, autocorrect: false,
			frame: ui.rect(8, 6, panel_width - 16, 28), text_style: ui.TextStyle{ size: 14 }) or { panic(err) }
		accessibility_label: tr('tab.switcher.hint')
	}
	if switcher.matches.len == 0 {
		children << ui.label('tab-switcher-empty', tr('tab.switcher.empty'), ui.rect(12, 46, panel_width - 24, 24), ui.TextStyle{ size: 12, color: 0x777777 })
	}
	start := if switcher.matches.len <= rows {
		0
	} else {
		math.max(0, math.min(switcher.active - rows / 2, switcher.matches.len - rows))
	}
	for row in 0 .. rows {
		position := start + row
		entry := switcher.entries[switcher.matches[position]]
		children << ui.Element{
			...ui.button('tab-switcher-row-${position}', entry.title, ui.rect(8, 42 + f64(row) * 30, panel_width - 16, 26),
				ui.BoxStyle{ bg: if position == switcher.active { u32(0xdbeafe) } else { u32(0xf7f7f7) }, radius: 5 },
				ui.TextStyle{ size: 13, align: .left, color: 0x222222 })
			action_id:           switcher.action('select-${entry.index}')
			tooltip:             entry.url
			accessibility_role:  'tab'
			accessibility_label: entry.title
			accessibility_value: if entry.selected { 'selected' } else { '' }
		}
	}
	return [ui.Element{
		...ui.view('tab-switcher', ui.rect(x, y, panel_width, panel_height), ui.BoxStyle{
			bg:           0xf7f7f7
			radius:       10
			border_left:  1
			border_top:   1
			border_right: 1
			border_bottom: 1
			border_color: 0xadadad
		}, children)
		key:                 'tab-switcher-${switcher.token}'
		accessibility_role:  'dialog'
		accessibility_label: tr('tab.switcher.hint')
	}]
}
