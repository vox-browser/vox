// SPDX-License-Identifier: BSD-2-Clause
module libjs

import platform

// A module's import and export statements, in program order, with names
// owned outside its syntax. SourceTextModule's [[RequestedModules]],
// [[ImportEntries]] and export entries come from it, so loading, linking and
// export resolution never need the syntax tree again once it was built, and a
// module whose syntax was released is not parsed again to link it.
struct ModuleStatementSummary {
	is_import      bool
	module_request ?ModuleRequest
	imports        []ImportEntry
	exports        []ExportEntry
}

@[heap]
struct ModuleSummary {
	statements []ModuleStatementSummary
}

fn own_module_request(request ModuleRequest) ModuleRequest {
	return ModuleRequest{
		module_specifier: request.module_specifier.clone()
		attributes:       request.attributes.map(ImportAttribute{key: it.key.clone(), value: it.value.clone()})
	}
}

fn own_optional_name(name ?Utf16String) ?Utf16String {
	if value := name { return value.clone() }
	return none
}

fn module_summary_from_program(program ProgramData) &ModuleSummary {
	mut statements := []ModuleStatementSummary{}
	for statement in program.scope.children {
		if statement.kind.tag == .import_stmt {
			data := statement.kind.import_data() or { continue }
			statements << ModuleStatementSummary{
				is_import:      true
				module_request: own_module_request(data.module_request)
				imports:        data.entries.map(ImportEntry{import_name: own_optional_name(it.import_name), local_name: it.local_name.clone()})
			}
		} else if statement.kind.tag == .export_stmt {
			data := statement.kind.export_data() or { continue }
			statements << ModuleStatementSummary{
				module_request: if request := data.module_request { ?ModuleRequest(own_module_request(request)) } else { none }
				exports:        data.entries.map(ExportEntry{kind: it.kind, export_name: own_optional_name(it.export_name), local_or_import_name: own_optional_name(it.local_or_import_name)})
			}
		}
	}
	return &ModuleSummary{statements: statements}
}

// Built from the syntax on first use, which loading reaches before any
// release; afterwards it outlives the syntax.
fn (module_record &SourceTextModule) module_summary() ?&ModuleSummary {
	if summary := module_record.summary_ { return summary }
	mut owner := unsafe { &SourceTextModule(module_record) }
	if cached := code_cache_entry(module_record.parsed) {
		if summary := cached.summary {
			owner.summary_ = summary
			return summary
		}
	}
	module_record.parsed.ensure_syntax() or { return none }
	program := module_record.parsed.program.kind.program_data() or { return none }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	summary := module_summary_from_program(program)
	owner.summary_ = summary
	return summary
}
