// Copyright (c) 2026-present, the Ladybird developers.
// SPDX-License-Identifier: BSD-2-Clause

module dom

// Ladybird 786ea690c1a419593e7b22d353ea8057f1ddad67.
fn test_foreign_raw_text_names_escape_text_during_html_serialization() {
	mut document := Document.create(url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	for namespace_ in [namespace_html_uri, namespace_svg_uri, 'http://www.w3.org/1998/Math/MathML'] {
		for name in ['style', 'script', 'xmp', 'iframe', 'noembed', 'noframes', 'plaintext'] {
			mut element := document.create_element_ns(namespace_, name)!
			mut node := element.as_node()
			node.append_child(document.create_text_node('</svg><img>').as_node())!
			expected := if namespace_ == namespace_html_uri { '</svg><img>' } else { '&lt;/svg&gt;&lt;img&gt;' }
			assert element.inner_html()! == expected
			assert element.outer_html()! == '<${name}>${expected}</${name}>'
		}
	}
}

fn test_foreign_noscript_escapes_text_regardless_of_scripting_state() {
	mut document := Document.create(url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	for namespace_ in [namespace_svg_uri, 'http://www.w3.org/1998/Math/MathML'] {
		mut element := document.create_element_ns(namespace_, 'noscript')!
		mut node := element.as_node()
		node.append_child(document.create_text_node('</svg><img>').as_node())!
		assert element.outer_html()! == '<noscript>&lt;/svg&gt;&lt;img&gt;</noscript>'
	}
}

fn test_foreign_void_names_keep_children_and_end_tags() {
	mut document := Document.create(url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	for namespace_ in [namespace_html_uri, namespace_svg_uri, 'http://www.w3.org/1998/Math/MathML'] {
		for name in ['link', 'input', 'br', 'img', 'basefont', 'bgsound', 'frame', 'keygen'] {
			mut element := document.create_element_ns(namespace_, name)!
			mut node := element.as_node()
			node.append_child(document.create_text_node('text').as_node())!
			expected := if namespace_ == namespace_html_uri { '<${name}>' } else { '<${name}>text</${name}>' }
			assert element.outer_html()! == expected
		}
	}
}

fn test_fragment_serialization_preserves_siblings_and_nested_markup() {
	mut document := Document.create(url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	root := document.create_element_ns(namespace_html_uri, 'div')!
	mut parent := root.as_node()
	mut span := document.create_element_ns(namespace_html_uri, 'span')!
	span.set_attribute_value('title', 'a&"')
	mut child := span.as_node()
	child.append_child(document.create_text_node('x<y').as_node())!
	assert span.inner_html()! == 'x&lt;y'
	saved := child.text_content()?
	assert saved == 'x<y'
	parent.append_child(child)!
	parent.append_child(document.create_comment('tail').as_node())!
	parent.append_child(document.create_element_ns(namespace_html_uri, 'br')!.as_node())!
	parent.append_child(document.create_text_node('&').as_node())!
	expected := '<span title="a&amp;&quot;">x&lt;y</span><!--tail--><br>&amp;'
	assert parent.text_content()? == 'x<y&'
	assert root.inner_html()! == expected
	assert root.outer_html()! == '<div>${expected}</div>'
	child.append_child(document.create_text_node('!').as_node())!
	assert child.text_content()? == 'x<y!'
	assert saved == 'x<y'
}

fn test_fragment_single_text_shortcut_respects_template_and_serializable_shadow_content() {
	mut document := Document.create(url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	template_element := document.create_element_ns(namespace_html_uri, 'template')!
	mut template_node := template_element.as_node()
	template_node.append_child(document.create_text_node('ordinary').as_node())!
	template := unsafe { &HTMLTemplateElement(template_element) }
	mut content := template.content().as_node()
	content.append_child(document.create_text_node('template text').as_node())!
	assert template_element.inner_html()! == 'template text'
	mut host := document.create_element_ns(namespace_html_uri, 'div')!
	mut light := host.as_node()
	light.append_child(document.create_text_node('light').as_node())!
	root := host.attach_shadow(ShadowRootInit{ mode: .open, serializable: true })!
	mut shadow := root.as_node()
	shadow.append_child(document.create_text_node('shadow').as_node())!
	assert host.inner_html()! == 'light'
	assert host.get_html(GetHTMLOptions{serializable_shadow_roots: true})! == '<template shadowrootmode="open" shadowrootserializable="">shadow</template>light'
}

// Ladybird ea58ced171ff93b774680f5099dd78201bb3eea9.
fn test_deep_detached_html_serialization_keeps_the_innermost_leaf_and_closing_tags() {
	mut document := Document.create(url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	root := document.create_element_ns(namespace_html_uri, 'div')!
	mut leaf := root.as_node()
	// Link the detached fixture directly to avoid quadratic insertion checks.
	depth := if separate_html_buffers { 64 } else { 16384 }
	for _ in 0 .. depth {
		mut child := document.create_element_ns(namespace_html_uri, 'i')!.as_node()
		child.parent_ = leaf
		child.index_in_parent_ = 0
		leaf.children << child
		leaf = child
	}
	mut text := document.create_text_node('&').as_node()
	text.parent_ = leaf
	text.index_in_parent_ = 0
	leaf.children << text
	expected := '<i>'.repeat(depth) + '&amp;' + '</i>'.repeat(depth)
	assert root.inner_html()! == expected
	assert root.outer_html()! == '<div>' + expected + '</div>'
}
