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
void *vox_js_heap_malloc_atomic(int64_t size);
void vox_js_heap_add_block(void *block);
void vox_js_heap_remove_block(void *block);
void vox_js_heap_start(void);
void vox_js_heap_register_thread(void);
void vox_js_heap_set_collection_trace(uint64_t (*begin)(void), void (*finish)(uint64_t));

static inline int vox_js_heap_routing(void) { return vox_js_heap_depth; }

/* Arena scopes whose allocations are collected too: the arenas of page
 * documents (VOX_JS_HEAP_DOCUMENT=0 keeps them uncollected). The heap knows
 * which arena an object belongs to. Releasing the arena retires its objects:
 * the next collection frees all of them, whatever still points to them, as
 * releasing an ordinary arena does. Main thread only, like platform arenas. */
#define VOX_JS_HEAP_COLLECTED_SCOPES 8
extern void *vox_js_heap_collected_scopes[VOX_JS_HEAP_COLLECTED_SCOPES];
extern int64_t vox_js_heap_scope_reserve[VOX_JS_HEAP_COLLECTED_SCOPES];
extern int vox_js_heap_scope_limit;  /* slots from here on were never used */
extern int vox_js_heap_matched_scope; /* for the allocation that follows a match */
static inline int vox_js_heap_routes_scope(void *scope) {
    for (int index = 0; index < vox_js_heap_scope_limit; index++) {
        if (vox_js_heap_collected_scopes[index] == scope) {
            vox_js_heap_matched_scope = index;
            return 1;
        }
    }
    return 0;
}
/* A scope can keep an initial, bounded prefix in its ordinary arena. Once
 * an allocation cannot fit the remaining reserve, route the rest to libgc. */
static inline int vox_js_heap_routes_allocation(void *scope, int64_t bytes) {
    if (!vox_js_heap_routes_scope(scope)) return 0;
    int64_t *remaining = &vox_js_heap_scope_reserve[vox_js_heap_matched_scope];
    if (*remaining <= 0) return 1;
    if (bytes <= *remaining) {
        *remaining -= bytes;
        return 0;
    }
    *remaining = 0;
    return 1;
}
/* Returns 1 when the scope's allocations will be collected. */
int vox_js_heap_collect_scope(void *scope, int64_t reserve);
void *vox_js_heap_malloc_untracked(int64_t size);
void *vox_js_heap_malloc_untracked_atomic(int64_t size);
/* Whether the pointer is into an object of a collected scope. */
int vox_js_heap_scope_owns(void *scope, void *pointer);
/* Whether the pointer is into a collected object that lives as long as it is
 * referenced, unlike one of a document's scope. */
int vox_js_heap_keeps(void *pointer);
/* Whether a released scope waits for a collection. */
int vox_js_heap_has_retired(void);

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
int64_t vox_js_heap_allocated_total(void);
int64_t vox_js_heap_allocated_since_gc(void);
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
