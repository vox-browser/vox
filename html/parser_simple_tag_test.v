module html

fn assert_same_tree_tokens(markup string) {
	mut reference := HTMLTokenizer.new(markup)
	mut fast := HTMLTokenizer.new(markup)
	for {
		token := reference.next_token() or { break }
		result := fast.next_tree_token(.no) or { panic('missing token') }
		assert result == token
		assert fast.current_offset == reference.current_offset
		assert fast.prev_offset == reference.prev_offset
		assert fast.source_positions == reference.source_positions
		assert fast.last_emitted_start_tag_name == reference.last_emitted_start_tag_name
		if token.is_end_of_file() { break }
	}
}

fn test_simple_tag_positions_and_duplicate_attributes_match_tokenizer() {
	mut t := HTMLTokenizer.new('<a id="123" id="second" data-x=\'→\' >')
	token := t.consume_simple_tag() or { panic('expected literal tag') }
	assert token.had_duplicate_attribute()
	assert token.attribute('id')? == '123'
	for input in [
		'<div><p>text</p></div>',
		'abc\n π <a id="123" id="second" data-x=\'→\' >x</a >',
		'<img src="abc.gif"  width="40" alt=""><b>ok</b>',
		'<tr class="athing comtr" id="1"><td><a href="x?a=1&amp;b=2">link</a></td></tr>',
		'<svg><path d="M0 0"/><text>text</text></svg>',
		'<a x="1" y="2" a="3" b="4" c="5" d="6" e="7" f="8" g="9">',
		'<b x="α→" y="x > y">x</b>\r\n<link rel="x">',
		'<script src="a"></script><!--x--><style></style>',
		'<A ID="a">X</A><span\n id="y">\n</span>',
		'<div hidden> <i a=foo></i><p id="\u0000"><input type="x',
	] {
		assert_same_tree_tokens(input)
	}
}

fn test_simple_tag_fallback_does_not_consume_partial_input() {
	for markup in ['<span a="x&amp;y">', '<a href="x\ny">', '<br/>', '<div a=', '<tr', '<', '</',
		'<x A="b">'] {
		mut t := HTMLTokenizer.new(markup)
		assert t.consume_simple_tag() == none
		assert t.current_offset == 0
		assert t.source_positions == [Position{}]
		mut expected := HTMLTokenizer.new(markup)
		assert t.next_tree_token(.no) == expected.next_token()
	}
	mut t := HTMLTokenizer.new('<a href="abc">')
	t.insertion_point = 5
	assert t.next_tree_token(.yes) == none
	assert t.current_offset == 5
}

fn test_discovery_simple_tags_match_state_machine() {
	for markup in [
		'<div data-tag="<link href=wrong.css>" id="first" id="last"></div>',
		'<img data-img=unquoted src="x&amp;y"><link href="real.css" rel="stylesheet">',
		'<a data-x="😀" class="c" href="a">x</a>\n<script src="b"></script>',
		'<input data-id="α" data-id="β"><p data-x="a\nb">x</p>',
		'<img data-broken="unfinished',
	] {
		mut reference := HTMLTokenizer.new_for_navigation_resource_discovery(markup)
		mut actual := HTMLTokenizer.new_for_navigation_resource_discovery(markup)
		for {
			expected := reference.next_token_impl(.no) or { break }
			token := actual.next_token() or { panic('missing discovery token') }
			assert token == expected, markup
			assert actual.current_offset == reference.current_offset
			assert actual.prev_offset == reference.prev_offset
			assert actual.source_positions == reference.source_positions
			assert actual.last_emitted_start_tag_name == reference.last_emitted_start_tag_name
			if token.is_end_of_file() { break }
		}
	}
}
