module html

import dom

fn test_svg_image_document_decodes_both_utf16_byte_orders() {
	source := '<svg xmlns="http://www.w3.org/2000/svg" width="18" height="24"/>'
	for little in [true, false] {
		mut bytes := if little { [u8(0xff), 0xfe] } else { [u8(0xfe), 0xff] }
		for byte in source.bytes() {
			bytes << if little { byte } else { u8(0) }
			bytes << if little { u8(0) } else { byte }
		}
		mut document := decode_svg_image_document(dom.URL{ value: 'https://example.test/image.svg' }, bytes)!
		defer { document.finalize() }
		root := document.document_element()?
		assert root.local_name() == 'svg'
		assert root.get_attribute_value('width') == '18'
		assert document.get_encoding()? == if little { 'UTF-16LE' } else { 'UTF-16BE' }
	}
}

fn test_svg_image_document_honors_xml_declaration_and_rejects_invalid_bytes() {
	mut bytes := '<?xml version="1.0" encoding="windows-1252"?><svg xmlns="http://www.w3.org/2000/svg" id="'.bytes()
	bytes << u8(0xe9)
	bytes << '"/>'.bytes()
	address := dom.URL{ value: 'https://example.test/image.svg' }
	mut document := decode_svg_image_document(address, bytes)!
	defer { document.finalize() }
	assert document.document_element()?.get_attribute_value('id') == 'é'
	for invalid in [[u8(0xff), 0xfe, 0x41], [u8(0xc0), 0xaf]] {
		if mut unexpected := decode_svg_image_document(address, invalid) {
			unexpected.finalize()
			assert false
		}
	}
}
