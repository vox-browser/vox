module libjs

import platform

// Literal programs live with the executable that compiled and validated them.
// Pattern operands are assigned increasing constant indices during generation.
struct RegExpLiteralProgram {
	constant_index u32
	engine         &RegexEngine = unsafe { nil }
	lazy           &LazyRegexEngine = unsafe { nil }
}

// A literal of cached code (code_cache.v). Its pattern compiled when the code
// did, so its program is compiled only when an object first matches. All
// objects the literal creates share it.
@[heap]
struct LazyRegexEngine {
	pattern Utf16String
	flags   Utf16String
mut:
	engine &RegexEngine = unsafe { nil }
}

fn (lazy &LazyRegexEngine) compiled() &RegexEngine {
	if lazy.engine != unsafe { nil } { return lazy.engine }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut owner := unsafe { &LazyRegexEngine(lazy) }
	owner.engine = compile_regexp_engine(lazy.pattern, lazy.flags) or {
		panic('LibJS code cache: a stored RegExp literal does not compile: ${err.msg()}')
	}
	return owner.engine
}

// The shared engine of a literal in a mapped executable.
fn (executable &Executable) lazy_regexp_literal(constant_index u32, pattern Utf16String, flags Utf16String) &LazyRegexEngine {
	for program in executable.regexp_literal_programs {
		if program.constant_index == constant_index { return program.lazy }
	}
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	lazy := &LazyRegexEngine{pattern: pattern, flags: flags}
	mut owner := unsafe { &Executable(executable) }
	owner.regexp_literal_programs << RegExpLiteralProgram{constant_index: constant_index, lazy: lazy}
	return lazy
}

fn (executable &Executable) regexp_literal_engine(constant_index u32) ?&RegexEngine {
	mut low := 0
	mut high := executable.regexp_literal_programs.len
	for low < high {
		middle := low + (high - low) / 2
		entry := executable.regexp_literal_programs[middle]
		if constant_index < entry.constant_index {
			high = middle
		} else if constant_index > entry.constant_index {
			low = middle + 1
		} else {
			return entry.engine
		}
	}
	return none
}
