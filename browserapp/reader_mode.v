module main

import browsersettings
import dom
import math
import platform
import ui

const reader_max_depth = 64
const reader_min_text_length = 140
const reader_max_blocks = 400
const reader_min_font_size = 14.0
const reader_max_font_size = 32.0

enum ReaderTheme {
	light
	sepia
	dark
}

enum ReaderSpacing {
	compact
	normal
	relaxed
}

enum ReaderBlockKind {
	heading
	paragraph
	list
	quote
	code
}

struct ReaderBlock {
	kind ReaderBlockKind
	text string
}

struct ReaderArticle {
	title  string
	blocks []ReaderBlock
}

struct ReaderCandidate {
	element &dom.Element = unsafe { nil }
	score   f64
}

struct ReaderPalette {
	background u32
	surface    u32
	text       u32
	muted      u32
}

// The panel's presentation state belongs to the tab that opened it, while the
// extracted article is a plain snapshot so later page mutations do not change
// what the reader is showing.
struct ReaderUI {
mut:
	font_size   f64 = 18.0
	theme       ReaderTheme
	spacing     ReaderSpacing
	document_id dom.UniqueNodeID
	article     ReaderArticle
}

const reader_skip_tags = ['script', 'style', 'noscript', 'template', 'nav', 'aside',
	'header', 'footer', 'form', 'menu', 'button', 'select', 'textarea', 'svg', 'canvas',
	'video', 'audio', 'iframe', 'object', 'embed']

const reader_skip_markers = ['ad', 'ads', 'advert', 'banner', 'comment', 'cookie', 'footer',
	'header', 'menu', 'modal', 'nav', 'popup', 'promo', 'related', 'share', 'sidebar',
	'social', 'sponsor', 'subscribe']

const reader_candidate_tags = ['article', 'main', 'div', 'section', 'td', 'body', 'figure']

const reader_block_tags = ['p', 'li', 'blockquote', 'pre', 'dd', 'dt', 'figcaption', 'td',
	'th']

// Elements whose own text is article content. The walk stops at these so a
// nested list item is not emitted twice with its paragraph.
fn reader_is_block_tag(name string) bool {
	return name in reader_block_tags
}

fn reader_is_heading_tag(name string) bool {
	return name in ['h1', 'h2', 'h3', 'h4', 'h5', 'h6']
}

fn reader_skip_element(element &dom.Element) bool {
	name := element.local_name()
	if name in reader_skip_tags { return true }
	id := element.id() or { '' }
	marker := (id + ' ' + element.get_attribute_value('class')).to_lower()
	for part in marker.split_any(' -_') {
		if part in reader_skip_markers { return true }
	}
	return false
}

fn reader_link_text_length(node &dom.Node) int {
	mut length := 0
	if element := node.as_element() {
		if element.local_name() in ['a', 'button', 'nav'] {
			return element.descendant_text_content().len
		}
	}
	for child in node.children {
		length += reader_link_text_length(child)
	}
	return length
}

fn reader_paragraph_count(node &dom.Node, depth int) int {
	if depth > reader_max_depth { return 0 }
	mut count := 0
	for child in node.children {
		if element := child.as_element() {
			if reader_is_block_tag(element.local_name()) || reader_is_heading_tag(element.local_name()) {
				count++
			}
		}
		count += reader_paragraph_count(child, depth + 1)
	}
	return count
}

// A readability-style score: readable text, not link text, rewards containers
// that already group paragraphs and penalizes link-heavy layout.
fn reader_candidate_score(element &dom.Element) f64 {
	text := element.descendant_text_content().trim_space()
	if text.len < reader_min_text_length { return 0 }
	links := reader_link_text_length(element.as_node())
	readable := f64(math.max(0, text.len - links))
	if readable < 100 { return 0 }
	density := if text.len > 0 { readable / f64(text.len) } else { f64(0) }
	mut score := readable * (0.5 + density)
	score += f64(reader_paragraph_count(element.as_node(), 0)) * 40.0
	match element.local_name() {
		'article' { score *= 3.0 }
		'main' { score *= 2.0 }
		'section' { score *= 1.2 }
		else {}
	}
	return score
}

fn reader_find_candidate(node &dom.Node, depth int, mut visited []int) ?ReaderCandidate {
	if depth > reader_max_depth || visited[0] >= 2000 { return none }
	visited[0]++
	mut best := ReaderCandidate{}
	mut found := false
	if element := node.as_element() {
		if reader_skip_element(element) { return none }
		if element.local_name() in reader_candidate_tags {
			score := reader_candidate_score(element)
			if score > 0 {
				best = ReaderCandidate{element: element, score: score}
				found = true
			}
		}
	}
	for child in node.children {
		if candidate := reader_find_candidate(child, depth + 1, mut visited) {
			if !found || candidate.score > best.score {
				best = candidate
				found = true
			}
		}
	}
	if !found { return none }
	return best
}

fn reader_normalize_text(text string) string {
	return text.split_any(' \t\r\n').filter(it != '').join(' ')
}

fn reader_collect_blocks(node &dom.Node, mut blocks []ReaderBlock, depth int) {
	if depth > reader_max_depth || blocks.len >= reader_max_blocks { return }
	if element := node.as_element() {
		if reader_skip_element(element) { return }
		name := element.local_name()
		if reader_is_heading_tag(name) {
			text := reader_normalize_text(element.descendant_text_content())
			if text != '' { blocks << ReaderBlock{ kind: .heading, text: text } }
			return
		}
		if reader_is_block_tag(name) {
			text := reader_normalize_text(element.descendant_text_content())
			if text != '' {
				kind := match name {
					'blockquote' { ReaderBlockKind.quote }
					'pre' { ReaderBlockKind.code }
					'li', 'dd', 'dt' { ReaderBlockKind.list }
					else { ReaderBlockKind.paragraph }
				}
				blocks << ReaderBlock{ kind: kind, text: text }
			}
			return
		}
	}
	for child in node.children {
		reader_collect_blocks(child, mut blocks, depth + 1)
	}
}

fn reader_article_title(document &dom.Document, blocks []ReaderBlock) string {
	title := reader_normalize_text(document.title())
	if title != '' { return title }
	for block in blocks {
		if block.kind == .heading { return block.text }
	}
	return 'Reader'
}

// Extract the page's main article text. Returns none when the document has no
// container with enough readable content, so the caller can report that reader
// mode is unavailable instead of showing navigation or a link list.
fn extract_reader_article(document &dom.Document) ?ReaderArticle {
	root := document.document_element() or { return none }
	mut visited := [0]
	candidate := reader_find_candidate(root.as_node(), 0, mut visited) or { return none }
	mut blocks := []ReaderBlock{}
	reader_collect_blocks(candidate.element.as_node(), mut blocks, 0)
	if blocks.len == 0 {
		text := reader_normalize_text(candidate.element.descendant_text_content())
		if text == '' { return none }
		blocks << ReaderBlock{ kind: .paragraph, text: text }
	}
	return ReaderArticle{
		title:  reader_article_title(document, blocks)
		blocks: blocks
	}
}

fn reader_theme_label(theme ReaderTheme) string {
	return match theme {
		.light { 'Light' }
		.sepia { 'Sepia' }
		.dark { 'Dark' }
	}
}

fn reader_spacing_label(spacing ReaderSpacing) string {
	return match spacing {
		.compact { 'Compact' }
		.normal { 'Normal' }
		.relaxed { 'Relaxed' }
	}
}

fn reader_palette(theme ReaderTheme) ReaderPalette {
	return match theme {
		.light {
			ReaderPalette{
				background: 0xffffff
				surface:    0xf0f1f3
				text:       0x1f2328
				muted:      0x57606a
			}
		}
		.sepia {
			ReaderPalette{
				background: 0xf4ecd8
				surface:    0xe9dfc6
				text:       0x3b3020
				muted:      0x6b5d43
			}
		}
		.dark {
			ReaderPalette{
				background: 0x1e1f22
				surface:    0x2b2d31
				text:       0xe6e6e6
				muted:      0xa0a4ab
			}
		}
	}
}

fn reader_line_height(font_size f64, spacing ReaderSpacing) f64 {
	scale := match spacing {
		.compact { 1.35 }
		.normal { 1.6 }
		.relaxed { 1.9 }
	}
	return font_size * scale
}

fn reader_paragraph_gap(line_height f64, spacing ReaderSpacing) f64 {
	gap := match spacing {
		.compact { 0.35 }
		.normal { 0.6 }
		.relaxed { 0.9 }
	}
	return line_height * gap
}

fn reader_block_font_size(kind ReaderBlockKind, font_size f64) f64 {
	return match kind {
		.heading { font_size * 1.4 }
		.code { font_size * 0.9 }
		else { font_size }
	}
}

fn reader_block_style(kind ReaderBlockKind, font_size f64, palette ReaderPalette) ui.TextStyle {
	base := ui.TextStyle{
		size:   math.round(font_size)
		color:  palette.text
		lines:  0
		valign: .top
	}
	return match kind {
		.heading { ui.TextStyle{ ...base, bold: true } }
		.quote { ui.TextStyle{ ...base, color: palette.muted } }
		.code { ui.TextStyle{ ...base, color: palette.muted } }
		else { base }
	}
}

fn (reader &ReaderUI) content_rows(width f64, minimum_font_size f64, palette ReaderPalette) []ui.Element {
	mut rows := []ui.Element{}
	font_size := math.max(reader.font_size, minimum_font_size)
	mut y := 0.0
	for index, block in reader.article.blocks {
		size := reader_block_font_size(block.kind, font_size)
		line_height := reader_line_height(size, reader.spacing)
		style := reader_block_style(block.kind, size, palette)
		lines := ui.wrap_text_to_width(block.text, style, width)
		height := f64(math.max(1, lines.len)) * line_height
		rows << ui.label('reader-block-${index}', block.text, ui.rect(0, y, width, height), style)
		y += height + reader_paragraph_gap(line_height, reader.spacing)
	}
	return rows
}

fn (app &BrowserApp) reader_overlay(width int, height int) []ui.Element {
	state := app.browser_ui()
	reader := state.reader or { return []ui.Element{} }
	// A navigation replaced the document the snapshot came from.
	if app.document == unsafe { nil } || app.document.unique_id() != reader.document_id {
		return []ui.Element{}
	}
	palette := reader_palette(reader.theme)
	panel_width := math.min(f64(width) - 32.0, 760.0)
	panel_height := math.min(f64(height) - 32.0, 640.0)
	if panel_width < 320.0 || panel_height < 280.0 { return []ui.Element{} }
	left := (f64(width) - panel_width) / 2.0
	top := (f64(height) - panel_height) / 2.0
	minimum_font_size := f64(browsersettings.current().minimum_font_size)
	font_size := math.max(reader.font_size, minimum_font_size)
	mut panel := []ui.Element{}
	panel << ui.label('reader-title', reader.article.title, ui.rect(24, 14, panel_width - 88, 32),
		ui.TextStyle{ size: 24, bold: true, color: palette.text })
	panel << ui.with_action(ui.button('reader-close-button', '×', ui.rect(panel_width - 48, 14, 30, 30),
		ui.BoxStyle{ transparent: true }, ui.TextStyle{ size: 20, color: palette.muted }), 'reader-close')
	panel << ui.with_action(ui.button('reader-font-decrease', 'A-', ui.rect(24, 52, 38, 26),
		ui.BoxStyle{ bg: palette.surface, radius: 6 }, ui.TextStyle{ size: 13, color: palette.text }), 'reader-font-decrease')
	panel << ui.label('reader-font-size', '${int(math.round(font_size))} px', ui.rect(68, 56, 64, 20),
		ui.TextStyle{ size: 12, color: palette.muted })
	panel << ui.with_action(ui.button('reader-font-increase', 'A+', ui.rect(136, 52, 38, 26),
		ui.BoxStyle{ bg: palette.surface, radius: 6 }, ui.TextStyle{ size: 13, color: palette.text }), 'reader-font-increase')
	for index, theme in [ReaderTheme.light, .sepia, .dark] {
		selected := reader.theme == theme
		x := 24.0 + f64(index) * 72.0
		panel << ui.with_action(ui.button('reader-theme-${index}', reader_theme_label(theme),
			ui.rect(x, 84, 64, 26), ui.BoxStyle{
			bg:     if selected { u32(0x2168d6) } else { palette.surface }
			radius: 6
		}, ui.TextStyle{ size: 12, color: if selected { u32(0xffffff) } else { palette.text } }), 'reader-theme-${index}')
	}
	for index, spacing in [ReaderSpacing.compact, .normal, .relaxed] {
		selected := reader.spacing == spacing
		x := 24.0 + f64(index) * 80.0
		panel << ui.with_action(ui.button('reader-spacing-${index}', reader_spacing_label(spacing),
			ui.rect(x, 116, 72, 26), ui.BoxStyle{
			bg:     if selected { u32(0x2168d6) } else { palette.surface }
			radius: 6
		}, ui.TextStyle{ size: 12, color: if selected { u32(0xffffff) } else { palette.text } }), 'reader-spacing-${index}')
	}
	panel << ui.view('reader-divider', ui.rect(24, 148, panel_width - 48, 1),
		ui.BoxStyle{ bg: palette.surface }, [])
	rows := reader.content_rows(panel_width - 48, minimum_font_size, palette)
	panel << ui.scroll('reader-content', ui.rect(24, 156, panel_width - 48, panel_height - 172),
		palette.background, rows)
	return [
		ui.view('reader-overlay', ui.rect(0, 0, width, height), ui.BoxStyle{ transparent: true }, [
			ui.with_action(ui.button('reader-dismiss', '', ui.rect(0, 0, width, height),
				ui.BoxStyle{ transparent: true }, ui.TextStyle{}), 'reader-close'),
			ui.view('reader-panel', ui.rect(left, top, panel_width, panel_height),
				ui.BoxStyle{ bg: palette.background, radius: 12 }, panel),
		]),
	]
}

fn (mut app BrowserApp) toggle_reader_mode() {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut state := app.browser_ui()
	if state.reader != none {
		state.reader = none
		state.version++
		app.refresh_browser_ui()
		return
	}
	if app.document == unsafe { nil } { return }
	article := extract_reader_article(app.document) or {
		app.status = 'Reader mode is not available on this page.'
		app.refresh_browser_ui()
		return
	}
	app.dismiss_browser_popup()
	state.reader = ReaderUI{
		article:     article
		document_id: app.document.unique_id()
		spacing:     .normal
	}
	state.version++
	app.refresh_browser_ui()
}

fn (mut app BrowserApp) reader_event(event string) {
	// The menu dispatches through the event pipeline, so the toggle action
	// shares the reader- prefix but must work with no panel open.
	if event == 'reader-toggle' {
		app.toggle_reader_mode()
		return
	}
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut state := app.browser_ui()
	mut reader := state.reader or { return }
	if event == 'reader-close' {
		state.reader = none
		state.version++
		app.refresh_browser_ui()
		return
	}
	if event == 'reader-font-decrease' {
		reader.font_size = math.max(reader_min_font_size, reader.font_size - 2)
	} else if event == 'reader-font-increase' {
		reader.font_size = math.min(reader_max_font_size, reader.font_size + 2)
	} else if event.starts_with('reader-theme-') {
		reader.theme = match event.all_after('reader-theme-') {
			'0' { ReaderTheme.light }
			'1' { ReaderTheme.sepia }
			'2' { ReaderTheme.dark }
			else { return }
		}
	} else if event.starts_with('reader-spacing-') {
		reader.spacing = match event.all_after('reader-spacing-') {
			'0' { ReaderSpacing.compact }
			'1' { ReaderSpacing.normal }
			'2' { ReaderSpacing.relaxed }
			else { return }
		}
	} else {
		return
	}
	state.reader = reader
	state.version++
	app.refresh_browser_ui()
}
