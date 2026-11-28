module libjs

// Parser lists gather their elements on a per-parser scratch stack and are
// copied once into an exact-size array. Grown from two slots by doubling,
// each list copied its elements again at every step and, with the prealloc
// arena, left every outgrown buffer behind; lists are short and their
// elements large (Statement 552, CallArgument 320, Expression 264 bytes).
// A nested list pushes above its enclosing list's elements and takes its
// own back before the enclosing list continues, so each list's elements stay
// contiguous from the mark it started at.
@[inline]
fn take_scratch_list[T](mut scratch []T, mark int) []T {
	result := scratch[mark..].clone()
	unsafe {
		scratch.len = mark
	}
	return result
}

// Published lists own their copies, and interned names have separate text
// allocations. At the end of parsing only the scratch containers are dead.
fn (parser &Parser) release_scratch_pages() {
	$if prealloc {
		release_parser_buffer_pages(parser.statement_scratch)
		release_parser_buffer_pages(parser.argument_scratch)
		release_parser_buffer_pages(parser.expression_scratch)
		release_parser_buffer_pages(parser.property_scratch)
		release_parser_buffer_pages(parser.element_scratch)
		release_parser_buffer_pages(parser.declarator_scratch)
		release_parser_buffer_pages(parser.parameter_scratch)
		release_parser_buffer_pages(parser.names.entries)
		release_parser_buffer_pages(parser.names.slots)
	}
}

fn release_parser_buffer_pages[T](buffer []T) {
	$if prealloc {
		prealloc_discard_pages(buffer.data, uint(buffer.cap) * uint(sizeof(T)))
	}
}
