#pragma once
// Results of document leaf draws, keyed by every input of the draw: the
// descriptor, its surface and region, and the backdrop pixels it blends with.
// A draw with an identical key produces identical pixels, so a later frame
// that repaints an unchanged leaf copies them instead of waiting for the GPU.
// The main thread owns the cache.
#include <mach/mach.h>
#include <mach/mach_vm.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../platform/native_state.h"

#define VOX_LEAF_CACHE_SLOTS 4096u
#define VOX_LEAF_CACHE_PROBES 8u
// Icons and borders are a few kilobytes; a larger leaf is drawn every time.
#define VOX_LEAF_CACHE_MAX_ENTRY_BYTES (512u * 1024u)
#define VOX_LEAF_CACHE_MAX_BYTES (32u * 1024u * 1024u)

typedef struct {
	uint64_t hash;
	uint32_t key_bytes, pixel_bytes;
	// The key bytes, then the result pixels.
	uint8_t *data;
} VoxLeafCacheEntry;

VOX_NATIVE_STATE VoxLeafCacheEntry vox_leaf_cache_entries[VOX_LEAF_CACHE_SLOTS];
VOX_NATIVE_STATE size_t vox_leaf_cache_bytes;
VOX_NATIVE_STATE uint8_t *vox_leaf_cache_payload;
VOX_NATIVE_STATE size_t vox_leaf_cache_payload_used;
VOX_NATIVE_STATE bool vox_leaf_cache_payload_idle;
// Hits, misses, stores and whole-cache clears.
VOX_NATIVE_STATE uint64_t vox_leaf_cache_counters[4];

static void vox_leaf_cache_clear(void) {
	if (!vox_leaf_cache_payload) {
		for (unsigned index = 0; index < VOX_LEAF_CACHE_SLOTS; ++index)
			free(vox_leaf_cache_entries[index].data);
	}
	memset(vox_leaf_cache_entries, 0, sizeof vox_leaf_cache_entries);
	vox_leaf_cache_payload_used = 0;
	vox_leaf_cache_bytes = 0;
	++vox_leaf_cache_counters[3];
}

static void vox_leaf_cache_activate(void) {
	if (!vox_leaf_cache_payload_idle) return;
	int state = VM_PURGABLE_NONVOLATILE;
	mach_vm_address_t address = (mach_vm_address_t)(uintptr_t)vox_leaf_cache_payload;
	kern_return_t result = mach_vm_purgable_control(mach_task_self(), address,
		VM_PURGABLE_SET_STATE, &state);
	vox_leaf_cache_payload_idle = false;
	if (result != KERN_SUCCESS || (state & VM_PURGABLE_STATE_MASK) == VM_PURGABLE_EMPTY)
		vox_leaf_cache_clear();
	if (result != KERN_SUCCESS) {
		mach_vm_deallocate(mach_task_self(), address, VOX_LEAF_CACHE_MAX_BYTES);
		vox_leaf_cache_payload = NULL;
	}
}

static uint64_t vox_leaf_cache_make_idle(void) {
	if (!vox_leaf_cache_payload || vox_leaf_cache_payload_idle || !vox_leaf_cache_bytes) return 0;
	int state = VM_PURGABLE_VOLATILE;
	if (mach_vm_purgable_control(mach_task_self(),
			(mach_vm_address_t)(uintptr_t)vox_leaf_cache_payload, VM_PURGABLE_SET_STATE,
			&state) != KERN_SUCCESS) return 0;
	vox_leaf_cache_payload_idle = true;
	return vox_leaf_cache_bytes;
}

// Copies the cached result of an identical draw into `pixels` and returns 1,
// or returns 0 and leaves `pixels` unchanged.
static int vox_leaf_cache_fetch(uint64_t hash, const uint8_t *key, uint32_t key_bytes,
	uint8_t *pixels, uint32_t pixel_bytes) {
	vox_leaf_cache_activate();
	for (unsigned probe = 0; probe < VOX_LEAF_CACHE_PROBES; ++probe) {
		const VoxLeafCacheEntry *entry = &vox_leaf_cache_entries[(hash + probe) & (VOX_LEAF_CACHE_SLOTS - 1)];
		if (!entry->data) break;
		if (entry->hash == hash && entry->key_bytes == key_bytes && entry->pixel_bytes == pixel_bytes
			&& memcmp(entry->data, key, key_bytes) == 0) {
			memcpy(pixels, entry->data + key_bytes, pixel_bytes);
			++vox_leaf_cache_counters[0];
			return 1;
		}
	}
	++vox_leaf_cache_counters[1];
	return 0;
}

static void vox_leaf_cache_store(uint64_t hash, const uint8_t *key, uint32_t key_bytes,
	const uint8_t *pixels, uint32_t pixel_bytes, int purgeable) {
	size_t size = (size_t)key_bytes + pixel_bytes;
	if (!size || size > VOX_LEAF_CACHE_MAX_ENTRY_BYTES) return;
	vox_leaf_cache_activate();
	if (purgeable && !vox_leaf_cache_payload && !vox_leaf_cache_bytes) {
		mach_vm_address_t address = 0;
		if (mach_vm_allocate(mach_task_self(), &address, VOX_LEAF_CACHE_MAX_BYTES,
				VM_FLAGS_ANYWHERE | VM_FLAGS_PURGABLE) == KERN_SUCCESS)
			vox_leaf_cache_payload = (void *)(uintptr_t)address;
	}
	// Entries have no order of use. A full cache starts over, including
	// payload space from slots that were replaced after a hash collision.
	size_t occupied = vox_leaf_cache_payload ? vox_leaf_cache_payload_used : vox_leaf_cache_bytes;
	if (occupied + size > VOX_LEAF_CACHE_MAX_BYTES) vox_leaf_cache_clear();
	VoxLeafCacheEntry *slot = &vox_leaf_cache_entries[hash & (VOX_LEAF_CACHE_SLOTS - 1)];
	for (unsigned probe = 0; probe < VOX_LEAF_CACHE_PROBES; ++probe) {
		VoxLeafCacheEntry *entry = &vox_leaf_cache_entries[(hash + probe) & (VOX_LEAF_CACHE_SLOTS - 1)];
		if (!entry->data || (entry->hash == hash && entry->key_bytes == key_bytes
			&& entry->pixel_bytes == pixel_bytes && memcmp(entry->data, key, key_bytes) == 0)) {
			slot = entry;
			break;
		}
	}
	uint8_t *data;
	if (vox_leaf_cache_payload) {
		data = vox_leaf_cache_payload + vox_leaf_cache_payload_used;
		vox_leaf_cache_payload_used += size;
	} else {
		data = malloc(size);
	}
	if (!data) return;
	memcpy(data, key, key_bytes);
	memcpy(data + key_bytes, pixels, pixel_bytes);
	if (slot->data) {
		vox_leaf_cache_bytes -= (size_t)slot->key_bytes + slot->pixel_bytes;
		if (!vox_leaf_cache_payload) free(slot->data);
	}
	slot->hash = hash;
	slot->key_bytes = key_bytes;
	slot->pixel_bytes = pixel_bytes;
	slot->data = data;
	vox_leaf_cache_bytes += size;
	++vox_leaf_cache_counters[2];
}

static uint64_t vox_leaf_cache_counter(int index) {
	return index >= 0 && index < 4 ? vox_leaf_cache_counters[index] : 0;
}

static uint64_t vox_leaf_cache_size(void) { return (uint64_t)vox_leaf_cache_bytes; }
