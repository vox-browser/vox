module libjs

fn test_native_compiler_path_is_resolved_once_per_spelling() {
	first := resolved_native_compiler_path('clang')
	assert first == resolved_native_compiler_path('clang')
	if first != '' { assert first.starts_with('/') }
	assert 'clang' in native_compiler_paths
	assert resolved_native_compiler_path('vox-no-such-compiler-for-tests') == ''
	assert native_compiler_paths['vox-no-such-compiler-for-tests'] == ''
}
