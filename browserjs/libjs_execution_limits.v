// SPDX-License-Identifier: BSD-2-Clause
module browserjs

import dom
import libjs

// Document entries share one budget across their module graph and nested
// callbacks. GitHub's repository React commits can exceed 10 million
// instructions during hydration and same-document navigation.
const libjs_document_instruction_limit = u64(20_000_000)

// ChatGPT hydrates its signed-out composer in a single promise job that can
// exhaust the ordinary document budget.
fn libjs_document_execution_limits(document &dom.Document) libjs.ExecutionLimits {
	limit := if document.origin().serialize() == 'https://chatgpt.com' {
		u64(100_000_000)
	} else {
		libjs_document_instruction_limit
	}
	return libjs.ExecutionLimits{max_instructions: limit}
}

fn (runtime &Runtime) libjs_execution_limits() libjs.ExecutionLimits {
	if host := runtime.libjs_document_host_ {
		return host.execution_limits()
	}
	return libjs.ExecutionLimits{max_instructions: 1_000_000}
}
