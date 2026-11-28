/* SPDX-License-Identifier: BSD-2-Clause */
/* See js_heap.h. Linked with V's bundled libgc (thirdparty/libgc/gc.c) by
 * build-prod-browser.sh when VOX_JS_HEAP is enabled. */
#define GC_NO_THREAD_REDIRECTS 1
#include <gc/gc.h>
#include <gc/gc_mark.h>
#include <pthread.h>
#include <stdlib.h>
#include <string.h>
#include "js_heap.h"

__thread int vox_js_heap_depth;

/* Mirrors the first fields of the runtime's VMemoryBlock. */
typedef struct {
    char *current;
    char *stop;
    char *start;
} VoxArenaBlockView;

static pthread_mutex_t vox_js_heap_blocks_lock = PTHREAD_MUTEX_INITIALIZER;
static VoxArenaBlockView **vox_js_heap_blocks;
static size_t vox_js_heap_block_slots;
static size_t vox_js_heap_block_count;
static size_t vox_js_heap_block_used; /* live + tombstones */
#define VOX_JS_HEAP_TOMBSTONE ((VoxArenaBlockView *)1)

static int vox_js_heap_state; /* 0 unset, 1 enabled, 2 disabled */
static int64_t vox_js_heap_collection_count;

static size_t vox_js_heap_hash(void *block, size_t mask) {
    uint64_t value = (uint64_t)(uintptr_t)block;
    value ^= value >> 33;
    value *= 0xff51afd7ed558ccdULL;
    value ^= value >> 33;
    return (size_t)value & mask;
}

static void vox_js_heap_insert_unlocked(VoxArenaBlockView *block) {
    size_t mask = vox_js_heap_block_slots - 1;
    size_t index = vox_js_heap_hash(block, mask);
    while (vox_js_heap_blocks[index] && vox_js_heap_blocks[index] != VOX_JS_HEAP_TOMBSTONE) {
        if (vox_js_heap_blocks[index] == block) return;
        index = (index + 1) & mask;
    }
    if (!vox_js_heap_blocks[index]) vox_js_heap_block_used++;
    vox_js_heap_blocks[index] = block;
    vox_js_heap_block_count++;
}

static void vox_js_heap_grow_unlocked(void) {
    VoxArenaBlockView **previous = vox_js_heap_blocks;
    size_t previous_slots = vox_js_heap_block_slots;
    size_t slots = previous_slots ? previous_slots * 2 : 1024;
    while (vox_js_heap_block_count * 2 >= slots) slots *= 2;
    vox_js_heap_blocks = calloc(slots, sizeof(*vox_js_heap_blocks));
    if (!vox_js_heap_blocks) abort();
    vox_js_heap_block_slots = slots;
    vox_js_heap_block_count = 0;
    vox_js_heap_block_used = 0;
    for (size_t index = 0; index < previous_slots; index++) {
        VoxArenaBlockView *block = previous[index];
        if (block && block != VOX_JS_HEAP_TOMBSTONE) vox_js_heap_insert_unlocked(block);
    }
    free(previous);
}

void vox_js_heap_add_block(void *block) {
    pthread_mutex_lock(&vox_js_heap_blocks_lock);
    if ((vox_js_heap_block_used + 1) * 2 >= vox_js_heap_block_slots) vox_js_heap_grow_unlocked();
    vox_js_heap_insert_unlocked((VoxArenaBlockView *)block);
    pthread_mutex_unlock(&vox_js_heap_blocks_lock);
}

void vox_js_heap_remove_block(void *block) {
    pthread_mutex_lock(&vox_js_heap_blocks_lock);
    if (vox_js_heap_block_slots) {
        size_t mask = vox_js_heap_block_slots - 1;
        size_t index = vox_js_heap_hash(block, mask);
        while (vox_js_heap_blocks[index]) {
            if (vox_js_heap_blocks[index] == block) {
                vox_js_heap_blocks[index] = VOX_JS_HEAP_TOMBSTONE;
                vox_js_heap_block_count--;
                break;
            }
            index = (index + 1) & mask;
        }
    }
    pthread_mutex_unlock(&vox_js_heap_blocks_lock);
}

/* Called by the collector's mark phase with the block lock held (see
 * vox_js_heap_collection_event()): every allocated byte of every arena block can point
 * into the collected heap. */
static void vox_js_heap_push_arena_roots(void) {
    for (size_t index = 0; index < vox_js_heap_block_slots; index++) {
        VoxArenaBlockView *block = vox_js_heap_blocks[index];
        if (!block || block == VOX_JS_HEAP_TOMBSTONE) continue;
        char *start = block->start;
        char *end = block->current;
        if (!start || end <= start || end > block->stop) end = block->stop;
        if (start && end > start) GC_push_all(start, end);
    }
}

static GC_push_other_roots_proc vox_js_heap_previous_push;

/* Other threads neither map nor unmap arena blocks while a collection marks
 * them. */
static void vox_js_heap_collection_event(GC_EventType event) {
    if (event == GC_EVENT_START) pthread_mutex_lock(&vox_js_heap_blocks_lock);
    else if (event == GC_EVENT_END) pthread_mutex_unlock(&vox_js_heap_blocks_lock);
}

static void vox_js_heap_push_roots(void) {
    vox_js_heap_push_arena_roots();
    if (vox_js_heap_previous_push) vox_js_heap_previous_push();
}

static int vox_js_heap_is_main_thread(void) {
    return pthread_main_np() != 0;
}

/* Initialized on the main thread, the only thread that allocates or collects. */
static int vox_js_heap_ready(void) {
    if (vox_js_heap_state == 0) {
        const char *setting = getenv("VOX_JS_HEAP");
        if ((setting && strcmp(setting, "0") == 0) || !vox_js_heap_is_main_thread()) {
            if (setting && strcmp(setting, "0") == 0) vox_js_heap_state = 2;
            return 0;
        }
        GC_set_pages_executable(0);
        GC_set_all_interior_pointers(1);
        GC_INIT();
        /* Collections run only at idle points (vox_js_heap_collect()). */
        GC_disable();
        vox_js_heap_previous_push = GC_get_push_other_roots();
        GC_set_push_other_roots(vox_js_heap_push_roots);
        GC_set_on_collection_event(vox_js_heap_collection_event);
        vox_js_heap_state = 1;
    }
    return vox_js_heap_state == 1;
}

int vox_js_heap_enabled(void) { return vox_js_heap_state == 1; }

int vox_js_heap_enter(void) {
    if (vox_js_heap_state == 2 || !vox_js_heap_is_main_thread() || !vox_js_heap_ready()) return 0;
    vox_js_heap_depth++;
    return 1;
}

void vox_js_heap_leave(int entered) {
    if (entered && vox_js_heap_depth > 0) vox_js_heap_depth--;
}

/* VOX_JS_HEAP_STRESS_BYTES=N collects after every N routed bytes, inside
 * JavaScript execution, to find references the collector cannot see. */
static int64_t vox_js_heap_stress_interval = -1;
static int64_t vox_js_heap_stress_since;

static void vox_js_heap_collect_locked(void) {
    GC_enable();
    GC_gcollect_and_unmap();
    GC_disable();
    vox_js_heap_collection_count++;
}

void *vox_js_heap_malloc(int64_t size) {
    if (vox_js_heap_stress_interval != 0) {
        if (vox_js_heap_stress_interval < 0) {
            const char *value = getenv("VOX_JS_HEAP_STRESS_BYTES");
            vox_js_heap_stress_interval = value ? strtoll(value, NULL, 10) : 0;
        }
        if (vox_js_heap_stress_interval > 0) {
            vox_js_heap_stress_since += size;
            if (vox_js_heap_stress_since >= vox_js_heap_stress_interval) {
                vox_js_heap_stress_since = 0;
                vox_js_heap_collect_locked();
            }
        }
    }
    void *result = GC_MALLOC(size > 0 ? (size_t)size : 1);
    if (!result) abort();
    return result;
}

int64_t vox_js_heap_collect(void) {
    if (vox_js_heap_state != 1 || !vox_js_heap_is_main_thread() || vox_js_heap_depth != 0) return 0;
    /* Blocks are neither mapped nor unmapped by other threads while marking. */
    vox_js_heap_collect_locked();
    return vox_js_heap_bytes();
}

int64_t vox_js_heap_bytes(void) {
    if (vox_js_heap_state != 1) return 0;
    /* The free count includes unmapped pages. */
    return (int64_t)(GC_get_heap_size() - GC_get_free_bytes());
}

int64_t vox_js_heap_mapped_bytes(void) {
    if (vox_js_heap_state != 1) return 0;
    return (int64_t)(GC_get_heap_size() - GC_get_unmapped_bytes());
}

int64_t vox_js_heap_collections(void) { return vox_js_heap_collection_count; }

int64_t vox_js_heap_available(void *pointer) {
    if (vox_js_heap_state != 1) return -1;
    void *base = GC_base(pointer);
    if (!base) return -1;
    return (int64_t)GC_size(base) - (int64_t)((char *)pointer - (char *)base);
}

int vox_js_heap_owns(void *pointer) {
    return vox_js_heap_state == 1 && GC_base(pointer) != NULL;
}

/* A collected target gets an atomic slot that libgc clears before reclaiming
 * the target. Any other target keeps a plain slot: it is never freed. */
void *vox_js_heap_weak_cell_new(void *target) {
    if (vox_js_heap_state == 1 && vox_js_heap_is_main_thread()) {
        void *base = GC_base(target);
        if (base) {
            void **slot = GC_MALLOC_ATOMIC(sizeof(void *));
            if (!slot) return NULL;
            *slot = target;
            int result = GC_GENERAL_REGISTER_DISAPPEARING_LINK(slot, base);
            if (result != GC_SUCCESS && result != GC_DUPLICATE) return NULL;
            return slot;
        }
    }
    /* Hidden from the conservative scan like the non-collecting encoding. */
    uintptr_t *slot = malloc(sizeof(uintptr_t));
    if (!slot) return NULL;
    *slot = ~(uintptr_t)target;
    return slot;
}

static void *vox_js_heap_weak_cell_read_locked(void *slot) {
    return *(void **)slot;
}

void *vox_js_heap_weak_cell_read(void *slot) {
    if (!slot) return NULL;
    if (vox_js_heap_state == 1 && GC_base(slot)) {
        return GC_call_with_alloc_lock(vox_js_heap_weak_cell_read_locked, slot);
    }
    return (void *)~*(uintptr_t *)slot;
}

uint64_t vox_js_heap_weak_cell_epoch(void) {
    return vox_js_heap_state == 1 ? (uint64_t)GC_get_gc_no() : 0;
}
