module libjs

import os

const borrow_compiler_statements = os.getenv('VOX_LIBJS_BORROW_COMPILER_STATEMENTS') != '0'

// The emitter reads the syntax synchronously. Its callers already bound the
// index and keep the statement array live until emission returns.
@[inline]
fn compiler_statement_at(statements []Statement, index int) &Statement {
	if borrow_compiler_statements {
		return unsafe { &Statement(statements.data) + index }
	}
	statement := statements[index]
	return &statement
}

$if test {
	__global statement_temporary_reuse_disabled bool
	pub fn set_statement_temporary_reuse_for_testing(enabled bool) {
		statement_temporary_reuse_disabled = !enabled
	}
}

// Only complete script/function body statements have this boundary. Locals,
// reserved completion registers and declaration/parameter setup stay below
// base. Nested blocks, loop bodies, finally bodies and expression evaluation
// keep their ordinary allocation, including temporaries held across a nested
// statement or a suspension. No instruction/PC/source-map entry is removed.
fn (mut generator BytecodeGenerator) body_statements(mut vm VM, statements []Statement) ! {
	$if test {
		if statement_temporary_reuse_disabled {
			for index in 0 .. statements.len { generator.statement(mut vm, compiler_statement_at(statements, index))! }
			return
		}
	}
	base := generator.executable.registers_and_locals_count
	mut maximum := base
	for index in 0 .. statements.len {
		generator.executable.registers_and_locals_count = base
		generator.statement(mut vm, compiler_statement_at(statements, index))!
		if generator.executable.registers_and_locals_count > maximum {
			maximum = generator.executable.registers_and_locals_count
		}
	}
	generator.executable.registers_and_locals_count = maximum
}
