// vtest build: macos
module cpuraster

import os
import time

fn test_registered_and_file_faces_reuse_exact_strikes_for_native_advances() {
	$if macos {
		directory := os.join_path(os.temp_dir(), 'vox-exact-strikes-${os.getpid()}-${time.sys_mono_now()}')
		os.mkdir_all(directory) or { panic(err) }
		defer { os.rmdir_all(directory) or {} }
		binary := os.join_path(directory, 'exact-strikes')
		fixture := os.join_path(@VMODROOT, 'cpuraster/fixtures/exact_strike_cache.c')
		font := os.join_path(@VMODROOT, 'Tests/Browser/Brave/resources/Ahem.ttf')
		compiled := os.exec(['clang', '-std=c11', '-framework', 'CoreText', '-framework',
			'CoreGraphics', '-framework', 'CoreFoundation', fixture, '-o', binary])
		assert compiled.exit_code == 0, compiled.output
		result := os.exec([binary, font, os.join_path(directory, 'face.ttf'),
			os.join_path(directory, 'replacement.ttf')])
		assert result.exit_code == 0, result.output
	}
}
