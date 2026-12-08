module libjs

import crypto.rand
import crypto.sha256
import dl
import json2
import math
import os
import platform
import processmetrics
import sync
import time

const native_sort_all_pending_keys = os.getenv('VOX_LIBJS_NATIVE_SORT_ALL_PENDING') == '1'
const native_refine_pending_key_prefix = os.getenv('VOX_LIBJS_NATIVE_REFINE_PENDING_KEY_PREFIX') != '0'
const reserve_native_key_operands = os.getenv('VOX_LIBJS_NATIVE_RESERVE_KEY_OPERANDS') != '0'
const share_native_cache_abi = os.getenv('VOX_LIBJS_SHARED_NATIVE_CACHE_ABI') != '0'
const native_update_deferred_cache_keys = os.getenv('VOX_LIBJS_UPDATE_DEFERRED_CACHE_KEYS') != '0'

// Per-source, per-executable disk lookup. Unlike the manual warmup experiment,
// a new VM can attach code before an executable's first instruction runs.
@[heap]
struct NativeCodeCache {
	directory string
	compiler  string
	abi       string
	arm64_runner string
	packaged_compiler PackagedNativeCompiler
	generated_code_identity bool
	lookup_only bool
	scope_revisit_templates bool
	new_document_cache bool
mut:
	measure_startup_work bool
	checked       []&Executable
	keys          map[voidptr]string
	// These entries are owned by cold_executables until registration or abandonment.
	deferred_template_keys map[voidptr]string
	source_hashes map[voidptr]string
	filename_digests map[voidptr]NativeFilenameDigest
	lookup_misses []NativeCacheMissDiagnostic
	pending       map[string]&Executable
	pending_key_index &NativePendingKeyIndex = unsafe { nil }
	// Multiple executable instances can share one pending disk record.
	pending_aliases map[string][]&Executable
	completed_module_bodies map[string][]&Executable
	module_bytecode_jobs map[voidptr]NativeTemplateBytecodeJob
	template_syntax_reserved i64
	module_template_sources map[string]NativeModuleTemplateSource
	ready_module_template_sources int
	collect_cold_executables bool
	eager_startup_candidate bool
	eager_startup_batches int
	eager_boundary_mapping_failed bool
	quiet_hot_batch_attempted bool
	cold_executables []&Executable
	cold_executable_cursor int
	entries       map[string]NativeCachedEntry
	libraries     map[string]NativeCachedLibrary
	batch_directory string
	batch_identity [7]u64
	batch_files    map[string]bool
	batch_records  map[string]NativeCacheRecord
	individual_empty_identity ?[7]u64
	individual_records_seen bool
	stats         NativeCacheStats
	background_batch ?&NativeCacheBackgroundBatch
}

struct NativeCachedLibrary {
	handle voidptr
	mapping voidptr
	digest string
}

fn (library &NativeCachedLibrary) close() {
	close_native_image(library.handle, library.mapping)
}

fn (library &NativeCachedLibrary) entry(index int) !NativeEntry {
	if library.mapping != unsafe { nil } { return native_mapped_entry(library.mapping, index) }
	symbol := dl.sym_opt(library.handle, 'vox_native_${index}')!
	return unsafe { NativeEntry(symbol) }
}

struct NativeCachedEntry {
	entry   NativeEntry @[required]
	library string
	digest  string
	symbol  int
}

struct NativeLoadedEntry {
	cached NativeCachedEntry @[required]
	library NativeCachedLibrary
	opened  bool
}

struct NativeCacheRecord {
	key            string
	abi            string
	library        string
	library_sha256 string
	symbol         int
}

// The generic struct encoder memoizes field names in process-wide storage.
// Publish from short-lived compiler workspaces using the string encoder.
fn encode_native_cache_record(record NativeCacheRecord) string {
	return '{"key":${json2.encode(record.key)},"abi":${json2.encode(record.abi)},'
		+ '"library":${json2.encode(record.library)},"library_sha256":${json2.encode(record.library_sha256)},'
		+ '"symbol":${record.symbol}}'
}

pub struct NativeCacheStats {
pub mut:
	abi                  string
	identity_kind        string
	lookup_only          bool
	pending_executables  int
	pending_index_recoveries u64
	// Part of pending_executables. These are counted by live executable until
	// the idle checkpoint computes their keys and can coalesce identical code.
	deferred_key_executables int
	cache_hits           u64
	batch_receipt_hits   u64
	individual_probes_skipped u64
	cache_misses         u64
	invalid_entries      u64
	compiled_executables u64
	compiled_instructions u64
	// Emitted inline paths, including paths guarded by runtime value tags.
	fast_instructions     u64
	compiler_invocations u64
	mapped_batches        u64
	compile_ms           f64
	load_ms              f64
	accelerated_key_bytes u64
	in_place_encoded_key_bytes u64
	packed_key_bytes      u64
	batched_key_bytes     u64
	filename_digests      int
	observed_template_reuses u64
	reused_template_disk_keys u64
	eager_selected_bodies u64
	eager_selected_instructions u64
	startup_work_selected_bodies u64
	eager_boundary_batches u64
	quiet_hot_selected_bodies u64
	quiet_hot_selected_instructions u64
	last_error           string
	encoded_disk_keys    u64
	disk_keys_with_buffer_growth u64
	// Counted only when native execution diagnostics are enabled.
	updated_deferred_keys u64
	pending_identity_reuses u64
}

fn native_cache_binary_abi(executable string) !string {
	return sha256.hexhash('native-disk-binary-v1:${os.user_os()}:${os.uname().machine}:${native_nullish_literal_equality}:${native_dynamic_nullish_equality}:${native_tagged_integer_addition}:' +
		os.read_file(executable)!)
}

fn native_cache_abi() !string {
	$if !prod {
		// Development builds reload $embed_file inputs from the working tree.
		// Those files can change without changing this executable's generator or
		// Value layout. Bind their cache to the executable instead, and fail
		// closed if its identity cannot be read. Production embeds the sources
		// below, so unrelated browser rebuilds can still share native code.
		return native_cache_binary_abi(native_cache_executable()!)
	} $else {
		parts := native_cache_abi_source_parts()
		mut payload := parts[0]
		for part in parts[1..] { payload += part }
		return sha256.hexhash(payload)
	}
}

$if prod {
	__global native_cache_abi_once &sync.Once = sync.new_once()
	__global native_cache_abi_digest = [65]u8{}

	// Keep the original source order and digest input. Unrelated browser and
	// documentation rebuilds can continue to share native code.
	fn native_cache_abi_source_parts() []string {
		return [
			'native-disk-v4:${native_cache_runtime_mode()}:${os.user_os()}:${os.uname().machine}:${native_nullish_literal_equality}:${native_dynamic_nullish_equality}:${native_tagged_integer_addition}:${native_primitive_layout_identity()}:',
			$embed_file('@VMODROOT/libjs/native_tier.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_bulk_moves.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_bulk_steps.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_bulk_function.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_call_plan.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_arm64_bulk.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_arm64_object.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_arm64_jit.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_arm64_jit.h').to_string(),
			$embed_file('@VMODROOT/libjs/native_bulk_tables.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_combined_helpers.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_value_layout.v').to_string(),
			$embed_file('@VMODROOT/libjs/value.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_number_ops.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_dynamic_dispatch.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_property_read.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_property_length.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_property_index.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_property_named.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_binding_read.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_code_cache.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_key_encoding.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_generated_code_cache.v').to_string(),
			$embed_file('@VMODROOT/libjs/instruction.v').to_string(),
			$embed_file('@VMODROOT/libjs/value.v').to_string(),
			$embed_file('@VMODROOT/libjs/object.v').to_string(),
			$embed_file('@VMODROOT/libjs/primitive_string.v').to_string(),
			$embed_file('@VMODROOT/libjs/native_primitive_ops.v').to_string(),
			$embed_file('@VMODROOT/libjs/utf16_utils.v').to_string(),
			$embed_file('@VMODROOT/libjs/utf16_ascii_storage.v').to_string(),
			$embed_file('@VMODROOT/libjs/operand.v').to_string(),
		]
	}

	fn initialize_shared_native_cache_abi() {
		mut scratch := platform.begin_thread_scratch('LibJS native cache identity')
		defer { scratch.finish() }
		// Join once before hashing. The result is fixed-size process storage,
		// even when the first caller owns a short-lived document arena.
		digest := native_cache_digest_string(native_cache_abi_source_parts().join(''))
		unsafe { vmemcpy(&native_cache_abi_digest[0], digest.str, 64) }
	}
}

// Return a caller-owned copy after any temporary hashing workspace retires.
fn native_cache_abi_in_scratch() !string {
	stage := processmetrics.begin_thread_instruction_substage('libjs_native_cache_abi')
	defer { stage.finish() }
	$if prod {
		if share_native_cache_abi {
			native_cache_abi_once.do(initialize_shared_native_cache_abi)
			return unsafe { tos(&native_cache_abi_digest[0], 64) }.clone()
		}
	}
	mut scratch := platform.begin_thread_scratch('LibJS native cache identity')
	identity := native_cache_abi() or {
		scratch.suspend()
		message := err.msg().clone()
		scratch.finish()
		return error(message)
	}
	scratch.suspend()
	result := identity.clone()
	scratch.finish()
	return result
}

fn native_cache_runtime_mode() string {
	$if test { return 'test' }
	return 'production'
}

// The caller supplies a private executable cache, not the HTTP resource cache.
// Enabling lookup never starts a compiler. Compilation is an explicit idle
// checkpoint, and the next VM needs no warmup or profile to use that result.
pub fn (mut vm VM) enable_native_code_cache(directory string, compiler string) ! {
	vm.enable_native_code_cache_with_options(directory, compiler, NativeCodeCacheOptions{})!
}

pub struct NativeCodeCacheOptions {
pub:
	// Experimental reuse of exactly matching generated function code, across
	// source URLs and edits. The ordinary source-bound cache remains default.
	generated_code_identity bool
	// Execute existing native entries and interpret misses without queuing native work.
	lookup_only bool
	// A newly created cache has nothing to load during document startup.
	// Register its executables now and resolve their cache keys at idle.
	defer_keys_for_new_cache bool
}

pub fn (mut vm VM) enable_native_code_cache_with_options(directory string, compiler string, options NativeCodeCacheOptions) ! {
	if vm.run_executable_depth != 0 || vm.external_budget_depth != 0 {
		return error('Cannot enable the native disk cache during JavaScript execution')
	}
	if vm.native_tier != none { return error('Native tier already initialized') }
	base_abi := native_cache_abi_in_scratch()!
	abi := if options.generated_code_identity {
		sha256.hexhash('native-generated-code-v1:' + base_abi)
	} else {
		base_abi
	}
	path := os.join_path(directory, abi)
	os.mkdir_all(directory)!
	// The successful mkdir identifies the creator even when two documents
	// share a profile. An existing directory can already have entries.
	created := if _ := os.mkdir(path) {
		true
	} else {
		os.mkdir_all(path)!
		false
	}
	defer_keys := !options.lookup_only && created && options.defer_keys_for_new_cache
	vm.ensure_native_type_names()
	packaged := packaged_native_compiler()
	arm64_runner := existing_native_compiler_asset(packaged.arm64)
	vm.native_tier = &NativeTier{
		enabled:    true
		profiling:  false
		persistent: &NativeCodeCache{
			directory: os.real_path(path)
			compiler: compiler
			arm64_runner: arm64_runner
			packaged_compiler: packaged
			measure_startup_work: defer_keys && native_cache_startup_measured_work && native_cache_startup_work_score
				&& native_cache_prioritize_startup && !native_regenerate_packaged_preamble
				&& native_packaged_arm64_batches_enabled(arm64_runner, compiler) && os.is_file(packaged.object)
			abi: abi
			generated_code_identity: options.generated_code_identity
			lookup_only: options.lookup_only
			scope_revisit_templates: !options.lookup_only && scope_revisit_native_templates && options.defer_keys_for_new_cache && !created
			new_document_cache: created && !options.lookup_only
			collect_cold_executables: defer_keys
		}
	}
}

pub fn (vm &VM) native_code_cache_stats() NativeCacheStats {
	if tier := vm.native_tier {
		if cache := tier.persistent {
			deferred_count := cache.cold_executables.len - cache.cold_executable_cursor
			return NativeCacheStats{
				...cache.stats
				abi: cache.abi
				identity_kind: if cache.generated_code_identity { 'generated-code' } else { 'source' }
				lookup_only: cache.lookup_only
				pending_executables: cache.pending.len + deferred_count
				deferred_key_executables: deferred_count
				filename_digests: cache.filename_digests.len
			}
		}
	}
	return NativeCacheStats{}
}

pub fn (vm &VM) native_code_cache_is_idle() bool {
	return vm.run_executable_depth == 0 && vm.external_budget_depth == 0 && !vm.running_promise_jobs
}

fn (mut cache NativeCodeCache) key(executable &Executable) string {
	parsed := executable.parsed_source
	if parsed == unsafe { nil } || executable.native_cache_scope == '' { return '' }
	if cache.generated_code_identity {
		code := native_generated_code_identity(executable) or {
			cache.stats.last_error = err.msg()
			return ''
		}
		return sha256.hexhash(cache.abi + ':' + code)
	}
	source_hash := cache.source_hashes[voidptr(parsed)] or {
		hash := native_cache_digest_string(parsed.source_text)
		cache.source_hashes[voidptr(parsed)] = hash
		hash
	}
	filename_digest := cached_native_filename_digest(executable.source_code, mut cache.filename_digests)
	// The per-source digest is retained; the bytecode encoding is temporary
	// workspace (about 50 MB over a GitHub visit in the never-reset arena).
	$if prealloc {
		scope := unsafe { prealloc_scope_begin() }
		defer { unsafe { prealloc_scope_free_after(scope) } }
		key := cache.encoded_key_in_workspace(source_hash, filename_digest, executable)
		unsafe { prealloc_scope_leave(scope) }
		return key.clone()
	}
	return cache.encoded_key_in_workspace(source_hash, filename_digest, executable)
}

// Keep the source alive while its address indexes a filename digest. The
// filename itself is immutable even when the source text has been released.
struct NativeFilenameDigest {
	source &SourceCode
	digest string
}

fn cached_native_filename_digest(source_code ?&SourceCode, mut memo map[voidptr]NativeFilenameDigest) string {
	source := source_code or { return native_cache_digest_string('') }
	address := voidptr(source)
	if cached := memo[address] { return cached.digest }
	mut scratch := platform.begin_thread_scratch('LibJS native filename digest')
	defer { scratch.finish() }
	digest := native_cache_digest_string(source.filename.str().all_before('#vox-libjs-inline-'))
	scratch.leave()
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	retained := digest.clone()
	memo[address] = NativeFilenameDigest{source, retained}
	return retained
}

fn (mut cache NativeCodeCache) encoded_key_in_workspace(source_hash string, filename_digest string, executable &Executable) string {
	header := [executable.registers_and_locals_count, executable.local_index_base,
		u32(executable.constants.len), u32(executable.local_variable_names.len),
		executable.bytecode_length]!
	mut capacity := header.len * int(sizeof(u32)) + executable.instructions.len * native_instruction_key_row_bytes
	// Compiler-produced calls normally reference disjoint ranges. Reused
	// ranges can still append more bytes than this reservation covers.
	if reserve_native_key_operands && executable.argument_operands.len <= (max_int - capacity) / int(sizeof(u32)) {
		capacity += executable.argument_operands.len * int(sizeof(u32))
	}
	mut bytes := []u8{cap: capacity}
	native_key_words(mut bytes, &header[0], header.len)
	encoding := append_native_instruction_keys(mut bytes, executable)
	if encoding != .scalar {
		row_bytes := u64(bytes.len - header.len * int(sizeof(u32)))
		cache.stats.packed_key_bytes += row_bytes
		if encoding == .batched { cache.stats.batched_key_bytes += row_bytes }
	}
	if use_native_cache_digests() && u64(bytes.len) <= 0xffffffff {
		cache.stats.accelerated_key_bytes += u64(bytes.len)
	}
	if use_native_key_encoding() { cache.stats.in_place_encoded_key_bytes += u64(bytes.len) }
	cache.stats.encoded_disk_keys++
	if bytes.cap > capacity { cache.stats.disk_keys_with_buffer_growth++ }
	return native_cache_disk_key_digest(cache.abi, source_hash, filename_digest,
		executable.native_cache_scope, bytes)
}

fn valid_native_digest(value string) bool {
	if value.len != 64 { return false }
	if !direct_native_receipt_decode {
		return value.bytes().all((it >= `0` && it <= `9`) || (it >= `a` && it <= `f`))
	}
	for index in 0 .. 64 {
		byte := unsafe { value.str[index] }
		if (byte < `0` || byte > `9`) && (byte < `a` || byte > `f`) { return false }
	}
	return true
}

fn (mut cache NativeCodeCache) load(key string) !NativeCachedEntry {
	return cache.load_with_receipt(key, none)
}

fn (mut cache NativeCodeCache) load_with_receipt(key string, receipt ?NativeCacheRecord) !NativeCachedEntry {
	loaded := if record := receipt { cache.open_native_record(record)! } else { cache.read_entry(key)! }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	cached := NativeCachedEntry{
		...loaded.cached
		library: loaded.cached.library.clone()
		digest: loaded.cached.digest.clone()
	}
	if loaded.opened {
		cache.libraries[cached.library] = NativeCachedLibrary{
			...loaded.library
			digest: cached.digest
		}
	}
	return cached
}

fn native_library_digest(path string) !string {
	$if prealloc {
		scope := unsafe { prealloc_scope_begin() }
		defer { unsafe { prealloc_scope_free_after(scope) } }
		digest := native_library_digest_in_workspace(path) or {
			unsafe { prealloc_scope_leave(scope) }
			return error_with_code(err.msg().clone(), err.code())
		}
		unsafe { prealloc_scope_leave(scope) }
		return digest.clone()
	}
	return native_library_digest_in_workspace(path)
}

fn native_library_digest_in_workspace(path string) !string {
	return native_cache_digest_string(os.read_file(path)!)
}

fn (cache &NativeCodeCache) read_entry(key string) !NativeLoadedEntry {
	path := os.join_path(cache.directory, key + '.json')
	// A missing record is an ordinary first-visit miss. Corrupt records are
	// diagnostics and get replaced only after a successful compilation.
	text := os.read_file(path)!
	if text.len > 16384 { return error('Native cache record is too large') }
	record := decode_native_cache_record(text)!
	if record.key != key || record.abi != cache.abi || record.symbol < 0
		|| record.symbol > 1000000 || !valid_native_digest(record.library_sha256)
		|| !native_lookup_library_name(record.library) {
		return error('Invalid native cache identity')
	}
	return cache.open_native_record(record)
}

fn (cache &NativeCodeCache) open_native_record(record NativeCacheRecord) !NativeLoadedEntry {
	mut library := NativeCachedLibrary{}
	mut opened := false
	if loaded := cache.libraries[record.library] {
		if loaded.digest != record.library_sha256 {
			return error('Native cache library identity changed')
		}
		library = loaded
	} else {
		library = cache.open_native_cache_library(record.library, record.library_sha256, true)!
		opened = true
	}
	entry := library.entry(record.symbol) or {
		if opened { library.close() }
		return err
	}
	return NativeLoadedEntry{
		cached: NativeCachedEntry{
			entry: entry
			library: record.library
			digest: record.library_sha256
			symbol: record.symbol
		}
		library: library
		opened: opened
	}
}

fn (cache &NativeCodeCache) open_native_cache_library(name string, digest string, verify bool) !NativeCachedLibrary {
	path := os.join_path(cache.directory, name)
	if name.ends_with(native_arm64_image_extension) {
		image := open_native_arm64_image(path, digest, cache.arm64_runner)!
		return NativeCachedLibrary{handle: image.handle, mapping: image.mapping, digest: digest}
	}
	if verify && native_library_digest(path)! != digest {
		return error('Native cache library digest mismatch')
	}
	handle := dl.open_opt(path, dl.rtld_now | dl.rtld_local)!
	return NativeCachedLibrary{handle: handle, digest: digest}
}

fn native_record_string(fields map[string]json2.Any, name string) !string {
	value := fields[name] or { return error('Missing native cache field: ${name}') }
	if value is string { return value }
	return error('Invalid native cache string: ${name}')
}

// Typed struct decoding caches process-wide reflection metadata in the current
// allocator. A first decode inside load's temporary arena would leave that
// cache dangling. Map/Any decoding has no retained struct metadata. Require the
// canonical record field types and keep all decoded values inside this lookup.
fn decode_native_cache_record(text string) !NativeCacheRecord {
	fields := json2.decode[map[string]json2.Any](text)!
	key := native_record_string(fields, 'key')!
	abi := native_record_string(fields, 'abi')!
	library := native_record_string(fields, 'library')!
	digest := native_record_string(fields, 'library_sha256')!
	symbol := fields['symbol'] or { return error('Missing native cache field: symbol') }
	if symbol !is int && symbol !is i64 && symbol !is u64 && symbol !is f64 {
		return error('Invalid native cache symbol type')
	}
	number := symbol.f64()
	if math.is_nan(number) || number < 0 || number > 1000000 || math.trunc(number) != number {
		return error('Invalid native cache symbol')
	}
	return NativeCacheRecord{key: key, abi: abi, library: library, library_sha256: digest, symbol: int(number)}
}

fn (mut tier NativeTier) prepare_cached_entry(executable &Executable, defer_key bool) {
	mut lookup := NativeBatchReceiptLookup{}
	tier.prepare_cached_entry_with_receipts(executable, defer_key, false, '', mut lookup)
}

fn (mut tier NativeTier) prepare_cached_entry_with_receipts(executable &Executable, defer_key bool,
	resolving_deferred bool, template_key string, mut lookup NativeBatchReceiptLookup) {
	mut cache := tier.persistent or { return }
	address := voidptr(executable)
	if _ := tier.entries[address] {
		if resolving_deferred { cache.keys.delete(address) }
		return
	}
	if !resolving_deferred {
		if _ := cache.keys[address] { return }
	}
	// Completed module bodies retain bytecode only once their cache key
	// registers them for compilation.
	if defer_key && cache.collect_cold_executables && executable.native_cache_scope != 'module' {
		if executable.parsed_source == unsafe { nil } || executable.native_cache_scope == '' { return }
		// The empty key marks an unresolved entry. The queue owns its executable
		// until regular cache preparation takes over.
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		cache.keys[address] = ''
		cache.cold_executables << executable
		return
	}
	key := if template_key != '' { template_key } else { cache.key(executable) }
	if key == '' {
		if resolving_deferred { cache.keys.delete(address) }
		return
	}
	if template_key != '' { cache.stats.reused_template_disk_keys++ }
	// Keep the executable and its ParsedSource alive while their addresses are
	// used as VM-local keys, including otherwise transient closure instances.
	cache.checked << executable
	cache.keys[address] = key
	if resolving_deferred && tier.diagnostics { cache.stats.updated_deferred_keys++ }
	if entry := cache.entries[key] {
		tier.set_native_entry(executable, entry.entry)
		return
	}
	receipt := cache.batch_receipt_in_lookup(key, mut lookup)
	has_record := receipt != none || cache.individual_record_in_lookup(key, mut lookup.individual)
	if has_record {
		started := time.sys_mono_now()
		if entry := cache.load_with_receipt(key, receipt) {
			cache.stats.load_ms += f64(time.sys_mono_now() - started) / 1e6
			cache.entries[key] = entry
			tier.set_native_entry(executable, entry.entry)
			cache.stats.cache_hits++
			if receipt != none { cache.stats.batch_receipt_hits++ }
			return
		} else {
			cache.stats.invalid_entries++
			cache.stats.last_error = err.msg()
		}
	}
	cache.stats.cache_misses++
	if cache.lookup_only {
		if tier.diagnostics { cache.record_native_cache_miss(key, executable, has_record) }
		return
	}
	if cache.scope_revisit_templates && executable.parsed_source.syntax_type == .module {
		if source := executable.source_code { cache.note_module_template_source_miss(source.filename) }
	}
	if previous := cache.pending[key] {
		// An observed body may already have been queued by its own
		// template. Installation only needs distinct executable owners.
		if native_update_deferred_cache_keys && voidptr(previous) == address {
			if tier.diagnostics { cache.stats.pending_identity_reuses++ }
			return
		}
		mut aliases := cache.pending_aliases[key] or { []&Executable{} }
		aliases << previous
		cache.pending_aliases[key] = aliases
	}
	cache.set_pending_executable(key, executable)
}

// Keep ownership and lookup on the VM thread. Check for sibling publications
// on each idle slice, including after creating a new cache directory.
fn (mut tier NativeTier) resolve_cold_native_cache_keys(limit int) bool {
	return tier.resolve_native_cache_key_queue(limit, false)
}

fn (mut tier NativeTier) resolve_native_cache_key_queue(limit int, keep_collecting bool) bool {
	mut cache := tier.persistent or { return true }
	if cache.cold_executables.len == 0 { return true }
	if !keep_collecting { cache.collect_cold_executables = false }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	remaining := cache.cold_executables.len - cache.cold_executable_cursor
	end := if limit < remaining { cache.cold_executable_cursor + limit } else { cache.cold_executables.len }
	mut lookup := NativeBatchReceiptLookup{}
	for cache.cold_executable_cursor < end {
		executable := cache.cold_executables[cache.cold_executable_cursor]
		address := voidptr(executable)
		// The queue owns the unresolved marker. Replace its value in
		// place unless lookup cannot keep a valid key for this body.
		if !native_update_deferred_cache_keys { cache.keys.delete(address) }
		mut template_key := ''
		if cache.deferred_template_keys.len != 0 {
			if key := cache.deferred_template_keys[address] {
				template_key = key
				cache.deferred_template_keys.delete(address)
			}
		}
		tier.prepare_cached_entry_with_receipts(executable, false, native_update_deferred_cache_keys,
			template_key, mut lookup)
		cache.cold_executable_cursor++
	}
	if end < cache.cold_executables.len { return false }
	cache.cold_executables = []
	cache.cold_executable_cursor = 0
	return true
}

// Cache directories are already absolute and keys contain only hexadecimal
// ASCII. On POSIX one stat can check the individual record with no arena.
fn native_cache_record_exists(directory string, key string) bool {
	$if !windows {
		if !native_cache_probe_each_key {
			result := C.vox_libjs_native_record_exists(&char(directory.str), uint(directory.len),
				&char(key.str), uint(key.len))
			if result >= 0 { return result == 1 }
		}
	}
	$if prealloc {
		scope := unsafe { prealloc_scope_begin() }
		defer { unsafe { prealloc_scope_free_after(scope) } }
		exists := os.is_file(os.join_path(directory, key + '.json'))
		unsafe { prealloc_scope_leave(scope) }
		return exists
	}
	return os.is_file(os.join_path(directory, key + '.json'))
}

// Run after the outer script/callback/module entry has finished, or before
// disposing its runtime. Never run a compiler from the interpreter hot loop.
pub fn (mut vm VM) flush_native_code_cache() !NativeCacheStats {
	mut stats := vm.flush_native_code_cache_batch()!
	for stats.pending_executables>0 { stats=vm.flush_native_code_cache_batch()! }
	return stats
}

// Bound each compiler invocation by function count and bytecode size. HTML
// embedders can return to their event loop between batches; a full flush still
// completes every pending entry before shutdown or an explicit checkpoint.
pub fn (mut vm VM) flush_native_code_cache_batch() !NativeCacheStats {
	if vm.run_executable_depth != 0 || vm.external_budget_depth != 0 {
		return error('Native disk cache compilation requires an idle VM')
	}
	mut tier := vm.native_tier or { return NativeCacheStats{} }
	mut cache := tier.persistent or { return NativeCacheStats{} }
	if cache.lookup_only { return vm.native_code_cache_stats() }
	if cache.background_batch != none {
		return error('Native disk cache compilation already running in the background')
	}
	tier.resolve_cold_native_cache_keys(cache.cold_executables.len)
	if cache.pending.len == 0 { return vm.native_code_cache_stats() }
	keys, selected := cache.select_batch(vm)!
	compiled := native_compile_library(selected, cache.directory, cache.compiler) or {
		cache.stats.last_error = err.msg()
		return err
	}
	publish_native_cache_batch(cache.directory, cache.abi, keys, compiled.stats) or {
		compiled.close()
		cache.stats.last_error = err.msg()
		return err
	}
	cache.install_batch(mut tier, keys, compiled)!
	return vm.native_code_cache_stats()
}

fn (mut cache NativeCodeCache) select_batch(vm &VM) !([]string, []&Executable) {
	mut keys := []string{}
	mut selected := []&Executable{}
	mut instructions := u64(0)
	for key in cache.pending_batch_candidates() {
		executable := cache.pending[key] or {
			if cache.abandon_pending_key_index() { return cache.select_batch(vm) }
			return error('Missing pending native executable')
		}
		if selected.len > 0 && (selected.len >= native_batch_receipt_limit || instructions + u64(executable.instructions.len) > 32768) { break }
		vm.validate_native_candidate(executable)!
		keys << key
		selected << executable
		instructions += u64(executable.instructions.len)
	}
	if keys.len == 0 && cache.pending.len != 0 {
		if cache.abandon_pending_key_index() { return cache.select_batch(vm) }
		return error('No pending native executable selected')
	}
	return keys, selected
}

@[inline]
fn native_batch_key_prefix(key string) int {
	return if key.len == 0 { 0 } else { int(unsafe { key.str[0] }) + 1 }
}

@[inline]
fn native_batch_key_second_byte(key string) int {
	return if key.len < 2 { 0 } else { int(unsafe { key.str[1] }) + 1 }
}

// Earlier first-byte buckets already fit. Refine only the border bucket,
// retaining every key up to and including the last needed second-byte bucket.
fn refine_native_pending_key_prefix(mut candidates []string, first_cutoff int, needed int) {
	mut counts := [257]int{}
	unsafe {
		keys := &string(candidates.data)
		for index in 0 .. candidates.len {
			key := keys[index]
			if native_batch_key_prefix(key) == first_cutoff {
				counts[native_batch_key_second_byte(key)]++
			}
		}
		mut remaining := needed
		mut second_cutoff := 0
		for prefix, size in counts {
			if size >= remaining {
				second_cutoff = prefix
				break
			}
			remaining -= size
		}
		mut kept := 0
		for index in 0 .. candidates.len {
			key := keys[index]
			if native_batch_key_prefix(key) < first_cutoff || native_batch_key_second_byte(key) <= second_cutoff {
				keys[kept] = key
				kept++
			}
		}
		candidates.len = kept
	}
}

// Sorting the retained buckets gives the same prefix as sorting the whole
// map, even when the instruction budget stops before the function count cap.
fn native_pending_batch_candidates(pending []string) []string {
	if native_sort_all_pending_keys { return pending.sorted() }
	mut candidates := unsafe { pending }
	if candidates.len > 2 * native_batch_receipt_limit {
		mut bucket_sizes := [257]int{}
		unsafe {
			mut keys := &string(candidates.data)
			for index in 0 .. candidates.len { bucket_sizes[native_batch_key_prefix(keys[index])]++ }
			mut needed := native_batch_receipt_limit
			mut cutoff := 0
			for prefix, size in bucket_sizes {
				if size >= needed {
					cutoff = prefix
					break
				}
				needed -= size
			}
			mut kept := 0
			for index in 0 .. candidates.len {
				key := keys[index]
				if native_batch_key_prefix(key) <= cutoff {
					keys[kept] = key
					kept++
				}
			}
			candidates.len = kept
			if native_refine_pending_key_prefix && bucket_sizes[cutoff] - needed >= native_batch_receipt_limit / 2 {
				refine_native_pending_key_prefix(mut candidates, cutoff, needed)
				if diagnose_native_compiler_preamble && candidates.len < kept {
					write_native_compiler_diagnostic('narrowed pending batch from ${kept} to ${candidates.len} candidates')
				}
			}
		}
	}
	candidates.sort()
	return candidates
}

fn (mut cache NativeCodeCache) install_batch(mut tier NativeTier, keys []string, compiled NativeCompiledLibrary) ! {
	library := os.file_name(compiled.stats.library).clone()
	digest := compiled.stats.library_sha256.clone()
	mut replacement := []NativeEntry{}
	if loaded := cache.libraries[library] {
		// dlopen shares addresses, but two JIT mappings have distinct entries.
		// Retain the old owner and only publish addresses from that mapping.
		compiled.close()
		if loaded.digest != compiled.stats.library_sha256 {
			return error('Compiled native library identity changed')
		}
		if compiled.mapping != unsafe { nil } {
			replacement = []NativeEntry{cap: keys.len}
			for index in 0 .. keys.len { replacement << loaded.entry(index)! }
		}
	} else {
		cache.libraries[library] = NativeCachedLibrary{
			handle: compiled.handle, mapping: compiled.mapping, digest: digest
		}
	}
	cache.stats.compiled_executables += u64(keys.len)
	cache.stats.compiled_instructions += u64(compiled.stats.compiled_instructions)
	cache.stats.fast_instructions += u64(compiled.stats.fast_instructions)
	if compiled.mapping != unsafe { nil } {
		cache.stats.mapped_batches++
	} else if !compiled.stats.cache_hit { cache.stats.compiler_invocations++ }
	cache.stats.compile_ms += compiled.stats.compile_ms
	cache.stats.load_ms += compiled.stats.load_ms
	installed := if replacement.len == 0 { compiled.entries } else { replacement }
	for index, key in keys {
		entry := installed[index]
		cache.entries[key.clone()] = NativeCachedEntry{
			entry: entry
			library: library
			digest: digest
			symbol: index
		}
		if executable := cache.pending[key] {
			tier.install_native_entry(executable, entry)
		}
		if aliases := cache.pending_aliases[key] {
			for executable in aliases {
				tier.install_native_entry(executable, entry)
			}
			cache.pending_aliases.delete(key)
		}
		cache.remove_pending_executable(key)
		if mut bodies := cache.completed_module_bodies[key] {
			for mut body in bodies {
				body.release_module_bytecode()
			}
			cache.completed_module_bodies.delete(key)
		}
	}
}

fn publish_native_cache_batch(directory string, abi string, keys []string, stats NativeCodeStats) ! {
	library := os.file_name(stats.library)
	if use_native_batch_receipts() {
		return publish_native_batch_receipt(directory, abi, library, stats.library_sha256, keys)
	}
	suffix := rand.bytes(16)!.hex()
	for index, key in keys {
		record := NativeCacheRecord{
			key:            key
			abi:            abi
			library:        library
			library_sha256: stats.library_sha256
			symbol:         index
		}
		path := os.join_path(directory, key + '.json')
		temporary := path + '.' + suffix + '.tmp'
		os.write_file(temporary, encode_native_cache_record(record)) or {
			os.rm(temporary) or {}
			return err
		}
		os.mv(temporary, path) or {
			os.rm(temporary) or {}
			return err
		}
	}
}
