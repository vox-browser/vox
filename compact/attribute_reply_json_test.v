module main

import browserjs
import html
import x.json2

// setAttribute and inline style writes reply with the element's attribute
// state, now written directly. The replies must keep json2's exact bytes.
fn test_attribute_replies_match_their_json2_encoding() {
	mut document := html.parse_document('<!doctype html><body><div id="host" class="a b" title="q &quot;x&quot; \\ é" style="color: red"></div></body>')
	mut runtime := browserjs.Runtime.create_with_engine(.javascriptcore)
	defer { runtime.close(); document.finalize() }
	mut host := document.get_element_by_id('host') or { panic('host') }
	host.set_attribute_value('data-zeta', 'tab\tnewline\n')
	mut binding := &CompactElementQueryBinding{ document: document, runtime: &runtime }
	assert binding.element_attribute_snapshot_reply_json(host) == '{"refresh":[]}'
	binding.keys[voidptr(host)] = 'element-1'
	assert binding.element_attribute_snapshot_reply_json(host) == json2.encode({
		'refresh': binding.element_attribute_snapshot(host)
	})
	records, attributes := browserjs.compact_attribute_state(host)
	for result in [json2.Any(''), json2.Any('red'), json2.Any(true), json2.Any([json2.Any('color')])] {
		assert compact_inline_style_reply_json(host, result) == json2.encode({
			'value':            result
			'styleText':        json2.Any(host.get_attribute_value('style'))
			'attributeRecords': json2.Any(records)
			'attributes':       json2.Any(attributes)
		})
	}
}
