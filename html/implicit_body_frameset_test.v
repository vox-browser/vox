module html

fn test_implicit_body_after_template_resets_frameset_ok() {
	for source in ['<head><template></template></head><p><frameset>', '<template>x</template><p><frameset>', '<head></head><template></template><p><frameset>'] {
		document := parse_document(source)
		html_element := document.document_element() or { panic('missing html') }
		children := html_element.as_node().children_as_vector()
		assert children.len == 2
		assert (children[1].as_element() or { panic('missing frameset') }).local_name() == 'frameset'
	}
}

fn test_explicit_body_and_visible_text_still_disallow_frameset() {
	for source in ['<body><template></template><frameset>', '<template></template>text<frameset>'] {
		document := parse_document(source)
		html_element := document.document_element() or { panic('missing html') }
		children := html_element.as_node().children_as_vector()
		assert (children[1].as_element() or { panic('missing body') }).local_name() == 'body'
	}
}
