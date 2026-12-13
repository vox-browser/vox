module buildtools

import os

fn test_ui_manifest_drops_only_the_ownership_key() {
	manifest := "Module {\n\tname: 'ui'\n\tsubdirs: ['core', 'appkit']\n\tvalue_semantics: true\n\tdependencies: []\n}\n"
	assert ui_manifest_without_ownership_keys(manifest)? == "Module {\n\tname: 'ui'\n\tsubdirs: ['core', 'appkit']\n\tdependencies: []\n}\n"
	assert ui_manifest_without_ownership_keys("Module {\n\tname: 'ui'\n}\n") == none
}

// The staged UI module keeps its sources but carries a manifest every
// supported compiler can read.
fn test_staged_ui_manifest_has_no_ownership_key() ! {
	root := temporary(os.temp_dir(), 'vox-ui-manifest-test-')!
	defer { remove(root) or {} }
	source := join(root, 'ui')
	os.mkdir_all(join(source, 'core'))!
	os.write_file(join(source, 'v.mod'), "Module {\n\tname: 'ui'\n\tsubdirs: ['core']\n\tvalue_semantics: true\n}\n")!
	os.write_file(join(source, 'core/ui.v'), 'module ui\n')!
	previous := os.getenv_opt('VOX_BUILD_TOOLS_CACHE_ROOT')
	os.setenv('VOX_BUILD_TOOLS_CACHE_ROOT', join(root, 'cache'), true)
	defer {
		if value := previous { os.setenv('VOX_BUILD_TOOLS_CACHE_ROOT', value, true) } else { os.unsetenv('VOX_BUILD_TOOLS_CACHE_ROOT') }
	}
	mut overrides := map[string]string{}
	staged := stage_ui_module(source, mut overrides)!
	assert os.read_file(join(source, 'v.mod'))!.contains('value_semantics')
	assert os.is_link(join(staged, 'core'))
	assert staged != source
	assert !os.is_link(join(staged, 'v.mod'))
	assert !os.read_file(join(staged, 'v.mod'))!.contains('value_semantics')
	assert os.read_file(join(staged, 'core/ui.v'))! == 'module ui\n'
	// A second preparation reuses the same staged tree.
	assert prepare_ui2_native_owners(source)! == staged
}
