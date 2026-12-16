module buildtools

fn test_windows_gc_extends_only_the_known_cross_compiler_rule() ! {
	source := "return mode.starts_with('boehm') && backend == 'c' && host.os == 'macos'\n" +
		"\t\t&& pref.normalized_os(target_os.trim_space().to_lower()) == 'linux'\n" +
		"\t\t&& arch in ['', 'amd64']"
	patched := windows_gc_source(source)!
	assert patched.contains("target == 'windows'")
	assert patched.contains("host.os == 'macos' && target == 'linux'")
	assert patched.contains("mode.starts_with('boehm') && backend == 'c'")
	assert patched.ends_with("&& arch in ['', 'amd64']")
	assert windows_gc_source(patched)! == patched
	assert windows_gc_source('unrecognized rule')! == 'unrecognized rule'
}
