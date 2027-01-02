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

fn find_in_elements(elements []ui.Element, id string) ?ui.Element {
	for element in elements {
		if found := find_element(element, id) {
			return found
		}
	}
	return none
}

fn test_styles_empty_inline_rule_fits_property_placeholder() {
	s := sample()
	mut tools := opened(s)
	id := node_id(s.body)
	tools.select(id)
	tools.styles = StyleSnapshot{
		node:  id
		rules: [
			StyleRule{
				selector:     'element.style'
				origin:       .inline
				declarations: []StyleDeclaration{}
			},
		]
	}
	pane := tools.elements(ui.rect(0, 500, 1000, 400))
	name_input := find_element(pane, new_style_name_id(id)) or { panic('missing new style name') }
	value_input := find_element(pane, new_style_value_id(id)) or { panic('missing new style value') }
	add_button := find_element(pane, 'devtools-style-add') or { panic('missing add button') }
	placeholder_w := ui.measure_text_width('property', name_input.text_style)
	// Account for ui.text_input's inner viewport (frame.width - padding_left - 8).
	name_inner_w := name_input.frame.width - name_input.padding_left - 8.0
	value_placeholder_w := ui.measure_text_width('value', value_input.text_style)
	value_inner_w := value_input.frame.width - value_input.padding_left - 8.0
	assert name_inner_w >= placeholder_w
	assert value_inner_w >= value_placeholder_w
	assert name_input.frame.x + name_input.frame.width < value_input.frame.x
	assert value_input.frame.width >= style_min_value_width
	assert value_input.frame.x + value_input.frame.width <= add_button.frame.x
}

fn test_styles_pane_fits_common_and_long_property_names() {
	s := sample()
	mut tools := opened(s)
	id := node_id(s.main)
	tools.select(id)
	tools.styles = StyleSnapshot{
		node:  id
		rules: [
			StyleRule{
				selector:     'element.style'
				origin:       .inline
				declarations: parse_declarations('margin: 8px; font-family: sans-serif; background-color: #fff')
			},
			StyleRule{
				selector:     '.panel'
				source:       'theme.css'
				origin:       .author
				declarations: parse_declarations('border-bottom-color: #ccc; grid-template-columns: 1fr 2fr')
			},
			StyleRule{
				selector:     'main'
				source:       'user agent stylesheet'
				origin:       .user_agent
				declarations: parse_declarations('background-color: transparent; grid-template-columns: none')
			},
		]
	}
	pane := tools.elements(ui.rect(0, 500, 1000, 400))
	for index, expected in ['margin', 'font-family', 'background-color'] {
		label := find_element(pane, 'devtools-style-name-0-${index}') or {
			panic('missing label ${index}')
		}
		assert label.text == '${expected}:'
		assert label.tooltip == expected
		assert label.frame.width >= ui.measure_text_width(label.text, label.text_style)
		value_input := find_element(pane, style_value_id(id, 0, index)) or {
			panic('missing value ${index}')
		}
		remove_button := find_element(pane, 'devtools-style-remove-0-${index}') or {
			panic('missing remove ${index}')
		}
		assert label.frame.x + label.frame.width < value_input.frame.x
		assert value_input.frame.width >= style_min_value_width
		assert value_input.frame.x + value_input.frame.width <= remove_button.frame.x
	}
	for index, expected in ['border-bottom-color', 'grid-template-columns'] {
		label := find_element(pane, 'devtools-style-name-1-${index}') or {
			panic('missing author label ${expected}')
		}
		assert label.text == '${expected}:'
		assert label.frame.width >= ui.measure_text_width(label.text, label.text_style)
		value_input := find_element(pane, style_value_id(id, 1, index)) or {
			panic('missing author value ${expected}')
		}
		remove_button := find_element(pane, 'devtools-style-remove-1-${index}') or {
			panic('missing author remove ${expected}')
		}
		assert label.frame.x + label.frame.width < value_input.frame.x
		assert value_input.frame.width >= style_min_value_width
		assert value_input.frame.x + value_input.frame.width <= remove_button.frame.x
	}
	// Read-only user-agent rules fit long property names and give values the full right edge.
	sidebar_content_width := layout(1000, 400).sidebar_width - 1.0
	for index, expected in ['background-color', 'grid-template-columns'] {
		ua_label := find_element(pane, 'devtools-style-name-2-${index}') or {
			panic('missing ua label ${expected}')
		}
		ua_value := find_element(pane, 'devtools-style-value-2-${index}') or {
			panic('missing ua value ${expected}')
		}
		assert ua_label.frame.width >= ui.measure_text_width(ua_label.text, ua_label.text_style)
		assert ua_label.frame.x + ua_label.frame.width < ua_value.frame.x
		assert ua_value.frame.width == sidebar_content_width - ua_value.frame.x - 12.0
		assert ua_value.frame.width >= style_min_value_width
	}
}

fn test_computed_tab_fits_property_names_and_handles_narrow_widths() {
	s := sample()
	mut tools := opened(s)
	id := node_id(s.main)
	tools.select(id)
	tools.sidebar = .computed
	tools.styles = StyleSnapshot{
		node:     id
		computed: [
			ComputedProperty{'font-family', 'sans-serif'},
			ComputedProperty{'background-color', 'rgb(255, 255, 255)'},
			ComputedProperty{'grid-template-columns', '100px 200px'},
		]
	}
	pane := tools.elements(ui.rect(0, 500, 1000, 400))
	for index, expected in ['font-family', 'background-color', 'grid-template-columns'] {
		name_label := find_element(pane, 'devtools-computed-name-${index}') or {
			panic('missing computed name ${expected}')
		}
		value_label := find_element(pane, 'devtools-computed-value-${index}') or {
			panic('missing computed value ${expected}')
		}
		assert name_label.text == expected
		assert name_label.frame.width >= ui.measure_text_width(name_label.text, name_label.text_style)
		assert name_label.frame.x + name_label.frame.width < value_label.frame.x
		assert value_label.frame.width >= style_min_value_width
	}
	// Narrow and degenerate widths keep non-negative, non-overlapping frames.
	narrow_children := tools.computed_content(199)
	narrow_name := find_in_elements(narrow_children, 'devtools-computed-name-2') or {
		panic('missing narrow computed name')
	}
	narrow_value := find_in_elements(narrow_children, 'devtools-computed-value-2') or {
		panic('missing narrow computed value')
	}
	assert narrow_name.frame.x + narrow_name.frame.width < narrow_value.frame.x
	assert narrow_value.frame.width >= style_min_value_width

	tiny_children := tools.computed_content(20)
	tiny_filter := find_in_elements(tiny_children, computed_filter_id) or {
		panic('missing tiny computed filter')
	}
	tiny_name := find_in_elements(tiny_children, 'devtools-computed-name-0') or {
		panic('missing tiny computed name')
	}
	tiny_value := find_in_elements(tiny_children, 'devtools-computed-value-0') or {
		panic('missing tiny computed value')
	}
	assert tiny_filter.frame.width >= 0
	assert tiny_name.frame.width >= 0 && tiny_value.frame.width >= 0
	assert tiny_name.frame.x + tiny_name.frame.width <= tiny_value.frame.x
}

fn test_styles_pane_handles_narrow_wide_and_extreme_sidebar_widths() {
	s := sample()
	mut tools := opened(s)
	id := node_id(s.main)
	tools.select(id)
	tools.styles = StyleSnapshot{
		node:  id
		rules: [
			StyleRule{
				selector:     'element.style'
				origin:       .inline
				declarations: []StyleDeclaration{}
			},
			StyleRule{
				selector:     '.long'
				origin:       .author
				declarations: parse_declarations('border-bottom-left-radius: 4px; --very-long-custom-design-token-property-name: blue')
			},
		]
	}
	// Narrow window (500px -> 200px sidebar -> 199px content width):
	// placeholder still fits and ultra-long names do not crush the value field.
	narrow_pane := tools.elements(ui.rect(0, 500, 500, 300))
	narrow_new_name := find_element(narrow_pane, new_style_name_id(id)) or {
		panic('missing narrow new name')
	}
	narrow_new_value := find_element(narrow_pane, new_style_value_id(id)) or {
		panic('missing narrow new value')
	}
	narrow_add := find_element(narrow_pane, 'devtools-style-add') or { panic('missing narrow add') }
	assert narrow_new_name.frame.width - narrow_new_name.padding_left - 8.0 >= ui.measure_text_width('property',
		narrow_new_name.text_style)
	assert narrow_new_value.frame.width >= style_min_value_width
	assert narrow_new_value.frame.x + narrow_new_value.frame.width <= narrow_add.frame.x

	narrow_long_value := find_element(narrow_pane, style_value_id(id, 1, 1)) or {
		panic('missing narrow long value')
	}
	narrow_long_remove := find_element(narrow_pane, 'devtools-style-remove-1-1') or {
		panic('missing narrow long remove')
	}
	assert narrow_long_value.frame.width >= style_min_value_width
	assert narrow_long_value.frame.x + narrow_long_value.frame.width <= narrow_long_remove.frame.x

	// Wide sidebar gives long standard properties room without truncation.
	wide_children := tools.styles_content(id, 480)
	wide_radius := find_in_elements(wide_children, 'devtools-style-name-1-0') or {
		panic('missing wide radius')
	}
	wide_radius_value := find_in_elements(wide_children, style_value_id(id, 1, 0)) or {
		panic('missing wide radius value')
	}
	assert wide_radius.frame.width >= ui.measure_text_width(wide_radius.text, wide_radius.text_style)
	assert wide_radius_value.frame.width > 100

	// Degenerate very narrow width produces non-negative, non-overlapping frames.
	tiny_children := tools.styles_content(id, 80)
	tiny_name := find_in_elements(tiny_children, new_style_name_id(id)) or {
		panic('missing tiny new name')
	}
	tiny_value := find_in_elements(tiny_children, new_style_value_id(id)) or {
		panic('missing tiny new value')
	}
	tiny_add := find_in_elements(tiny_children, 'devtools-style-add') or { panic('missing tiny add') }
	assert tiny_name.frame.width >= 0 && tiny_value.frame.width >= 0
	assert tiny_value.frame.x + tiny_value.frame.width <= tiny_add.frame.x
}

fn test_dom_tree_segments_fit_without_truncation_or_overlap() {
	s := sample()
	sample_attribute(s.body, 'data-user', 'alice')
	sample_attribute(s.body, 'class', 'active')
	sample_attribute(s.main, 'data-payload', 'abcdefghijklmnopqrstuvwxyz0123456789-abcdefghijklmnopqrstuvwxyz0123456789')
	mut tools := opened(s)
	l := layout(1000, 300)
	pane := tools.elements(ui.rect(0, 500, 1000, 300))
	body_key := 'devtools-row-${node_id(s.body)}'
	body_row := find_element(pane, body_key) or { panic('missing body row') }
	mut segments := []ui.Element{}
	for child in body_row.children {
		if child.id.starts_with('${body_key}-') && child.id != '${body_key}-toggle' {
			segments << child
		}
	}
	assert segments.len >= 4
	assert segments[0].text == '<body'
	assert segments[1].text == ' data-user'
	inset := mono_label_inset(mono_style(color_text))
	mut expected_x := segments[0].frame.x
	for seg in segments {
		measured := ui.measure_text_width(seg.text, seg.text_style)
		// Every segment label must be wide enough to avoid ellipsis truncation.
		assert seg.frame.width >= measured
		// Segments must start flush at the previous segment's glyph advance without overlap.
		assert seg.frame.x >= expected_x - 0.001 && seg.frame.x <= expected_x + 0.001
		assert seg.frame.x + seg.frame.width <= body_row.frame.width
		expected_x += measured - inset
	}
	// Long rows expand tree content_width beyond l.tree_width so the final segment is not clipped.
	main_key := 'devtools-row-${node_id(s.main)}'
	main_row := find_element(pane, main_key) or { panic('missing main row') }
	assert main_row.frame.width > l.tree_width
	mut main_segments := []ui.Element{}
	for child in main_row.children {
		if child.id.starts_with('${main_key}-') && child.id != '${main_key}-toggle' {
			main_segments << child
		}
	}
	assert main_segments.len > 0
	last_main_seg := main_segments.last()
	assert last_main_seg.frame.x + last_main_seg.frame.width <= main_row.frame.width
	// Verify segment_layout subtracts backend cell inset from advance while keeping full label width.
	adv_no_inset, w_no_inset := segment_layout('<body', mono_style(color_tag), 0.0)
	adv_inset, w_inset := segment_layout('<body', mono_style(color_tag), 4.0)
	assert w_no_inset == w_inset
	assert adv_no_inset - adv_inset == 4.0
	assert w_no_inset >= ui.measure_text_width('<body', mono_style(color_tag))
	empty_adv, empty_w := segment_layout('', mono_style(color_tag), 4.0)
	assert empty_adv == 0 && empty_w == 0
}
