#pragma once
// Results of document leaf draws, keyed by every input of the draw: the
// descriptor, its surface and region, and the backdrop pixels it blends with.
// A draw with an identical key produces identical pixels, so a later frame
// that repaints an unchanged leaf copies them instead of waiting for the GPU.
// The main thread owns the cache.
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
#define VOX_LEAF_CACHE_MIN_COMPRESS_BYTES 4096u
#define VOX_LEAF_CACHE_DELTA_BLOCK_BYTES 64u

typedef struct {
	uint64_t hash;
	uint32_t key_bytes, pixel_bytes;
	uint32_t stored_pixel_bytes, backdrop_offset;
	// The exact key, then raw pixels or a bit mask and the changed blocks.
	// Pixels equal to the backdrop can be recovered from the key itself.
	uint8_t *data;
} VoxLeafCacheEntry;

VOX_NATIVE_STATE VoxLeafCacheEntry vox_leaf_cache_entries[VOX_LEAF_CACHE_SLOTS];
VOX_NATIVE_STATE size_t vox_leaf_cache_bytes;
VOX_NATIVE_STATE size_t vox_leaf_cache_stored_bytes;
VOX_NATIVE_STATE uint8_t vox_leaf_cache_workspace[VOX_LEAF_CACHE_MAX_ENTRY_BYTES];
// Hits, misses, stores, whole-cache clears, and packed pixel bytes that
// formerly needed temporary arrays for padded fetches and stores.
VOX_NATIVE_STATE uint64_t vox_leaf_cache_counters[6];

static void vox_leaf_cache_clear(void) {
	for (unsigned index = 0; index < VOX_LEAF_CACHE_SLOTS; ++index) free(vox_leaf_cache_entries[index].data);
	memset(vox_leaf_cache_entries, 0, sizeof vox_leaf_cache_entries);
	vox_leaf_cache_bytes = 0;
	vox_leaf_cache_stored_bytes = 0;
	++vox_leaf_cache_counters[3];
}

static uint32_t vox_leaf_cache_encode_delta(const uint8_t *backdrop, const uint8_t *pixels, uint32_t bytes) {
	const uint32_t block_bytes = VOX_LEAF_CACHE_DELTA_BLOCK_BYTES;
	const uint32_t blocks = bytes / block_bytes;
	const uint32_t mask_bytes = (blocks + 7) / 8;
	const uint32_t limit = bytes - bytes / 8;
	uint8_t *mask = vox_leaf_cache_workspace;
	memset(mask, 0, mask_bytes);
	uint32_t stored = mask_bytes;
	for (uint32_t i = 0; i < blocks; ++i) {
		const uint32_t offset = i * block_bytes;
		if (memcmp(backdrop + offset, pixels + offset, block_bytes) == 0) continue;
		if (block_bytes > limit - stored) return bytes;
		mask[i / 8] |= (uint8_t)(1u << (i % 8));
		memcpy(mask + stored, pixels + offset, block_bytes);
		stored += block_bytes;
	}
	const uint32_t tail = bytes % block_bytes;
	if (tail > limit - stored) return bytes;
	memcpy(mask + stored, pixels + blocks * block_bytes, tail);
	return stored + tail;
}

static bool vox_leaf_cache_matches(const VoxLeafCacheEntry *entry, uint64_t hash,
	const uint8_t *key, uint32_t key_bytes, uint32_t pixel_bytes) {
	return entry->hash == hash && entry->key_bytes == key_bytes && entry->pixel_bytes == pixel_bytes
		&& memcmp(entry->data, key, key_bytes) == 0;
}

static void vox_leaf_cache_copy_rows(uint8_t *destination, uint32_t destination_pitch,
	const uint8_t *source, uint32_t source_pitch, uint32_t row_bytes, uint32_t rows) {
	if (destination_pitch == row_bytes && source_pitch == row_bytes) {
		memcpy(destination, source, (size_t)row_bytes * rows);
		return;
	}
	for (uint32_t y = 0; y < rows; ++y) {
		memcpy(destination + (size_t)y * destination_pitch,
			source + (size_t)y * source_pitch, row_bytes);
	}
}

static void vox_leaf_cache_decode_delta(const VoxLeafCacheEntry *entry, uint8_t *pixels) {
	const uint8_t *stored = entry->data + entry->key_bytes;
	const uint32_t block_bytes = VOX_LEAF_CACHE_DELTA_BLOCK_BYTES;
	const uint32_t blocks = entry->pixel_bytes / block_bytes;
	const uint8_t *changed = stored + (blocks + 7) / 8;
	const uint8_t *backdrop = entry->data + entry->backdrop_offset;
	for (uint32_t i = 0; i < blocks; ++i) {
		const uint32_t offset = i * block_bytes;
		const bool replaced = (stored[i / 8] & (1u << (i % 8))) != 0;
		memcpy(pixels + offset, replaced ? changed : backdrop + offset, block_bytes);
		if (replaced) changed += block_bytes;
	}
	memcpy(pixels + blocks * block_bytes, changed, entry->pixel_bytes % block_bytes);
}

// A miss never needs a pixel buffer. Copy hits into the caller's rows and
// leave row padding untouched.
static int vox_leaf_cache_fetch(uint64_t hash, const uint8_t *key, uint32_t key_bytes,
	uint8_t *pixels, uint32_t pitch, uint32_t row_bytes, uint32_t rows) {
	const uint64_t payload = (uint64_t)row_bytes * rows;
	if (!payload || payload > VOX_LEAF_CACHE_MAX_ENTRY_BYTES || pitch < row_bytes) {
		++vox_leaf_cache_counters[1];
		return 0;
	}
	const uint32_t pixel_bytes = (uint32_t)payload;
	if (pitch != row_bytes) vox_leaf_cache_counters[4] += pixel_bytes;
	for (unsigned probe = 0; probe < VOX_LEAF_CACHE_PROBES; ++probe) {
		const VoxLeafCacheEntry *entry = &vox_leaf_cache_entries[(hash + probe) & (VOX_LEAF_CACHE_SLOTS - 1)];
		if (!entry->data) break;
		if (vox_leaf_cache_matches(entry, hash, key, key_bytes, pixel_bytes)) {
			if (entry->stored_pixel_bytes == pixel_bytes) {
				vox_leaf_cache_copy_rows(pixels, pitch, entry->data + key_bytes, row_bytes, row_bytes, rows);
			} else if (pitch == row_bytes) {
				vox_leaf_cache_decode_delta(entry, pixels);
			} else {
				vox_leaf_cache_decode_delta(entry, vox_leaf_cache_workspace);
				vox_leaf_cache_copy_rows(pixels, pitch, vox_leaf_cache_workspace, row_bytes, row_bytes, rows);
			}
			++vox_leaf_cache_counters[0];
			return 1;
		}
	}
	++vox_leaf_cache_counters[1];
	return 0;
}

static void vox_leaf_cache_store(uint64_t hash, const uint8_t *key, uint32_t key_bytes,
	const uint8_t *pixels, uint32_t pitch, uint32_t row_bytes, uint32_t rows, uint32_t backdrop_offset) {
	const uint64_t payload = (uint64_t)row_bytes * rows;
	const uint64_t size = payload + key_bytes;
	if (!payload || size > VOX_LEAF_CACHE_MAX_ENTRY_BYTES || pitch < row_bytes) return;
	const uint32_t pixel_bytes = (uint32_t)payload;
	if (pitch != row_bytes) vox_leaf_cache_counters[5] += pixel_bytes;
	// The original byte budget keeps admission and eviction independent of
	// compressibility. Entries have no order of use; a full cache starts over.
	if (vox_leaf_cache_bytes + size > VOX_LEAF_CACHE_MAX_BYTES) vox_leaf_cache_clear();
	VoxLeafCacheEntry *slot = &vox_leaf_cache_entries[hash & (VOX_LEAF_CACHE_SLOTS - 1)];
	for (unsigned probe = 0; probe < VOX_LEAF_CACHE_PROBES; ++probe) {
		VoxLeafCacheEntry *entry = &vox_leaf_cache_entries[(hash + probe) & (VOX_LEAF_CACHE_SLOTS - 1)];
		if (!entry->data || vox_leaf_cache_matches(entry, hash, key, key_bytes, pixel_bytes)) {
			slot = entry;
			break;
		}
	}
	uint32_t stored_pixels = pixel_bytes;
	if (pixel_bytes >= VOX_LEAF_CACHE_MIN_COMPRESS_BYTES && backdrop_offset > 0
		&& backdrop_offset <= key_bytes && pixel_bytes <= key_bytes - backdrop_offset) {
		const uint8_t *packed = pixels;
		if (pitch != row_bytes) {
			// The key already contains a backdrop of this size, so the
			// entry budget leaves separate room for the pixels and delta.
			uint8_t *tail = vox_leaf_cache_workspace + VOX_LEAF_CACHE_MAX_ENTRY_BYTES - pixel_bytes;
			vox_leaf_cache_copy_rows(tail, row_bytes, pixels, pitch, row_bytes, rows);
			packed = tail;
		}
		stored_pixels = vox_leaf_cache_encode_delta(key + backdrop_offset, packed, pixel_bytes);
	}
	size_t stored_size = (size_t)key_bytes + stored_pixels;
	uint8_t *data = malloc(stored_size);
	if (!data) return;
	memcpy(data, key, key_bytes);
	if (stored_pixels == pixel_bytes) {
		vox_leaf_cache_copy_rows(data + key_bytes, row_bytes, pixels, pitch, row_bytes, rows);
	} else {
		memcpy(data + key_bytes, vox_leaf_cache_workspace, stored_pixels);
	}
	if (slot->data) {
		vox_leaf_cache_bytes -= (size_t)slot->key_bytes + slot->pixel_bytes;
		vox_leaf_cache_stored_bytes -= (size_t)slot->key_bytes + slot->stored_pixel_bytes;
		free(slot->data);
	}
	slot->hash = hash;
	slot->key_bytes = key_bytes;
	slot->pixel_bytes = pixel_bytes;
	slot->stored_pixel_bytes = stored_pixels;
	slot->backdrop_offset = backdrop_offset;
	slot->data = data;
	vox_leaf_cache_bytes += size;
	vox_leaf_cache_stored_bytes += stored_size;
	++vox_leaf_cache_counters[2];
}

static uint64_t vox_leaf_cache_counter(int index) {
	return index >= 0 && index < 6 ? vox_leaf_cache_counters[index] : 0;
}

static uint64_t vox_leaf_cache_size(void) { return (uint64_t)vox_leaf_cache_bytes; }
static uint64_t vox_leaf_cache_stored_size(void) { return (uint64_t)vox_leaf_cache_stored_bytes; }
