module libjs

import os

const scan_block_bindings_once = os.getenv('VOX_LIBJS_SCAN_BLOCK_BINDINGS_ONCE') != '0'

pub struct EmptyScopeActivity {
pub:
	elided   u64
	retained u64
}

$if test {
	__global empty_scopes_disabled_for_test bool
	__global empty_scopes_diagnostic_for_test bool
	__global empty_scopes_elided_for_test u64
	__global empty_scopes_retained_for_test u64
	pub fn set_empty_scope_elision_for_testing(enabled bool) {
		empty_scopes_disabled_for_test = !enabled
	}
	// Compilation counts; native activity separately verifies executed no-ops.
	pub fn diagnose_empty_scopes_for_testing(enabled bool) EmptyScopeActivity {
		previous := EmptyScopeActivity{empty_scopes_elided_for_test, empty_scopes_retained_for_test}
		empty_scopes_elided_for_test = 0
		empty_scopes_retained_for_test = 0
		empty_scopes_diagnostic_for_test = enabled
		return previous
	}
}

// A block whose let/const bindings all live in registers needs no environment.
fn (generator &BytecodeGenerator) elide_empty_block(scope &ScopeData) bool {
	mut eligible := if scan_block_bindings_once {
		generator.can_elide_block_environment(scope)
	} else {
		elide_empty_block_after_lexical_scan(scope, generator.lexicals_in_registers(scope.children))
	}
	$if test {
		if empty_scopes_disabled_for_test { eligible = false }
		if empty_scopes_diagnostic_for_test {
			if eligible { empty_scopes_elided_for_test++ } else { empty_scopes_retained_for_test++ }
		}
	}
	return eligible
}

fn (generator &BytecodeGenerator) can_elide_block_environment(scope &ScopeData) bool {
	if scope.contains_direct_call_to_eval || scope.annexb_function_names.len != 0 { return false }
	children := scope.children
	for index in 0 .. children.len {
		child := unsafe { &children[index] }
		match child.kind.tag {
			.class_declaration, .function_declaration { return false }
			.labelled {
				if child.function_declaration_for_labelled_item() != none { return false }
			}
			.variable_declaration {
				if child.kind.decl_kind != .var_kind && !generator.declaration_in_registers(child) { return false }
			}
			else {}
		}
	}
	return true
}

fn elide_empty_block_after_lexical_scan(scope &ScopeData, lexicals_in_registers bool) bool {
	mut eligible := !scope.contains_direct_call_to_eval && scope.annexb_function_names.len == 0
	for child in scope.children {
		if child.kind.tag == .class_declaration || child.function_declaration_for_labelled_item() != none
			|| (child.kind.tag == .variable_declaration && child.kind.decl_kind != .var_kind
			&& !lexicals_in_registers) {
			eligible = false
			break
		}
	}
	return eligible
}
