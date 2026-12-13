module buildtools

import os
import json2 as json

fn test_shell_words_round_trip() ! {
	values := ['clang', '-I/path with spaces', 'quote\'and"dollar\$', '', 'a\\b', '\n']
	assert shell_split(shell_join(values))! == values
	assert shell_split("a 'unterminated") or { []string{} } == []string{}
}

fn test_backend_rejects_ambiguous_or_argument_values() ! {
	root := temporary(os.temp_dir(), 'vox-backend-test-')!
	defer { remove(root) or {} }
	for source in ["Module {\nbackend: 'c'\n}\n", "Module {\n backend: 'fastc', // accepted\n}\n"] {
		os.write_file(join(root, 'v.mod'), source)!
		assert browser_backend(root)! in ['c', 'fastc']
	}
	for source in ['Module {}', "backend: 'c'\nbackend: 'fastc'", "backend: 'c -skip-check'\n"] {
		os.write_file(join(root, 'v.mod'), source)!
		mut failed := false
		browser_backend(root) or { failed = true }
		assert failed
	}
}

fn test_fingerprints_detect_changed_and_deleted_inputs() ! {
	root := temporary(os.temp_dir(), 'vox-fingerprint-test-')!
	defer { remove(root) or {} }
	path := join(root, 'input')
	os.write_file(path, 'first')!
	inputs := fingerprint([path])!
	check_fingerprints(inputs)!
	os.write_file(path, 'second')!
	mut rejected := false
	check_fingerprints(inputs) or { rejected = true }
	assert rejected
	os.rm(path)!
	rejected = false
	check_fingerprints(inputs) or { rejected = true }
	assert rejected
}

fn test_atomic_write_replaces_the_existing_file() ! {
	root := temporary(os.temp_dir(), 'vox-atomic-write-test-')!
	defer { remove(root) or {} }
	path := join(root, 'staged file.v')
	write_changed(path, 'upstream source')!
	write_changed(path, 'patched source')!
	assert read(path)! == 'patched source'
	assert listing(root)! == [path]
}

fn test_compiler_manifest_rejects_conflicts_and_unverified_buffers() ! {
	root := temporary(os.temp_dir(), 'vox-manifest-test-')!
	defer { remove(root) or {} }
	path := join(root, 'source.v')
	os.write_file(path, 'module example\n')!
	sha := digest(path)!
	os.write_file(join(root, 'v_sources'), path)!
	os.write_file(join(root, 'v_source_digests'), sha)!
	assert component_inputs(root)! == {
		path: sha
	}
	mut rejected := false
	verified_component(root) or { rejected = true }
	assert rejected
	write_json(join(root, 'parsed-verified.json'), json.Any(map[string]json.Any{
		'protocol': 'verified-parsed-buffers-v1'
		'sources':  record_strings({
			path: sha
		})
	}))!
	assert verified_component(root)! == {
		path: sha
	}
	os.write_file(join(root, 'v_source_digests'), hash('different'))!
	rejected = false
	verified_component(root) or { rejected = true }
	assert rejected
	os.write_file(join(root, 'v_sources'), path + '\x00' + path)!
	os.write_file(join(root, 'v_source_digests'), sha + '\x00' + hash('different'))!
	rejected = false
	component_inputs(root) or { rejected = true }
	assert rejected
}

fn test_frozen_flags_reject_unsealed_inputs() ! {
	for flags in [['@unsealed.rsp'], ['-fmodules'], ['-Xlinker'], ['-Wl,-filelist,files'],
		['-Wl,-force_load,library.a'], ['-o', 'wrong'], ['-I']] {
		mut rejected := false
		parse_flags(flags, os.getwd()) or { rejected = true }
		assert rejected
	}
	parts := parse_flags(['-I', 'source.c', '-DVALUE=1', '-Wl,-rpath,@executable_path'], os.getwd())!
	assert parts.len == 3
	assert parts[0].kind == 'option'
	// The browser links libVoxLaunch as a needed, weak library.
	libraries := parse_flags(['-Wl,-needed-lVoxLaunch', '-Wl,-weak-lVoxLaunch'], os.getwd())!
	assert libraries.len == 2
	mut rejected := false
	parse_flags(['-Wl,-needed-lVoxLaunch,-dylib_file'], os.getwd()) or { rejected = true }
	assert rejected
}

fn test_bounded_guard_completes_and_stops_timeout_and_children() ! {
	result := bounded_run(['/bin/sh', '-c', 'exit 7'], 3 * 1073741824, 5, .01, '')!
	assert (result['reason'] or { json.Null{} }).str() == 'completed'
	assert (result['child_exit_code'] or { json.Null{} }).int() == 7
	timed := bounded_run(['/bin/sleep', '5'], 3 * 1073741824, .03, .01, '')!
	assert (timed['reason'] or { json.Null{} }).str() == 'timeout'
	limited := bounded_run(['/bin/sleep', '5'], 1, 5, .01, '')!
	assert (limited['reason'] or { json.Null{} }).str() == 'memory_limit'
	remaining := bounded_run(['/bin/sh', '-c', 'sleep 5 &'], 3 * 1073741824, 5, .01, '')!
	assert (remaining['reason'] or { json.Null{} }).str() == 'remaining_children'
}

fn test_guard_rejects_invalid_adoption_records() ! {
	root := temporary(os.temp_dir(), 'vox-adoption-test-')!
	defer { remove(root) or {} }
	path := join(root, 'registry.json')
	for value in ['{}', '[{"pid":true,"started":"identity"}]', '[{"pid":2,"started":""}]',
		'[{"pid":2.5,"started":"identity"}]'] {
		os.write_file(path, value)!
		mut rejected := false
		adopted_processes(path) or { rejected = true }
		assert rejected
	}
}

fn test_lock_is_exclusive_and_released() ! {
	root := temporary(os.temp_dir(), 'vox-lock-test-')!
	defer { remove(root) or {} }
	mut held := acquire(join(root, 'job.lock'), true)!
	mut rejected := false
	acquire(join(root, 'job.lock'), true) or { rejected = true }
	assert rejected
	held.release()
	mut next := acquire(join(root, 'job.lock'), true)!
	next.release()
}

fn test_patch_source_mismatch_fails_closed() {
	mut rejected := false
	replace_once('one one', 'one', 'two') or { rejected = true }
	assert rejected
	rejected = false
	patch_allocator('unsupported', 'unsupported') or { rejected = true }
	assert rejected
}

fn fixture_repository() !string {
	root := temporary(os.temp_dir(), 'vox-build-repository-test-')!
	git(root, 'init', '-b', 'master')!
	git(root, 'config', 'user.email', 'build-test@example.invalid')!
	git(root, 'config', 'user.name', 'Vox build tests')!
	os.write_file(join(root, '.gitignore'), 'Build/\n')!
	git(root, 'add', '.gitignore')!
	git(root, 'commit', '-m', 'Initialize build fixture')!
	return real(root)
}

fn test_queue_coalesces_explicit_backend_and_prod_requests() ! {
	root := fixture_repository()!
	defer { remove(root) or {} }
	enqueue(root, false, '', '', 'c')!
	enqueue(root, false, '', '', '')!
	state := state_dir(root)
	first := load(join(state, 'request.json'))!
	assert (first['backend'] or { json.Null{} }).str() == 'c'
	write_json(join(state, 'started.json'), json.Any(map[string]json.Any{
		'id': (first['id'] or { json.Null{} })
	}))!
	enqueue(root, false, '', '', '')!
	assert maybe_load(join(state, 'request.json'))['backend'] is json.Null
	enqueue(root, false, 'single', '1', 'c')!
	enqueue(root, false, '', '', '')!
	pending := load(join(state, 'request.json'))!
	assert (pending['v_prod'] or { json.Null{} }).bool()
	assert (pending['c_mode'] or { json.Null{} }).str() == 'single'
}

fn test_queued_build_uses_its_own_compiler_scratch_directory() ! {
	root := fixture_repository()!
	defer { remove(root) or {} }
	key := 'VOX_BUILD_SCRATCH_DIR'
	previous := os.getenv_opt(key)
	defer {
		if value := previous {
			os.setenv(key, value, true)
		} else {
			os.unsetenv(key)
		}
	}
	request_path := join(state_dir(root), 'request.json')
	os.setenv(key, 'compiler scratch', true)
	enqueue(root, false, '', '', '')!
	custom := load(request_path)!
	os.unsetenv(key)
	enqueue(root, false, '', '', '')!
	default_request := load(request_path)!
	os.setenv(key, join(root, 'worker scratch'), true)
	assert build_attempt_environment(custom)[key] == join(root, 'compiler scratch')
	assert key !in build_attempt_environment(default_request)
}

fn test_managed_prod_request_selects_platform_c_mode() ! {
	root := fixture_repository()!
	defer { remove(root) or {} }
	write_changed(join(root, 'tools/run_v_tool.sh'), '#!/bin/sh\nexit 0\n')!
	enqueue(root, false, 'single', '1', 'c')!
	assert rebuild_command(root, ['--request', '--backend', 'c', '--prod'])! == 0
	request := load(join(state_dir(root), 'request.json'))!
	assert (request['backend'] or { json.Null{} }).str() == 'c'
	assert (request['v_prod'] or { json.Null{} }).bool()
	expected := if os.user_os() == 'macos' { 'parallel' } else { 'single' }
	assert (request['c_mode'] or { json.Null{} }).str() == expected
}

fn test_native_header_overlay_copies_changed_files_and_links_the_rest() ! {
	$if macos {
		root := temporary(os.temp_dir(), 'vox-native-header-overlay-')!
		defer { remove(root) or {} }
		source := join(root, 'source')
		stage := join(root, 'stage')
		write_changed(join(source, 'appkit/native.h'), 'original header')!
		write_changed(join(source, 'appkit/native.v'), 'V binding')!
		write_changed(join(source, 'ui/files.v'), 'UI module')!
		stage_source_overlay(source, stage, ['appkit/native.h'])!
		assert !os.is_link(join(stage, 'appkit/native.h'))
		assert os.is_link(join(stage, 'appkit/native.v'))
		assert os.is_link(join(stage, 'ui'))
		write_changed(join(stage, 'appkit/native.h'), 'patched header')!
		assert read(join(source, 'appkit/native.h'))! == 'original header'
		assert read(join(stage, 'ui/files.v'))! == 'UI module'
	}
}

fn test_build_tool_sources_are_pinned_before_browser_parsing() ! {
	root := fixture_repository()!
	defer { remove(root) or {} }
	write_changed(join(root, 'tools/buildtools/adapter.v'), 'module buildtools\n')!
	inventory := begin_inventory(root)!
	validate_inventory(root, inventory, true)!
	write_changed(join(root, 'tools/buildtools/adapter.v'), 'module buildtools\n// changed\n')!
	mut rejected := false
	validate_inventory(root, inventory, true) or { rejected = true }
	assert rejected
	write_changed(join(root, 'tools/buildtools/adapter.v'), 'module buildtools\n')!
	write_changed(join(root, 'tools/buildtools/new_adapter.v'), 'module buildtools\n')!
	rejected = false
	validate_inventory(root, inventory, true) or { rejected = true }
	assert rejected
}

fn test_atomic_bundle_publication_obeys_reader_lock() ! {
	$if macos {
		root := fixture_repository()!
		defer { remove(root) or {} }
		stage := join(root, 'Build/stage')
		target := join(root, 'Build/v')
		write_changed(join(stage, 'Vox.app/Contents/MacOS/Vox'), 'candidate')!
		write_changed(join(target, 'Vox.app/Contents/MacOS/Vox'), 'previous')!
		mut held := acquire(join(state_dir(root), 'bundle.lock'), false)!
		assert !try_publish(root, stage)!
		assert read(join(target, 'Vox.app/Contents/MacOS/Vox'))! == 'previous'
		held.release()
		assert try_publish(root, stage)!
		assert read(join(target, 'Vox.app/Contents/MacOS/Vox'))! == 'candidate'
	}
}

fn test_staged_file_check_rejects_forbidden_outputs() ! {
	root := fixture_repository()!
	defer { remove(root) or {} }
	write_changed(join(root, 'docs/performance/result.json'), '{}')!
	git(root, 'add', 'docs/performance/result.json')!
	assert pre_commit(root)! == 1
	git(root, 'reset', 'HEAD', '--', 'docs/performance/result.json')!
	write_changed(join(root, 'docs/report.md'), 'Result')!
	git(root, 'add', 'docs/report.md')!
	assert pre_commit(root)! == 0
}

fn test_frozen_clang_compilation_uses_sealed_sources_and_headers() ! {
	$if macos {
		root := fixture_repository()!
		defer { remove(root) or {} }
		stage := join(root, 'Build/stage')
		receipt := join(root, 'Build/receipt')
		mkdir(receipt)!
		write_changed(join(stage, 'Vox.app/Contents/Resources/resource'), 'resource')!
		write_changed(join(root, 'packaging/Vox.entitlements.plist'), 'entitlements')!
		write_changed(join(root, 'tools/localize_bundle_rpaths.vsh'), '// packaging helper')!
		header := join(root, 'header.h')
		write_changed(header, '#define FROZEN_VALUE 7\n')!
		extra := join(root, 'extra.c')
		write_changed(extra, 'int extra_value(void) { return 3; }\n')!
		source := join(receipt, 'main.c')
		write_changed(source, '#include <stdio.h>\nint extra_value(void);\nint main(void) { printf("%d\\n", FROZEN_VALUE + extra_value()); }\n')!
		flags := join(receipt, 'flags')
		write_changed(flags, shell_join(['-O1', '-include', header, '-x', 'c', extra, '-x', 'none']))!
		inventory := begin_inventory(root)!
		inventory_path := join(receipt, 'inventory.json')
		manifest_path := join(receipt, 'manifest.json')
		write_json(inventory_path, json.Any(inventory))!
		write_json(manifest_path, (inventory['early_inputs'] or { json.Null{} }))!
		before := repository_state(root)!
		write_json(join(receipt, 'inputs-before.json'), json.Any(before))!
		output := join(stage, 'probe')
		a := arguments(['--root', root, '--stage', stage, '--receipt', receipt, '--source', source,
			'--flags', flags, '--output', output, '--source-manifest', manifest_path,
			'--source-inventory', inventory_path], []string{})!
		mut data := prepare_frozen(a)!
		write_changed(header, '#error must not reread this live header\n')!
		write_changed(extra, '#error must not reread this live source\n')!
		validate_frozen(receipt, before, false)!
		checked(strings((data['compiler_command'] or { json.Null{} })))!
		assert trimmed_eq(capture([output])!, '10')
		data['compiler_exit'] = 0
		data['complete'] = true
		write_json(join(receipt, 'frozen-compile.json'), json.Any(data))!
		validate_frozen(receipt, before, true)!
		write_changed(join(stage, 'Vox.app/Contents/Resources/resource'), 'changed')!
		mut rejected := false
		validate_frozen(receipt, before, true) or { rejected = true }
		assert rejected
	}
}

fn test_frozen_preprocessing_failure_releases_partial_outputs() ! {
	$if macos {
		root := fixture_repository()!
		defer { remove(root) or {} }
		stage := join(root, 'Build/stage')
		receipt := join(root, 'Build/receipt')
		write_changed(join(stage, 'Vox.app/Contents/Resources/resource'), 'resource')!
		write_changed(join(root, 'packaging/Vox.entitlements.plist'), 'entitlements')!
		write_changed(join(root, 'tools/localize_bundle_rpaths.vsh'), '// packaging helper')!
		source := join(receipt, 'main.c')
		extra := join(receipt, 'extra.c')
		flags := join(receipt, 'flags')
		write_changed(source, 'int main(void) { return 0; }\n')!
		write_changed(extra, '#error deliberate preprocessing failure\n')!
		write_changed(flags, shell_join(['-x', 'c', extra, '-x', 'none']))!
		write_json(join(receipt, 'inputs-before.json'), json.Any(repository_state(root)!))!
		a := arguments(['--root', root, '--stage', stage, '--receipt', receipt, '--source', source,
			'--flags', flags, '--output', join(stage, 'probe')], []string{})!
		mut failure := ''
		prepare_frozen(a) or { failure = err.msg() }
		assert failure.contains('Command failed') && failure.contains('1-extra.c.i')
		assert read(join(receipt, 'preprocess-commands.json'))!.contains('0-main.c.i')
		assert !exists(join(receipt, 'frozen-compile.json'))
		assert !exists(join(receipt, 'frozen-compiler-inputs'))
		assert exists(source)

		write_changed(extra, 'int extra_value(void) { return 1; }\n')!
		prepare_frozen(a)!
		assert exists(join(receipt, 'frozen-compiler-inputs/0-main.c.i'))
		assert exists(join(receipt, 'frozen-compiler-inputs/1-extra.c.i'))
		validate_frozen(receipt, repository_state(root)!, false)!
	}
}

fn test_compact_frozen_inputs_leave_the_receipt_unchanged_on_compression_failure() ! {
	$if macos {
		root := temporary(os.temp_dir(), 'vox-compact-input-failure-')!
		defer { remove(root) or {} }
		source := join(root, 'large.c')
		destination := join(root, 'retained.c')
		write_changed(source, 'x'.repeat(8 * 1024 * 1024))!
		write_changed(destination, 'previous input')!
		mut rejected := false
		retain_compact_file('/usr/bin/true', source, destination) or {
			rejected = err.msg().contains('did not compress')
		}
		assert rejected
		assert read(destination)! == 'previous input'
	}
}

fn test_compact_frozen_compilation_retains_the_original_paths_and_hashes() ! {
	$if macos {
		compressor := os.getenv_opt('VOX_TEST_BUILD_INPUT_COMPRESSOR') or { return }
		root := fixture_repository()!
		defer { remove(root) or {} }
		stage := join(root, 'Build/stage')
		receipt := join(root, 'Build/receipt')
		scratch := join(root, 'Build/scratch')
		write_changed(join(stage, 'Vox.app/Contents/Resources/resource'), 'resource')!
		write_changed(join(root, 'packaging/Vox.entitlements.plist'), 'entitlements')!
		write_changed(join(root, 'tools/localize_bundle_rpaths.vsh'), '// packaging helper')!
		source := join(receipt, 'main.c')
		raw := join(scratch, 'main.c')
		write_changed(raw, 'static const char data[] = "' + 'x'.repeat(8 * 1024 * 1024)
			+ '";\nint main(void) { return data[0] != 120; }\n')!
		expected := digest(raw)!
		flags := join(receipt, 'flags')
		write_changed(flags, '-O1')!
		before := repository_state(root)!
		write_json(join(receipt, 'inputs-before.json'), json.Any(before))!
		output := join(stage, 'probe')
		assert freeze_command(['--root', root, '--stage', stage, '--receipt', receipt, '--source',
			source, '--flags', flags, '--output', output, '--input-scratch', scratch,
			'--input-compressor', compressor])! == 0
		checked([output])!
		remove(scratch)!
		data := validate_frozen(receipt, before, true)!
		inputs := string_map(data['sealed_inputs'] or { json.Null{} })
		assert inputs[source] == expected
		preprocessed := join(receipt, 'frozen-compiler-inputs/0-main.c.i')
		assert inputs[preprocessed] == digest(preprocessed)!
		assert strings(data['compiler_command'] or { json.Null{} }).contains(preprocessed)
		assert inputs.keys().all(!it.starts_with(scratch + '/'))
	}
}

fn test_stage_compact_browser_preserves_bundle_signature_and_entitlements() ! {
	$if macos {
		compressor := os.getenv_opt('VOX_TEST_BUILD_INPUT_COMPRESSOR') or { '/usr/bin/false' }
		compact := compressor != '/usr/bin/false'
		root := temporary(os.temp_dir(), 'vox-compact-browser-')!
		defer { remove(root) or {} }
		scratch := temporary(os.getenv_opt('VOX_TEST_BUILD_INPUT_SCRATCH') or { os.temp_dir() },
			'vox-compact-browser-signing-')!
		defer { remove(scratch) or {} }
		bundle := join(root, 'Vox.app')
		resource := join(bundle, 'Contents/Resources/test.txt')
		write_changed(resource, 'sealed resource')!
		checked(['/usr/bin/ditto', join(root_dir(), 'packaging/Info.plist'),
			join(bundle, 'Contents/Info.plist')])!
		binary_dir := join(bundle, 'Contents/MacOS')
		mkdir(binary_dir)!
		helper := join(binary_dir, 'VoxAdblockWorker')
		write_changed(join(scratch, 'helper.c'), 'int main(void) { return 0; }\n')!
		checked(['clang', join(scratch, 'helper.c'), '-o', helper])!
		checked(['/usr/bin/codesign', '--force', '--sign', '-', helper])!
		helper_digest := digest(helper)!
		source := join(scratch, 'main.c')
		payload_size := if compact { '8388608' } else { '1' }
		write_changed(source, 'static const volatile unsigned char payload[${payload_size}] = { 90 };\n'
			+ 'int main(void) { return payload[0] != 90; }\n')!
		executable := join(scratch, 'Vox')
		checked(['clang', source, '-o', executable])!
		mut options := ['--executable', executable, '--bundle', bundle,
			'--entitlements', join(root_dir(), 'packaging/Vox.entitlements.plist')]
		if compact { options << ['--input-compressor', compressor] }
		stage_compact_browser(arguments(options, []string{})!)!
		remove(scratch)!
		staged := join(binary_dir, 'Vox')
		assert digest(helper)! == helper_digest
		assert capture(['/usr/bin/codesign', '--display', '--entitlements', '-', staged])!.contains('com.apple.security.cs.allow-jit')
		checked(['/usr/bin/codesign', '--verify', '--deep', '--strict', bundle])!
		checked([staged])!
		if compact {
			assert os.file_size(staged) > 8 * 1024 * 1024
			assert capture(['/usr/bin/stat', '-f', '%b', staged])!.trim_space().u64() * 512 < os.file_size(staged)
		}
		write_changed(resource, 'changed resource')!
		assert execute(['/usr/bin/codesign', '--verify', '--strict', bundle]) != 0
	}
}

fn test_process_identity_preserves_ps_date_spacing() {
	assert process_start_identity('  31  20  31  1024 S  Thu Nov  5 12:34:56 2026') == 'Thu Nov  5 12:34:56 2026'
}

fn test_managed_hooks_upgrade_without_replacing_custom_hooks() ! {
	root := fixture_repository()!
	defer { remove(root) or {} }
	install_hook(root)!
	install_hook(root)!
	assert read(join(root, '.git/hooks/post-commit'))!.contains('rebuild_browser --request --backend c --prod')
	assert !read(join(root, '.git/hooks/pre-commit'))!.contains('python')
	os.write_file(join(root, '.git/hooks/post-commit'), '#!/bin/sh\necho custom\n')!
	mut rejected := false
	install_hook(root) or { rejected = true }
	assert rejected
	assert read(join(root, '.git/hooks/post-commit'))! == '#!/bin/sh\necho custom\n'
}

fn test_pruning_preserves_published_and_newest_payloads_and_retention() ! {
	root := temporary(os.temp_dir(), 'vox-prune-test-')!
	defer { remove(root) or {} }
	build := join(root, 'Build')
	state := join(build, 'production-build')
	for i in 100 .. 123 {
		receipt := join(state, 'receipts', i.str())
		write_changed(join(receipt, 'result.json'), i.str())!
		write_changed(join(receipt, 'generated/source.c'), 'generated fixture')!
	}
	write_changed(join(state, 'latest.json'), '101')!
	mut report := PruneReport{}
	prune_receipts_report(build, []string{}, mut report)!
	assert !exists(join(state, 'receipts/100'))
	assert exists(join(state, 'receipts/101/generated/source.c'))
	assert !exists(join(state, 'receipts/102'))
	assert exists(join(state, 'receipts/103/result.json'))
	assert !exists(join(state, 'receipts/103/generated'))
	assert exists(join(state, 'receipts/122/generated/source.c'))
}

fn test_pruning_protects_payloads_of_an_older_build_with_an_open_log() ! {
	root := real(temporary(os.temp_dir(), 'vox-prune-active-test-')!)
	defer { remove(root) or {} }
	build := join(root, 'Build')
	receipts := join(build, 'production-build', 'receipts')
	for i in 100 .. 123 {
		write_changed(join(receipts, i.str(), 'frozen-compiler-inputs', '0-Vox.c.i'), 'input')!
	}
	active := join(receipts, '100')
	mut log := os.create(join(active, 'build.log'))!
	prune_receipts(build, false) or {
		log.close()
		return err
	}
	log.close()
	sealed := join(active, 'frozen-compiler-inputs', '0-Vox.c.i')
	assert exists(sealed)
	assert !exists(join(receipts, '101'))
	prune_receipts(build, false)!
	assert !exists(active)
}

fn test_pruning_does_not_follow_symlinks() ! {
	root := temporary(os.temp_dir(), 'vox-prune-link-test-')!
	defer { remove(root) or {} }
	write_changed(join(root, 'keep/input'), 'preserved')!
	link_to(join(root, 'discard'), join(root, 'keep'))!
	retire(join(root, 'discard'), false)!
	assert read(join(root, 'keep/input'))! == 'preserved'
	assert !exists(join(root, 'discard'))
}

fn test_pruning_removes_siblings_when_one_file_cannot_be_removed() ! {
	$if macos {
		root := temporary(os.temp_dir(), 'vox-prune-blocked-test-')!
		blocked := join(root, 'a-blocked')
		removable := join(root, 'z-removable')
		defer {
			checked(['chflags', 'nouchg', blocked]) or {}
			remove(root) or {}
		}
		write_changed(blocked, 'protected')!
		write_changed(removable, 'disposable')!
		checked(['chflags', 'uchg', blocked])!
		mut failure := ''
		prune_remove(root) or { failure = err.msg() }
		assert failure.contains(blocked)
		assert exists(blocked)
		assert !exists(removable)
	}
}

fn test_build_lock_is_not_inherited_by_executed_children() ! {
	$if !windows {
		root := temporary(os.temp_dir(), 'vox-lock-inheritance-test-')!
		defer { remove(root) or {} }
		path := join(root, 'build.lock')
		mut held := acquire(path, true)!
		mut child := os.new_process('/bin/sh')
		child.set_args(['-c', 'echo ready >"$1"; exec sleep 5', 'sh', join(root, 'ready')])
		child.run()
		defer {
			child.signal_kill()
			child.wait()
			child.close()
		}
		for !exists(join(root, 'ready')) { if !child.is_alive() { panic('Child did not start') } }
		// Model abrupt parent exit: close without explicitly unlocking the OFD.
		held.file.close()
		held.held = false
		mut next := acquire(path, true)!
		next.release()
	}
}

fn test_windows_mesa_rejects_corrupt_cached_archives() ! {
    root := temporary(os.temp_dir(), 'vox-mesa-checksum-')!
    defer { remove(root) or {} }
    mkdir(join(root, 'mesa'))!
    mesa_version := load(join(root_dir(), 'tools/windows_mesa.json'))!['version']!.str()
    for kind in ['devel-mingw', 'release-mingw'] {
        os.write_file(join(root, 'mesa', 'mesa3d-${mesa_version}-${kind}.7z'), 'corrupt dependency')!
    }
    mut failure := ''
    prepare_windows_mesa(root) or { failure = err.msg() }
    assert failure.starts_with('Mesa archive checksum mismatch:')
    assert !os.exists(join(root, 'mesa/lib/pkgconfig/vox-mesa-egl.pc'))
}

// The staged response decoder uses the V Brotli module, which has no
// streaming entry point: the adapter collects its output and hands it to the
// same bounded sink. Other streaming Brotli call shapes fail closed.
fn test_response_adapter_replaces_the_streaming_brotli_decoder() ! {
	prefix := 'module http\n\nimport compress.brotli\nimport compress.gzip\n\nfn decode() {\n\t\tmatch encoding {\n\t\t\t\'br\' {\n\t\t\t\t'
	suffix := '\n\t\t\t}\n\t\t}\n}\n'
	patched := patch_response(prefix + streamed_brotli_response + suffix)!
	assert patched.contains('import x.compress.brotli\n') && !patched.contains('import compress.brotli\n')
	assert patched.contains(collected_brotli_response)
	assert !patched.contains('decompress_with_callback')
	// Staging an already staged file changes nothing.
	assert patch_response(patched)! == patched
	// A source that decodes at once only needs the import.
	plain := patch_response(prefix + 'body = brotli.decompress(decoded)!' + suffix)!
	assert plain.contains('import x.compress.brotli\n') && plain.contains('brotli.decompress(decoded)!')
	// An unknown streaming call is not staged silently.
	if _ := patch_response(prefix + 'brotli.decompress_with_callback(decoded, other, sink)!' + suffix) {
		assert false
	}
}

fn test_removal_finds_app_bundles_to_unregister() ! {
	root := real(temporary(os.temp_dir(), 'vox-bundle-unregister-test-')!)
	defer { remove(root) or {} }
	stage := join(root, 'stage')
	write_changed(join(stage, 'Vox.app/Contents/Frameworks/Helper.app/Contents/Info.plist'), 'helper')!
	write_changed(join(stage, 'nested/Other.app/Contents/Info.plist'), 'other')!
	write_changed(join(stage, 'smoke-profile/state.json'), '{}')!
	write_changed(join(root, 'outside/Linked.app/Contents/Info.plist'), 'linked')!
	os.symlink(join(root, 'outside'), join(stage, 'link'))!
	// A bundle's own nested apps go with it; symlinked trees are not ours.
	assert app_bundles(stage) == [join(stage, 'Vox.app'), join(stage, 'nested/Other.app')]
	assert app_bundles(join(stage, 'missing')) == []string{}
	remove_unregistering(stage, remove)!
	assert !exists(stage)
	assert exists(join(root, 'outside/Linked.app/Contents/Info.plist'))
	retire(join(root, 'outside'), false)!
	assert !exists(join(root, 'outside'))
}

fn test_launchservices_sweep_selects_missing_vox_records() {
	separator := '-'.repeat(80)
	listing_text := [
		'BundleClass table',
		separator,
		'bundle id:                  Vox (0x277d4)',
		'path:                       /gone/Build/.production-output-1/Vox.app (0x287c0)',
		'name:                       Vox',
		'identifier:                 org.ladybirdbrowser.vox',
		separator,
		'bundle id:                  Vox (0x277d5)',
		'path:                       /live/Build/v/Vox.app (0x287c1)',
		'identifier:                 org.ladybirdbrowser.vox',
		separator,
		'bundle id:                  Other (0x277d6)',
		'path:                       /gone/Other (1).app (0x287c2)',
		'identifier:                 com.example.other',
		separator,
		'bundle id:                  Vox (0x277d7)',
		'path:                       /gone/Build/.production-output-1/Vox.app (0x287c0)',
		'identifier:                 org.ladybirdbrowser.vox',
		separator,
		'bundle id:                  Vox (0x277d8)',
		'path:                       /gone/with (0xparen)/Vox.app (0x287c3)',
		'identifier:                 org.ladybirdbrowser.vox',
	].join('\n')
	assert registered_bundles(listing_text)[2] == ['/gone/Other (1).app', 'com.example.other']
	present := fn (path string) bool { return path.starts_with('/live/') }
	// Only missing records with Vox's identifier are swept, each path once.
	assert stale_bundle_paths(listing_text, vox_bundle_identifier, present) == [
		'/gone/Build/.production-output-1/Vox.app',
		'/gone/with (0xparen)/Vox.app',
	]
}
