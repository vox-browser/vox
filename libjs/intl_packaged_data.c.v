// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import platform
import sync

$if vox_packaged_intl_data ? {
	#include "@DIR/intl_packaged_data.h"
	fn C.vox_map_intl_resource(path &char, length &usize) &u8

	struct IntlPackagedResource {
		name string
	mut:
		once    &sync.Once = sync.new_once()
		payload []u8
	}

	__global intl_packaged_locales = IntlPackagedResource{ name: 'locales.dat' }
	__global intl_packaged_collation_root = IntlPackagedResource{ name: 'collation-root.dat' }

	fn initialize_intl_packaged_resource(context voidptr) {
		mut resource := unsafe { &IntlPackagedResource(context) }
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		path := os.join_path(os.dir(os.executable()), '..', 'Resources', 'intl', resource.name)
		mut length := usize(0)
		bytes := C.vox_map_intl_resource(path.str, &length)
		if bytes != unsafe { nil } {
			// The mapping is shared by every realm and stays valid for the process.
			resource.payload = unsafe {
				array{
					data:         bytes
					len:          int(length)
					cap:          int(length)
					element_size: 1
					flags:        .nofree | .nogrow
				}
			}
		}
	}

	fn (mut resource IntlPackagedResource) bytes() ![]u8 {
		resource.once.do_with_param(initialize_intl_packaged_resource, voidptr(resource))
		if resource.payload.len == 0 {
			return error('Cannot map bundled Intl resource ${resource.name}')
		}
		return resource.payload
	}
}
