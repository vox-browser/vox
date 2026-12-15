module css

import dom
import hash
import os
import platform

const compiled_test_selectors = ['.a', '#x .a > b ~ c', 'a + b + c', '.a::before', ':is(.a, #x)::after', '::slotted(.a)',
	'::slotted(.a:hover)::before', '::part(p q)', ':nth-child(2n+1 of .a, b)', ':dir(rtl)', ':lang(en, "fr")', ':state(open)',
	':not(:hover):where(#x, [data-y])', '[data-X="Y" i]', '[lang|=en]', '*', 'DIV.B', '::highlight(name)',
	'::view-transition-group(*)', '::-webkit-scrollbar', ':heading(1, 2)', '.中文 > .\\31 23', ':is(:not(.q), :where())',
	'& .nested', ':host(.a) b', 'ul li:first-child a:hover::after', '.cache::before::marker']

fn compiled_test_entries() []CompiledStylesheetEntry {
	mut entries := []CompiledStylesheetEntry{}
	for text in compiled_test_selectors {
		entries << CompiledStylesheetEntry{ text: text, slot: 0, selector: selector_from_text(text) }
	}
	return entries
}

fn compiled_test_sources() [][]DeferredPropertySource {
	return [
		[pack_deferred_property_source('color', 'red', .no)],
		[pack_deferred_property_source('color', 'red', .yes)],
		[pack_deferred_property_source('--x', '', .no), pack_deferred_property_source('width', '1/**/px', .no),
			pack_deferred_property_source('content', '"中"', .yes)],
	]
}

fn test_compiled_text_index_checks_collisions_after_buffer_growth() {
	red := 'color\x00red'
	tan := 'color\x00tan'
	mut writer := CompiledStylesheetWriter{ address: compiled_stylesheet_address('text') }
	writer.reserve(int(sizeof(CompiledStylesheetHeader)))
	red_address := writer.text_address(red)
	// Seed the second spelling's slot with a different spelling of equal length.
	writer.text_locations[hash.sum64_string(tan, compiled_stylesheet_hash_seed)] =
		CompiledTextLocation{offset: int(red_address - writer.address), length: red.len}
	tan_address := writer.text_address(tan)
	assert tan_address != red_address
	for index in 0 .. 512 {
		writer.text_address('spelling-${index}')
	}
	for spelling, address in {red: red_address, tan: tan_address} {
		assert writer.text_address(spelling) == address
		offset := int(address - writer.address)
		assert writer.bytes[offset..offset + spelling.len] == spelling.bytes()
		assert writer.bytes[offset + spelling.len] == 0
	}
}

fn assert_compiled_graph_matches(actual Selector, expected Selector) {
	assert (actual.data_ == unsafe { nil }) == (expected.data_ == unsafe { nil })
	if expected.data_ == unsafe { nil } { return }
	assert actual.text() == expected.text()
	assert actual.serialize() == expected.serialize()
	assert actual.specificity() == expected.specificity()
	assert actual.sibling_invalidation_distance() == expected.sibling_invalidation_distance()
	a, e := unsafe { actual.data_ }, unsafe { expected.data_ }
	assert a.repeated_rule_parse == e.repeated_rule_parse && a.can_use_fast_matches == e.can_use_fast_matches
	assert a.can_use_ancestor_filter == e.can_use_ancestor_filter
	assert a.contains_the_nesting_selector == e.contains_the_nesting_selector
	assert a.contains_part_pseudo_element == e.contains_part_pseudo_element
	assert a.contained_pseudo_classes == e.contained_pseudo_classes
	assert a.ancestor_hashes == e.ancestor_hashes
	assert (a.pseudo_element == unsafe { nil }) == (e.pseudo_element == unsafe { nil })
	if e.pseudo_element != unsafe { nil } { assert_compiled_pseudo_element_matches(*a.pseudo_element, *e.pseudo_element) }
	assert a.compound_selectors.len == e.compound_selectors.len
	for index in 0 .. e.compound_selectors.len {
		left, right := unsafe { &a.compound_selectors[index] }, unsafe { &e.compound_selectors[index] }
		assert left.combinator == right.combinator
		assert left.simple_selectors.len == right.simple_selectors.len
		for i in 0 .. right.simple_selectors.len {
			l, r := unsafe { &left.simple_selectors[i] }, unsafe { &right.simple_selectors[i] }
			assert l.type_ == r.type_ && l.payload_kind_ == r.payload_kind_
			assert l.name() == r.name()
			assert l.qualified_name() == r.qualified_name()
			assert l.attribute() == r.attribute()
			assert l.invalid_text() == r.invalid_text()
			lc, rc := l.pseudo_class(), r.pseudo_class()
			assert lc.type_ == rc.type_ && lc.an_plus_b_pattern == rc.an_plus_b_pattern && lc.is_forgiving == rc.is_forgiving
			assert lc.languages == rc.languages
			assert lc.has_ident == rc.has_ident && lc.ident == rc.ident
			assert lc.levels == rc.levels
			assert lc.argument_selector_list.selectors.len == rc.argument_selector_list.selectors.len
			for n, child in rc.argument_selector_list.selectors {
				assert_compiled_graph_matches(lc.argument_selector_list.selectors[n], child)
			}
			assert_compiled_pseudo_element_matches(l.pseudo_element(), r.pseudo_element())
		}
	}
}

fn assert_compiled_pseudo_element_matches(actual PseudoElementSelector, expected PseudoElementSelector) {
	assert actual.type_ == expected.type_ && actual.name == expected.name && actual.value_kind == expected.value_kind
	assert actual.pt_name_selector == expected.pt_name_selector
	assert actual.ident_list == expected.ident_list
	assert_compiled_graph_matches(actual.compound_selector, expected.compound_selector)
}

fn compiled_test_folder(name string) string {
	folder := os.join_path(os.temp_dir(), 'vox-compiled-css-${name}-${os.getpid()}')
	os.rmdir_all(folder) or {}
	os.mkdir_all(folder) or { panic(err) }
	return folder
}

fn compiled_test_map(folder string, name string, bytes []u8, address u64) []u8 {
	path := os.join_path(folder, name)
	os.write_file_array(path, bytes) or { panic(err) }
	return platform.map_file_at(path, address, false)
}

fn test_a_mapped_file_provides_equal_graphs_and_sources() {
	$if windows { return }
	folder := compiled_test_folder('graphs')
	defer { os.rmdir_all(folder) or {} }
	address := compiled_stylesheet_address('graphs')
	entries := compiled_test_entries()
	lists := compiled_test_sources()
	bytes := compiled_test_map(folder, 'a', encode_compiled_stylesheet(entries, lists, none, '', 7, address), address)
	assert bytes.len > 0
	header := unsafe { &CompiledStylesheetHeader(bytes.data) }
	assert header.is_valid(bytes, 7)
	start, end := u64(bytes.data), u64(bytes.data) + u64(bytes.len)
	for entry in entries {
		selector := header.selector(entry.text, 0) or { panic('missing ${entry.text}') }
		assert u64(voidptr(selector.data_)) >= start && u64(voidptr(selector.data_)) < end
		assert_compiled_graph_matches(selector, entry.selector)
		assert header.selector(entry.text, 1) == none
		if entry.selector.data_.pseudo_element != unsafe { nil } {
			compounds := selector.compound_selectors()
			simples := compounds[compounds.len - 1].simple_selectors
			mut payload := unsafe { &PseudoElementSelector(nil) }
			for index in 0 .. simples.len {
				simple := unsafe { &simples[index] }
				if simple.type_ == .pseudo_element { payload = simple.pseudo_element_payload() }
			}
			assert voidptr(selector.data_.pseudo_element) == voidptr(payload)
		}
	}
	assert header.selector('.absent', 0) == none
	for list in lists {
		known := header.declaration_sources(list) or { panic('missing sources') }
		assert known.len == list.len
		for index, source in list {
			assert known[index].name() == source.name() && known[index].text() == source.text()
			assert known[index].important == source.important
			assert u64(voidptr(known[index].spelling)) >= start && u64(voidptr(known[index].spelling)) < end
		}
	}
	assert header.declaration_sources([pack_deferred_property_source('color', 'blue', .no)]) == none
	assert header.declaration_sources([pack_deferred_property_source('colo', 'rred', .no)]) == none
	assert header.declaration_sources([]DeferredPropertySource{}) == none
	// A list handed out cannot grow into the file.
	mut grown := header.declaration_sources(lists[0]) or { panic('missing sources') }
	grown << lists[1][0]
	assert u64(grown.data) < start || u64(grown.data) >= end
	assert header.is_valid(bytes, 7)
	platform.unmap_file(bytes)
	// A matching hash is not enough: the stored spelling must match too.
	changed := platform.map_file_at(os.join_path(folder, 'a'), address, true)
	assert changed.len == bytes.len
	unsafe {
		for index in 0 .. int(header.selector_count) {
			stored := &header.selectors[index]
			if stored.text == '.a' { stored.text.str[1] = `z` }
		}
		for index in 0 .. int(header.list_count) {
			stored := &header.lists[index]
			if stored.count == 1 { stored.sources[0].spelling[0] = `z` }
		}
	}
	assert header.selector('.a', 0) == none
	assert header.declaration_sources(lists[0]) == none
	platform.unmap_file(changed)
}

fn test_compiled_stylesheet_stores_identical_declaration_lists_once() {
	$if windows { return }
	folder := compiled_test_folder('duplicate-declarations')
	defer { os.rmdir_all(folder) or {} }
	address := compiled_stylesheet_address('duplicate-declarations')
	lists := compiled_test_sources()
	duplicate := [pack_deferred_property_source('color', 'red', .no)]
	reordered := [lists[2][1], lists[2][0], lists[2][2]]
	bytes := compiled_test_map(folder, 'a', encode_compiled_stylesheet([],
		[lists[0], lists[1], duplicate, lists[2], reordered], none, '', 7, address), address)
	assert bytes.len > 0
	defer { platform.unmap_file(bytes) }
	header := unsafe { &CompiledStylesheetHeader(bytes.data) }
	assert header.is_valid(bytes, 7)
	assert header.list_count == 4
	first := header.declaration_sources(lists[0]) or { panic('missing first list') }
	repeated := header.declaration_sources(duplicate) or { panic('missing repeated list') }
	assert first.data == repeated.data
	important := header.declaration_sources(lists[1]) or { panic('missing important list') }
	assert first.data != important.data
	assert important[0].important == .yes
	original_order := header.declaration_sources(lists[2]) or { panic('missing original order') }
	new_order := header.declaration_sources(reordered) or { panic('missing new order') }
	assert original_order.data != new_order.data
	assert new_order[0].name() == 'width'
	assert new_order[1].name() == '--x'
}

// Slicing, cloning and appending are what the engine does with a selector's
// vectors. V marks a sliced buffer in a header of its own buffers.
fn compiled_test_use_vectors(selector Selector) {
	compounds := selector.compound_selectors()
	if compounds.len > 0 {
		prefix := compounds[..compounds.len - 1]
		assert prefix.len == compounds.len - 1
		mut rest := compounds[1..].clone()
		rest << compounds[0]
		assert rest.len == compounds.len
	}
	for index in 0 .. compounds.len {
		compound := unsafe { &compounds[index] }
		half := compound.simple_selectors[..compound.simple_selectors.len / 2]
		assert half.clone().len == half.len
		mut more := unsafe { compound.simple_selectors }
		more << SimpleSelector{ type_: .universal }
		assert more.len == compound.simple_selectors.len + 1
		for i in 0 .. compound.simple_selectors.len {
			simple := unsafe { &compound.simple_selectors[i] }
			pseudo := simple.pseudo_class()
			assert pseudo.languages[..pseudo.languages.len / 2].len == pseudo.languages.len / 2
			assert pseudo.levels[..pseudo.levels.len / 2].len == pseudo.levels.len / 2
			children := pseudo.argument_selector_list.selectors
			assert children[..children.len / 2].clone().len == children.len / 2
			for child in children { compiled_test_use_vectors(child) }
			element := simple.pseudo_element()
			assert element.ident_list[..element.ident_list.len / 2].len == element.ident_list.len / 2
			if child := element.argument_selector() { compiled_test_use_vectors(child) }
		}
	}
}

fn test_using_mapped_vectors_leaves_the_file_unchanged() {
	$if windows { return }
	folder := compiled_test_folder('vectors')
	defer { os.rmdir_all(folder) or {} }
	address := compiled_stylesheet_address('vectors')
	lists := compiled_test_sources()
	entries := compiled_test_entries()
	path := os.join_path(folder, 'a')
	os.write_file_array(path, encode_compiled_stylesheet(entries, lists, none, '', 7, address)) or { panic(err) }
	// Writable, so that a stray write is reported by the hash here.
	for writable in [true, false] {
		bytes := platform.map_file_at(path, address, writable)
		header := unsafe { &CompiledStylesheetHeader(bytes.data) }
		for entry in entries {
			selector := header.selector(entry.text, 0) or { panic('missing') }
			compiled_test_use_vectors(selector)
		}
		for list in lists {
			known := header.declaration_sources(list) or { panic('missing') }
			assert known[1..].len == known.len - 1
			assert known[..1].clone()[0].name() == list[0].name()
		}
		assert header.is_valid(bytes, 7)
		platform.unmap_file(bytes)
	}
}

fn test_an_expanded_target_points_into_its_stored_payload() {
	$if windows { return }
	folder := compiled_test_folder('expanded')
	defer { os.rmdir_all(folder) or {} }
	address := compiled_stylesheet_address('expanded')
	source := create_selector('expanded', [CompoundSelector{
		simple_selectors: [SimpleSelector.create(SimpleSelectorInit{
			type_:          .pseudo_element
			name:           SelectorName.new('Inactive')
			pseudo_element: PseudoElementSelector{ type_: .slotted, compound_selector: selector_from_text('.child') }
		})]
	}])
	entries := [CompiledStylesheetEntry{ text: 'expanded', slot: 0, selector: source }]
	bytes := compiled_test_map(folder, 'a', encode_compiled_stylesheet(entries, [], none, '', 7, address), address)
	header := unsafe { &CompiledStylesheetHeader(bytes.data) }
	assert header.is_valid(bytes, 7)
	selector := header.selector('expanded', 0) or { panic('missing') }
	assert_compiled_graph_matches(selector, source)
	simples := selector.compound_selectors()[0].simple_selectors
	simple := unsafe { &simples[0] }
	assert simple.payload_kind_ == .expanded
	assert voidptr(selector.data_.pseudo_element) == voidptr(simple.pseudo_element_payload())
	assert voidptr(selector.data_.pseudo_element) == unsafe { voidptr(&simple.payload_.expanded.pseudo_element) }
	platform.unmap_file(bytes)
}

// Two owners of equal graphs make equal files, and nothing in a file points
// into this process's executable or heap.
fn test_a_file_has_no_outside_pointers() {
	mut images := [][]u8{}
	for _ in 0 .. 2 {
		mut arena := platform.new_retained_arena('compiled stylesheet input')
		mut scope := arena.enter_nested()
		mut entries := compiled_test_entries()
		child := selector_from_text('.child')
		entries << CompiledStylesheetEntry{ text: 'expanded', slot: 2, selector: create_selector('expanded', [CompoundSelector{
			simple_selectors: [SimpleSelector.create(SimpleSelectorInit{
				type_:          .pseudo_element
				name:           SelectorName.new('Inactive')
				attribute:      SelectorAttribute{ value: 'v' }
				pseudo_class:   PseudoClassSelector{ type_: .is_, argument_selector_list: SelectorList{ selectors: [child, child] }, levels: [i64(2)] }
				pseudo_element: PseudoElementSelector{ type_: .slotted, compound_selector: child, ident_list: ['one', 'two'] }
			})]
		}]) }
		images << encode_compiled_stylesheet(entries, compiled_test_sources(), none, '', 7, 0x2000_0000_0000)
		scope.finish()
		images[images.len - 1] = images.last().clone()
	}
	assert images[0] == images[1]
	code := u64(voidptr(selector_from_text))
	for offset := 0; offset + 8 <= images[0].len; offset += 8 {
		word := unsafe { *(&u64(&u8(images[0].data) + offset)) }
		// Two small 32-bit fields can look like an address near 4 GB.
		if word & 0xffff_ffff < 0x10000 { continue }
		assert word < code - 0x800_0000 || word > code + 0x800_0000, 'pointer at ${offset}: ${word:x}'
	}
	// Only internal pointers depend on the address.
	moved := encode_compiled_stylesheet(compiled_test_entries(), [], none, '', 7, 0x2100_0000_0000)
	placed := encode_compiled_stylesheet(compiled_test_entries(), [], none, '', 7, 0x2000_0000_0000)
	assert moved.len == placed.len
	mut pointers := 0
	for offset := int(sizeof(CompiledStylesheetHeader)); offset + 8 <= moved.len; offset += 8 {
		a := unsafe { *(&u64(&u8(moved.data) + offset)) }
		b := unsafe { *(&u64(&u8(placed.data) + offset)) }
		if a == b { continue }
		assert a - b == 0x100_0000_0000
		assert b >= 0x2000_0000_0000 && b < 0x2000_0000_0000 + u64(placed.len)
		pointers++
	}
	assert pointers > 100
}

fn test_damaged_foreign_and_misplaced_files_are_rejected() {
	$if windows { return }
	folder := compiled_test_folder('damaged')
	defer { os.rmdir_all(folder) or {} }
	address := compiled_stylesheet_address('damaged')
	image := encode_compiled_stylesheet(compiled_test_entries(), compiled_test_sources(), none, '', 7, address)
	good := compiled_test_map(folder, 'good', image, address)
	header := unsafe { &CompiledStylesheetHeader(good.data) }
	assert header.is_valid(good, 7)
	assert !header.is_valid(good, 8)
	assert !header.is_valid(unsafe { good[..good.len - 1] }, 7)
	assert !header.is_valid(unsafe { good[..8] }, 7)
	// The address is taken: the other mapping is not replaced.
	assert platform.map_file_at(os.join_path(folder, 'good'), address, false).len == 0
	assert header.is_valid(good, 7)
	platform.unmap_file(good)
	elsewhere := compiled_test_map(folder, 'good', image, address + u64(compiled_stylesheet_maximum_bytes))
	assert elsewhere.len == image.len
	assert !unsafe { &CompiledStylesheetHeader(elsewhere.data) }.is_valid(elsewhere, 7)
	platform.unmap_file(elsewhere)
	for position in [0, 8, 30, int(sizeof(CompiledStylesheetHeader)), image.len / 2, image.len - 1] {
		mut damaged := image.clone()
		damaged[position] ^= 1
		bytes := compiled_test_map(folder, 'bad', damaged, address)
		assert !unsafe { &CompiledStylesheetHeader(bytes.data) }.is_valid(bytes, 7), 'byte ${position}'
		platform.unmap_file(bytes)
	}
	assert platform.map_file_at(os.join_path(folder, 'absent'), address, false).len == 0
	assert compiled_test_map(folder, 'empty', []u8{}, address).len == 0
}

const compiled_test_sheet = '/*' + 'padding'.repeat(2500) + '*/' + '.a, .b > c { color: red; width: 1/**/px !important; }
@media screen { .a:hover::before { content: "x"; --y: calc( 1px + 2px ); } }
.outer { color: green; & .inner, &:hover { color: blue; } }
.a { color: red; width: 1/**/px !important; }
.never:unknown-pseudo { color: red }
@layer base { :is(.x, :unknown-pseudo, .y) { margin: 0 } }'

fn compiled_test_parse(text string) (&dom.Document, &CSSStyleSheet) {
	mut document := dom.Document.create(dom.url_about_blank())
	document.enable_native_storage()
	mut owner := document.enter_native_storage()
	sheet := parse_css_stylesheet_in_workspace(ParsingParams{ document: document }, text, 'https://compiled.test/a.css', none, true)
	owner.finish()
	return document, sheet
}

fn compiled_test_close(documents []&dom.Document) {
	for each in documents {
		mut document := unsafe { &dom.Document(each) }
		document.finalize()
		document.release_native_storage()
	}
}

fn compiled_test_rules(rules []&CSSRule, mut output []&CSSRule) {
	for rule in rules {
		output << rule
		if children := rule.css_rules() { compiled_test_rules(children.rules, mut output) }
	}
}

fn compiled_test_flat(sheet &CSSStyleSheet) []&CSSRule {
	mut output := []&CSSRule{}
	compiled_test_rules(sheet.css_rules().rules, mut output)
	return output
}

fn compiled_test_reset(directory string) {
	persistent := platform.enter_persistent()
	compiled_stylesheets_.directory = directory.clone()
	compiled_stylesheets_.abi = 11
	compiled_stylesheets_.read_only = true
	compiled_stylesheets_.directory_bytes = -1
	for _, header in compiled_stylesheets_.files {
		if header != unsafe { nil } { platform.unmap_file(unsafe { (&u8(header)).vbytes(int(header.size)) }) }
	}
	compiled_stylesheets_.files.clear()
	compiled_stylesheets_.syntax_ids.clear()
	platform.leave_persistent(persistent)
}

fn compiled_test_files(directory string) []string {
	return os.walk_ext(directory, compiled_stylesheet_extension)
}

fn test_a_second_parse_takes_selectors_and_declarations_from_the_file() {
	$if windows { return }
	$if !prealloc { return }
	folder := compiled_test_folder('parse')
	defer {
		compiled_test_reset('')
		os.rmdir_all(folder) or {}
	}
	compiled_test_reset('')
	mut plain_document, plain := compiled_test_parse(compiled_test_sheet)
	assert compiled_test_files(folder).len == 0
	compiled_test_reset(folder)
	mut first_document, first := compiled_test_parse(compiled_test_sheet)
	files := compiled_test_files(folder)
	assert files.len == 1
	assert compiled_stylesheets_.files.len == 0
	// Neither the syntax cache nor the first document's memo may help.
	release_unused_stylesheet_rule_syntax()
	mut second_document, second := compiled_test_parse(compiled_test_sheet)
	mut third_document, third := compiled_test_parse(compiled_test_sheet)
	defer {
		compiled_test_close([plain_document, first_document, second_document, third_document])
	}
	assert compiled_stylesheets_.files.len == 1
	header := compiled_stylesheets_.files.values()[0]
	assert header != unsafe { nil }
	start, end := u64(voidptr(header)), u64(voidptr(header)) + header.size
	expected := compiled_test_flat(plain)
	mut mapped_selectors, mut mapped_sources, mut style_rules := 0, 0, 0
	for sheet in [first, second, third] {
		actual := compiled_test_flat(sheet)
		assert actual.len == expected.len
		for index, rule in expected {
			assert actual[index].type_ == rule.type_
			assert actual[index].selectors.selectors.len == rule.selectors.selectors.len
			for n, selector in rule.selectors.selectors {
				other := actual[index].selectors.selectors[n]
				assert other.serialize() == selector.serialize() && other.specificity() == selector.specificity()
				address := u64(voidptr(other.data_))
				if address >= start && address < end { mapped_selectors++ }
			}
			if rule.type_ == .style { style_rules++ }
			declaration := actual[index].declaration() or { continue }
			deferred := declaration.deferred_declarations_ or { continue }
			if deferred.source_declarations.len > 0 {
				address := u64(deferred.source_declarations.data)
				if address >= start && address < end { mapped_sources++ }
			}
		}
	}
	// Two of the three sheets come from the file.
	assert mapped_selectors >= 2 * 5
	assert mapped_sources >= 2 * 6
	for sheet in [first, second, third] {
		actual := compiled_test_flat(sheet)
		for index, rule in expected { assert actual[index].css_text() == rule.css_text() }
	}
	// Serializing, resolving and editing left the file's pages as they were.
	mut edited := compiled_test_flat(second)[0].declaration() or { panic('no declaration') }
	second_owner := second_document.enter_native_storage()
	edited.set_property('color', 'blue', '') or { panic(err) }
	mut owner := second_owner
	owner.finish()
	assert compiled_test_flat(third)[0].css_text() == compiled_test_flat(plain)[0].css_text()
	assert header.is_valid(unsafe { (&u8(header)).vbytes(int(header.size)) }, 11)
}

fn test_repeated_selectors_keep_their_hint_and_the_file_unchanged() {
	$if windows { return }
	$if !prealloc { return }
	folder := compiled_test_folder('repeat')
	defer {
		compiled_test_reset('')
		os.rmdir_all(folder) or {}
	}
	compiled_test_reset(folder)
	text := compiled_test_sheet + '.only-here { color: red }'
	mut first_document, _ := compiled_test_parse(text)
	release_unused_stylesheet_rule_syntax()
	mut second_document, second := compiled_test_parse(text)
	defer {
		compiled_test_close([first_document, second_document])
	}
	mut found := 0
	for rule in compiled_test_flat(second) {
		for selector in rule.selectors.selectors {
			if selector.text() == '.a' {
				assert selector.data_.repeated_rule_parse
				found++
			}
			if selector.text() == '.only-here' {
				assert !selector.data_.repeated_rule_parse
				found++
			}
		}
	}
	assert found >= 3
	header := compiled_stylesheets_.files.values()[0]
	assert header.is_valid(unsafe { (&u8(header)).vbytes(int(header.size)) }, 11)
}

fn test_damaged_files_are_replaced_and_unusable_addresses_fall_back() {
	$if windows { return }
	$if !prealloc { return }
	folder := compiled_test_folder('replace')
	defer {
		compiled_test_reset('')
		os.rmdir_all(folder) or {}
	}
	compiled_test_reset(folder)
	mut documents := []&dom.Document{}
	document, plain := compiled_test_parse(compiled_test_sheet)
	documents << document
	file := compiled_test_files(folder)[0]
	mut bytes := os.read_bytes(file) or { panic(err) }
	original := bytes.clone()
	bytes[bytes.len / 2] ^= 1
	os.write_file_array(file, bytes) or { panic(err) }
	release_unused_stylesheet_rule_syntax()
	second, parsed := compiled_test_parse(compiled_test_sheet)
	documents << second
	assert parsed.css_rules().rules[0].css_text() == plain.css_rules().rules[0].css_text()
	assert os.read_bytes(file) or { panic(err) } == original
	assert compiled_stylesheets_.files.len == 0
	// Another mapping occupies the file's address.
	address := unsafe { (&CompiledStylesheetHeader(original.data)).address }
	other := os.join_path(folder, 'other')
	os.write_file(other, 'occupied') or { panic(err) }
	taken := platform.map_file_at(other, address, false)
	assert taken.len > 0
	release_unused_stylesheet_rule_syntax()
	third, fallback := compiled_test_parse(compiled_test_sheet)
	documents << third
	assert fallback.css_rules().rules[0].css_text() == plain.css_rules().rules[0].css_text()
	assert os.read_bytes(file) or { panic(err) } == original
	platform.unmap_file(taken)
	compiled_test_close(documents)
}

fn test_only_large_author_stylesheets_of_a_document_are_cached() {
	$if !prealloc { return }
	folder := compiled_test_folder('eligible')
	defer {
		compiled_test_reset('')
		os.rmdir_all(folder) or {}
	}
	compiled_test_reset(folder)
	document := dom.Document.create(dom.url_about_blank())
	large := compiled_test_sheet
	assert compiled_stylesheets_.open(ParsingParams{ document: document }, large) != unsafe { nil }
	assert compiled_stylesheets_.open(ParsingParams{ document: document }, '.a { color: red }') == unsafe { nil }
	assert compiled_stylesheets_.open(ParsingParams{ document: document, is_ua_style_sheet: .yes }, large) == unsafe { nil }
	assert compiled_stylesheets_.open(ParsingParams{}, large) == unsafe { nil }
	mut namespaces := map[string]bool{}
	namespaces['svg'] = true
	assert compiled_stylesheets_.open(ParsingParams{ document: document, declared_namespaces: namespaces }, large) == unsafe { nil }
	compiled_test_reset('')
	assert compiled_stylesheets_.open(ParsingParams{ document: document }, large) == unsafe { nil }
	assert compiled_stylesheet_key(large, 1, 'a') != compiled_stylesheet_key(large, 2, 'a')
	assert compiled_stylesheet_key(large, 1, 'a') != compiled_stylesheet_key(large, 1, 'b')
	assert compiled_stylesheet_key(large, 1, 'a') != compiled_stylesheet_key(large + ' ', 1, 'a')
	assert platform.is_cache_file_name(compiled_stylesheet_key(large, 1, 'a') + '.vcss', compiled_stylesheet_digits)
}

fn test_the_directory_is_bounded() {
	folder := compiled_test_folder('prune')
	defer { os.rmdir_all(folder) or {} }
	for index in 0 .. 4 {
		name := index.str().repeat(32)
		os.mkdir_all(os.join_path(folder, name[..2])) or { panic(err) }
		path := os.join_path(folder, name[..2], name + '.vcss')
		os.write_file(path, 'x'.repeat(1000)) or { panic(err) }
		os.utime(path, 1000 + index, 1000 + index) or { panic(err) }
	}
	os.write_file(os.join_path(folder, '00', 'notes.vcss'), 'kept') or { panic(err) }
	assert platform.prune_cache_files(folder, '.vcss', 32, 10000) == 4000
	assert platform.prune_cache_files(folder, '.vcss', 32, 3000) == 2000
	assert !os.exists(os.join_path(folder, '00', '0'.repeat(32) + '.vcss'))
	assert os.exists(os.join_path(folder, '33', '3'.repeat(32) + '.vcss'))
	assert os.exists(os.join_path(folder, '00', 'notes.vcss'))
}

// Every kind of rule, nested where a sheet can nest it.
const compiled_rule_tree_sheet = '/*' + 'padding'.repeat(2500) + '*/' + '@import url("x.css") layer(base) supports(display: grid) screen;
@layer base, theme;
.a, .b > c { color: red; width: 1/**/px !important; }
.empty {}
.outer { color: green; & .inner, &:hover { color: blue; } margin: 0; @media (min-width: 10px) { color: tan; .deep { top: 0 } } }
@media screen and (min-width: 100px) { .m { color: red } @supports (display: grid) { .g { display: grid } } }
@media screen and (min-width: 100px) { .m2 { color: red } }
@supports (display: grid) { .s { color: red } }
@supports not (display: nope) { .s2 { color: red } }
@layer { .anon { color: red } @layer { .anon2 { color: blue } } }
@layer theme { .t { color: red } }
@container card (min-width: 400px) { .c { color: red } }
@scope (.card) to (.content) { img { border: 0 } }
@scope { .implicit { color: red } }
@keyframes spin { from { transform: rotate(0deg) } 50% { opacity: .5 !important; color: red } to { transform: rotate(360deg) } }
@-webkit-keyframes "quoted" { 0%, 100% { opacity: 0 } }
@font-face { font-family: "X"; src: url(x.woff2) format("woff2"); unicode-range: U+0-FF; }
@property --size { syntax: "<length>"; inherits: false; initial-value: 0px; }
@counter-style thumbs { system: cyclic; symbols: "*"; suffix: " "; }
@page :first { margin: 1in; @top-left { content: "x" } }
@font-feature-values Font One { @styleset { nice-style: 12; } }
@position-try --flip { top: anchor(bottom); }
@function --double(--x) { result: calc(var(--x) * 2); }
@unknown-rule foo { bar: baz }
.after-all:hover::before { content: "\\2014 \\00A0"; }
@media print { @font-face { font-family: "Y"; src: local(Y); } .p { color: red } }'

fn compiled_test_parse_deferred(text string, deferred bool) (&dom.Document, &CSSStyleSheet) {
	mut document := dom.Document.create(dom.url_about_blank())
	document.enable_native_storage()
	mut owner := document.enter_native_storage()
	sheet := parse_css_stylesheet_in_workspace(ParsingParams{ document: document }, text, 'https://compiled.test/a.css', none, deferred)
	owner.finish()
	return document, sheet
}

fn compiled_test_assert_parents(rules []&CSSRule, parent ?&CSSRule) {
	for rule in rules {
		actual := rule.parent_rule or { unsafe { &CSSRule(nil) } }
		expected := parent or { unsafe { &CSSRule(nil) } }
		assert voidptr(actual) == voidptr(expected), rule.css_text()
		if children := rule.rules { compiled_test_assert_parents(children.rules, rule) }
	}
}

fn compiled_test_assert_equal_sheets(actual &CSSStyleSheet, expected &CSSStyleSheet) {
	left, right := compiled_test_flat(actual), compiled_test_flat(expected)
	assert left.len == right.len
	for index, rule in right {
		assert left[index].type_ == rule.type_
		assert left[index].css_text() == rule.css_text()
	}
}

fn test_a_second_parse_builds_every_rule_from_the_file() {
	$if windows { return }
	$if !prealloc { return }
	folder := compiled_test_folder('rules')
	defer {
		compiled_test_reset('')
		os.rmdir_all(folder) or {}
	}
	for deferred in [true, false] {
		compiled_test_reset('')
		mut documents := []&dom.Document{}
		plain_document, plain := compiled_test_parse_deferred(compiled_rule_tree_sheet, deferred)
		documents << plain_document
		os.rmdir_all(folder) or {}
		compiled_test_reset(folder)
		first_document, first := compiled_test_parse_deferred(compiled_rule_tree_sheet, deferred)
		documents << first_document
		assert compiled_test_files(folder).len == 1
		release_unused_stylesheet_rule_syntax()
		second_document, second := compiled_test_parse_deferred(compiled_rule_tree_sheet, deferred)
		documents << second_document
		third_document, third := compiled_test_parse_deferred(compiled_rule_tree_sheet, deferred)
		documents << third_document
		header := compiled_stylesheets_.files.values()[0]
		assert header != unsafe { nil }
		assert header.has_rules == 1
		types := compiled_test_flat(plain).map(it.type_)
		for kind in [CSSRuleType.import_rule, .layer_statement, .style, .nested_declarations, .media, .supports,
			.layer_block, .container_rule, .scope, .keyframes, .keyframe, .font_face, .property, .counter_style,
			.page, .margin, .font_feature_values, .position_try, .function_rule] {
			assert kind in types, '${kind}'
		}
		// Replayed style rules take their graphs and deferred sources from the file.
		start, end := u64(voidptr(header)), u64(voidptr(header)) + header.size
		mut mapped_selectors, mut mapped_sources := 0, 0
		for rule in compiled_test_flat(second) {
			for selector in rule.selectors.selectors {
				address := u64(voidptr(selector.data_))
				if address >= start && address < end { mapped_selectors++ }
			}
			deferred_input := compiled_rule_deferred_input(rule)
			if deferred_input != unsafe { nil } && deferred_input.source_declarations.len > 0 {
				address := u64(deferred_input.source_declarations.data)
				if address >= start && address < end { mapped_sources++ }
			}
		}
		assert mapped_selectors >= 20
		assert (mapped_sources > 10) == deferred
		for sheet in [first, second, third] {
			compiled_test_assert_equal_sheets(sheet, plain)
			compiled_test_assert_parents(sheet.css_rules().rules, none)
		}
		// Anonymous layers are distinct in every sheet.
		mut anonymous := []string{}
		for sheet in [plain, second, third] {
			for rule in compiled_test_flat(sheet) {
				if rule.type_ == .layer_block && rule.layer_block_name() == '' {
					anonymous << rule.layer_block_internal_name()
				}
			}
		}
		assert anonymous.len == 6
		for index, name in anonymous { assert name !in anonymous[index + 1..] }
		// Replayed copies are interchangeable duplicates of each other.
		assert second.source_syntax_id_ != 0 && second.source_syntax_id_ == third.source_syntax_id_
		if first.source_syntax_id_ != 0 { assert first.source_syntax_id_ == second.source_syntax_id_ }
		// Materializing declarations left the file's pages as they were.
		for rule in compiled_test_flat(third) {
			if declaration := rule.declaration() { _ = declaration.length() }
		}
		compiled_test_assert_equal_sheets(third, plain)
		assert header.is_valid(unsafe { (&u8(header)).vbytes(int(header.size)) }, 11)
		compiled_test_close(documents)
	}
}

fn test_sheets_without_a_rule_tree_parse_as_before() {
	$if windows { return }
	$if !prealloc { return }
	folder := compiled_test_folder('no-tree')
	defer {
		compiled_test_reset('')
		os.rmdir_all(folder) or {}
	}
	padding := '/*' + 'padding'.repeat(2500) + '*/'
	// Namespace prefixes change how later selectors parse.
	namespaced := padding + '@namespace svg url(http://www.w3.org/2000/svg); svg|a, .b { color: red } .c { color: blue }'
	// Converting only at-rules from their sources would save nothing.
	fonts := padding + '@font-face { font-family: "X"; src: local(X); } @font-face { font-family: "Y"; src: local(Y); }'
	for text in [namespaced, fonts] {
		compiled_test_reset('')
		mut documents := []&dom.Document{}
		plain_document, plain := compiled_test_parse(text)
		documents << plain_document
		os.rmdir_all(folder) or {}
		compiled_test_reset(folder)
		first_document, _ := compiled_test_parse(text)
		documents << first_document
		release_unused_stylesheet_rule_syntax()
		second_document, second := compiled_test_parse(text)
		documents << second_document
		compiled_test_assert_equal_sheets(second, plain)
		if text == fonts {
			assert compiled_test_files(folder).len == 0
		} else {
			header := compiled_stylesheets_.files.values()[0]
			assert header != unsafe { nil } && header.has_rules == 0
		}
		compiled_test_close(documents)
	}
}

fn test_the_token_text_keeps_adjacent_texts_apart() {
	mut rules := [
		CompiledRuleInput{ kind: .keyframe, text: 'from' },
		CompiledRuleInput{ kind: .keyframe, text: 'to' },
		CompiledRuleInput{ kind: .media, text: 'screen', children: [CompiledRuleInput{ kind: .source, text: '@font-face{src:url(a)}' }] },
		CompiledRuleInput{ kind: .prelude, text: ' (.a) to (.b) ', children: [CompiledRuleInput{ kind: .keyframe, text: '0%,50%' }] },
	]
	text := compiled_token_text(mut rules) or { panic('no token text') }
	assert text == 'from/**/to/**/@font-face{src:url(a)}/**/0%,50%/**/ (.a) to (.b) '
	assert rules[0].value_count == 1 && rules[1].value_count == 1
	assert rules[2].children[0].value_count == 2
	assert rules[3].children[0].value_count == 3 && rules[3].value_count == 7
	// A text that ends inside a token cannot be separated.
	mut unterminated := [CompiledRuleInput{ kind: .source, text: '@x "a' }, CompiledRuleInput{ kind: .source, text: 'b";' }]
	if _ := compiled_token_text(mut unterminated) { assert false }
}

fn test_compiled_rule_sources_probe_collisions_and_share_unindexed_blocks() {
	lists := compiled_test_sources()
	mut writer := CompiledStylesheetWriter{ address: compiled_stylesheet_address('sources') }
	writer.reserve(int(sizeof(CompiledStylesheetHeader)))
	// Force equal hashes and wrap the probe from the final slot to zero.
	value := u64(7)
	first := writer.write_sources(lists[0])
	second := writer.write_sources(lists[1])
	writer.indexed_lists = [
		CompiledSourceList{ sources: lists[0], hash: value, address: first },
		CompiledSourceList{ sources: lists[1], hash: value, address: second },
	]
	writer.source_slots = []u32{len: 8}
	writer.source_slots[7] = 1
	writer.source_slots[0] = 2
	size := writer.bytes.len
	assert writer.sources(own_deferred_property_sources(lists[1]), value) == second
	assert writer.sources(lists[0], value) == first
	assert writer.bytes.len == size
	other := [pack_deferred_property_source('color', 'tan', .no)]
	extra := writer.sources(other, value)
	assert extra != first && extra != second
	assert writer.sources(own_deferred_property_sources(other), value) == extra
	assert writer.sources(lists[0], value) == first
}

fn test_compiled_records_align_and_zero_dirty_padding() {
	for length in 1 .. 9 {
		mut writer := CompiledStylesheetWriter{
			address: compiled_stylesheet_address('alignment')
			bytes: []u8{len: 32, init: 0xff}
		}
		writer.bytes.trim(length)
		assert writer.reserve(0) == writer.address + 8
		assert writer.reserve(3) == writer.address + 8
		assert writer.bytes.len == 11
		assert writer.bytes[length - 1] == 0xff
		for byte in writer.bytes[length..] { assert byte == 0 }
	}
}

fn test_compiled_names_share_only_identical_spellings() {
	mut writer := CompiledStylesheetWriter{ address: compiled_stylesheet_address('names') }
	empty := writer.text('')
	same := writer.name(SelectorName{ name: 'div', lowercase_name: 'div' })
	mixed := writer.name(SelectorName{ name: 'DIV', lowercase_name: 'div' })
	assert voidptr(same.name.str) == voidptr(same.lowercase_name.str)
	assert voidptr(mixed.name.str) != voidptr(mixed.lowercase_name.str)
	assert voidptr(mixed.lowercase_name.str) == voidptr(same.name.str)
	writer.reserve(4096)
	again := writer.text('')
	assert voidptr(empty.str) == voidptr(again.str)
	assert writer.bytes[..20] == '\x00\x00\x00\x00\x00\x00\x00\x00div\x00\x00\x00\x00\x00DIV\x00'.bytes()
}

fn test_compiled_stylesheet_directories_recover_after_removal_and_reject_files() {
	folder := compiled_test_folder('directories')
	defer { os.rmdir_all(folder) or {} }
	root := os.join_path(folder, 'nested', 'compiled-css')
	first := os.join_path(root, 'ab')
	second := os.join_path(root, 'cd')
	ensure_compiled_stylesheet_directory(first)!
	ensure_compiled_stylesheet_directory(second)!
	ensure_compiled_stylesheet_directory(first)!
	assert os.is_dir(first) && os.is_dir(second)
	os.rmdir_all(root)!
	ensure_compiled_stylesheet_directory(second)!
	assert os.is_dir(second)
	os.write_file(first, 'keep')!
	mut rejected := false
	ensure_compiled_stylesheet_directory(first) or { rejected = true }
	assert rejected
	assert os.read_file(first)! == 'keep'
}
