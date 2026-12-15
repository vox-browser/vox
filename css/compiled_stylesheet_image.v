module css

import hash
import os

// A compiled stylesheet is a file of validated selector graphs, deferred
// declaration sources and the converted rule tree, in the layout the engine
// uses. Its records point to each other: it is only valid at the address it
// was written for, in the executable that wrote it. Nothing in it points
// outside the file.
const compiled_stylesheet_magic = u64(0x32305353_43584f56) // 'VOXCSS02'
const compiled_stylesheet_maximum_bytes = 64 << 20
const compiled_stylesheet_hash_seed = u64(0x435353)

struct CompiledStylesheetHeader {
	magic          u64
	abi            u64
	address        u64
	size           u64
	content_hash   u64
	selectors      &CompiledSelector = unsafe { nil }
	selector_count u64
	selector_table &u32 = unsafe { nil }
	selector_slots u64
	lists          &CompiledDeclarationSources = unsafe { nil }
	list_count     u64
	list_table     &u32 = unsafe { nil }
	list_slots     u64
	// The sheet's converted rules, when has_rules is 1.
	rules          &CompiledRule = unsafe { nil }
	rule_count     u64
	has_rules      u64
	token_text     string
}

struct CompiledSelector {
	hash u64
	slot u64
	text string
	data &SelectorData = unsafe { nil }
}

struct CompiledDeclarationSources {
	hash    u64
	sources &DeferredPropertySource = unsafe { nil }
	count   u64
}

struct CompiledStylesheetEntry {
	text     string
	slot     int
	selector Selector
}

fn compiled_selector_hash(text string, slot int) u64 {
	return hash.sum64_string(text, u64(slot) + 1)
}

fn compiled_sources_hash(sources []DeferredPropertySource) u64 {
	mut result := u64(sources.len)
	for index in 0 .. sources.len {
		source := unsafe { &sources[index] }
		seed := result ^ (u64(source.name_length) << 32) ^ (u64(source.important) << 63)
		result = unsafe { hash.wyhash_c(source.spelling, u64(source.name_length + source.text_length + 1), seed) }
	}
	return result
}

fn compiled_sources_are_equal(a &DeferredPropertySource, b &DeferredPropertySource) bool {
	return a.name_length == b.name_length && a.text_length == b.text_length && a.important == b.important
		&& unsafe { vmemcmp(a.spelling, b.spelling, a.name_length + a.text_length + 1) } == 0
}

// The caller checks both lengths before comparing spellings in order.
fn compiled_source_list_matches(sources []DeferredPropertySource, other &DeferredPropertySource) bool {
	for index in 0 .. sources.len {
		if !compiled_sources_are_equal(unsafe { &sources[index] }, unsafe { &other[index] }) {
			return false
		}
	}
	return true
}

// Open addressing with at most half of the slots used; 0 marks a free slot.
fn compiled_table_slots(count int) int {
	mut slots := 8
	for slots < count * 2 { slots *= 2 }
	return slots
}

// Reading

fn (header &CompiledStylesheetHeader) is_valid(bytes []u8, abi u64) bool {
	if bytes.len < int(sizeof(CompiledStylesheetHeader)) { return false }
	if header.magic != compiled_stylesheet_magic || header.abi != abi || header.address != u64(voidptr(header))
		|| header.size != u64(bytes.len) {
		return false
	}
	return header.content_hash == compiled_stylesheet_content_hash(bytes)
}

fn compiled_stylesheet_content_hash(bytes []u8) u64 {
	start := int(sizeof(CompiledStylesheetHeader))
	return unsafe { hash.wyhash_c(&u8(bytes.data) + start, u64(bytes.len - start), compiled_stylesheet_hash_seed) }
}

fn (header &CompiledStylesheetHeader) selector(text string, slot int) ?Selector {
	if header.selector_count == 0 { return none }
	value := compiled_selector_hash(text, slot)
	mask := header.selector_slots - 1
	mut position := value & mask
	for {
		index := unsafe { header.selector_table[position] }
		if index == 0 { return none }
		entry := unsafe { &header.selectors[index - 1] }
		if entry.hash == value && entry.slot == u64(slot) && entry.text == text {
			return Selector{ data_: entry.data }
		}
		position = (position + 1) & mask
	}
	return none
}

fn (header &CompiledStylesheetHeader) declaration_sources(sources []DeferredPropertySource) ?[]DeferredPropertySource {
	if header.list_count == 0 || sources.len == 0 { return none }
	value := compiled_sources_hash(sources)
	mask := header.list_slots - 1
	mut position := value & mask
	for {
		index := unsafe { header.list_table[position] }
		if index == 0 { return none }
		entry := unsafe { &header.lists[index - 1] }
		if entry.hash == value && entry.count == u64(sources.len)
			&& compiled_source_list_matches(sources, entry.sources) {
			mut result := []DeferredPropertySource{}
			point_array_at(mut result, u64(voidptr(entry.sources)), sources.len)
			return result
		}
		position = (position + 1) & mask
	}
	return none
}

// Writing

const retain_compiled_stylesheet_text_keys = os.getenv('VOX_RETAIN_COMPILED_STYLESHEET_TEXT_KEYS') == '1'

struct CompiledTextLocation {
	offset int
	length int
}

const scalar_css_records = os.getenv('VOX_SCALAR_CSS_RECORDS') == '1'

struct CompiledStylesheetWriter {
	address u64
mut:
	bytes           []u8
	empty_text      u64
	texts           map[string]u64
	text_locations  map[u64]CompiledTextLocation
	graphs          map[voidptr]u64
	pseudo_elements map[voidptr]u64
	indexed_lists   []CompiledSourceList
	source_slots    []u32
	source_lists    map[u64][]CompiledWrittenSources
}

struct CompiledWrittenSources {
	sources []DeferredPropertySource
	address u64
}

// A mapped buffer has none of the header that V's own buffers keep before their
// data: an array that claims one would write into it when sliced.
fn point_array_at[T](mut target []T, address u64, count int) {
	unsafe {
		target.flags = .nofree
		target.data = if count == 0 { nil } else { voidptr(address) }
		target.offset = 0
		target.len = count
		target.cap = count
	}
}

fn (mut w CompiledStylesheetWriter) reserve(size int) u64 {
	if scalar_css_records {
		for w.bytes.len % 8 != 0 { w.bytes << 0 }
	}
	// Include the alignment gap in the zero-filled region, even for an
	// empty record. The returned address still points past the gap.
	padding := (-w.bytes.len) & 7
	start := w.bytes.len
	unsafe {
		w.bytes.grow_len(size + padding)
		vmemset(&u8(w.bytes.data) + start, 0, size + padding)
	}
	return w.address + u64(start + padding)
}

fn (mut w CompiledStylesheetWriter) store(address u64, source voidptr, size int) {
	unsafe { vmemcpy(&u8(w.bytes.data) + int(address - w.address), source, size) }
}

// Every text has a terminator and is marked as a literal: it is never freed.
fn (mut w CompiledStylesheetWriter) text(value string) string {
	address := if !scalar_css_records && value.len == 0 {
		// Remember the mapped address, never a pointer into the growing buffer.
		if w.empty_text == 0 { w.empty_text = w.reserve(1) }
		w.empty_text
	} else if retain_compiled_stylesheet_text_keys {
		w.texts[value] or {
			written := w.reserve(value.len + 1)
			w.store(written, value.str, value.len)
			w.texts[value] = written
			written
		}
	} else {
		w.text_address(value)
	}
	return unsafe { string{ str: &u8(voidptr(address)), len: value.len, is_lit: 1 } }
}

fn (mut w CompiledStylesheetWriter) text_address(value string) u64 {
	mut key := hash.sum64_string(value, compiled_stylesheet_hash_seed)
	for {
		location := w.text_locations[key] or {
			address := w.reserve(value.len + 1)
			w.store(address, value.str, value.len)
			w.text_locations[key] = CompiledTextLocation{
				offset: int(address - w.address)
				length: value.len
			}
			return address
		}
		// Offsets remain valid when reserving space relocates the buffer.
		// Check the complete spelling, including embedded NULs in declarations.
		if location.length == value.len
			&& (value.len == 0 || unsafe {
				vmemcmp(&u8(w.bytes.data) + location.offset, value.str, value.len)
			} == 0) {
			return w.address + u64(location.offset)
		}
		key++
	}
	return 0
}

fn (mut w CompiledStylesheetWriter) name(source SelectorName) SelectorName {
	name := w.text(source.name)
	lower := if !scalar_css_records && source.name == source.lowercase_name {
		name
	} else {
		w.text(source.lowercase_name)
	}
	return SelectorName{ name: name, lowercase_name: lower }
}

fn (mut w CompiledStylesheetWriter) qualified_name(source SelectorQualifiedName) SelectorQualifiedName {
	return SelectorQualifiedName{ ...source, namespace_: w.text(source.namespace_), name: w.name(source.name) }
}

fn (mut w CompiledStylesheetWriter) attribute(source SelectorAttribute) SelectorAttribute {
	return SelectorAttribute{ ...source, qualified_name: w.qualified_name(source.qualified_name), value: w.text(source.value) }
}

fn (mut w CompiledStylesheetWriter) text_list(source []string) []string {
	address := w.reserve(source.len * int(sizeof(string)))
	for index, value in source {
		written := w.text(value)
		w.store(address + u64(index) * u64(sizeof(string)), &written, int(sizeof(string)))
	}
	mut result := []string{}
	point_array_at(mut result, address, source.len)
	return result
}

fn (mut w CompiledStylesheetWriter) selector_list(source SelectorList) SelectorList {
	address := w.reserve(source.selectors.len * int(sizeof(Selector)))
	for index, selector in source.selectors {
		written := w.selector(selector)
		w.store(address + u64(index) * u64(sizeof(Selector)), &written, int(sizeof(Selector)))
	}
	mut result := []Selector{}
	point_array_at(mut result, address, source.selectors.len)
	return SelectorList{ selectors: result }
}

fn (mut w CompiledStylesheetWriter) pseudo_class(source PseudoClassSelector) PseudoClassSelector {
	mut result := PseudoClassSelector{
		...source
		argument_selector_list: w.selector_list(source.argument_selector_list)
		languages:              w.text_list(source.languages)
		ident:                  PseudoClassIdent{ ...source.ident, string_value: w.text(source.ident.string_value) }
		levels:                 []i64{}
	}
	address := w.reserve(source.levels.len * int(sizeof(i64)))
	if source.levels.len > 0 { w.store(address, source.levels.data, source.levels.len * int(sizeof(i64))) }
	point_array_at(mut result.levels, address, source.levels.len)
	return result
}

fn (mut w CompiledStylesheetWriter) pseudo_element(source PseudoElementSelector) PseudoElementSelector {
	return PseudoElementSelector{
		...source
		name:              w.text(source.name)
		pt_name_selector:  PseudoElementPTNameSelector{ ...source.pt_name_selector, value: w.text(source.pt_name_selector.value) }
		compound_selector: w.selector(source.compound_selector)
		ident_list:        w.text_list(source.ident_list)
	}
}

// The target pseudo-element of a graph is a payload of one of its selectors.
fn (mut w CompiledStylesheetWriter) pseudo_element_payload(source &PseudoElementSelector) u64 {
	if source == unsafe { nil } { return 0 }
	if known := w.pseudo_elements[voidptr(source)] { return known }
	address := w.reserve(int(sizeof(PseudoElementSelector)))
	value := w.pseudo_element(*source)
	w.store(address, &value, int(sizeof(PseudoElementSelector)))
	w.pseudo_elements[voidptr(source)] = address
	return address
}

fn (mut w CompiledStylesheetWriter) expanded(source &SimpleSelectorInit) u64 {
	address := w.reserve(int(sizeof(SimpleSelectorInit)))
	offset := u64(voidptr(&source.pseudo_element)) - u64(voidptr(source))
	w.pseudo_elements[voidptr(&source.pseudo_element)] = address + offset
	value := SimpleSelectorInit{
		type_:          source.type_
		name:           w.name(source.name)
		qualified_name: w.qualified_name(source.qualified_name)
		attribute:      w.attribute(source.attribute)
		pseudo_class:   w.pseudo_class(source.pseudo_class)
		pseudo_element: w.pseudo_element(source.pseudo_element)
		invalid_text:   w.text(source.invalid_text)
	}
	w.store(address, &value, int(sizeof(SimpleSelectorInit)))
	return address
}

fn (mut w CompiledStylesheetWriter) simple(source &SimpleSelector, address u64) {
	mut result := SimpleSelector{ type_: source.type_ }
	result.clear_payload(source.payload_kind_)
	match source.payload_kind_ {
		.empty {}
		.name { unsafe { result.payload_.name = w.name(source.payload_.name) } }
		.qualified_name { unsafe { result.payload_.qualified_name = w.qualified_name(source.payload_.qualified_name) } }
		.attribute {
			written := w.reserve(int(sizeof(SelectorAttribute)))
			value := w.attribute(source.attribute())
			w.store(written, &value, int(sizeof(SelectorAttribute)))
			unsafe { result.payload_.attribute = &SelectorAttribute(voidptr(written)) }
		}
		.pseudo_class {
			written := w.reserve(int(sizeof(PseudoClassSelector)))
			value := w.pseudo_class(source.pseudo_class())
			w.store(written, &value, int(sizeof(PseudoClassSelector)))
			unsafe { result.payload_.pseudo_class = &PseudoClassSelector(voidptr(written)) }
		}
		.pseudo_element {
			written := w.pseudo_element_payload(unsafe { source.payload_.pseudo_element })
			unsafe { result.payload_.pseudo_element = &PseudoElementSelector(voidptr(written)) }
		}
		.invalid_text { unsafe { result.payload_.invalid_text = w.text(source.payload_.invalid_text) } }
		.expanded {
			written := w.expanded(unsafe { source.payload_.expanded })
			unsafe { result.payload_.expanded = &SimpleSelectorInit(voidptr(written)) }
		}
	}
	w.store(address, &result, int(sizeof(SimpleSelector)))
}

// Graphs are acyclic; shared ones are written once. Invalidation projections
// belong to the process that made them.
fn (mut w CompiledStylesheetWriter) selector(source Selector) Selector {
	if source.data_ == unsafe { nil } { return Selector{} }
	address := w.graphs[voidptr(source.data_)] or { w.graph(source.data_) }
	return Selector{ data_: unsafe { &SelectorData(voidptr(address)) } }
}

fn (mut w CompiledStylesheetWriter) graph(source &SelectorData) u64 {
	address := w.reserve(int(sizeof(SelectorData)))
	w.graphs[voidptr(source)] = address
	count := source.compound_selectors.len
	compounds := w.reserve(count * int(sizeof(CompoundSelector)))
	for compound_index in 0 .. count {
		compound := unsafe { &source.compound_selectors[compound_index] }
		simples := w.reserve(compound.simple_selectors.len * int(sizeof(SimpleSelector)))
		for index in 0 .. compound.simple_selectors.len {
			w.simple(unsafe { &compound.simple_selectors[index] }, simples + u64(index) * u64(sizeof(SimpleSelector)))
		}
		mut written := CompoundSelector{ combinator: compound.combinator }
		point_array_at(mut written.simple_selectors, simples, compound.simple_selectors.len)
		w.store(compounds + u64(compound_index) * u64(sizeof(CompoundSelector)), &written, int(sizeof(CompoundSelector)))
	}
	mut data := SelectorData{
		text:                          w.text(source.text)
		pseudo_element:                unsafe { &PseudoElementSelector(voidptr(w.pseudo_element_payload(source.pseudo_element))) }
		specificity:                   source.specificity
		sibling_invalidation_distance: source.sibling_invalidation_distance
		repeated_rule_parse:           source.repeated_rule_parse
		can_use_fast_matches:          source.can_use_fast_matches
		can_use_ancestor_filter:       source.can_use_ancestor_filter
		contains_the_nesting_selector: source.contains_the_nesting_selector
		contains_part_pseudo_element:  source.contains_part_pseudo_element
		contained_pseudo_classes:      source.contained_pseudo_classes
		ancestor_hashes:               source.ancestor_hashes
	}
	point_array_at(mut data.compound_selectors, compounds, count)
	w.store(address, &data, int(sizeof(SelectorData)))
	return address
}

fn (mut w CompiledStylesheetWriter) table(hashes []u64) (u64, int) {
	slots := compiled_table_slots(hashes.len)
	address := w.reserve(slots * int(sizeof(u32)))
	mut table := []u32{len: slots}
	for index, value in hashes {
		mut position := int(value & u64(slots - 1))
		for table[position] != 0 { position = (position + 1) & (slots - 1) }
		table[position] = u32(index + 1)
	}
	w.store(address, table.data, slots * int(sizeof(u32)))
	return address, slots
}

const retain_compiled_source_map = os.getenv('VOX_RETAIN_COMPILED_SOURCE_MAP') == '1'
const trace_compiled_source_index = os.getenv('VOX_TRACE_COMPILED_SOURCE_INDEX') == '1'

struct CompiledSourceList {
	sources []DeferredPropertySource
	hash u64
mut:
	address u64
}

// Build the lookup table while collecting the records it addresses. Common
// declaration blocks such as `display:none` only need one record per sheet.
fn index_compiled_source_lists(lists [][]DeferredPropertySource) ([]CompiledSourceList, []u32) {
	slots := compiled_table_slots(lists.len)
	mut table := []u32{len: slots}
	mut distinct := []CompiledSourceList{cap: lists.len}
	for sources in lists {
		value := compiled_sources_hash(sources)
		mut position := int(value & u64(slots - 1))
		for table[position] != 0 {
			entry := unsafe { &distinct[table[position] - 1] }
			if entry.hash == value && entry.sources.len == sources.len
				&& compiled_source_list_matches(sources, unsafe { &DeferredPropertySource(entry.sources.data) }) {
				break
			}
			position = (position + 1) & (slots - 1)
		}
		if table[position] != 0 { continue }
		distinct << CompiledSourceList{sources: sources, hash: value}
		table[position] = u32(distinct.len)
	}
	return distinct, table
}

// Each distinct declaration list is written once, for the lookup table and
// for every rule that has it.
fn (mut w CompiledStylesheetWriter) sources(list []DeferredPropertySource, value u64) u64 {
	if list.len == 0 { return 0 }
	// Reuse the table destined for the file. Rule-only blocks (such as
	// nested declarations) may be missing, so keep a separate overflow map.
	if w.source_slots.len > 0 {
		mask := w.source_slots.len - 1
		mut position := int(value & u64(mask))
		for w.source_slots[position] != 0 {
			entry := unsafe { &w.indexed_lists[w.source_slots[position] - 1] }
			if entry.hash == value && entry.sources.len == list.len
				&& compiled_source_list_matches(list, unsafe { &DeferredPropertySource(entry.sources.data) }) {
				if trace_compiled_source_index { eprintln('Vox source index: reused') }
				return entry.address
			}
			position = (position + 1) & mask
		}
	}
	candidates := w.source_lists[value] or { []CompiledWrittenSources{} }
	for candidate in candidates {
		if candidate.sources.len == list.len
			&& compiled_source_list_matches(list, unsafe { &DeferredPropertySource(candidate.sources.data) }) {
			return candidate.address
		}
	}
	address := w.write_sources(list)
	mut known := w.source_lists[value] or { []CompiledWrittenSources{} }
	known << CompiledWrittenSources{sources: list, address: address}
	w.source_lists[value] = known
	return address
}

fn (mut w CompiledStylesheetWriter) write_sources(list []DeferredPropertySource) u64 {
	address := w.reserve(list.len * int(sizeof(DeferredPropertySource)))
	for index in 0 .. list.len {
		source := unsafe { &list[index] }
		spelling := w.text(unsafe { tos(source.spelling, source.name_length + source.text_length + 1) })
		written := DeferredPropertySource{
			spelling:    spelling.str
			name_length: source.name_length
			text_length: source.text_length
			important:   source.important
		}
		w.store(address + u64(index) * u64(sizeof(DeferredPropertySource)), &written, int(sizeof(DeferredPropertySource)))
	}
	return address
}

fn encode_compiled_stylesheet(entries []CompiledStylesheetEntry, lists [][]DeferredPropertySource, rules ?[]CompiledRuleInput,
	token_text string, abi u64, address u64) []u8 {
	mut w := CompiledStylesheetWriter{ address: address }
	w.reserve(int(sizeof(CompiledStylesheetHeader)))
	mut hashes := []u64{cap: entries.len}
	selectors := w.reserve(entries.len * int(sizeof(CompiledSelector)))
	for index, entry in entries {
		written := CompiledSelector{
			hash: compiled_selector_hash(entry.text, entry.slot)
			slot: u64(entry.slot)
			text: w.text(entry.text)
			data: w.selector(entry.selector).data_
		}
		hashes << written.hash
		w.store(selectors + u64(index) * u64(sizeof(CompiledSelector)), &written, int(sizeof(CompiledSelector)))
	}
	selector_table, selector_slots := w.table(hashes)
	mut distinct_lists, source_table := index_compiled_source_lists(lists)
	records := w.reserve(distinct_lists.len * int(sizeof(CompiledDeclarationSources)))
	for index, mut entry in distinct_lists {
		list := entry.sources
		entry.address = if retain_compiled_source_map { w.sources(list, entry.hash) }
			else if list.len == 0 { u64(0) }
			else { w.write_sources(list) }
		record := CompiledDeclarationSources{
			hash:    entry.hash
			sources: unsafe { &DeferredPropertySource(voidptr(entry.address)) }
			count:   u64(list.len)
		}
		w.store(records + u64(index) * u64(sizeof(CompiledDeclarationSources)), &record, int(sizeof(CompiledDeclarationSources)))
	}
	if !retain_compiled_source_map {
		w.indexed_lists = distinct_lists
		w.source_slots = source_table
	}
	table_size := source_table.len * int(sizeof(u32))
	list_table := w.reserve(table_size)
	w.store(list_table, source_table.data, table_size)
	mut rule_records, mut rule_count, mut has_rules := u64(0), u64(0), u64(0)
	written_token_text := w.text(token_text)
	if converted := rules {
		rule_records = w.rules(converted)
		rule_count = u64(converted.len)
		has_rules = 1
	}
	header := CompiledStylesheetHeader{
		magic:          compiled_stylesheet_magic
		abi:            abi
		address:        address
		size:           u64(w.bytes.len)
		content_hash:   compiled_stylesheet_content_hash(w.bytes)
		selectors:      unsafe { &CompiledSelector(voidptr(selectors)) }
		selector_count: u64(entries.len)
		selector_table: unsafe { &u32(voidptr(selector_table)) }
		selector_slots: u64(selector_slots)
		lists:          unsafe { &CompiledDeclarationSources(voidptr(records)) }
		list_count:     u64(distinct_lists.len)
		list_table:     unsafe { &u32(voidptr(list_table)) }
		list_slots:     u64(source_table.len)
		rules:          unsafe { &CompiledRule(voidptr(rule_records)) }
		rule_count:     rule_count
		has_rules:      has_rules
		token_text:     written_token_text
	}
	w.store(address, &header, int(sizeof(CompiledStylesheetHeader)))
	return w.bytes
}
