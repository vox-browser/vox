module libjs

// `array << value` is a helper call that checks capacity and copies the
// element bytes. Per-call stacks push one small element into existing
// capacity almost every time; only growth needs the helper.
@[inline]
fn push_within_capacity[T](mut values []T, value T) {
	if values.len < values.cap {
		unsafe {
			mut data := &T(values.data)
			data[values.len] = value
			values.len++
		}
		return
	}
	values << value
}

// The compiler owns these arrays until it publishes the executable. They
// can return the old buffer's pages as soon as growth has copied its values.
@[inline]
fn push_compiler_output[T](mut values []T, value T) {
	$if prealloc {
		if values.len == values.cap {
			previous := values.data
			bytes := uint(values.cap) * uint(sizeof(T))
			values << value
			if previous != values.data {
				prealloc_discard_pages(previous, bytes)
			}
			return
		}
	}
	push_within_capacity(mut values, value)
}

// array.last() followed by delete_last(), with one emptiness check.
@[inline]
fn pop_last[T](mut values []T, empty_message string) T {
	if values.len == 0 { panic(empty_message) }
	unsafe {
		values.len--
		return (&T(values.data))[values.len]
	}
}
