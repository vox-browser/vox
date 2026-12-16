module buildtools

import os

// Current V3 drops -gc boehm on cross builds, except for a short list
// of targets. MinGW can compile the same bundled gc.c as native Windows.
fn windows_gc_source(source string) !string {
	old := "return mode.starts_with('boehm') && backend == 'c' && host.os == 'macos'\n" +
		"\t\t&& pref.normalized_os(target_os.trim_space().to_lower()) == 'linux'"
	if !source.contains(old) { return source }
	return replace_once(source, old, "target := pref.normalized_os(target_os.trim_space().to_lower())\n" +
		"\treturn mode.starts_with('boehm') && backend == 'c'\n" +
		"\t\t&& (target == 'windows' || (host.os == 'macos' && target == 'linux'))")!
}

fn prepare_windows_gc(selected string) !string {
	if os.user_os() == 'windows' { return selected }
	resolved := real(selected)
	upstream := os.dir(resolved)
	path := 'v/driver/gc.v'
	original := join(upstream, 'vlib', path)
	if !os.is_file(original) { return selected }
	source := read(original)!
	patched := windows_gc_source(source)!
	if source == patched { return selected }
	cache := os.getenv_opt('XDG_CACHE_HOME') or { join(os.home_dir(), '.cache') }
	id := hash(digest(resolved)! + upstream + patched + read(@FILE)!)[..24]
	root := join(cache, 'vox/compilers', 'windows-gc-' + id)
	mkdir(os.dir(root))!
	mut held := acquire(root + '.lock', false)!
	defer { held.release() }
	target := join(root, 'v')
	if os.is_file(target) && read(join(root, 'vlib', path))! == patched
		&& digest(target)! == read(join(root, 'sha256'))! { return target }
	work := temporary(os.dir(root), 'windows-gc-prepare-')!
	defer { remove(work) or {} }
	stage_source_overlay(join(upstream, 'vlib'), join(work, 'vlib'), [path])!
	os.write_file(join(work, 'vlib', path), patched)!
	for name in ['thirdparty', 'cmd', 'v.mod'] {
		link_to(join(work, name), join(upstream, name))!
	}
	bootstrap := join(work, 'bootstrap-v')
	os.cp(resolved, bootstrap)!
	os.chmod(bootstrap, 0o755)!
	mut command := [bootstrap, '-b', 'c', '-nocache', '-memory-limit', '10G', '-cc', 'clang',
		'-prod', '-no-prod-options', '-cflags', '-O2', '-o', join(work, 'v')]
	for backend in ['fastc', 'x64', 'amd64', 'arm64', 'ssa', 'eval', 'wasm'] {
		command << ['-d', 'skip_' + backend]
	}
	command << join(work, 'cmd/v')
	if supervised_command(work, command, os.environ(), root + '.log')! != 0 {
		return error('Windows GC compiler bootstrap failed. See ' + root + '.log')
	}
	os.rm(bootstrap)!
	remove(join(work, 'v.c'))!
	os.write_file(join(work, 'sha256'), digest(join(work, 'v'))!)!
	os.rename(work, root)!
	return target
}
