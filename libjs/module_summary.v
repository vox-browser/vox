// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import platform

const index_module_export_lists = os.getenv('VOX_LIBJS_INDEX_MODULE_EXPORT_LISTS') != '0'
const index_module_export_imports = os.getenv('VOX_LIBJS_INDEX_MODULE_EXPORT_IMPORTS') != '0'
const module_export_index_minimum = 16
const module_export_index_limit = 4096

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
	export_positions &PositionTable = unsafe { nil }
}

@[heap]
struct ModuleSummary {
	statements []ModuleStatementSummary
	imported_locals &ModuleImportedLocals = unsafe { nil }
}

struct ModuleImportLocation {
	statement int
	entry     int
}

@[heap]
struct ModuleImportedLocals {
	locations []ModuleImportLocation
	positions PositionTable
}

struct ModuleLocalImport {
	request ModuleRequest
	import_name ?Utf16String
}

fn new_module_summary(statements []ModuleStatementSummary) &ModuleSummary {
	return &ModuleSummary{
		statements: statements
		imported_locals: module_imported_locals(statements)
	}
}

fn module_imported_locals(statements []ModuleStatementSummary) &ModuleImportedLocals {
	if !index_module_export_imports { return unsafe { platform.null_reference[ModuleImportedLocals]() } }
	mut imports := 0
	mut local_exports := 0
	for statement in statements {
		if statement.is_import {
			if statement.module_request != none { imports += statement.imports.len }
		} else if statement.module_request == none {
			local_exports += statement.exports.len
		}
	}
	if imports < 16 || imports > 4096 || local_exports < 8 { return unsafe { platform.null_reference[ModuleImportedLocals]() } }
	mut locations := []ModuleImportLocation{cap: imports}
	mut positions := PositionTable{}
	positions.reset_for_entries(imports)
	for statement_index, statement in statements {
		if !statement.is_import || statement.module_request == none { continue }
		for entry, binding in statement.imports {
			hash := utf16_lookup_hash(binding.local_name)
			if positions.get(hash) != none { continue }
			positions.set(hash, locations.len)
			locations << ModuleImportLocation{statement_index, entry}
		}
	}
	return &ModuleImportedLocals{locations, positions}
}

fn (summary &ModuleSummary) find_local_import(name Utf16String) ?ModuleLocalImport {
	if summary.imported_locals != unsafe { nil } {
		position := summary.imported_locals.positions.get(utf16_lookup_hash(name)) or { return none }
		location := summary.imported_locals.locations[position]
		statement := &summary.statements[location.statement]
		binding := &statement.imports[location.entry]
		if binding.local_name == name {
			request := statement.module_request or { return none }
			return ModuleLocalImport{request, binding.import_name}
		}
		// A shared hash may belong to another local import name.
	}
	for statement in summary.statements {
		if !statement.is_import { continue }
		for binding in statement.imports {
			if binding.local_name != name { continue }
			request := statement.module_request or { continue }
			return ModuleLocalImport{request, binding.import_name}
		}
	}
	return none
}

fn module_export_positions(exports []ExportEntry) &PositionTable {
	if !index_module_export_lists || exports.len < module_export_index_minimum
		|| exports.len > module_export_index_limit {
		return unsafe { platform.null_reference[PositionTable]() }
	}
	mut positions := &PositionTable{}
	positions.reset_for_entries(exports.len)
	for index, entry in exports {
		if name := entry.export_name {
			hash := utf16_lookup_hash(name)
			// Keep the first position. A different name at that hash
			// uses the exact scan, including on a mapped code cache.
			if positions.get(hash) == none {
				positions.set(hash, index)
			}
		}
	}
	return positions
}

@[inline]
fn (statement &ModuleStatementSummary) named_export_position(name Utf16String) int {
	if statement.export_positions != unsafe { nil } {
		index := statement.export_positions.get(utf16_lookup_hash(name)) or { return -1 }
		if stored := statement.exports[index].export_name {
			if stored == name {
				return index
			}
		}
	}
	for index, entry in statement.exports {
		if stored := entry.export_name {
			if stored == name {
				return index
			}
		}
	}
	return -1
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
			exports := data.entries.map(ExportEntry{kind: it.kind,
				export_name: own_optional_name(it.export_name),
				local_or_import_name: own_optional_name(it.local_or_import_name)})
			statements << ModuleStatementSummary{
				module_request: if request := data.module_request { ?ModuleRequest(own_module_request(request)) } else { none }
				exports: exports
				export_positions: module_export_positions(exports)
			}
		}
	}
	return new_module_summary(statements)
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
