module css

import dom
import os
import platform

const disable_shared_deferred_stylesheet_sources = os.getenv('VOX_DISABLE_SHARED_DEFERRED_STYLESHEET_SOURCES') != ''
const shared_deferred_stylesheet_sources_diagnostics = os.getenv('VOX_SHARED_DEFERRED_STYLESHEET_SOURCES_DIAGNOSTICS') != ''

// The index belongs to the exact raw syntax entry. Each immutable declaration
// list in that entry has a unique backing address. CSSOM keeps only the compact
// source vectors, so evicting the entry can retire its raw rules and index.
@[heap]
struct SharedDeferredStylesheetSources {
	index_storage   &platform.RetainedArena
	source_storage  &platform.RetainedArena
mut:
	sources map[voidptr][]DeferredPropertySource
	owners  map[voidptr]bool
}

fn release_stylesheet_storage_with(mut owner platform.RetainedArena,
	mut storage platform.RetainedArena) {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	owner.add_cleanup(fn [mut storage] () {
		storage.release()
	})
}

fn (mut entry StylesheetRuleEntry) shared_deferred_sources(document &dom.Document) &SharedDeferredStylesheetSources {
	$if prealloc {
		if disable_shared_deferred_stylesheet_sources || document == unsafe { nil } {
			return unsafe { platform.null_reference[SharedDeferredStylesheetSources]() }
		}
		mut owner := document.native_storage()
		if owner == unsafe { nil } || voidptr(owner) != voidptr(platform.current_retained_arena())
			|| !platform.arena_entered() || platform.transient_arena_entered() {
			return unsafe { platform.null_reference[SharedDeferredStylesheetSources]() }
		}
		if entry.deferred_sources_ != unsafe { nil } && voidptr(owner) in entry.deferred_sources_.owners {
			return entry.deferred_sources_
		}
		mut index_storage := entry.storage
		mut index_scope := index_storage.enter_nested()
		defer { index_scope.finish() }
		if entry.deferred_sources_ == unsafe { nil } {
			mut source_storage := platform.new_retained_arena('shared deferred stylesheet sources')
			entry.deferred_sources_ = &SharedDeferredStylesheetSources{
				index_storage: index_storage
				source_storage: source_storage
			}
			release_stylesheet_storage_with(mut index_storage, mut source_storage)
		}
		mut shared := entry.deferred_sources_
		mut source_storage := shared.source_storage
		// One lease per allocation owner. Separate documents can finish
		// independently, including when a scene still holds a document lease.
		source_storage.retain()
		release_stylesheet_storage_with(mut owner, mut source_storage)
		shared.owners[voidptr(owner)] = true
		return shared
	}
	return unsafe { platform.null_reference[SharedDeferredStylesheetSources]() }
}

fn (mut parser RuleSelectorParser) source_declarations_for_style_rule(declarations []Declaration) []DeferredPropertySource {
	mut compiled := parser.compiled_stylesheet
	if compiled != unsafe { nil } { return compiled.declaration_sources(declarations) }
	mut shared := parser.shared_deferred_sources
	if shared == unsafe { nil } { return deferred_property_sources(declarations) }
	key := declarations.data
	if sources := shared.sources[key] {
		parser.reused_deferred_source_lists++
		return sources
	}
	mut source_storage := shared.source_storage
	mut source_scope := source_storage.enter_nested()
	sources := deferred_property_sources(declarations)
	source_scope.finish()
	mut index_storage := shared.index_storage
	mut index_scope := index_storage.enter_nested()
	shared.sources[key] = sources
	index_scope.finish()
	return sources
}
