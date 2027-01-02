module devtools

import dom
import ui

const html_namespace = 'http://www.w3.org/1999/xhtml'

struct Sample {
	document &dom.Document
	html     &dom.Node
	head     &dom.Node
	body     &dom.Node
	main     &dom.Node
	para     &dom.Node
	image    &dom.Node
	comment  &dom.Node
	empty    &dom.Node
}

fn sample_element(document &dom.Document, name string) &dom.Node {
	element := document.create_element_ns(html_namespace, name) or { panic(err) }
	return element.as_node()
}

fn sample_append(parent &dom.Node, child &dom.Node) {
	mut target := unsafe { &dom.Node(parent) }
	target.append_child(child) or { panic(err) }
}

fn sample_attribute(node &dom.Node, name string, value string) {
	mut element := node.as_element() or { panic('not an element') }
	element.set_attribute_value(name, value)
}

// <html><head><title>Hello</title></head><body>
//   <main id="app" class="card wide"><p>…long text…</p><img src="a.png"></main>
//   <!-- note --><div></div></body></html>
fn sample() Sample {
	document := dom.Document.create(dom.url_about_blank())
	html := sample_element(document, 'html')
	head := sample_element(document, 'head')
	title := sample_element(document, 'title')
	body := sample_element(document, 'body')
	main := sample_element(document, 'main')
	para := sample_element(document, 'p')
	image := sample_element(document, 'img')
	empty := sample_element(document, 'div')
	comment := document.create_comment(' note ').as_node()
	sample_append(document.as_node(), html)
	sample_append(html, head)
	sample_append(head, title)
	sample_append(title, document.create_text_node('Hello').as_node())
	sample_append(html, body)
	sample_append(body, document.create_text_node('\n  ').as_node())
	sample_append(body, main)
	sample_attribute(main, 'id', 'app')
	sample_attribute(main, 'class', 'card wide')
	sample_append(main, para)
	sample_append(para, document.create_text_node('First line\nsecond   line').as_node())
	sample_append(main, image)
	sample_attribute(image, 'src', 'a.png')
	sample_append(body, comment)
	sample_append(body, empty)
	return Sample{
		document: document
		html:     html
		head:     head
		body:     body
		main:     main
		para:     para
		image:    image
		comment:  comment
		empty:    empty
	}
}

fn row_text(row Row) string {
	mut text := ''
	for segment in row.segments {
		text += segment.text
	}
	return '${'  '.repeat(row.depth)}${text}'
}

fn tree_text(tools &DevTools) []string {
	return tools.rows.map(row_text(it))
}

fn opened(s Sample) &DevTools {
	mut tools := &DevTools{
		open: true
	}
	tools.sync(s.document, 1)
	tools.rebuild(s.document)
	return tools
}

fn test_opens_with_html_and_body_expanded_and_body_selected() {
	s := sample()
	tools := opened(s)
	assert tools.selected == node_id(s.body)
	assert tree_text(tools) == [
		'<html>',
		'  <head>…</head>',
		'  <body>',
		'    <main id="app" class="card wide">…</main>',
		'    <!-- note -->',
		'    <div></div>',
		'  </body>',
		'</html>',
	]
	assert tools.rows[0].expandable && tools.rows[0].expanded
	assert tools.rows[1].expandable && !tools.rows[1].expanded
	assert tools.rows[6].kind == .close_tag
}

fn test_rows_inline_short_text_and_omit_void_closing_tags() {
	s := sample()
	mut tools := opened(s)
	tools.toggle(node_id(s.head))
	tools.toggle(node_id(s.main))
	tools.rebuild(s.document)
	tools.toggle(node_id(s.para))
	tools.rebuild(s.document)
	text := tree_text(tools)
	assert '    <title>Hello</title>' in text
	assert '        "First line second line"' in text
	assert '      <img src="a.png">' in text
	assert !text.any(it.contains('</img>'))
	title_row := tools.rows[tools.row_index(node_id(s.head)) + 1]
	assert !title_row.expandable
}

fn test_collapsing_an_ancestor_moves_the_selection_to_it() {
	s := sample()
	mut tools := opened(s)
	tools.toggle(node_id(s.main))
	tools.rebuild(s.document)
	tools.select(node_id(s.image))
	assert tools.selected == node_id(s.image)
	tools.toggle(node_id(s.main))
	assert tools.selected == node_id(s.main)
	tools.rebuild(s.document)
	assert tools.row_index(node_id(s.image)) < 0
}

fn test_keyboard_navigation_follows_rows() {
	s := sample()
	mut tools := opened(s)
	tools.select(node_id(s.main))
	assert tools.key('down')
	assert tools.selected == node_id(s.comment)
	assert tools.key('up')
	assert tools.selected == node_id(s.main)
	assert tools.key('right')
	tools.rebuild(s.document)
	assert tools.expanded[node_id(s.main)] or { false }
	assert tools.key('right')
	assert tools.selected == node_id(s.para)
	assert tools.key('left')
	assert tools.selected == node_id(s.main)
	assert tools.key('left')
	tools.rebuild(s.document)
	assert !(tools.expanded[node_id(s.main)] or { false })
	assert tools.key('home')
	assert tools.selected == node_id(s.html)
	assert !tools.key('x')
}

fn test_reveal_expands_ancestors_and_survives_rebuild() {
	s := sample()
	mut tools := opened(s)
	assert tools.reveal_node(s.image)
	tools.rebuild(s.document)
	assert tools.selected == node_id(s.image)
	assert tools.row_index(node_id(s.image)) > 0
	assert tools.reveal
	assert tools.breadcrumbs().map(node_label(it)) == ['html', 'body', 'main#app.card.wide', 'img']
}

fn test_attribute_edits_reach_the_dom() {
	s := sample()
	mut tools := opened(s)
	id := node_id(s.main)
	assert tools.set_attribute(id, 'data-state', 'ready')
	element := s.main.as_element() or { panic('main') }
	assert element.get_attribute('data-state') or { '' } == 'ready'
	assert tools.set_attribute(id, 'class', 'card')
	assert tools.remove_attribute(id, 'id')
	tools.rebuild(s.document)
	assert tree_text(tools)[3] == '    <main class="card" data-state="ready">…</main>'
	assert !tools.set_attribute(id, '  ', 'x')
	assert tools.error == 'Enter an attribute name'
	assert !tools.set_attribute(id, 'bad name', 'x')
	assert tools.error != ''
}

fn test_delete_selects_next_then_previous_sibling_then_parent() {
	s := sample()
	mut tools := opened(s)
	assert tools.delete(node_id(s.comment))
	assert tools.selected == node_id(s.empty)
	assert s.comment.parent() == none
	tools.rebuild(s.document)
	assert tools.delete(node_id(s.empty))
	assert tools.selected == node_id(s.main)
	tools.rebuild(s.document)
	assert tools.delete(node_id(s.main))
	assert tools.selected == node_id(s.body)
	tools.rebuild(s.document)
	assert tree_text(tools) == ['<html>', '  <head>…</head>', '  <body></body>', '</html>']
	assert !tools.delete(node_id(s.document.as_node()))
}

fn test_text_editor_replaces_character_data() {
	s := sample()
	mut tools := opened(s)
	tools.toggle(node_id(s.main))
	tools.rebuild(s.document)
	tools.toggle(node_id(s.para))
	tools.rebuild(s.document)
	text := s.para.first_child() or { panic('text') }
	assert tools.begin_edit(node_id(text), .text)
	tools.rebuild(s.document)
	editor_index := tools.row_index(node_id(text))
	assert tools.rows[editor_index].kind == .editor
	assert tools.row_extent(tools.rows[editor_index]) > row_height
	assert tools.row_at(tools.row_top(editor_index) + 30) == editor_index
	assert tools.row_at(tools.row_top(editor_index + 1) + 1) == editor_index + 1
	assert tools.apply_edit('Edited')
	assert text.text_content() or { '' } == 'Edited'
	assert tools.editor == none
	// The document element cannot be replaced from markup.
	assert !tools.begin_edit(node_id(s.html), .html)
	assert tools.error.contains('document element')
	assert !tools.begin_edit(node_id(s.main), .text)
}

fn test_navigation_resets_per_document_state() {
	s := sample()
	mut tools := opened(s)
	tools.toggle(node_id(s.main))
	assert !tools.sync(s.document, 1)
	assert tools.sync(s.document, 2)
	assert !(tools.expanded[node_id(s.main)] or { false })
	other := sample()
	assert tools.sync(other.document, 2)
	tools.rebuild(other.document)
	assert tools.node(node_id(s.main)) == none
	assert tools.selected == node_id(other.body)
}

fn test_actions_round_trip() {
	assert action('close', 0, '') == 'devtools:close'
	assert action('select', 42, '') == 'devtools:select:42'
	parsed := parse_action(action('attr-set', 7, 'xlink:href')) or { panic('parse') }
	assert parsed.verb == 'attr-set' && parsed.node == 7 && parsed.arg == 'xlink:href'
	assert (parse_action('devtools:pick') or { panic('pick') }).verb == 'pick'
	assert parse_action('find-bar:1:next') == none
}

fn test_click_detects_double_clicks_on_the_same_row() {
	mut tools := &DevTools{}
	assert !tools.click(5, 0)
	assert tools.click(5, double_click_ns - 1)
	assert !tools.click(5, double_click_ns)
	assert !tools.click(6, double_click_ns + 1)
	assert !tools.click(5, double_click_ns * 4)
}

fn test_pane_height_keeps_part_of_the_document_visible() {
	assert pane_height(300, 900) == 300
	assert pane_height(10, 900) == min_height
	assert pane_height(2000, 900) == 900 - min_document_height
	assert pane_height(300, 100) == min_height
}

fn test_shorten_collapses_whitespace() {
	assert shorten('  a \n\t b  ', 10) == 'a b'
	assert shorten('abcdef', 3) == 'abc…'
	assert collapse_whitespace('  a \n\t\r\f\v b  ') == ' a b '
	assert collapse_whitespace('first\n\tsecond\v  third') == 'first second third'
}

fn assert_row_segments_do_not_truncate_or_overlap(pane ui.Element, row Row) {
	metrics := mono_metrics()
	row_el := find_element(pane, row.key()) or { panic('missing row ${row.key()}') }
	mut prev_x := row_text_x(row)
	mut prev_advance := 0.0
	mut rightmost := row_text_x(row)
	for index, segment in row.segments {
		label_el := find_element(row_el, '${row.key()}-${index}') or {
			panic('missing segment ${index} of ${row.key()}')
		}
		assert label_el.text == segment.text
		measured := ui.measure_text_width(segment.text, label_el.text_style)
		assert label_el.frame.width >= measured
		if index == 0 {
			assert label_el.frame.x == row_text_x(row)
		} else {
			assert label_el.frame.x >= prev_x + prev_advance
		}
		edge := label_el.frame.x + label_el.frame.width
		if edge > rightmost {
			rightmost = edge
		}
		prev_x = label_el.frame.x
		prev_advance = metrics.segment_advance(segment.text)
	}
	assert row_el.frame.width >= rightmost
}

fn test_elements_tree_does_not_truncate_long_attributes_text_comments_or_doctype() {
	document := dom.Document.create(dom.url_about_blank())
	mut doctype := dom.DocumentType.create(document)
	long_public := '-//W3C//DTD HTML 4.01 Transitional//' + 'EN/'.repeat(50)
	long_system := 'https://example.invalid/dtd/' + 'segment/'.repeat(25) + 'loose.dtd'
	doctype.set_name('html')
	doctype.set_public_id(long_public)
	doctype.set_system_id(long_system)
	html := sample_element(document, 'html')
	body := sample_element(document, 'body')
	link := sample_element(document, 'a')
	para := sample_element(document, 'p')
	short_span := sample_element(document, 'span')
	long_href := 'https://example.invalid/path/' + 'abcdefghij'.repeat(18) + '/end'
	long_title := '  part one\n\t\v' + 'word '.repeat(35) + 'tail  '
	expected_title := 'part one ' + 'word '.repeat(35) + 'tail'
	long_text := '  intro\n\t' + 'paragraph '.repeat(26) + 'finish  '
	expected_text := 'intro ' + 'paragraph '.repeat(26) + 'finish'
	long_comment := ' leading\n\t' + 'comment '.repeat(32) + 'ending '
	expected_comment := ' leading ' + 'comment '.repeat(32) + 'ending '
	sample_attribute(link, 'href', long_href)
	sample_attribute(link, 'data-title', long_title)
	sample_append(document.as_node(), doctype.as_node())
	sample_append(document.as_node(), html)
	sample_append(html, body)
	sample_append(body, link)
	sample_append(body, para)
	sample_append(para, document.create_text_node(long_text).as_node())
	sample_append(body, short_span)
	sample_append(short_span, document.create_text_node('short inline text').as_node())
	comment := document.create_comment(long_comment).as_node()
	sample_append(body, comment)

	mut tools := &DevTools{
		open: true
	}
	tools.sync(document, 1)
	tools.rebuild(document)

	// Long single text child still stays expandable (> inline_text_limit),
	// while short text stays inline on its element's row.
	para_row_collapsed := tools.rows[tools.row_index(node_id(para))]
	assert para_row_collapsed.expandable && !para_row_collapsed.expanded
	assert row_text(para_row_collapsed) == '    <p>…</p>'
	span_row := tools.rows[tools.row_index(node_id(short_span))]
	assert !span_row.expandable
	assert row_text(span_row) == '    <span>short inline text</span>'

	tools.toggle(node_id(para))
	tools.rebuild(document)

	doctype_row := tools.rows[tools.row_index(node_id(doctype.as_node()))]
	expected_doctype := '<!DOCTYPE html PUBLIC "${long_public}" "${long_system}">'
	assert row_text(doctype_row) == expected_doctype
	assert !row_text(doctype_row).contains('…')

	link_row := tools.rows[tools.row_index(node_id(link))]
	expected_link := '    <a href="${long_href}" data-title="${expected_title}"></a>'
	assert row_text(link_row) == expected_link
	assert !row_text(link_row).contains('…')

	text_node := para.first_child() or { panic('missing text child') }
	text_row := tools.rows[tools.row_index(node_id(text_node))]
	assert row_text(text_row) == '      "${expected_text}"'
	assert !row_text(text_row).contains('…')

	comment_row := tools.rows[tools.row_index(node_id(comment))]
	assert row_text(comment_row) == '    <!--${expected_comment}-->'
	assert !row_text(comment_row).contains('…')

	// Tree enables horizontal scrolling and sizes every row & label using
	// backend text metrics so labels never truncate or overlap.
	pane := tools.elements(ui.rect(0, 500, 900, 300))
	l := layout(900, 300)
	tree := find_element(pane, tree_id) or { panic('tree') }
	assert tree.scroll_mode == .both
	expected_width := row_content_width(link_row)
	assert expected_width > l.tree_width
	link_el := find_element(pane, link_row.key()) or { panic('link element') }
	assert link_el.frame.width >= expected_width
	assert link_el.accessibility_label == '<a href="${long_href}" data-title="${expected_title}"></a>'
	// Short prefix labels stay sized to their own text rather than spanning the full row.
	tag_label := find_element(link_el, '${link_row.key()}-0') or { panic('missing tag label') }
	assert tag_label.frame.width < link_el.frame.width / 2
	assert_row_segments_do_not_truncate_or_overlap(pane, doctype_row)
	assert_row_segments_do_not_truncate_or_overlap(pane, link_row)
	assert_row_segments_do_not_truncate_or_overlap(pane, text_row)
	assert_row_segments_do_not_truncate_or_overlap(pane, comment_row)

	// Breadcrumb labels remain bounded by node_label's shorten limit.
	sample_attribute(link, 'id', 'very-long-id-' + 'x'.repeat(80))
	assert node_label(link).ends_with('…')
	assert node_label(link).runes().len == 61
}

fn test_elements_tree_utf8_cjk_symbols_and_combining_marks_do_not_truncate_or_overlap() {
	document := dom.Document.create(dom.url_about_blank())
	html := sample_element(document, 'html')
	body := sample_element(document, 'body')
	div := sample_element(document, 'div')
	long_accented := 'e\u0301'.repeat(130)
	long_cjk_symbols := '漢⚡✅⭐'.repeat(40)
	long_utf8_text := '日本語の長いテキスト🚀⚡✅e\u0301'.repeat(20)
	sample_attribute(div, 'data-accent', long_accented)
	sample_attribute(div, 'data-symbols', long_cjk_symbols)
	sample_append(document.as_node(), html)
	sample_append(html, body)
	sample_append(body, div)
	sample_append(div, document.create_text_node(long_utf8_text).as_node())

	mut tools := &DevTools{
		open: true
	}
	tools.sync(document, 1)
	tools.rebuild(document)
	tools.toggle(node_id(div))
	tools.rebuild(document)

	div_row := tools.rows[tools.row_index(node_id(div))]
	expected_div := '    <div data-accent="${long_accented}" data-symbols="${long_cjk_symbols}">'
	assert row_text(div_row) == expected_div
	assert !row_text(div_row).contains('…')

	text_node := div.first_child() or { panic('missing utf8 text') }
	text_row := tools.rows[tools.row_index(node_id(text_node))]
	assert row_text(text_row) == '      "${long_utf8_text}"'
	assert !row_text(text_row).contains('…')

	pane := tools.elements(ui.rect(0, 500, 900, 300))
	div_el := find_element(pane, div_row.key()) or { panic('div element') }
	text_el := find_element(pane, text_row.key()) or { panic('text element') }
	assert div_el.frame.width >= row_content_width(div_row)
	assert text_el.frame.width >= row_content_width(text_row)
	assert_row_segments_do_not_truncate_or_overlap(pane, div_row)
	assert_row_segments_do_not_truncate_or_overlap(pane, text_row)
}

fn find_element(element ui.Element, id string) ?ui.Element {
	if element.id == id {
		return element
	}
	for child in element.children {
		if found := find_element(child, id) {
			return found
		}
	}
	return none
}

fn test_elements_declare_tree_sidebar_and_editor() {
	s := sample()
	mut tools := opened(s)
	tools.picking = true
	pane := tools.elements(ui.rect(0, 500, 1000, 300))
	assert pane.id == 'devtools'
	picker := find_element(pane, 'devtools-pick') or { panic('picker') }
	assert picker.action_id == 'devtools:pick' && picker.accessibility_value == 'on'
	tree := find_element(pane, tree_id) or { panic('tree') }
	assert tree.children.len == tools.rows.len
	body_row := find_element(pane, 'devtools-row-${node_id(s.body)}') or { panic('body row') }
	assert body_row.action_id == action('select', node_id(s.body), '')
	assert body_row.accessibility_value == 'selected'
	assert body_row.menu.any(it.id == action('delete', node_id(s.body), ''))
	assert find_element(pane, 'devtools-row-${node_id(s.body)}-end') != none
	main_toggle := find_element(pane, 'devtools-row-${node_id(s.main)}-toggle') or { panic('toggle') }
	assert main_toggle.action_id == action('toggle', node_id(s.main), '')
	tools.select(node_id(s.main))
	assert tools.sidebar == .styles
	tools.sidebar = .attributes
	pane2 := tools.elements(ui.rect(0, 500, 1000, 300))
	class_field := find_element(pane2, attribute_value_id(node_id(s.main), 1)) or { panic('class field') }
	assert class_field.text == 'card wide'
	assert class_field.submit_id == action('attr-set', node_id(s.main), 'class')
	assert find_element(pane2, new_attribute_name_id(node_id(s.main))) != none
	crumbs := find_element(pane2, 'devtools-breadcrumbs') or { panic('crumbs') }
	assert crumbs.children.len == 3
	assert tools.begin_edit(node_id(s.comment), .text)
	tools.rebuild(s.document)
	pane3 := tools.elements(ui.rect(0, 500, 1000, 300))
	editor := find_element(pane3, editor_id) or { panic('editor') }
	assert editor.text == ' note '
	assert find_element(pane3, 'devtools-editor-apply') != none
	// Narrow windows drop the sidebar width proportionally.
	assert layout(500, 300).sidebar_width == 200
}

fn styled_tools(s Sample) &DevTools {
	mut tools := opened(s)
	tools.select(node_id(s.main))
	mut rules := [
		StyleRule{
			selector:     'element.style'
			origin:       .inline
			declarations: parse_declarations('color: red')
		},
		StyleRule{
			selector:     '.card'
			source:       'style.css'
			origin:       .author
			declarations: parse_declarations('color: blue; border: 1px solid')
		},
		StyleRule{
			selector:     'main'
			source:       'user agent stylesheet'
			origin:       .user_agent
			declarations: parse_declarations('display: block')
		},
	]
	mark_overridden(mut rules)
	tools.styles = StyleSnapshot{
		node:     node_id(s.main)
		rules:    rules
		computed: [ComputedProperty{'display', 'block'}, ComputedProperty{'margin-top', '8px'}]
		box:      BoxModel{
			margin:  [8.0, 0, 8, 0]
			border:  [1.0, 1, 1, 1]
			padding: [0.0, 0, 0, 0]
			width:   300
			height:  40
		}
	}
	return tools
}

fn test_styles_tab_shows_editable_author_rules_and_read_only_user_agent_rules() {
	s := sample()
	mut tools := styled_tools(s)
	id := node_id(s.main)
	pane := tools.elements(ui.rect(0, 500, 1000, 400))
	tab := find_element(pane, 'devtools-sidebar-tab-styles') or { panic('styles tab') }
	assert tab.accessibility_value == 'selected'
	assert tab.action_id == action('sidebar', 0, 'styles')
	inline_color := find_element(pane, style_value_id(id, 0, 0)) or { panic('inline field') }
	assert inline_color.text == 'red'
	assert inline_color.submit_id == action('style-set', id, '0:color')
	author_color := find_element(pane, style_value_id(id, 1, 0)) or { panic('author field') }
	assert author_color.text == 'blue'
	struck := find_element(pane, 'devtools-style-name-1-0') or { panic('author name') }
	assert struck.text_style.strikethrough
	assert find_element(pane, style_value_id(id, 2, 0)) == none
	ua := find_element(pane, 'devtools-style-value-2-0') or { panic('ua value') }
	assert ua.text == 'block;'
	assert find_element(pane, new_style_name_id(id)) != none
	source := find_element(pane, 'devtools-style-source-1') or { panic('source') }
	assert source.text == 'style.css'
}

fn test_computed_tab_shows_box_model_and_filtered_values() {
	s := sample()
	mut tools := styled_tools(s)
	tools.sidebar = .computed
	tools.computed_filter = 'margin'
	pane := tools.elements(ui.rect(0, 500, 1000, 400))
	size := find_element(pane, 'devtools-box-size') or { panic('box size') }
	assert size.text == '300 × 40'
	top := find_element(pane, 'devtools-box-margin-top') or { panic('margin top') }
	assert top.text == '8'
	assert (find_element(pane, 'devtools-box-padding-left') or { panic('padding') }).text == '-'
	filter := find_element(pane, computed_filter_id) or { panic('filter') }
	assert filter.action_id == action('computed-filter', 0, '')
	name := find_element(pane, 'devtools-computed-name-0') or { panic('computed row') }
	assert name.text == 'margin-top'
	assert find_element(pane, 'devtools-computed-name-1') == none
	// Non-elements keep their text editor whichever tab is chosen.
	tools.select(node_id(s.comment))
	comment_pane := tools.elements(ui.rect(0, 500, 1000, 400))
	assert find_element(comment_pane, 'devtools-edit-text') != none
}

fn test_undo_and_redo_attribute_delete_and_text_edits() {
	s := sample()
	mut tools := opened(s)
	main_id := node_id(s.main)
	element := s.main.as_element() or { panic('main') }
	assert !tools.undo() && !tools.redo()
	assert tools.set_attribute(main_id, 'data-state', 'ready')
	assert tools.set_attribute(main_id, 'class', 'card')
	assert tools.remove_attribute(main_id, 'id')
	assert tools.undo()
	assert element.get_attribute('id') or { '' } == 'app'
	assert tools.undo()
	assert element.get_attribute('class') or { '' } == 'card wide'
	assert tools.undo()
	assert element.get_attribute('data-state') == none
	assert !tools.undo()
	assert tools.redo()
	assert element.get_attribute('data-state') or { '' } == 'ready'
	// A new edit discards what could be redone.
	assert tools.set_attribute(main_id, 'title', 'Main')
	assert !tools.redo()
	// Deleted nodes return to their place, selected.
	tools.rebuild(s.document)
	assert tools.delete(node_id(s.comment))
	assert s.comment.parent() == none
	assert tools.undo()
	assert voidptr(s.comment.parent() or { panic('detached') }) == voidptr(s.body)
	assert voidptr(s.comment.next_sibling() or { panic('no sibling') }) == voidptr(s.empty)
	assert tools.selected == node_id(s.comment)
	assert tools.redo()
	assert s.comment.parent() == none
	assert tools.selected == node_id(s.empty)
	// Text edits restore the previous data.
	tools.rebuild(s.document)
	tools.toggle(main_id)
	tools.rebuild(s.document)
	tools.toggle(node_id(s.para))
	tools.rebuild(s.document)
	text := s.para.first_child() or { panic('text') }
	assert tools.begin_edit(node_id(text), .text)
	assert tools.apply_edit('Edited')
	assert tools.undo()
	assert text.text_content() or { '' } == 'First line\nsecond   line'
	assert tools.redo()
	assert text.text_content() or { '' } == 'Edited'
	// Navigation drops the history.
	assert tools.sync(s.document, 99)
	assert !tools.undo()
}

fn test_console_panel_lists_messages_and_prompt() {
	s := sample()
	mut tools := opened(s)
	tools.panel = .console
	tools.add_console(.input, '1 + 1')
	tools.add_console(.result, '2')
	tools.add_console(.error, 'Uncaught ReferenceError: nope')
	pane := tools.elements(ui.rect(0, 500, 1000, 300))
	assert find_element(pane, tree_id) == none
	assert find_element(pane, 'devtools-sidebar-pane') == none
	list := find_element(pane, console_list_id) or { panic('console list') }
	assert list.children.len == 3
	error_text := find_element(pane, 'devtools-console-text-2') or { panic('error row') }
	assert error_text.text == 'Uncaught ReferenceError: nope'
	assert (find_element(pane, 'devtools-console-prefix-0') or { panic('prefix') }).text == '›'
	prompt := find_element(pane, console_input_id) or { panic('prompt') }
	assert prompt.submit_id == action('console-run', 0, '')
	tab := find_element(pane, 'devtools-tab-console') or { panic('tab') }
	assert tab.accessibility_value == 'selected' && tab.action_id == action('panel', 0, 'console')
	clear := find_element(pane, 'devtools-console-clear') or { panic('clear') }
	assert !clear.hidden
	assert tools.console_content_height(1000) == 2 + 3 * 21
	tools.panel = .elements
	elements_pane := tools.elements(ui.rect(0, 500, 1000, 300))
	assert find_element(elements_pane, console_list_id) == none
	assert (find_element(elements_pane, 'devtools-console-clear') or { panic('clear') }).hidden
}

fn test_search_finds_markup_text_and_selector_matches() {
	s := sample()
	mut tools := opened(s)
	tools.open_search()
	tools.search(s.document, 'CARD', []&dom.Node{})
	assert tools.search_results == [node_id(s.main)]
	assert tools.search_status() == '1 of 1'
	assert tools.selected == node_id(s.main)
	// Short text shown on its element's row finds that element.
	tools.search(s.document, 'hello', []&dom.Node{})
	title := s.head.first_child() or { panic('title') }
	assert tools.search_results == [node_id(title)]
	tools.rebuild(s.document)
	assert tools.row_index(node_id(title)) >= 0
	// Selector matches join text matches, in tree order.
	tools.search(s.document, 'note', [s.image, s.empty])
	assert tools.search_results == [node_id(s.image), node_id(s.comment), node_id(s.empty)]
	assert tools.search_step(true) && tools.selected == node_id(s.comment)
	assert tools.search_step(true) && tools.selected == node_id(s.empty)
	assert tools.search_step(true) && tools.selected == node_id(s.image)
	assert tools.search_step(false) && tools.selected == node_id(s.empty)
	tools.rebuild(s.document)
	pane := tools.elements(ui.rect(0, 500, 1000, 300))
	assert find_element(pane, 'devtools-breadcrumbs') == none
	bar := find_element(pane, search_id) or { panic('search field') }
	assert bar.text == 'note' && bar.submit_id == action('search-next', 0, '')
	assert (find_element(pane, 'devtools-search-status') or { panic('status') }).text == '3 of 3'
	image_row := find_element(pane, 'devtools-row-${node_id(s.image)}') or { panic('image row') }
	assert !image_row.box.transparent
	tools.search(s.document, 'zzz', []&dom.Node{})
	assert tools.search_status() == 'No matches' && !tools.search_step(true)
	tools.close_search()
	assert !tools.search_open && tools.search_status() == ''
	assert find_element(tools.elements(ui.rect(0, 500, 1000, 300)), 'devtools-breadcrumbs') != none
}
