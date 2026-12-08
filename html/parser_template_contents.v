module html

// https://html.spec.whatwg.org/multipage/parsing.html#parsing-template-contents
fn (p &HTMLParser) parsing_template_contents() bool {
	if p.stack_of_open_elements.contains_template_element() {
		return true
	}
	if context := p.context_element {
		return element_in_namespace(context, ns_html) && context.local_name() == 'template'
	}
	return false
}
