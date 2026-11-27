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


// Only growth allocates. Keep the backing arrays in the parser workspace;
// elements and the completed lists still belong to the AST's allocator.
@[inline]
fn append_parser_list[T](mut collector ScopeCollector, mut scratch []T, item T) {
	if scratch.len < scratch.cap {
		push_within_capacity(mut scratch, item)
		return
	}
	workspace := collector.enter_workspace()
	scratch << item
	collector.leave_workspace(workspace)
}
