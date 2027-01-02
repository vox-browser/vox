module devtools

import dom
import math
import ui

pub const toolbar_height = 28.0
pub const breadcrumb_height = 22.0
pub const resize_handle_height = 4.0
pub const font_size = 11.0
// Default monospace character advance estimate at `font_size` (11pt Menlo).
// Layout helpers prefer `ui.measure_text_width` for active-backend metrics.
pub const char_width = font_size * 0.6021
const mono_font_family = 'monospace'
const style_input_padding_left = 4.0
// Horizontal space reserved inside a single-line text_input for left/right
// padding and borders so placeholders and short values do not clip.
const style_input_horizontal_inset = style_input_padding_left + 10.0
// Gap plus rounding slack between a style property label and its value.
const style_name_gap = 6.0
const style_min_value_width = 48.0
const style_max_name_ratio = 0.65
pub const editor_id = 'devtools-editor'
pub const tree_id = 'devtools-tree'
pub const computed_filter_id = 'devtools-computed-filter'
pub const console_input_id = 'devtools-console-input'
pub const console_list_id = 'devtools-console'
pub const sidebar_tab_height = 26.0
pub const search_bar_height = 30.0

const color_border = u32(0xcacdd1)
const color_toolbar = u32(0xf1f3f4)
const color_selected = u32(0xcfe8fc)
const color_hovered = u32(0xeef3fb)
const color_accent = u32(0x1a73e8)
const color_muted = u32(0x5f6368)
const color_property = u32(0xc80000)
const color_overridden = u32(0x9aa0a6)
const color_search_match = u32(0xfff3c4)

pub struct PaneLayout {
pub:
	width         f64
	height        f64
	tree_width    f64
	tree_height   f64
	sidebar_width f64
}

pub fn layout(width f64, height f64) PaneLayout {
	sidebar := if width >= 640 { 320.0 } else { math.floor(math.max(0.0, width * 0.4)) }
	return PaneLayout{
		width:         width
		height:        height
		tree_width:    width - sidebar
		tree_height:   math.max(0.0, height - toolbar_height - breadcrumb_height)
		sidebar_width: sidebar
	}
}

pub fn action(verb string, node i64, arg string) string {
	if node == 0 && arg == '' {
		return 'devtools:${verb}'
	}
	return if arg == '' { 'devtools:${verb}:${node}' } else { 'devtools:${verb}:${node}:${arg}' }
}

pub struct Action {
pub:
	verb string
	node i64
	arg  string
}

pub fn parse_action(value string) ?Action {
	if !value.starts_with('devtools:') {
		return none
	}
	rest := value.all_after('devtools:')
	if !rest.contains(':') {
		return Action{
			verb: rest
		}
	}
	tail := rest.all_after(':')
	return Action{
		verb: rest.all_before(':')
		node: tail.all_before(':').i64()
		arg:  if tail.contains(':') { tail.all_after(':') } else { '' }
	}
}

pub fn attribute_value_id(node i64, index int) string {
	return 'devtools-attr-value-${node}-${index}'
}

pub fn new_attribute_name_id(node i64) string {
	return 'devtools-attr-name-${node}'
}

pub fn new_attribute_value_id(node i64) string {
	return 'devtools-attr-new-value-${node}'
}

pub fn style_value_id(node i64, rule int, declaration int) string {
	return 'devtools-style-value-field-${node}-${rule}-${declaration}'
}

pub fn new_style_name_id(node i64) string {
	return 'devtools-style-new-name-${node}'
}

pub fn new_style_value_id(node i64) string {
	return 'devtools-style-new-value-${node}'
}

fn mono_style(color u32) ui.TextStyle {
	return ui.TextStyle{
		size:        font_size
		color:       color
		font_family: mono_font_family
	}
}

// mono_label_inset returns the horizontal inset a backend's label cell adds
// around its glyphs (such as AppKit's NSTextFieldCell padding), or 0 when
// ui.measure_text_width reports raw glyph advance.
fn mono_label_inset(style ui.TextStyle) f64 {
	w1 := ui.measure_text_width('MMMMMMMMMM', style)
	w2 := ui.measure_text_width('MMMMMMMMMMMMMMMMMMMM', style)
	inset := 2.0 * w1 - w2
	return if inset >= 1.5 { inset } else { 0.0 }
}

// mono_char_width returns the advance of a single monospace cell in the active
// UI backend (falling back to ui's estimate when no window is running).
fn mono_char_width() f64 {
	style := mono_style(color_text)
	w1 := ui.measure_text_width('MMMMMMMMMM', style)
	w2 := ui.measure_text_width('MMMMMMMMMMMMMMMMMMMM', style)
	advance := (w2 - w1) / 10.0
	return if advance > 0 { advance } else { char_width }
}

// segment_layout returns (advance, label_width) for a colored DOM row segment.
// `advance` places the next segment flush against this one's glyphs; `label_width`
// gives the label box enough room so the backend never truncates it with an ellipsis.
fn segment_layout(text string, style ui.TextStyle, label_inset f64) (f64, f64) {
	if text.len == 0 {
		return 0.0, 0.0
	}
	measured := ui.measure_text_width(text, style)
	advance := math.max(0.0, measured - label_inset)
	label_width := math.ceil(measured) + 2.0
	return advance, label_width
}

fn row_segments_width(row Row) f64 {
	inset := mono_label_inset(mono_style(color_text))
	mut x := 0.0
	mut right := 0.0
	for segment in row.segments {
		advance, label_width := segment_layout(segment.text, mono_style(segment.color), inset)
		right = math.max(right, x + label_width)
		x += advance
	}
	return right
}

fn flat_button(id string, title string, frame ui.Rect, action_id string) ui.Element {
	return ui.Element{
		...ui.button(id, title, frame, ui.BoxStyle{
			bg:            0xffffff
			radius:        4
			border_left:   1
			border_top:    1
			border_right:  1
			border_bottom: 1
			border_color:  0xdadce0
		}, ui.TextStyle{ size: 12, color: color_accent })
		action_id:           action_id
		accessibility_label: title
	}
}

fn icon_button(id string, title string, frame ui.Rect, action_id string, tooltip string) ui.Element {
	return ui.Element{
		...ui.button(id, title, frame, ui.BoxStyle{ transparent: true }, ui.TextStyle{ size: 15, color: color_muted })
		action_id:           action_id
		tooltip:             tooltip
		accessibility_label: tooltip
	}
}

fn point(x f64, y f64) ui.VectorPoint {
	return ui.VectorPoint{
		x: x
		y: y
	}
}

// elements is the docked panel. `frame` places it in the browser window.
pub fn (tools &DevTools) elements(frame ui.Rect) ui.Element {
	l := layout(frame.width, frame.height)
	mut children := [tools.toolbar(l)]
	if tools.panel == .console {
		children << tools.console_panel(l)
	} else {
		children << tools.tree(l)
		children << if tools.search_open { tools.search_bar(l) } else { tools.breadcrumb_bar(l) }
	}
	if tools.panel == .elements && l.sidebar_width > 0 {
		children << ui.view('devtools-divider', ui.rect(l.tree_width, toolbar_height, 1,
			l.height - toolbar_height), ui.BoxStyle{ bg: color_border }, [])
		children << tools.sidebar(l)
	}
	children << ui.Element{
		...ui.draggable_view_with_cursor('devtools-resize', ui.rect(0, 0, l.width, resize_handle_height),
			ui.BoxStyle{ transparent: true }, 'resize_ns', [])
		action_id:           'devtools-resize'
		accessibility_label: 'Resize Developer Tools'
	}
	return ui.Element{
		...ui.view('devtools', frame, ui.BoxStyle{
			bg:           0xffffff
			border_top:   1
			border_color: color_border
		}, children)
		accessibility_role:  'group'
		accessibility_label: 'Developer Tools'
	}
}

fn (tools &DevTools) toolbar(l PaneLayout) ui.Element {
	icon := if tools.picking { color_accent } else { color_muted }
	picker := ui.Element{
		...ui.button_view('devtools-pick', ui.rect(4, 3, 24, 22), ui.BoxStyle{
			bg:          0xd2e3fc
			radius:      4
			transparent: !tools.picking
		}, [
			ui.Element{
				...ui.view('devtools-pick-arrow', ui.rect(0, 0, 24, 22), ui.BoxStyle{ transparent: true }, [])
				vector: ui.VectorPath{
					points:       [point(11, 10), point(19, 13.2), point(15.6, 14.6), point(14.2, 18)]
					fill:         icon
					stroke_width: 0
				}
			},
		])
		vector:              ui.VectorPath{
			points:       [point(10.5, 15.5), point(5.5, 15.5), point(5.5, 5.5), point(15.5, 5.5),
				point(15.5, 10.5)]
			closed:       false
			fill_enabled: false
			stroke:       icon
			stroke_width: 1.2
		}
		action_id:           action('pick', 0, '')
		tooltip:             'Select an element in the page to inspect it'
		accessibility_label: 'Select an element in the page to inspect it'
		accessibility_value: if tools.picking { 'on' } else { '' }
	}
	return ui.view('devtools-toolbar', ui.rect(0, 0, l.width, toolbar_height), ui.BoxStyle{
		bg:            color_toolbar
		border_bottom: 1
		border_color:  color_border
	}, [
		picker,
		ui.view('devtools-toolbar-separator', ui.rect(33, 6, 1, 16), ui.BoxStyle{ bg: color_border }, []),
		tools.panel_tab(.elements, 'Elements', 38, 68),
		tools.panel_tab(.console, 'Console', 106, 64),
		ui.label('devtools-error', tools.error, ui.rect(180, 0, math.max(0.0, l.width - 312),
			toolbar_height - 1), ui.TextStyle{ size: 11, color: 0xb42318 }),
		ui.Element{
			...flat_button('devtools-console-clear', 'Clear console', ui.rect(l.width - 128, 4, 96,
				20), action('console-clear', 0, ''))
			hidden: tools.panel != .console
		},
		icon_button('devtools-close', '×', ui.rect(l.width - 28, 3, 22, 22), action('close', 0, ''),
			'Close Developer Tools'),
	])
}

fn (tools &DevTools) panel_tab(panel Panel, title string, x f64, width f64) ui.Element {
	selected := tools.panel == panel
	return ui.Element{
		...ui.button_view('devtools-tab-${panel}', ui.rect(x, 0, width, toolbar_height - 1), ui.BoxStyle{
			transparent: true
		}, [
			ui.label('devtools-tab-${panel}-title', title, ui.rect(0, 0, width, toolbar_height - 1),
				ui.TextStyle{
				size:  12
				color: if selected { u32(0x1f1f1f) } else { color_muted }
				align: .center
			}),
			ui.Element{
				...ui.view('devtools-tab-${panel}-underline', ui.rect(0, toolbar_height - 3, width,
					2), ui.BoxStyle{ bg: color_accent }, [])
				hidden: !selected
			},
		])
		action_id:           action('panel', 0, panel.str())
		accessibility_role:  'tab'
		accessibility_label: title
		accessibility_value: if selected { 'selected' } else { '' }
	}
}

pub fn console_columns(width f64) int {
	return math.max(20, int((width - 40) / mono_char_width()))
}

pub fn console_row_height(entry ConsoleEntry, columns int) f64 {
	return f64(console_line_count(entry.text, columns)) * 15 + 6
}

// console_content_height is the scrolled height of the message list.
pub fn (tools &DevTools) console_content_height(width f64) f64 {
	columns := console_columns(width)
	mut height := 2.0
	for entry in tools.console {
		height += console_row_height(entry, columns)
	}
	return height
}

// console_style is a message's prefix, prefix color, text color and background.
fn console_style(kind ConsoleKind) (string, u32, u32, u32) {
	match kind {
		.input { return '›', color_accent, u32(0x1f1f1f), u32(0) }
		.result { return '‹', color_muted, u32(0x1f1f1f), u32(0) }
		.error { return '×', u32(0xd93025), u32(0xb42318), u32(0xfdeded) }
		.log { return '', color_muted, color_text, u32(0) }
	}
}

fn (tools &DevTools) console_panel(l PaneLayout) []ui.Element {
	input_height := 28.0
	list_height := math.max(0.0, l.height - toolbar_height - input_height)
	columns := console_columns(l.width)
	mut rows := []ui.Element{cap: tools.console.len}
	mut y := 2.0
	for index, entry in tools.console {
		height := console_row_height(entry, columns)
		prefix, prefix_color, text_color, background := console_style(entry.kind)
		rows << ui.view('devtools-console-row-${index}', ui.rect(0, y, l.width, height),
			ui.BoxStyle{
			bg:            background
			transparent:   background == 0
			border_bottom: 1
			border_color:  0xeeeeee
		}, [
			ui.label('devtools-console-prefix-${index}', prefix, ui.rect(8, 3, 14, 15), mono_style(prefix_color)),
			ui.Element{
				...ui.label('devtools-console-text-${index}', entry.text, ui.rect(24, 3, l.width - 32,
					height - 6), ui.TextStyle{
					size:        font_size
					color:       text_color
					font_family: mono_font_family
					lines:       console_line_count(entry.text, columns)
					valign:      .top
				})
				accessibility_label: entry.text
			},
		])
		y += height
	}
	return [
		ui.Element{
			...ui.scroll(console_list_id, ui.rect(0, toolbar_height, l.width, list_height), 0xffffff,
				rows)
			accessibility_label: 'Console messages'
		},
		ui.view('devtools-console-prompt', ui.rect(0, toolbar_height + list_height, l.width,
			input_height), ui.BoxStyle{
			bg:           0xffffff
			border_top:   1
			border_color: color_border
		}, [
			ui.label('devtools-console-prompt-mark', '›', ui.rect(8, 6, 14, 16), mono_style(color_accent)),
			ui.Element{
				...ui.text_input(
					id:          console_input_id
					submit_id:   action('console-run', 0, '')
					hint_text:   'Evaluate JavaScript in the page'
					multiline:   false
					autocorrect: false
					frame:       ui.rect(24, 3, l.width - 32, 22)
					text_style:  mono_style(color_text)
				) or { panic(err) }
				accessibility_label: 'Console prompt'
			},
		]),
	]
}

fn row_text_x(row Row) f64 {
	return tree_padding + f64(row.depth) * indent_width + expander_width
}

fn (tools &DevTools) tree(l PaneLayout) ui.Element {
	mut content_width := l.tree_width
	for row in tools.rows {
		if row.kind != .editor {
			content_width = math.max(content_width, row_text_x(row) + row_segments_width(row) + 24)
		}
	}
	mut children := []ui.Element{cap: tools.rows.len}
	mut top := tree_padding
	for row in tools.rows {
		children << if row.kind == .editor {
			tools.editor_row(row, top, l)
		} else {
			tools.row_element(row, top, content_width)
		}
		top += tools.row_extent(row)
	}
	tree_height := if tools.search_open {
		math.max(0.0, l.tree_height + breadcrumb_height - search_bar_height)
	} else {
		l.tree_height
	}
	return ui.Element{
		...ui.scroll_with_mode(tree_id, ui.rect(0, toolbar_height, l.tree_width, tree_height),
			0xffffff, .both, children)
		accessibility_role:  'tree'
		accessibility_label: 'DOM tree'
	}
}

fn expander(row Row, x f64) ui.Element {
	title := if row.expanded { 'Collapse' } else { 'Expand' }
	return ui.Element{
		...ui.button('${row.key()}-toggle', '', ui.rect(x, 2, expander_width, 14), ui.BoxStyle{
			transparent: true
		}, ui.TextStyle{})
		vector:              ui.VectorPath{
			points:       if row.expanded {
				[point(3, 4.5), point(11, 4.5), point(7, 9.5)]
			} else {
				[point(4.5, 3), point(9.5, 7), point(4.5, 11)]
			}
			fill:         0x727272
			stroke_width: 0
		}
		action_id:           action('toggle', row.node, '')
		tooltip:             title
		accessibility_label: title
	}
}

fn (tools &DevTools) row_element(row Row, top f64, width f64) ui.Element {
	x := tree_padding + f64(row.depth) * indent_width
	selected := row.node == tools.selected && row.kind != .close_tag
	hovered := row.node == tools.hovered
	matched := row.kind != .close_tag && tools.is_search_result(row.node)
	mut children := []ui.Element{cap: row.segments.len + 1}
	if row.expandable {
		children << expander(row, x)
	}
	label_inset := mono_label_inset(mono_style(color_text))
	mut seg_x := row_text_x(row)
	mut text := ''
	for index, segment in row.segments {
		style := mono_style(segment.color)
		advance, label_width := segment_layout(segment.text, style, label_inset)
		children << ui.label('${row.key()}-${index}', segment.text, ui.rect(seg_x, 0, label_width,
			row_height), style)
		seg_x += advance
		text += segment.text
	}
	return ui.Element{
		...ui.button_view(row.key(), ui.rect(0, top, width, row_height), ui.BoxStyle{
			bg:          if selected {
				color_selected
			} else if hovered {
				color_hovered
			} else {
				color_search_match
			}
			transparent: !selected && !hovered && !matched
		}, children)
		key:                 row.key()
		action_id:           action('select', row.node, '')
		menu:                row_menu(row)
		accessibility_label: text
		accessibility_value: if selected { 'selected' } else { '' }
	}
}

fn row_menu(row Row) []ui.MenuEntry {
	id := row.node
	return match row.kind {
		.element, .close_tag {
			mut entries := [
				ui.MenuEntry{action('edit-html', id, ''), 'Edit as HTML'},
				ui.MenuEntry{action('add-attribute', id, ''), 'Add attribute'},
				ui.MenuEntry{action('copy', id, ''), 'Copy element'},
				ui.MenuEntry{action('delete', id, ''), 'Delete element'},
			]
			if row.expandable {
				entries << ui.MenuEntry{action('expand-all', id, ''), 'Expand recursively'}
				entries << ui.MenuEntry{action('collapse-all', id, ''), 'Collapse children'}
			}
			entries
		}
		.text, .comment {
			[
				ui.MenuEntry{action('edit-text', id, ''), 'Edit text'},
				ui.MenuEntry{action('copy', id, ''), 'Copy text'},
				ui.MenuEntry{action('delete', id, ''), 'Delete node'},
			]
		}
		else {
			[]ui.MenuEntry{}
		}
	}
}

fn (tools &DevTools) editor_row(row Row, top f64, l PaneLayout) ui.Element {
	editor := tools.editor or { return ui.view(row.key(), ui.rect(0, top, 0, 0), ui.BoxStyle{}, []) }
	x := row_text_x(row)
	width := math.max(220.0, l.tree_width - x - 16)
	text_height := tools.editor_text_height()
	label := if editor.kind == .html { 'Edit as HTML' } else { 'Edit text' }
	hint := $if macos { 'Cmd+Enter to apply, Esc to cancel' } $else {
		'Ctrl+Enter to apply, Esc to cancel'
	}
	return ui.view(row.key(), ui.rect(0, top, x + width + 8, text_height + 34), ui.BoxStyle{
		transparent: true
	}, [
		// Native text areas draw no border of their own.
		ui.view('devtools-editor-frame', ui.rect(x, 2, width, text_height), ui.BoxStyle{
			bg:            0xffffff
			border_left:   1
			border_top:    1
			border_right:  1
			border_bottom: 1
			border_color:  color_accent
		}, [
			ui.Element{
				...ui.text_input(
					id:           editor_id
					text:         editor.text
					multiline:    true
					autocorrect:  false
					padding_left: 4
					frame:        ui.rect(1, 1, width - 2, text_height - 2)
					text_style:   mono_style(color_text)
				) or { panic(err) }
				accessibility_label: label
			},
		]),
		ui.label('devtools-editor-hint', hint, ui.rect(x, text_height + 8, math.max(0.0, width - 150),
			22), ui.TextStyle{ size: 11, color: color_muted }),
		flat_button('devtools-editor-cancel', 'Cancel', ui.rect(x + width - 140, text_height + 7,
			66, 22), action('editor-cancel', 0, '')),
		flat_button('devtools-editor-apply', 'Apply', ui.rect(x + width - 68, text_height + 7, 66,
			22), action('editor-apply', 0, '')),
	])
}

fn (tools &DevTools) search_bar(l PaneLayout) ui.Element {
	width := l.tree_width
	return ui.Element{
		...ui.view('devtools-search', ui.rect(0, l.height - search_bar_height, width, search_bar_height),
			ui.BoxStyle{
			bg:           color_toolbar
			border_top:   1
			border_color: color_border
		}, [
			ui.Element{
				...ui.text_input(
					id:          search_id
					action_id:   action('search', 0, '')
					submit_id:   action('search-next', 0, '')
					text:        tools.search_query
					hint_text:   'Find by string or selector'
					multiline:   false
					autocorrect: false
					frame:       ui.rect(6, 4, math.max(60.0, width - 186), 22)
					text_style:  mono_style(color_text)
				) or { panic(err) }
				accessibility_label: 'Find in elements'
			},
			ui.label('devtools-search-status', tools.search_status(), ui.rect(width - 176, 4, 82,
				22), ui.TextStyle{ size: 11, color: color_muted, align: .right }),
			icon_button('devtools-search-previous', '‹', ui.rect(width - 88, 4, 24, 22), action('search-previous',
				0, ''), 'Previous match'),
			icon_button('devtools-search-next', '›', ui.rect(width - 62, 4, 24, 22), action('search-next',
				0, ''), 'Next match'),
			icon_button('devtools-search-close', '×', ui.rect(width - 32, 4, 24, 22), action('search-close',
				0, ''), 'Close search'),
		])
		accessibility_role: 'search'
	}
}

fn (tools &DevTools) breadcrumb_bar(l PaneLayout) ui.Element {
	crumbs := tools.breadcrumbs()
	crumb_style := mono_style(color_tag)
	widths := crumbs.map(math.ceil(ui.measure_text_width(node_label(it), crumb_style)) + 14)
	mut first := 0
	mut total := 0.0
	for width in widths {
		total += width
	}
	// Keep the innermost crumbs, as Chrome does when the path overflows.
	for total > l.tree_width - 8 && first < crumbs.len - 1 {
		total -= widths[first]
		first++
	}
	mut children := []ui.Element{}
	mut x := 4.0
	for index in first .. crumbs.len {
		node := crumbs[index]
		label := node_label(node)
		id := node_id(node)
		children << ui.Element{
			...ui.button('devtools-crumb-${index}', label, ui.rect(x, 2, widths[index], 17),
				ui.BoxStyle{
				bg:          0xdfe1e5
				radius:      3
				transparent: id != tools.selected
			}, mono_style(color_tag))
			action_id:           action('select', id, '')
			tooltip:             label
			accessibility_label: label
		}
		x += widths[index]
	}
	return ui.view('devtools-breadcrumbs', ui.rect(0, l.height - breadcrumb_height, l.tree_width,
		breadcrumb_height), ui.BoxStyle{
		bg:           color_toolbar
		border_top:   1
		border_color: color_border
	}, children)
}

fn section_heading(id string, title string, y f64, width f64) ui.Element {
	return ui.label(id, title, ui.rect(12, y, width - 24, 18), ui.TextStyle{
		size:  11
		bold:  true
		color: color_muted
	})
}

fn (tools &DevTools) sidebar(l PaneLayout) ui.Element {
	width := l.sidebar_width - 1
	content_frame := ui.rect(0, sidebar_tab_height, width, l.height - toolbar_height - sidebar_tab_height)
	node := tools.selected_node() or {
		return ui.view('devtools-sidebar-pane', ui.rect(l.tree_width + 1, toolbar_height, width,
			l.height - toolbar_height), ui.BoxStyle{ bg: 0xffffff }, [
			tools.sidebar_tabs(width),
			ui.scroll('devtools-sidebar', content_frame, 0xffffff, [
				ui.label('devtools-sidebar-empty', 'Select a node to inspect it.', ui.rect(12, 10,
					width - 24, 18), ui.TextStyle{ size: 12, color: color_muted }),
			]),
		])
	}
	children := if !node.is_element() {
		tools.node_content(node, width)
	} else {
		match tools.sidebar {
			.styles { tools.styles_content(node_id(node), width) }
			.computed { tools.computed_content(width) }
			.attributes { tools.node_content(node, width) }
		}
	}
	return ui.view('devtools-sidebar-pane', ui.rect(l.tree_width + 1, toolbar_height, width,
		l.height - toolbar_height), ui.BoxStyle{ bg: 0xffffff }, [
		tools.sidebar_tabs(width),
		ui.scroll('devtools-sidebar', content_frame, 0xffffff, children),
	])
}

fn (tools &DevTools) sidebar_tabs(width f64) ui.Element {
	mut children := []ui.Element{}
	mut x := 6.0
	for tab in [SidebarTab.styles, .computed, .attributes] {
		title := match tab {
			.styles { 'Styles' }
			.computed { 'Computed' }
			.attributes { 'Attributes' }
		}
		tab_width := f64(title.len) * 7 + 18
		selected := tab == tools.sidebar
		children << ui.Element{
			...ui.button('devtools-sidebar-tab-${tab}', title, ui.rect(x, 0, tab_width, sidebar_tab_height - 1),
				ui.BoxStyle{ transparent: true }, ui.TextStyle{
				size:  12
				color: if selected { u32(0x1f1f1f) } else { color_muted }
			})
			action_id:           action('sidebar', 0, tab.str())
			accessibility_role:  'tab'
			accessibility_label: title
			accessibility_value: if selected { 'selected' } else { '' }
		}
		if selected {
			children << ui.view('devtools-sidebar-tab-underline', ui.rect(x, sidebar_tab_height - 3,
				tab_width, 2), ui.BoxStyle{ bg: color_accent }, [])
		}
		x += tab_width
	}
	return ui.Element{
		...ui.view('devtools-sidebar-tabs', ui.rect(0, 0, width, sidebar_tab_height), ui.BoxStyle{
			bg:            color_toolbar
			border_bottom: 1
			border_color:  color_border
		}, children)
		accessibility_role: 'tab_list'
	}
}

// node_content edits attributes of an element, or the text of a text or
// comment node.
fn (tools &DevTools) node_content(node &dom.Node, width f64) []ui.Element {
	id := node_id(node)
	mut children := [
		ui.label('devtools-sidebar-title', node_label(node), ui.rect(12, 8, width - 24, 20),
			ui.TextStyle{ size: 12, bold: true, color: 0x1f1f1f }),
	]
	mut y := 36.0
	value_width := math.max(40.0, width - 128 - 38)
	if element := node.as_element() {
		children << section_heading('devtools-attributes-heading', 'Attributes', y, width)
		y += 22
		for index, attribute in attributes(element) {
			children << ui.Element{
				...ui.label('devtools-attr-label-${id}-${index}', attribute.name, ui.rect(12, y,
					112, 20), mono_style(color_attribute_name))
				tooltip: attribute.name
			}
			children << ui.Element{
				...ui.text_input(
					id:          attribute_value_id(id, index)
					submit_id:   action('attr-set', id, attribute.name)
					text:        attribute.value
					multiline:   false
					autocorrect: false
					frame:       ui.rect(128, y, value_width, 22)
					text_style:  mono_style(color_attribute_value)
				) or { panic(err) }
				accessibility_label: 'Value of ${attribute.name}'
			}
			children << icon_button('devtools-attr-remove-${id}-${index}', '×', ui.rect(width - 34,
				y, 22, 22), action('attr-remove', id, attribute.name), 'Remove ${attribute.name}')
			y += 26
		}
		children << ui.Element{
			...ui.text_input(
				id:          new_attribute_name_id(id)
				submit_id:   action('attr-add', id, '')
				hint_text:   'name'
				multiline:   false
				autocorrect: false
				frame:       ui.rect(12, y, 112, 22)
				text_style:  mono_style(color_attribute_name)
			) or { panic(err) }
			accessibility_label: 'New attribute name'
		}
		children << ui.Element{
			...ui.text_input(
				id:          new_attribute_value_id(id)
				submit_id:   action('attr-add', id, '')
				hint_text:   'value'
				multiline:   false
				autocorrect: false
				frame:       ui.rect(128, y, value_width, 22)
				text_style:  mono_style(color_attribute_value)
			) or { panic(err) }
			accessibility_label: 'New attribute value'
		}
		children << icon_button('devtools-attr-add-${id}', '+', ui.rect(width - 34, y, 22, 22),
			action('attr-add', id, ''), 'Add attribute')
		y += 38
		children << flat_button('devtools-edit-html', 'Edit as HTML', ui.rect(12, y, 108, 24),
			action('edit-html', id, ''))
		children << flat_button('devtools-delete', 'Delete element', ui.rect(128, y, 116, 24),
			action('delete', id, ''))
	} else if node.is_text() || node.is_comment() {
		children << section_heading('devtools-text-heading', if node.is_text() {
			'Text'
		} else {
			'Comment'
		}, y, width)
		y += 22
		children << ui.label('devtools-text-preview', shorten(node.node_value() or { '' }, 400),
			ui.rect(12, y, width - 24, 64), ui.TextStyle{
			size:   11
			color:  color_text
			lines:  4
			valign: .top
		})
		y += 72
		children << flat_button('devtools-edit-text', 'Edit text', ui.rect(12, y, 92, 24),
			action('edit-text', id, ''))
		children << flat_button('devtools-delete', 'Delete node', ui.rect(112, y, 104, 24),
			action('delete', id, ''))
	}
	return children
}

fn style_text(color u32, struck bool) ui.TextStyle {
	return ui.TextStyle{
		size:          font_size
		color:         if struck { color_overridden } else { color }
		font_family:   mono_font_family
		strikethrough: struck
	}
}

fn style_name_column_width(rule StyleRule, width f64) f64 {
	name_style := mono_style(color_property)
	mut desired := math.ceil(ui.measure_text_width('color:', name_style)) + style_name_gap
	if rule.origin == .inline {
		placeholder_width := math.ceil(ui.measure_text_width('property', name_style)) +
			style_input_horizontal_inset + 4.0
		desired = math.max(desired, placeholder_width)
	}
	for declaration in rule.declarations {
		label_width := math.ceil(ui.measure_text_width(declaration.name + ':', style_text(color_property,
			declaration.overridden))) + style_name_gap
		desired = math.max(desired, label_width)
	}
	right_margin := if rule.editable() { 36.0 } else { 12.0 }
	available := math.max(0.0, width - 24.0 - right_margin)
	max_name := math.max(0.0, math.min(width * style_max_name_ratio, math.max(available * 0.45,
		available - style_min_value_width)))
	return math.min(desired, max_name)
}

// styles_content lists the inline style and matched rules, highest
// precedence first. Author declarations are editable in place.
fn (tools &DevTools) styles_content(id i64, width f64) []ui.Element {
	snapshot := tools.styles
	if snapshot.node != id {
		return [
			ui.label('devtools-styles-empty', 'No style information.', ui.rect(12, 10, math.max(0.0,
				width - 24), 18), ui.TextStyle{ size: 12, color: color_muted }),
		]
	}
	mut children := []ui.Element{}
	mut y := 8.0
	source_style := ui.TextStyle{
		size:  11
		color: color_muted
		align: .right
	}
	for rule_index, rule in snapshot.rules {
		source_width := if rule.source == '' {
			0.0
		} else {
			math.min(math.ceil(ui.measure_text_width(rule.source, source_style)) + 8, math.max(0.0,
				width - 24) * 0.45)
		}
		children << ui.label('devtools-style-selector-${rule_index}', rule.selector + ' {',
			ui.rect(12, y, math.max(0.0, width - 24 - source_width), 18), mono_style(if rule.origin == .user_agent {
			color_muted
		} else {
			color_text
		}))
		if rule.source != '' {
			children << ui.Element{
				...ui.label('devtools-style-source-${rule_index}', rule.source, ui.rect(width - 12 - source_width,
					y, source_width, 18), source_style)
				tooltip: rule.source
			}
		}
		y += 20
		name_width := style_name_column_width(rule, width)
		name_label_width := math.max(0.0, name_width - 4)
		value_x := 24 + name_width
		value_width := math.max(0.0, width - value_x - 36)
		for declaration_index, declaration in rule.declarations {
			children << ui.Element{
				...ui.label('devtools-style-name-${rule_index}-${declaration_index}', declaration.name +
					':', ui.rect(24, y, name_label_width, 20), style_text(color_property, declaration.overridden))
				tooltip: declaration.name
			}
			if rule.editable() {
				children << ui.Element{
					...ui.text_input(
						id:           style_value_id(id, rule_index, declaration_index)
						submit_id:    action('style-set', id, '${rule_index}:${declaration.name}')
						text:         declaration.value_text()
						multiline:    false
						autocorrect:  false
						padding_left: style_input_padding_left
						frame:        ui.rect(value_x, y, value_width, 20)
						text_style:   style_text(color_text, declaration.overridden)
					) or { panic(err) }
					accessibility_label: 'Value of ${declaration.name}'
				}
				children << icon_button('devtools-style-remove-${rule_index}-${declaration_index}',
					'×', ui.rect(width - 32, y, 20, 20), action('style-remove', id, '${rule_index}:${declaration.name}'),
					'Remove ${declaration.name}')
			} else {
				children << ui.label('devtools-style-value-${rule_index}-${declaration_index}',
					declaration.value_text() + ';', ui.rect(value_x, y, math.max(0.0, width - value_x - 12),
					20), style_text(color_text, declaration.overridden))
			}
			y += 22
		}
		if rule.origin == .inline {
			children << ui.Element{
				...ui.text_input(
					id:           new_style_name_id(id)
					submit_id:    action('style-add', id, '')
					hint_text:    'property'
					multiline:    false
					autocorrect:  false
					padding_left: style_input_padding_left
					frame:        ui.rect(24, y, math.max(0.0, name_width - 4), 20)
					text_style:   mono_style(color_property)
				) or { panic(err) }
				accessibility_label: 'New style property'
			}
			children << ui.Element{
				...ui.text_input(
					id:           new_style_value_id(id)
					submit_id:    action('style-add', id, '')
					hint_text:    'value'
					multiline:    false
					autocorrect:  false
					padding_left: style_input_padding_left
					frame:        ui.rect(value_x, y, value_width, 20)
					text_style:   mono_style(color_text)
				) or { panic(err) }
				accessibility_label: 'New style value'
			}
			children << icon_button('devtools-style-add', '+', ui.rect(width - 32, y, 20, 20),
				action('style-add', id, ''), 'Add style property')
			y += 24
		}
		children << ui.label('devtools-style-close-${rule_index}', '}', ui.rect(12, y, 20, 18),
			mono_style(color_text))
		y += 26
	}
	return children
}

// box_layer nests one box-model edge around `inner`, with Chrome's colors.
fn box_layer(name string, edges []f64, color u32, frame ui.Rect, inner ui.Element) ui.Element {
	edge := fn [edges] (index int) string {
		return if index < edges.len { box_edge(edges[index]) } else { '-' }
	}
	w, h := frame.width, frame.height
	caption := ui.TextStyle{
		size:  10
		color: 0x333333
	}
	centered := ui.TextStyle{
		size:  10
		color: 0x333333
		align: .center
	}
	return ui.view('devtools-box-${name}', frame, ui.BoxStyle{
		bg:            color
		border_left:   1
		border_top:    1
		border_right:  1
		border_bottom: 1
		border_color:  0x8a8a8a
	}, [
		ui.label('devtools-box-${name}-caption', name, ui.rect(4, 1, 60, 14), caption),
		ui.label('devtools-box-${name}-top', edge(0), ui.rect(0, 1, w, 14), centered),
		ui.label('devtools-box-${name}-right', edge(1), ui.rect(w - 36, h / 2 - 7, 34, 14), centered),
		ui.label('devtools-box-${name}-bottom', edge(2), ui.rect(0, h - 16, w, 14), centered),
		ui.label('devtools-box-${name}-left', edge(3), ui.rect(2, h / 2 - 7, 34, 14), centered),
		inner,
	])
}

pub fn box_model_diagram(model BoxModel, width f64) ui.Element {
	w := math.max(200.0, math.min(width - 24, 320.0))
	h := 168.0
	dx, dy := 38.0, 20.0
	content_w, content_h := w - 6 * dx, h - 6 * dy
	content := ui.view('devtools-box-content', ui.rect(dx, dy, content_w, content_h), ui.BoxStyle{
		bg:            0x8cb6c0
		border_left:   1
		border_top:    1
		border_right:  1
		border_bottom: 1
		border_color:  0x8a8a8a
	}, [
		ui.label('devtools-box-size', '${box_edge(model.width)} × ${box_edge(model.height)}', ui.rect(0,
			0, content_w, content_h), ui.TextStyle{ size: 10, color: 0x1f1f1f, align: .center }),
	])
	padding := box_layer('padding', model.padding, 0xc3d08b, ui.rect(dx, dy, w - 4 * dx, h - 4 * dy),
		content)
	border := box_layer('border', model.border, 0xfddd9b, ui.rect(dx, dy, w - 2 * dx, h - 2 * dy),
		padding)
	return box_layer('margin', model.margin, 0xf9cc9d, ui.rect((width - w) / 2, 10, w, h), border)
}

fn computed_name_column_width(properties []ComputedProperty, width f64) f64 {
	name_style := mono_style(color_property)
	mut desired := math.ceil(ui.measure_text_width('color', name_style)) + style_name_gap
	for property in properties {
		label_width := math.ceil(ui.measure_text_width(property.name, name_style)) + style_name_gap
		desired = math.max(desired, label_width)
	}
	available := math.max(0.0, width - 24.0)
	max_name := math.max(0.0, math.min(width * style_max_name_ratio, math.max(available * 0.45,
		available - style_min_value_width)))
	return math.min(desired, max_name)
}

fn (tools &DevTools) computed_content(width f64) []ui.Element {
	mut children := []ui.Element{}
	mut y := 10.0
	if model := tools.styles.box {
		children << box_model_diagram(model, width)
		y += 182
	}
	children << ui.Element{
		...ui.text_input(
			id:          computed_filter_id
			action_id:   action('computed-filter', 0, '')
			text:        tools.computed_filter
			hint_text:   'Filter'
			multiline:   false
			autocorrect: false
			frame:       ui.rect(12, y, math.max(0.0, width - 24), 22)
			text_style:  ui.TextStyle{ size: 12 }
		) or { panic(err) }
		accessibility_label: 'Filter computed properties'
	}
	y += 30
	properties := tools.styles.filtered_computed(tools.computed_filter)
	name_width := computed_name_column_width(properties, width)
	name_label_width := math.max(0.0, name_width - 4)
	value_width := math.max(0.0, width - 24 - name_width)
	for index, property in properties {
		children << ui.Element{
			...ui.label('devtools-computed-name-${index}', property.name, ui.rect(12, y, name_label_width,
				18), mono_style(color_property))
			tooltip: property.name
		}
		children << ui.Element{
			...ui.label('devtools-computed-value-${index}', property.value, ui.rect(12 + name_width,
				y, value_width, 18), mono_style(color_text))
			tooltip: property.value
		}
		y += 18
	}
	return children
}
