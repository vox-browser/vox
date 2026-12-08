module libjs

import crypto.rand
import dl
import os
import strings
import time

const native_compiler_preamble_enabled = os.getenv('VOX_LIBJS_NATIVE_COMPILER_PREAMBLE') != '0'
const diagnose_native_compiler_preamble = os.getenv('VOX_LIBJS_NATIVE_DIAGNOSTICS') == '1'
const native_compiler_integrated = os.getenv('VOX_LIBJS_NATIVE_COMPILER_INTEGRATED') != '0'
const native_compiler_shared_runner = os.getenv('VOX_LIBJS_NATIVE_COMPILER_SHARED_RUNNER') != '0'
const native_compiler_assembly = os.getenv('VOX_LIBJS_NATIVE_ASSEMBLY') != '0'
const native_compiler_arm64_object = os.getenv('VOX_LIBJS_NATIVE_ARM64_OBJECT') != '0'
const native_regenerate_packaged_preamble = os.getenv('VOX_LIBJS_REGENERATE_PACKAGED_PREAMBLE') == '1'
const native_arm64_stage_mapped_jobs = os.getenv('VOX_LIBJS_NATIVE_ARM64_STAGE_MAPPED_JOBS') == '1'

fn write_native_compiler_diagnostic(message string) {
	// Include the newline in one write so the compiler and main-thread
	// instruction trace can share stderr without joining their records.
	eprint('LibJS native compiler: ${message}\n')
}

$if macos && arm64 {
	fn C.rename(source &char, destination &char) i32
}

struct NativeLibraryBuild {
	compiler           string
	job                string
	stats              NativeCodeStats
	optimization       NativeLibraryOptimization
	preamble_length    int
	runner_object      string
	arm64_runner       string
	arm64_image        []u8
	arm64_image_digest string
	arm64_preamble     string
	assembly           bool
	object_file        bool
}

enum NativeLibraryOptimization {
	optimized
	unoptimized
	fast_isel
}

fn use_native_arm64_batch_tables() bool {
	return native_compiler_assembly && native_compiler_shared_runner && native_compiler_preamble_enabled
		&& use_native_binary_tables && use_native_word_literals() && use_native_bulk_functions()
}

// Snapshot the compiler inputs while the VM owns the bytecode.
// The compiler can read the private job without borrowing anything from the VM.
fn prepare_native_library(selected []&Executable, directory string, compiler string, fast_compile bool) !NativeLibraryBuild {
	return prepare_native_library_inputs(selected, directory, compiler, fast_compile, false, PackagedNativeCompiler{})
}

fn prepare_native_library_inputs(selected []&Executable, directory string, compiler string, fast_compile bool, lazy_staging bool, packaged PackagedNativeCompiler) !NativeLibraryBuild {
	mut executable_path := compiler
	mut optimization := if fast_compile { NativeLibraryOptimization.unoptimized } else { .optimized }
	$if macos && arm64 {
		if fast_compile {
			resolved := os.find_abs_path_of_executable(compiler) or { '' }
			if resolved == '/usr/bin/clang' {
				// Apple Clang defaults to GlobalISel at -O0 on arm64. FastISel
				// spends less time selecting instructions for the bulk cache jobs.
				executable_path = resolved
				optimization = .fast_isel
			}
		}
	}
	mut tables := NativeBulkTables{
		binary: optimization == .fast_isel && use_native_binary_tables && use_native_word_literals()
	}
	mut source := ''
	mut assembly := ''
	mut fast_count := 0
	mut preamble_length := 0
	mut runner := ''
	mut object := []u8{}
	mut arm64_runner := ''
	mut arm64_entries := []NativeArm64BulkEntry{}
	mut arm64_image := []u8{}
	mut arm64_preamble := ''
	if tables.binary && use_native_arm64_batch_tables() && selected.len > 0
		&& selected.all(it.instructions.len > 0 && it.instructions.len == int(it.bytecode_length)) {
		reuse_packaged := packaged.preamble != '' && !native_regenerate_packaged_preamble
		preamble := if reuse_packaged { packaged.preamble } else {
			mut header := strings.new_builder(16384)
			write_native_preamble(mut header, true, true)
			header.str()
		}
		runner = if reuse_packaged { existing_native_compiler_asset(packaged.object) }
			else { packaged_native_bulk_runner(preamble) }
		if runner != '' {
			entries, count := native_arm64_operand_tables(selected, mut tables)!
			fast_count = count
			if native_compiler_arm64_object {
				if native_arm64_jit_enabled {
					arm64_runner = if reuse_packaged { existing_native_compiler_asset(packaged.arm64) }
						else { packaged_native_arm64_runner(preamble) }
					if lazy_staging && arm64_runner != '' {
						arm64_image = encode_native_arm64_image(entries, tables.data) or { []u8{} }
						if arm64_image.len > 0 { arm64_preamble = preamble }
					}
					if arm64_runner != '' && arm64_image.len == 0 {
						arm64_entries = entries.clone()
					}
				}
			}
			if arm64_image.len == 0 {
				source, assembly = native_arm64_bulk_text(entries, tables.data.len, preamble)
				if native_compiler_arm64_object {
					object = native_arm64_bulk_object(entries, tables.data) or { []u8{} }
				}
			}
			preamble_length = preamble.len
		}
	}
	if assembly == '' && arm64_image.len == 0 {
		source, fast_count, preamble_length = native_source_with_tables(selected, fast_compile, mut tables)!
	}
	use_preamble := native_compiler_preamble_enabled && optimization == .fast_isel
		&& selected.len > native_startup_batch_functions
	if runner == '' && use_preamble && native_compiler_shared_runner && use_native_bulk_functions()
		&& selected.any(it.instructions.len >= native_bulk_function_minimum
			&& it.instructions.len == int(it.bytecode_length)) {
		runner = packaged_native_bulk_runner(source[..preamble_length])
	}
	// The generated ABI, opcodes, target and optimization flags are part of the
	// key. No function pointer or process-specific payload is embedded in the file.
	optimization_key := match optimization {
		.optimized { 'O2' }
		.unoptimized { 'O0' }
		.fast_isel { 'O0:fast-isel' }
	}
	arm64_image_digest := if arm64_image.len > 0 { native_cache_digest_bytes(arm64_image) } else { '' }
	key := if arm64_image.len > 0 {
		native_cache_digest_string('libjs-native-arm64-image-v1:${os.file_name(runner)}:${arm64_image_digest}')
	} else {
		table_key := if tables.data.len == 0 { '' }
			else { 'binary-tables:${native_cache_digest_bytes(tables.data)}:' }
		runner_key := if runner == '' { '' } else { 'packaged-bulk-runner:' }
		assembly_key := if assembly == '' { '' } else { 'arm64-assembly:${native_cache_digest_string(assembly)}:' }
		object_key := if object.len == 0 { '' } else { 'arm64-object:' }
		native_cache_digest_string('libjs-native-v1:${os.user_os()}:${os.uname().machine}:${optimization_key}:no-strict-aliasing:${table_key}${runner_key}${assembly_key}${object_key}' + source)
	}
	os.mkdir_all(directory)!
	root := os.real_path(directory)
	library := os.join_path(root, key + dl.dl_ext)
	mut stats := NativeCodeStats{
		compiled_executables: selected.len
		fast_instructions:    fast_count
		cache_hit:            os.is_file(library)
		library:              library
	}
	for executable in selected {
		stats.compiled_instructions += executable.instructions.len
	}
	if stats.cache_hit {
		return NativeLibraryBuild{ stats: stats, optimization: optimization }
	}
	build := NativeLibraryBuild{
		compiler: executable_path
		stats: stats
		optimization: optimization
		preamble_length: if use_preamble { preamble_length } else { 0 }
		runner_object: runner
		arm64_runner: arm64_runner
		arm64_image: arm64_image
		arm64_image_digest: arm64_image_digest
		arm64_preamble: arm64_preamble
	}
	if arm64_image.len > 0 && !native_arm64_stage_mapped_jobs { return build }
	job := new_native_compiler_job(root)!
	if arm64_image.len > 0 { return NativeLibraryBuild{...build, job: job} }
	if arm64_runner != '' {
		write_native_arm64_image(os.join_path(job, native_arm64_image_input), arm64_entries, tables.data) or {
			arm64_runner = ''
		}
	}
	assembly_ready, object_ready := stage_native_library_inputs(job, source, assembly, tables, object) or {
		os.rmdir_all(job) or {}
		return err
	}
	return NativeLibraryBuild{...build, job: job, arm64_runner: arm64_runner,
		assembly: assembly_ready, object_file: object_ready}
}

fn new_native_compiler_job(root string) !string {
	job := os.join_path(root, '.compile-' + rand.bytes(16)!.hex())
	os.mkdir(job)!
	return job
}

fn stage_native_library_inputs(job string, source string, assembly string, tables &NativeBulkTables, object []u8) !(bool, bool) {
	mut input := source
	mut have_assembly := assembly != ''
	mut have_object := object.len != 0
	if have_object {
		os.write_file_array(os.join_path(job, 'code.o'), object) or { have_object = false }
	}
	if tables.data.len != 0 {
		table_path := os.join_path(job, native_table_file)
		os.write_file_array(table_path, tables.data)!
		input += tables.storage_source(table_path)
		if have_assembly {
			os.write_file(os.join_path(job, 'code.s'), assembly + tables.assembly_storage_source(table_path)) or {
				have_assembly = false
			}
		}
	}
	os.write_file(os.join_path(job, 'code.c'), input)!
	return have_assembly, have_object
}

fn packaged_native_bulk_runner(preamble string) string {
	executable := native_cache_executable() or { return '' }
	resources := os.join_path(os.dir(os.dir(executable)), 'Resources')
	path := os.join_path(resources, native_bulk_runner_filename(preamble))
	return if os.is_file(path) { path } else { '' }
}

fn (build &NativeLibraryBuild) discard() {
	if build.job != '' { os.rmdir_all(build.job) or {} }
}

fn (build &NativeLibraryBuild) compile() !f64 {
	if build.job == '' && build.arm64_image.len == 0 { return 0 }
	started := time.sys_mono_now()
	// A retained image normally maps without a compiler directory. Keep
	// the linker inputs private when mapping fails or a caller needs a dylib.
	job := if build.job == '' { new_native_compiler_job(os.dir(build.stats.library))! } else { build.job }
	defer { os.rmdir_all(job) or {} }
	staged := NativeLibraryBuild{...*build, job: job}
	prepared := if build.arm64_image.len > 0 { staged.stage_arm64_fallback()! } else { staged }
	input := os.join_path(job, 'code.c')
	output := os.join_path(job, 'code' + dl.dl_ext)
	mut args := [build.compiler]
	match build.optimization {
		.optimized { args << '-O2' }
		.unoptimized { args << '-O0' }
		.fast_isel {
			// Run cc1 inside Apple Clang's driver to avoid a second process.
			if native_compiler_integrated { args << '-fintegrated-cc1' }
			args << ['-O0', '-mllvm', '-global-isel=0', '-mllvm', '-fast-isel=1']
		}
	}
	args << ['-std=c11', '-fno-strict-aliasing']
	if !prepared.link_native_object(output) && !prepared.compile_as_assembly(output)
		&& !prepared.compile_with_preamble(args, input, output) {
		mut full := args.clone()
		$if macos {
			full << '-dynamiclib'
		} $else {
			full << ['-shared', '-fPIC']
		}
		full << [input, '-o', output]
		$if linux { full << '-lm' }
		run_native_compiler(full)!
	}
	os.mv(output, build.stats.library)!
	return f64(time.sys_mono_now() - started) / 1e6
}

fn (build &NativeLibraryBuild) stage_arm64_fallback() !NativeLibraryBuild {
	entries, tables := split_native_arm64_image(build.arm64_image)!
	source, assembly := native_arm64_bulk_text(entries, tables.data.len, build.arm64_preamble)
	object := native_arm64_bulk_object(entries, tables.data) or { []u8{} }
	assembly_ready, object_ready := stage_native_library_inputs(build.job, source, assembly, tables, object)!
	return NativeLibraryBuild{...*build, assembly: assembly_ready, object_file: object_ready}
}

fn (build &NativeLibraryBuild) link_native_object(output string) bool {
	if !build.object_file { return false }
	input := os.join_path(build.job, 'code.o')
	run_native_compiler([build.compiler, '-dynamiclib', input, build.runner_object,
		'-Wl,-unexported_symbol,${native_arm64_bulk_dispatch_symbol}', '-o', output]) or { return false }
	if diagnose_native_compiler_preamble { write_native_compiler_diagnostic('linked emitted arm64 object') }
	return true
}

fn (build &NativeLibraryBuild) compile_as_assembly(output string) bool {
	if !build.assembly { return false }
	input := os.join_path(build.job, 'code.s')
	mut args := [build.compiler]
	if native_compiler_integrated { args << '-fintegrated-cc1' }
	args << ['-dynamiclib', '-x', 'assembler', input, '-x', 'none', build.runner_object,
		'-Wl,-unexported_symbol,${native_arm64_bulk_dispatch_symbol}', '-o', output]
	run_native_compiler(args) or { return false }
	if diagnose_native_compiler_preamble { write_native_compiler_diagnostic('used arm64 bulk assembly') }
	return true
}

fn run_native_compiler(args []string) ! {
	// Capture both output streams together. Reading only stderr can leave the
	// child blocked writing stdout while the parent is waiting for EOF.
	result := os.exec(args)
	if result.exit_code != 0 {
		return error('Native compiler exited ${result.exit_code}: ${result.output}')
	}
}

fn (build &NativeLibraryBuild) compile_with_preamble(args []string, input string, output string) bool {
	if build.preamble_length == 0 { return false }
	source := os.read_file(input) or { return false }
	if build.preamble_length >= source.len { return false }
	mut preamble := source[..build.preamble_length]
	if build.runner_object != '' {
		definition := preamble.index(native_bulk_runner_definition) or { return false }
		preamble = preamble[..definition] + native_bulk_runner_external + ';\n'
	}
	base := os.join_path(os.dir(build.job), 'preamble-${native_cache_digest_string(preamble)}')
	header := base + '.h'
	if !os.is_file(header) {
		staged := os.join_path(build.job, 'preamble.h')
		os.write_file(staged, preamble) or { return false }
		// PCH validation uses the header's identity. A second browser must
		// leave the existing header in place when it publishes the same text.
		os.link(staged, header) or {
			if !os.is_file(header) { return false }
		}
	}
	header_source := os.read_file(header) or { return false }
	if header_source != preamble { return false }
	compiled := base + '.pch'
	if !os.is_file(compiled) {
		staged := os.join_path(build.job, 'preamble.pch')
		run_native_compiler([...args, '-x', 'c-header', header, '-o', staged]) or { return false }
		os.link(staged, compiled) or {
			if !os.is_file(compiled) { return false }
		}
	}
	body := os.join_path(build.job, 'body.c')
	os.write_file(body, source[build.preamble_length..]) or { return false }
	mut command := [...args, '-dynamiclib', '-include-pch', compiled, body]
	if build.runner_object != '' {
		command << [build.runner_object, '-Wl,-unexported_symbol,${native_arm64_bulk_dispatch_symbol}']
	}
	command << ['-o', output]
	run_native_compiler(command) or {
		// A compiler or SDK update can invalidate the PCH. The ordinary
		// compile still has the complete source, and the next job can rebuild it.
		os.rm(compiled) or {}
		return false
	}
	if diagnose_native_compiler_preamble { write_native_compiler_diagnostic('used precompiled header') }
	if diagnose_native_compiler_preamble && build.runner_object != '' { write_native_compiler_diagnostic('used packaged bulk runner') }
	return true
}

fn (build &NativeLibraryBuild) compile_and_publish(directory string, abi string, keys []string) !NativeCompiledLibrary {
	compiled := build.compile_prepared()!
	publish_native_cache_batch(directory, abi, keys, compiled.stats) or {
		compiled.close()
		return err
	}
	return compiled
}

fn (build &NativeLibraryBuild) compile_prepared() !NativeCompiledLibrary {
	if build.arm64_runner != '' {
		if compiled := build.compile_mapped() {
			build.discard()
			return compiled
		} else {
			if diagnose_native_compiler_preamble {
				write_native_compiler_diagnostic('could not map arm64 batch: ${err.msg()}')
			}
		}
	}
	compile_ms := build.compile()!
	return build.load(compile_ms)
}

fn (build &NativeLibraryBuild) compile_mapped() !NativeCompiledLibrary {
	started := time.sys_mono_now()
	input := if build.job == '' { '' } else { os.join_path(build.job, native_arm64_image_input) }
	image := if build.arm64_image.len > 0 {
		map_native_arm64_image(build.arm64_image, build.arm64_runner, prepared: build.arm64_image_digest)!
	} else {
		open_native_arm64_image(input, '', build.arm64_runner)!
	}
	mut keep := false
	defer {
		if !keep { close_native_image(image.handle, image.mapping) }
	}
	if image.count != build.stats.compiled_executables {
		return error('Native arm64 image has the wrong number of entries')
	}
	mut entries := []NativeEntry{cap: image.count}
	for index in 0 .. image.count {
		entries << native_mapped_entry(image.mapping, index)!
	}
	library := build.stats.library.all_before_last(dl.dl_ext) + native_arm64_image_extension
	if input == '' {
		publish_retained_native_image(library, build.arm64_image)!
	} else {
		if build.arm64_image.len > 0 { os.write_file_array(input, build.arm64_image)! }
		os.mv(input, library)!
	}
	keep = true
	if diagnose_native_compiler_preamble {
		mode := if build.arm64_image.len > 0 { 'from retained operands' } else { 'from staged file' }
		write_native_compiler_diagnostic('mapped arm64 batch in-process ${mode}')
	}
	return NativeCompiledLibrary{
		handle: image.handle
		mapping: image.mapping
		entries: entries
		stats: NativeCodeStats{
			...build.stats
			library: library
			library_sha256: image.digest
			compile_ms: f64(time.sys_mono_now() - started) / 1e6
		}
	}
}

// Write next to the destination so concurrent readers see a complete image
// even if another process publishes the same batch. Failed writes and
// renames leave the previous image in place.
fn publish_retained_native_image(path string, bytes []u8) ! {
	$if macos && arm64 {
		temporary := path + '.' + rand.bytes(16)!.hex() + '.tmp'
		os.write_file_array(temporary, bytes) or {
			os.rm(temporary) or {}
			return err
		}
		// Rename to this exact path. The V filesystem helper interprets an
		// existing destination directory as a request to move the file into it.
		if C.rename(&char(temporary.str), &char(path.str)) != 0 {
			failure := os.error_posix(msg: 'Could not publish native arm64 image')
			os.rm(temporary) or {}
			return failure
		}
	} $else {
		return error('Native arm64 image publication is unsupported on this platform')
	}
}

fn (build &NativeLibraryBuild) load(compile_ms f64) !NativeCompiledLibrary {
	mut stats := build.stats
	library := stats.library
	stats.compile_ms = compile_ms
	stats.library_sha256 = native_cache_digest_string(os.read_file(library)!)
	started := time.sys_mono_now()
	handle := dl.open_opt(library, dl.rtld_now | dl.rtld_local)!
	mut entries := []NativeEntry{cap: stats.compiled_executables}
	for index in 0 .. stats.compiled_executables {
		symbol := dl.sym_opt(handle, 'vox_native_${index}') or {
			dl.close(handle)
			return err
		}
		entries << unsafe { NativeEntry(symbol) }
	}
	stats.load_ms = f64(time.sys_mono_now() - started) / 1e6
	return NativeCompiledLibrary{handle: handle, entries: entries, stats: stats}
}
