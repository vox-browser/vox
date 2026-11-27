#pragma once
#include "leaf_cache.h"

static int vox_leaf_cache_test_is_idle(void) {
	return vox_leaf_cache_payload_idle;
}

static int vox_leaf_cache_test_evict_idle_payload(void) {
	if (!vox_leaf_cache_payload_idle) return 0;
	int state = VM_PURGABLE_EMPTY;
	return mach_vm_purgable_control(mach_task_self(),
		(mach_vm_address_t)(uintptr_t)vox_leaf_cache_payload, VM_PURGABLE_SET_STATE,
		&state) == KERN_SUCCESS;
}
