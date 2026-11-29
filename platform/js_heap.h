/* SPDX-License-Identifier: BSD-2-Clause */
/* Collected heap for JavaScript-time allocations in -prealloc builds
 * (`-d vox_js_heap`, platform/js_heap.c). The staged prealloc runtime routes a
 * main-thread base-arena allocation made while LibJS executes to libgc, and
 * reports every arena block so that the collector scans all arena memory as
 * conservative roots. */
#ifndef VOX_JS_HEAP_H
#define VOX_JS_HEAP_H
#include <stdint.h>

extern __thread int vox_js_heap_depth;

void *vox_js_heap_malloc(int64_t size);
void vox_js_heap_add_block(void *block);
void vox_js_heap_remove_block(void *block);
void vox_js_heap_start(void);
void vox_js_heap_register_thread(void);

static inline int vox_js_heap_routing(void) { return vox_js_heap_depth; }

/* Enter/leave LibJS execution on the calling thread. enter() returns 1 when it
 * started routing (main thread, heap enabled); pass that to leave(). */
int vox_js_heap_enter(void);
void vox_js_heap_leave(int entered);
/* Collect at an idle point; returns the bytes the heap holds afterwards. */
int64_t vox_js_heap_collect(void);
int vox_js_heap_enabled(void);
int64_t vox_js_heap_bytes(void);
/* Heap pages still mapped, live or free. */
int64_t vox_js_heap_mapped_bytes(void);
int64_t vox_js_heap_collections(void);
int vox_js_heap_owns(void *pointer);
int vox_js_heap_dump_blocks(const char *path);
void vox_js_heap_label_scope(void *scope, const char *label, int length);
void vox_js_heap_forget_scope(void *scope);
/* Bytes from pointer to the end of its collected object, or -1 outside the heap. */
int64_t vox_js_heap_available(void *pointer);

/* Weak references: cleared when a collected target dies. Targets outside the
 * collected heap (arena memory) are never freed and keep a plain slot. */
void *vox_js_heap_weak_cell_new(void *target);
void *vox_js_heap_weak_cell_read(void *slot);
uint64_t vox_js_heap_weak_cell_epoch(void);
#endif
