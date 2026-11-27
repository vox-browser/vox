#pragma once
// Results of document leaf draws, keyed by every input of the draw: the
// descriptor, its surface and region, and the backdrop pixels it blends with.
// A draw with an identical key produces identical pixels, so a later frame
// that repaints an unchanged leaf copies them instead of waiting for the GPU.
// The main thread owns the cache.
#include <compression.h>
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

typedef struct {
	uint64_t hash;
	uint32_t key_bytes, pixel_bytes;
	uint32_t stored_key_bytes, stored_pixel_bytes;
	// The key, then the result pixels. Equal stored and original lengths
	// identify a raw part. Shorter parts use lossless LZ4 blocks.
	uint8_t *data;
} VoxLeafCacheEntry;

VOX_NATIVE_STATE VoxLeafCacheEntry vox_leaf_cache_entries[VOX_LEAF_CACHE_SLOTS];
VOX_NATIVE_STATE size_t vox_leaf_cache_bytes;
VOX_NATIVE_STATE size_t vox_leaf_cache_stored_bytes;
VOX_NATIVE_STATE uint8_t vox_leaf_cache_workspace[VOX_LEAF_CACHE_MAX_ENTRY_BYTES];
VOX_NATIVE_STATE void *vox_leaf_cache_encode_scratch;
// Hits, misses, stores and whole-cache clears.
VOX_NATIVE_STATE uint64_t vox_leaf_cache_counters[4];

static void vox_leaf_cache_clear(void) {
	for (unsigned index = 0; index < VOX_LEAF_CACHE_SLOTS; ++index) free(vox_leaf_cache_entries[index].data);
	memset(vox_leaf_cache_entries, 0, sizeof vox_leaf_cache_entries);
	vox_leaf_cache_bytes = 0;
	vox_leaf_cache_stored_bytes = 0;
	++vox_leaf_cache_counters[3];
}

static uint32_t vox_leaf_cache_encode(uint8_t *destination, const uint8_t *source, uint32_t bytes) {
	if (bytes < VOX_LEAF_CACHE_MIN_COMPRESS_BYTES) return bytes;
	if (!vox_leaf_cache_encode_scratch) {
		size_t scratch_bytes = compression_encode_scratch_buffer_size(COMPRESSION_LZ4_RAW);
		vox_leaf_cache_encode_scratch = malloc(scratch_bytes);
		if (scratch_bytes && !vox_leaf_cache_encode_scratch) return bytes;
	}
	// Keep small savings and poorly compressible data on the memcpy path.
	size_t encoded = compression_encode_buffer(destination, bytes - bytes / 8,
		source, bytes, vox_leaf_cache_encode_scratch, COMPRESSION_LZ4_RAW);
	return encoded ? (uint32_t)encoded : bytes;
}

static const uint8_t *vox_leaf_cache_decode(const uint8_t *source, uint32_t stored_bytes, uint32_t bytes) {
	if (stored_bytes == bytes) return source;
	if (compression_decode_buffer(vox_leaf_cache_workspace, bytes, source, stored_bytes,
		NULL, COMPRESSION_LZ4_RAW) != bytes) return NULL;
	return vox_leaf_cache_workspace;
}

static bool vox_leaf_cache_matches(const VoxLeafCacheEntry *entry, uint64_t hash,
	const uint8_t *key, uint32_t key_bytes, uint32_t pixel_bytes) {
	if (entry->hash != hash || entry->key_bytes != key_bytes || entry->pixel_bytes != pixel_bytes)
		return false;
	const uint8_t *stored_key = vox_leaf_cache_decode(entry->data, entry->stored_key_bytes, key_bytes);
	return stored_key && memcmp(stored_key, key, key_bytes) == 0;
}

// Copies the cached result of an identical draw into `pixels` and returns 1,
// or returns 0 and leaves `pixels` unchanged.
static int vox_leaf_cache_fetch(uint64_t hash, const uint8_t *key, uint32_t key_bytes,
	uint8_t *pixels, uint32_t pixel_bytes) {
	for (unsigned probe = 0; probe < VOX_LEAF_CACHE_PROBES; ++probe) {
		const VoxLeafCacheEntry *entry = &vox_leaf_cache_entries[(hash + probe) & (VOX_LEAF_CACHE_SLOTS - 1)];
		if (!entry->data) break;
		if (vox_leaf_cache_matches(entry, hash, key, key_bytes, pixel_bytes)) {
			const uint8_t *stored_pixels = vox_leaf_cache_decode(entry->data + entry->stored_key_bytes,
				entry->stored_pixel_bytes, pixel_bytes);
			if (!stored_pixels) break;
			memcpy(pixels, stored_pixels, pixel_bytes);
			++vox_leaf_cache_counters[0];
			return 1;
		}
	}
	++vox_leaf_cache_counters[1];
	return 0;
}

static void vox_leaf_cache_store(uint64_t hash, const uint8_t *key, uint32_t key_bytes,
	const uint8_t *pixels, uint32_t pixel_bytes, bool compress) {
	size_t size = (size_t)key_bytes + pixel_bytes;
	if (!size || size > VOX_LEAF_CACHE_MAX_ENTRY_BYTES) return;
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
	uint8_t *encoded_pixels = vox_leaf_cache_workspace + key_bytes;
	uint32_t stored_key = compress ? vox_leaf_cache_encode(vox_leaf_cache_workspace, key, key_bytes) : key_bytes;
	uint32_t stored_pixels = compress ? vox_leaf_cache_encode(encoded_pixels, pixels, pixel_bytes) : pixel_bytes;
	size_t stored_size = (size_t)stored_key + stored_pixels;
	uint8_t *data = malloc(stored_size);
	if (!data) return;
	memcpy(data, stored_key == key_bytes ? key : vox_leaf_cache_workspace, stored_key);
	memcpy(data + stored_key, stored_pixels == pixel_bytes ? pixels : encoded_pixels, stored_pixels);
	if (slot->data) {
		vox_leaf_cache_bytes -= (size_t)slot->key_bytes + slot->pixel_bytes;
		vox_leaf_cache_stored_bytes -= (size_t)slot->stored_key_bytes + slot->stored_pixel_bytes;
		free(slot->data);
	}
	slot->hash = hash;
	slot->key_bytes = key_bytes;
	slot->pixel_bytes = pixel_bytes;
	slot->stored_key_bytes = stored_key;
	slot->stored_pixel_bytes = stored_pixels;
	slot->data = data;
	vox_leaf_cache_bytes += size;
	vox_leaf_cache_stored_bytes += stored_size;
	++vox_leaf_cache_counters[2];
}

static uint64_t vox_leaf_cache_counter(int index) {
	return index >= 0 && index < 4 ? vox_leaf_cache_counters[index] : 0;
}

static uint64_t vox_leaf_cache_size(void) { return (uint64_t)vox_leaf_cache_bytes; }
static uint64_t vox_leaf_cache_stored_size(void) { return (uint64_t)vox_leaf_cache_stored_bytes; }
