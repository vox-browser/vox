module libjs

// Own-property storage always owns an unsliced, managed V buffer. The shape
// provides its element type, so the object only needs the varying fields.
struct ObjectPropertyStorage {
mut:
	data voidptr
	len  int
	cap  int
}

@[inline]
fn ObjectPropertyStorage.from_array[T](values []T) ObjectPropertyStorage {
	$if test {
		assert values.offset == 0 && values.flags == .managed
	}
	return ObjectPropertyStorage{data: values.data, len: values.len, cap: values.cap}
}

// Reconstruct the full header when a storage operation needs the V array API.
// A view is local to that operation, and its caller publishes any changed fields.
@[inline]
fn (storage &ObjectPropertyStorage) view[T]() []T {
	return array{data: storage.data, len: storage.len, cap: storage.cap,
		element_size: int(sizeof(T)), flags: .managed}
}

@[inline]
fn (storage &ObjectPropertyStorage) at[T](index int) T {
	assert index >= 0 && index < storage.len
	return unsafe { (&T(storage.data))[index] }
}

@[inline]
fn (mut storage ObjectPropertyStorage) set[T](index int, value T) {
	assert index >= 0 && index < storage.len
	unsafe { (&T(storage.data))[index] = value }
}

@[inline]
fn (object &Object) dictionary_properties() []OwnProperty {
	return object.properties.view[OwnProperty]()
}

@[inline]
fn (mut object Object) set_dictionary_properties(properties []OwnProperty) {
	object.properties = ObjectPropertyStorage.from_array(properties)
}
