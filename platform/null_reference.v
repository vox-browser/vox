module platform

// null_reference is the nil sentinel of a non-option reference `&T`.
// Current V rejects `return nil` from a function that is not `@[unsafe]`,
// because callers of a safe function expect a valid reference. Functions
// translated from nullable pointers still return nil as a documented
// sentinel that their callers test; they spell it
// `return unsafe { platform.null_reference[T]() }` so every such contract
// stays explicit and can move to `?&T` one function at a time.
@[unsafe]
pub fn null_reference[T]() &T {
	return unsafe { nil }
}
