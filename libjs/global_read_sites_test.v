module libjs

import os
import rand

fn global_read_sites_run(enabled bool) ![]string {
	global_read_sites_disabled_for_test = !enabled
	defer { global_read_sites_disabled_for_test = false }
	cache := os.join_path(os.temp_dir(), 'vox-global-read-sites-' + rand.uuid_v4())
	defer { os.rmdir_all(cache) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.profile_native_code()!
	mut define := Script.parse('globalThis.gv=1;globalThis.other=5;var read=function(){return gv};var both=function(){return gv+other};read();both();', vm.realm(), 'global-read-sites-define.js', unsafe { nil })!
	vm.run(mut define)!
	vm.compile_native_code(cache, '/usr/bin/clang', 1)!
	vm.use_native_code(true)!
	mut results := []string{}
	for source in [
		'String([read(),read(),both()])',
		'gv=2;String([read(),both()])',
		'delete globalThis.gv;globalThis.gv=3;String([read(),both()])',
		'delete globalThis.other;globalThis.other=6;globalThis.extra=1;String([read(),both()])',
		'Object.defineProperty(globalThis,"gv",{get(){return 4},configurable:true});String([read(),both()])',
		'Object.defineProperty(globalThis,"gv",{value:7,writable:true,configurable:true});String([read(),both()])',
		'let gv=9;String([read(),both()])',
		'gv=10;String([read(),both()])',
	] {
		mut script := Script.parse(source, vm.realm(), 'global-read-sites.js', unsafe { nil })!
		results << vm.run(mut script)!.to_primitive_string(mut vm)!.str()
	}
	vm.close_native_code() or {}
	return results
}

// A cached native global read follows writes, deletion and redefinition,
// accessor replacement, and a later global lexical declaration that shadows
// the property, exactly as the full lookup does.
fn test_native_global_read_sites_follow_global_changes() {
	if !native_bulk_functions_enabled { return }
	expected := global_read_sites_run(false)!
	hits := global_read_site_hits_for_test
	actual := global_read_sites_run(true)!
	assert actual == expected
	assert actual == ['1,1,6', '2,7', '3,8', '3,9', '4,10', '7,13', '9,15', '10,16'], actual.str()
	assert global_read_site_hits_for_test > hits
}
