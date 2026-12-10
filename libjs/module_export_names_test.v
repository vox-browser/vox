// SPDX-License-Identifier: BSD-2-Clause
module libjs

fn test_module_export_names_reject_unpaired_surrogates_at_every_position() {
	for name in [r'\uD800', r'\uDC00', r'a\uD800b', r'a\uDC00b',
		r'\uD800\uD800', r'\uDC00\uD800', r'\uD800x\uDC00', r'\u{DFFF}'] {
		for source in ['const x=1;export {x as "${name}"};',
			'import {"${name}" as x} from "dep";',
			'export {"${name}" as x} from "dep";',
			'export * as "${name}" from "dep";'] {
			parsed := parse_source(source, .module)
			assert parsed.has_errors(), source
		}
	}
}

fn test_module_export_names_decode_string_escapes_and_keep_unicode_pairs() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut record := SourceTextModule.parse(r'const x=42;export {x as "\x41", x as "C\nD", x as "\uD83D\uDE00", x as "\u{1F601}", x as "\0", x as ""};',
		vm.realm(), 'escaped-export-names.mjs', unsafe { nil })!
	record.link(mut vm)!
	assert record.evaluate(mut vm)!.promise.state == .fulfilled
	for name in ['A', 'C\nD', '😀', '😁', '\x00', ''] {
		assert record.local_export_value(mut vm, name)!.as_double() == 42, name
	}
	for name in [r'\uD83D\uDE00', r'\u{1F600}', r'\x41', r'C\nD', ''] {
		assert !parse_source('import {"${name}" as x} from "dep";', .module).has_errors()
		assert !parse_source('export * as "${name}" from "dep";', .module).has_errors()
	}
}

fn test_import_attribute_duplicates_use_decoded_string_keys() {
	assert parse_source(r'import "dep" with {type:"json", "\x74ype":"json"};', .module).has_errors()
	assert !parse_source(r'import "dep" with {"\x74ype":"j\u0073on"};', .module).has_errors()
}
