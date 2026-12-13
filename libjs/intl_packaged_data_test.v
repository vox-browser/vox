// SPDX-License-Identifier: BSD-2-Clause
module libjs

import platform

fn test_packaged_intl_resource_resolves_lazily_and_outlives_the_first_caller() {
	$if vox_packaged_intl_data ? {
		mut resource := IntlPackagedResource{ name: 'collation-root.dat' }
		assert resource.payload.len == 0
		assert resource.once.count == 0
		scratch := platform.begin_thread_scratch('Intl resource test caller')
		first := resource.bytes()!
		scratch.finish()
		assert first.len > 16
		assert first[..8].bytestr() == 'VCOLL01\x00'
		second := resource.bytes()!
		assert first.data == second.data
		assert resource.once.count == 1
		assert second.flags.has(.nofree)
	}
}
