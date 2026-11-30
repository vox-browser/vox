module buildtools

import os
import json2 as json

const parallel_v_patch = $embed_file('../v_parallel_cc/native_headers.patch').to_string()

fn parallel_v_patch_paths() []string {
	return parallel_v_patch.split_into_lines().filter(it.starts_with('+++ b/')).map(it['+++ b/'.len..])
}

// Keep unmodified V sources linked to their original checkout. Patches are
// applied to private copies so the installed compiler remains available.
fn stage_source_overlay(source string, destination string, patched []string) ! {
	mut directories := {'.': true}
	for path in patched {
		mut parent := os.dir(path)
		for parent != '.' {
			directories[parent] = true
			parent = os.dir(parent)
		}
	}
	for dir, _ in directories { mkdir(join(destination, dir))! }
	for dir, _ in directories {
		for original in listing(join(source, dir))! {
			name := os.file_name(original)
			if name == '.git' { continue }
			path := if dir == '.' { name } else { join(dir, name) }
			if path in directories { continue }
			target := join(destination, path)
			if path in patched { os.cp(original, target)! }
			else { link_to(target, original)! }
		}
	}
}

fn prepare_parallel_v(selected string) !string {
	resolved := real(selected)
	compiler_bytes := read(resolved)!
	if compiler_bytes.contains('V3_PARALLEL_CC_REQUIRE_SPLIT') { return resolved }
	tmp := temporary(os.temp_dir(), 'vox-parallel-v-probe-')!
	defer { remove(tmp) or {} }
	vlib := compiler_vlib(resolved, tmp)!
	upstream := os.dir(vlib)
	paths := parallel_v_patch_paths()
	if paths.len == 0 { return error('Native-header patch has no compiler sources') }
	mut inputs := map[string]string{}
	for name in paths {
		path := join(upstream, name)
		inputs[name] = if os.is_file(path) { digest(path)! } else { '' }
	}
	identity := hash(hash(compiler_bytes) + upstream + parallel_v_patch + json.encode(inputs) + read(@FILE)!)
	cache := os.getenv_opt('XDG_CACHE_HOME') or { join(os.home_dir(), '.cache') }
	root := join(cache, 'vox/compilers', 'parallel-cc-' + identity[..24])
	mut held := acquire(root + '.lock', false)!
	defer { held.release() }
	target := join(root, 'v')
	manifest := join(root, 'manifest.json')
	if exists(root) {
		recorded := load(manifest)!
		if digest(target)! != (recorded['sha256'] or { json.Null{} }).str() {
			return error('Modified cached parallel V compiler: ${target}')
		}
		for name in paths {
			if digest(join(root, name))! != (recorded[name] or { json.Null{} }).str() {
				return error('Modified cached parallel V input: ${name}')
			}
		}
		return target
	}
	work := temporary(os.dir(root), 'parallel-cc-prepare-')!
	defer { remove(work) or {} }
	stage_source_overlay(vlib, join(work, 'vlib'), paths.map(it['vlib/'.len..]))!
	for name, checksum in inputs {
		if checksum != '' && (os.is_link(join(work, name)) || digest(join(work, name))! != checksum) {
			return error('Parallel compiler source changed while staging: ${name}')
		}
	}
	for name in ['thirdparty', 'cmd', 'v.mod'] {
		link_to(join(work, name), join(upstream, name))!
	}
	patch_path := join(work, 'native_headers.patch')
	os.write_file(patch_path, parallel_v_patch)!
	mut env := os.environ()
	env['VFLAGS'] = ''
	env['V_MACOS_V3_NO_FALLBACK'] = '1'
	log := root + '.log'
	if supervised_command(work, ['git', 'apply', patch_path], env, log)! != 0 {
		eprintln('Parallel C: V sources need an updated native-header patch. See ${log}.')
		return resolved
	}
	os.rm(patch_path)!
	bootstrap := join(work, 'bootstrap-v')
	os.cp(resolved, bootstrap)!
	os.chmod(bootstrap, 0o755)!
	mut command := [bootstrap, '-b', 'c', '-nocache', '-memory-limit', '10G', '-cc', 'clang',
		'-prod', '-no-prod-options', '-cflags', '-O1', '-o', join(work, 'v')]
	for backend in ['fastc', 'x64', 'amd64', 'arm64', 'ssa', 'eval', 'wasm'] {
		command << ['-d', 'skip_' + backend]
	}
	command << join(work, 'cmd/v')
	if supervised_command(work, command, env, log)! != 0 {
		return error('Parallel V compiler bootstrap failed. See ${log}.')
	}
	os.rm(bootstrap)!
	remove(join(work, 'v.c'))!
	if !read(join(work, 'v'))!.contains('V3_PARALLEL_CC_REQUIRE_SPLIT') {
		return error('Bootstrapped V compiler lacks native-header parallel C support')
	}
	mut recorded := map[string]json.Any{
		'sha256': digest(join(work, 'v'))!
	}
	for name in paths {
		recorded[name] = digest(join(work, name))!
	}
	write_json(join(work, 'manifest.json'), json.Any(recorded))!
	os.rename(work, root)!
	os.rm(log)!
	return target
}
