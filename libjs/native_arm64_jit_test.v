// SPDX-License-Identifier: BSD-2-Clause
module libjs

import dl
import os
import rand
import strings

fn test_packaged_compiler_keeps_the_runner_identity_and_checks_each_file() {
	$if macos && arm64 {
		root := os.join_path(os.temp_dir(), 'vox packaged compiler ' + rand.uuid_v4())
		defer { os.rmdir_all(root) or {} }
		contents := os.join_path(root, 'Contents')
		executable := os.join_path(contents, 'MacOS', 'Vox')
		assets := packaged_native_compiler_for(executable)
		mut header := strings.new_builder(16384)
		write_native_preamble(mut header, true, true)
		preamble := header.str()
		filename := native_bulk_runner_filename(preamble)
		assert assets.preamble == preamble
		assert assets.object == os.join_path(contents, 'Resources', filename)
		assert assets.arm64 == os.join_path(contents, 'MacOS', filename.all_before_last('.o') + dl.dl_ext)
		assert packaged_native_compiler_for(os.join_path(root, 'Vox')).preamble == ''
		for path in [assets.object, assets.arm64] {
			assert existing_native_compiler_asset(path) == ''
			os.mkdir_all(os.dir(path))!
			os.write_file(path, '')!
			assert existing_native_compiler_asset(path) == path
			os.rm(path)!
			assert existing_native_compiler_asset(path) == ''
		}
	}
}

fn test_arm64_mapped_batches_publish_reopen_and_keep_the_installed_mapping() {
	$if macos && arm64 {
		directory := os.join_path(os.temp_dir(), 'vox mapped native ' + rand.uuid_v4())
		os.mkdir_all(directory)!
		defer { os.rmdir_all(directory) or {} }
		runner_source := os.join_path(directory, 'runner.c')
		runner := os.join_path(directory, 'runner.dylib')
		write_native_bulk_runner_source(runner_source)!
		run_native_compiler(['/usr/bin/clang', '-O2', '-std=c11', '-fno-strict-aliasing',
			'-dynamiclib', '-Wl,-exported_symbol,_vox_arm64_bulk_dispatch',
			runner_source, '-o', runner])!

		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.use_immutable_compiler_executables(true)!
		vm.profile_native_code()!
		defer { vm.close_native_code() or {} }
		mut script := Script.parse('function read(o) {
		  try { return o.length + o[0] + o.x; } catch (reason) { return reason; }
		}
		function* sequence(o) { var x = o[0] + 2; yield x; return x + 1; }
		var array = [2]; array.x = 3;
		var iterator = sequence(array);
		[read(array),read({get length(){throw 77}}),iterator.next().value,iterator.next().value].join(":");',
			vm.realm(), 'arm64-jit.js', unsafe { nil })!
		expected := vm.run(mut script)!.as_string().str()
		assert expected == '6:77:4:5'
		mut tier := vm.native_tier or { panic('missing native tier') }
		selected := tier.observed
		mut tables := NativeBulkTables{binary: true}
		entries, fast_count := native_arm64_operand_tables(selected, mut tables)!
		assert fast_count > 0 && entries.any(it.property_offset >= 0)
		mut keys := []string{cap: selected.len}
		for index in 0 .. selected.len { keys << native_cache_digest_string(index.str()) }
		abi := 'a'.repeat(64)
		job := os.join_path(directory, 'compilation')
		library_base := os.join_path(directory, 'b'.repeat(64))
		build := NativeLibraryBuild{
			compiler: '/usr/bin/false'
			job: job
			stats: NativeCodeStats{compiled_executables: selected.len, library: library_base + dl.dl_ext}
			arm64_runner: runner
		}
		mut cache := &NativeCodeCache{directory: directory, abi: abi, arm64_runner: runner}
		tier.persistent = cache
		tier.profiling = false
		tier.enabled = true
		for index, executable in selected {
			cache.pending[keys[index]] = executable
			cache.keys[voidptr(executable)] = keys[index]
		}
		mut first_mapping := voidptr(0)
		mut first_digest := ''
		prepared_image := encode_native_arm64_image(entries, tables.data)!
		prepared_digest := native_cache_digest_bytes(prepared_image)
		for attempt in 0 .. 3 {
			if attempt < 2 { os.mkdir_all(job)! }
			prepared := if attempt == 0 {
				write_native_arm64_image(os.join_path(job, native_arm64_image_input), entries, tables.data)!
				build
			} else {
				NativeLibraryBuild{...build, job: if attempt == 1 { job } else { '' },
					arm64_image: prepared_image
					arm64_image_digest: if attempt == 2 { prepared_digest } else { '' }
				}
			}
			compiled := prepared.compile_and_publish(directory, abi, keys)!
			assert compiled.mapping != unsafe { nil }
			assert compiled.mapping != first_mapping
			if first_digest == '' { first_digest = compiled.stats.library_sha256 }
			assert compiled.stats.library_sha256 == first_digest
			assert native_library_digest(compiled.stats.library)! == first_digest
			assert !os.exists(job)
			assert !os.ls(directory)!.any(it.ends_with('.tmp'))
			cache.install_batch(mut tier, keys, compiled)!
			published := cache.libraries[os.file_name(compiled.stats.library)] or { panic('missing owner') }
			if first_mapping == unsafe { nil } { first_mapping = published.mapping }
			assert published.mapping == first_mapping
			vm.diagnose_native_code(true)!
			assert vm.run(mut script)!.as_string().str() == expected
			activity := vm.diagnose_native_code(false)!
			assert activity.entries >= 1 && activity.fast_steps > 0
			assert activity.specialized_property_steps > 0
		}
		assert cache.stats.mapped_batches == 3 && cache.stats.compiler_invocations == 0

		mut revisit := NativeCodeCache{directory: directory, abi: abi, arm64_runner: runner,
			compiler: '/usr/bin/false'}
		defer { for _, library in revisit.libraries { library.close() } }
		for index, key in keys {
			record := revisit.batch_receipt(key) or { panic('missing published receipt') }
			reopened := revisit.load_with_receipt(key, record)!
			tier.set_native_entry(selected[index], reopened.entry)
		}
		assert revisit.libraries.len == 1
		assert vm.run(mut script)!.as_string().str() == expected

		record := revisit.batch_receipt(keys[0]) or { panic('missing published receipt') }
		mut indexed_cache := NativeCodeCache{directory: directory, abi: abi, arm64_runner: runner}
		defer { for _, library in indexed_cache.libraries { library.close() } }
		mut lookup := NativeLookupIndex{}
		indexed := lookup.open(mut indexed_cache, NativeLookupRecord{
			key: record.key, library: record.library, digest: record.library_sha256, symbol: record.symbol
		})!
		assert lookup.stats.rehashed_libraries == 1 && lookup.stats.identity_libraries == 0
		tier.set_native_entry(selected[0], indexed)
		assert vm.run(mut script)!.as_string().str() == expected

		path := os.join_path(directory, record.library)
		mut bytes := os.read_bytes(path)!
		bytes[bytes.len - 1] ^= 1
		os.write_file_array(path, bytes)!
		if _ := open_native_arm64_image(path, record.library_sha256, runner) {
			assert false, 'Expected a digest mismatch'
		}
		if image := map_native_arm64_image(bytes, runner, expected: record.library_sha256,
			prepared: prepared_digest) {
			close_native_image(image.handle, image.mapping)
			assert false, 'An expected digest must verify the actual bytes'
		} else {
			assert err.msg() == 'Native arm64 image digest mismatch'
		}
		assert vm.run(mut script)!.as_string().str() == expected
		bytes[8] = 0
		bytes[9] = 0
		bytes[10] = 0
		bytes[11] = 0
		if image := map_native_arm64_image(bytes, runner, prepared: prepared_digest) {
			close_native_image(image.handle, image.mapping)
			assert false, 'A prepared digest does not validate the image layout'
		}
	}
}

fn test_retained_image_publication_cleans_up_after_a_failed_rename() {
	directory := os.join_path(os.temp_dir(), 'vox native publication ' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	occupied := os.join_path(directory, 'output.voxjit')
	os.mkdir_all(occupied)!
	if _ := publish_retained_native_image(occupied, [u8(1), 2, 3]) {
		assert false, 'Expected a rename over a directory to fail'
	}
	assert os.is_dir(occupied)
	assert os.ls(directory)! == ['output.voxjit']
}
