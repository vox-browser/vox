/* SPDX-License-Identifier: BSD-2-Clause */
/* See js_heap.h. Linked with V's bundled libgc, built by js_heap_gc.c, in
 * builds with -d vox_js_heap (VOX_BUILD_JS_HEAP=1). */
#define GC_THREADS 1
#define GC_NO_THREAD_REDIRECTS 1
#include <gc/gc.h>
#include <gc/gc_inline.h>
#include <gc/gc_mark.h>
#include <pthread.h>
#include <stdio.h>
#include <sys/mman.h>
#include <unistd.h>
#include <stdlib.h>
#include <string.h>
#ifdef __APPLE__
#include <dlfcn.h>
#include <mach-o/dyld.h>
#include <mach-o/getsect.h>
#include <mach-o/loader.h>
#endif
#include "js_heap.h"

__thread int vox_js_heap_depth;
void *vox_js_heap_collected_scopes[VOX_JS_HEAP_COLLECTED_SCOPES];
int64_t vox_js_heap_scope_reserve[VOX_JS_HEAP_COLLECTED_SCOPES];
int vox_js_heap_scope_limit;
int vox_js_heap_matched_scope;
/* A slot is free again once a collection has freed its retired objects. */
static unsigned vox_js_heap_retired_scopes; /* bit per slot */

enum {
    VOX_JS_HEAP_MIN_TASK_BYTES = 16 * 1024 * 1024,
    VOX_JS_HEAP_BASE_TASK_CAP = 64 * 1024 * 1024,
    VOX_JS_HEAP_MIN_ALLOC_BYTES = 64 * 1024 * 1024,
};

typedef struct {
    int64_t bytes;
    int overridden;
} VoxHeapCollectionTrigger;

static VoxHeapCollectionTrigger vox_js_heap_task_trigger = {VOX_JS_HEAP_MIN_TASK_BYTES, 0};
static VoxHeapCollectionTrigger vox_js_heap_alloc_trigger = {VOX_JS_HEAP_MIN_ALLOC_BYTES, 0};
static int vox_js_heap_retain_allocation_pages;
static int vox_js_heap_scale_large_tasks;
static int vox_js_heap_trace_triggers;

/* js_heap_gc.c */
void vox_js_heap_set_owner(void *base, int owner);
int vox_js_heap_owner(void *base);
void vox_js_heap_clear_owners(unsigned retired, int poison, int skip_unowned);
void vox_js_heap_enable_arena_root_scan(void);
void vox_js_heap_prepare_arena_root_scan(void);
void vox_js_heap_push_arena_range(void *start, void *end, int trim);

/* Mirrors the first fields of the runtime's VMemoryBlock. */
typedef struct {
    char *current;
    char *stop;
    char *start;
    char *zero_until;
    char *floor;
    void *previous;
    void *next;
    void *scope;
} VoxArenaBlockView;

static pthread_mutex_t vox_js_heap_blocks_lock = PTHREAD_MUTEX_INITIALIZER;
static VoxArenaBlockView **vox_js_heap_blocks;
static size_t vox_js_heap_block_slots;
static size_t vox_js_heap_block_count;
static size_t vox_js_heap_block_used; /* live + tombstones */
#define VOX_JS_HEAP_TOMBSTONE ((VoxArenaBlockView *)1)

static int vox_js_heap_state; /* 0 unset, 1 enabled, 2 disabled */
static int vox_js_heap_scan_noscan;
static int vox_js_heap_skip_unowned;
static int vox_js_heap_trim_arena_roots;
static int64_t vox_js_heap_collection_count;
static uint64_t (*vox_js_heap_trace_begin)(void);
static void (*vox_js_heap_trace_finish)(uint64_t);

void vox_js_heap_set_collection_trace(uint64_t (*begin)(void), void (*finish)(uint64_t)) {
    vox_js_heap_trace_begin = finish ? begin : NULL;
    vox_js_heap_trace_finish = finish;
}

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
    vox_js_heap_prepare_arena_root_scan();
    for (size_t index = 0; index < vox_js_heap_block_slots; index++) {
        VoxArenaBlockView *block = vox_js_heap_blocks[index];
        if (!block || block == VOX_JS_HEAP_TOMBSTONE) continue;
        char *start = block->start;
        char *end = block->current;
        /* An empty block (a reset arena, a fresh base block) holds no roots.
         * Scanning past the cursor would fault its trimmed pages back in and
         * treat stale words from before a reset as references. */
        if (!start || end == start) continue;
        if (end < start || end > block->stop) end = block->stop;
        vox_js_heap_push_arena_range(start, end, vox_js_heap_trim_arena_roots);
    }
}

static GC_push_other_roots_proc vox_js_heap_previous_push;

/* Marking is complete and the world stopped: without their marks the objects
 * of retired scopes are swept, and weak references to them cleared.
 * VOX_JS_HEAP_POISON_RETIRED=1 also overwrites them, to find uses after a
 * release. */
static void vox_js_heap_clear_retired(void) {
    static int poison = -1;
    if (poison < 0) {
        const char *setting = getenv("VOX_JS_HEAP_POISON_RETIRED");
        poison = setting && strcmp(setting, "1") == 0;
    }
    vox_js_heap_clear_owners(vox_js_heap_retired_scopes, poison, vox_js_heap_skip_unowned);
}

/* Other threads neither map nor unmap arena blocks while a collection marks
 * them. */
static void vox_js_heap_collection_event(GC_EventType event) {
    if (event == GC_EVENT_START) pthread_mutex_lock(&vox_js_heap_blocks_lock);
    else if (event == GC_EVENT_MARK_END && vox_js_heap_scope_limit) vox_js_heap_clear_retired();
    else if (event == GC_EVENT_END) pthread_mutex_unlock(&vox_js_heap_blocks_lock);
}

static void vox_js_heap_push_roots(void) {
    vox_js_heap_push_arena_roots();
    if (vox_js_heap_previous_push) vox_js_heap_previous_push();
}

static int vox_js_heap_is_main_thread(void) {
    return pthread_main_np() != 0;
}

/* Whether a library's static data is scanned. No system library keeps a
 * collected pointer there, and there are hundreds: AppKit loads more on
 * demand, such as the writing tools of a focused text field, and libgc aborts
 * at 2048 ranges. */
static int GC_CALLBACK vox_js_heap_has_roots(const char *name, void *start, size_t size) {
    (void)start;
    (void)size;
#ifdef __APPLE__
    if (name && (strncmp(name, "/System/", 8) == 0 || strncmp(name, "/usr/lib/", 9) == 0)) return 0;
#else
    (void)name;
#endif
    return 1;
}

#ifdef __APPLE__
/* libgc's own dyld hook formats and looks up 70 section names in every image
 * and finds each image's name with a scan of all loaded images, before
 * vox_js_heap_has_roots() declines the system libraries: about 10 ms of
 * start-up for the hundreds of shared-cache images AppKit brings, and more as
 * it loads others on demand. With dynamic-library registration off, this hook
 * declines shared-cache images from their header flag and registers the
 * other images' static data sections that libgc would register.
 * VOX_RETAIN_LIBGC_IMAGE_ROOTS=1 keeps libgc's registration. */
static const char *const vox_js_heap_image_sections[] = {
    SECT_DATA, "__static_data", SECT_BSS, SECT_COMMON, "__zobj_data", "__zobj_bss"};
static const char *const vox_js_heap_image_bss_prefixes[] = {"__bss", "__pu_bss", "__zo_bss", "__zo_pu_bss"};

int vox_js_heap_image_has_roots(const struct mach_header *header) {
    if (!header) return 0;
    if (header->flags & MH_DYLIB_IN_CACHE) return 0;
    Dl_info info;
    return vox_js_heap_has_roots(dladdr(header, &info) ? info.dli_fname : NULL, NULL, 0);
}

static void vox_js_heap_image_section(const struct mach_header *header, const char *name, int add) {
    unsigned long size = 0;
    char *start = (char *)getsectiondata((const struct mach_header_64 *)header, SEG_DATA, name, &size);
    if (!start || size < sizeof(void *)) return;
    if (add) GC_add_roots(start, start + size);
    else GC_remove_roots(start, start + size);
}

static void vox_js_heap_image_roots(const struct mach_header *header, int add) {
    if (!vox_js_heap_image_has_roots(header)) return;
    for (size_t index = 0; index < sizeof(vox_js_heap_image_sections) / sizeof(*vox_js_heap_image_sections); index++) {
        vox_js_heap_image_section(header, vox_js_heap_image_sections[index], add);
    }
    /* libgc's manufactured aligned BSS sections, up to 2^15 alignment. */
    for (size_t prefix = 0; prefix < sizeof(vox_js_heap_image_bss_prefixes) / sizeof(*vox_js_heap_image_bss_prefixes); prefix++) {
        for (int alignment = 0; alignment <= 15; alignment++) {
            char name[32];
            snprintf(name, sizeof(name), "%s%d", vox_js_heap_image_bss_prefixes[prefix], alignment);
            vox_js_heap_image_section(header, name, add);
        }
    }
}

static void vox_js_heap_image_added(const struct mach_header *header, intptr_t slide) {
    (void)slide;
    vox_js_heap_image_roots(header, 1);
}

static void vox_js_heap_image_removed(const struct mach_header *header, intptr_t slide) {
    (void)slide;
    vox_js_heap_image_roots(header, 0);
}

static int vox_js_heap_selective_image_roots(void) {
    const char *setting = getenv("VOX_RETAIN_LIBGC_IMAGE_ROOTS");
    return !setting || strcmp(setting, "1") != 0;
}
#endif

static void vox_js_heap_override_trigger(VoxHeapCollectionTrigger *trigger, const char *setting) {
    if (setting && *setting) {
        trigger->bytes = strtoll(setting, NULL, 10);
        trigger->overridden = 1;
    }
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
        GC_register_has_static_roots_callback(vox_js_heap_has_roots);
#ifdef __APPLE__
        int selective_image_roots = vox_js_heap_selective_image_roots();
        if (selective_image_roots) {
            GC_set_no_dls(1);
            /* A first collection only seeds the black list, which
             * NO_BLACK_LISTING leaves out, and the heap is still empty. */
            GC_set_dont_precollect(1);
        }
#endif
        /* js_heap_gc.c builds the collector with PARALLEL_MARK and atomic
         * mark bits, and the arena root scan counts with atomics, but this
         * libgc configured a single marker unless GC_MARKERS is set (neither
         * its CPU count nor GC_set_markers_count() changed that), so every
         * collection marked on the main thread alone: about 4% of a YouTube
         * load. GC_MARKERS is read during GC_INIT(), which runs before other
         * threads exist; set it only for that call, so child processes do
         * not inherit it. Up to four markers; a caller's GC_MARKERS wins and
         * VOX_JS_HEAP_PARALLEL_MARK=0 is the same-binary control. */
        const char *parallel = getenv("VOX_JS_HEAP_PARALLEL_MARK");
        int parallel_mark = !parallel || strcmp(parallel, "0") != 0;
        int set_markers = parallel_mark && !getenv("GC_MARKERS");
        if (set_markers) {
            long processors = sysconf(_SC_NPROCESSORS_ONLN);
            char markers[8];
            snprintf(markers, sizeof(markers), "%ld", processors > 4 ? 4L : (processors > 1 ? processors : 1L));
            setenv("GC_MARKERS", markers, 0);
        }
        GC_INIT();
        if (set_markers) unsetenv("GC_MARKERS");
        if (parallel_mark) GC_start_mark_threads();
#ifdef __APPLE__
        /* dyld reports every image already loaded before these return. */
        if (selective_image_roots) {
            _dyld_register_func_for_add_image(vox_js_heap_image_added);
            _dyld_register_func_for_remove_image(vox_js_heap_image_removed);
        }
#endif
        /* Use the growth and idle triggers for manual collections. */
        GC_disable();
        vox_js_heap_previous_push = GC_get_push_other_roots();
        GC_set_push_other_roots(vox_js_heap_push_roots);
        GC_set_on_collection_event(vox_js_heap_collection_event);
        const char *retain_pages = getenv("VOX_JS_HEAP_RETAIN_ALLOCATION_PAGES");
        vox_js_heap_retain_allocation_pages = !retain_pages || strcmp(retain_pages, "0") != 0;
        const char *scan = getenv("VOX_JS_HEAP_SCAN_NOSCAN");
        vox_js_heap_scan_noscan = scan && strcmp(scan, "1") == 0;
        const char *skip_unowned = getenv("VOX_JS_HEAP_SKIP_UNOWNED");
        vox_js_heap_skip_unowned = !skip_unowned || strcmp(skip_unowned, "0") != 0;
        const char *trim_roots = getenv("VOX_JS_HEAP_TRIM_ARENA_ROOTS");
        vox_js_heap_trim_arena_roots = !trim_roots || strcmp(trim_roots, "0") != 0;
        const char *vector_roots = getenv("VOX_JS_HEAP_VECTOR_ARENA_ROOTS");
        if (vox_js_heap_trim_arena_roots && (!vector_roots || strcmp(vector_roots, "0") != 0)) {
            vox_js_heap_enable_arena_root_scan();
        }
        const char *scale_tasks = getenv("VOX_JS_HEAP_SCALE_LARGE_TASKS");
        vox_js_heap_scale_large_tasks = !scale_tasks || strcmp(scale_tasks, "0") != 0;
        const char *trace_triggers = getenv("VOX_JS_HEAP_TRACE_TRIGGERS");
        vox_js_heap_trace_triggers = trace_triggers && strcmp(trace_triggers, "1") == 0;
        vox_js_heap_override_trigger(&vox_js_heap_task_trigger, getenv("VOX_JS_HEAP_TASK_BYTES"));
        const char *alloc = getenv("VOX_JS_HEAP_STRESS_BYTES");
        if (!alloc || !*alloc) alloc = getenv("VOX_JS_HEAP_ALLOC_BYTES");
        vox_js_heap_override_trigger(&vox_js_heap_alloc_trigger, alloc);
        vox_js_heap_state = 1;
    }
    return vox_js_heap_state == 1;
}

int vox_js_heap_enabled(void) { return vox_js_heap_state == 1; }

/* Called by the runtime's start-up on the main thread, before other threads
 * exist, so that each later thread can register itself. */
/* Diagnostic: VOX_ARENA_BLOCKS_AT=MS[,MS or +MS...]:PREFIX writes PREFIX.MS block
 * dumps (vox_js_heap_dump_blocks()) that many milliseconds after start-up,
 * from a thread of its own, with the collected heap's sizes appended, so a
 * load's peak can be attributed like the capture dump. */
static void *vox_js_heap_timed_dumps(void *argument) {
    char *spec = argument;
    char *prefix = strchr(spec, ':');
    if (!prefix) return NULL;
    *prefix++ = 0;
    long elapsed = 0;
    for (char *item = strtok(spec, ",+"); item; item = strtok(NULL, ",+")) {
        long at = strtol(item, NULL, 10);
        if (at > elapsed) usleep((useconds_t)(at - elapsed) * 1000);
        elapsed = at > elapsed ? at : elapsed;
        char path[1024];
        snprintf(path, sizeof(path), "%s.%ld", prefix, at);
        if (!vox_js_heap_dump_blocks(path)) continue;
        FILE *out = fopen(path, "a");
        if (!out) continue;
        fprintf(out, "gcheap %llu %llu %llu\n", (unsigned long long)GC_get_heap_size(),
                (unsigned long long)GC_get_free_bytes(), (unsigned long long)GC_get_unmapped_bytes());
        fclose(out);
    }
    return NULL;
}

void vox_js_heap_start(void) {
    if (vox_js_heap_ready()) GC_allow_register_threads();
    const char *dumps = getenv("VOX_ARENA_BLOCKS_AT");
    if (dumps && *dumps) {
        pthread_t thread;
        if (pthread_create(&thread, NULL, vox_js_heap_timed_dumps, strdup(dumps)) == 0) pthread_detach(thread);
    }
}

static pthread_key_t vox_js_heap_thread_key;
static pthread_once_t vox_js_heap_thread_key_once = PTHREAD_ONCE_INIT;

static void vox_js_heap_thread_exit(void *value) {
    (void)value;
    GC_unregister_my_thread();
}

static void vox_js_heap_create_thread_key(void) {
    pthread_key_create(&vox_js_heap_thread_key, vox_js_heap_thread_exit);
}

/* Called when a thread first allocates from the prealloc runtime. A collection
 * suspends registered threads and scans their stacks: a worker can hold the
 * only reference to an object the main thread allocated while JavaScript
 * ran, such as the argument record of a spawned request. */
void vox_js_heap_register_thread(void) {
    if (vox_js_heap_state != 1 || vox_js_heap_is_main_thread()) return;
    struct GC_stack_base base;
    if (GC_get_stack_base(&base) != GC_SUCCESS) return;
    if (GC_register_my_thread(&base) != GC_SUCCESS) return;
    pthread_once(&vox_js_heap_thread_key_once, vox_js_heap_create_thread_key);
    pthread_setspecific(vox_js_heap_thread_key, (void *)1);
}

int vox_js_heap_enter(void) {
    if (vox_js_heap_state == 2 || !vox_js_heap_is_main_thread() || !vox_js_heap_ready()) return 0;
    vox_js_heap_depth++;
    return 1;
}

/* Bytes routed since the last collection. At the end of a top-level
 * JavaScript task, collect once the task's growth threshold is reached. */
static int64_t vox_js_heap_since_collection;
static int64_t vox_js_heap_collected_total; /* routed before the last collection */

static void vox_js_heap_collect_locked(int release_pages);

void vox_js_heap_leave(int entered) {
    if (!entered || vox_js_heap_depth <= 0) return;
    vox_js_heap_depth--;
    if (vox_js_heap_depth != 0) return;
    if (vox_js_heap_task_trigger.bytes > 0 && vox_js_heap_since_collection >= vox_js_heap_task_trigger.bytes) {
        vox_js_heap_collect_locked(1);
    }
}

/* Small working sets collect at the original thresholds. A larger live set
 * costs more to scan, so give it room for more allocations between scans. */
static void vox_js_heap_adjust_triggers(void) {
    if (vox_js_heap_task_trigger.overridden && vox_js_heap_alloc_trigger.overridden) return;
    int64_t live = vox_js_heap_bytes();
    int64_t task = live >= VOX_JS_HEAP_BASE_TASK_CAP / 2 ? VOX_JS_HEAP_BASE_TASK_CAP : 2 * live;
    if (task < VOX_JS_HEAP_MIN_TASK_BYTES) task = VOX_JS_HEAP_MIN_TASK_BYTES;
    /* Keep the allocation trigger independent of task spacing. For a large
     * live set, allow one live heap of growth between task-end scans, up
     * to the existing automatic allocation limit. */
    int64_t alloc = 2 * task;
    if (alloc < VOX_JS_HEAP_MIN_ALLOC_BYTES) alloc = VOX_JS_HEAP_MIN_ALLOC_BYTES;
    if (!vox_js_heap_alloc_trigger.overridden) vox_js_heap_alloc_trigger.bytes = alloc;
    if (!vox_js_heap_task_trigger.overridden) {
        if (vox_js_heap_scale_large_tasks && live > VOX_JS_HEAP_BASE_TASK_CAP)
            task = live < alloc ? live : alloc;
        vox_js_heap_task_trigger.bytes = task;
    }
    if (vox_js_heap_trace_triggers)
        fprintf(stderr, "VOX_HEAP_TRIGGERS live=%lld task=%lld alloc=%lld\n",
                (long long)live, (long long)vox_js_heap_task_trigger.bytes,
                (long long)vox_js_heap_alloc_trigger.bytes);
}

/* The collection event callback holds the block lock while marking. */
static void vox_js_heap_collect_locked(int release_pages) {
    uint64_t trace = vox_js_heap_trace_begin ? vox_js_heap_trace_begin() : 0;
    vox_js_heap_collected_total += vox_js_heap_since_collection;
    vox_js_heap_since_collection = 0;
    unsigned retired = vox_js_heap_retired_scopes;
    GC_enable();
    if (release_pages || retired) {
        GC_gcollect_and_unmap();
    } else {
        /* The allocation that triggered this collection can reuse swept pages.
         * Leave eager page release to the task, idle and retirement paths. */
        if (trace) fputs("Vox LibJS heap collection retained pages for allocation\n", stderr);
        GC_gcollect();
    }
    vox_js_heap_retired_scopes &= ~retired;
    /* What only a retired document kept alive was still marked. */
    if (retired) GC_gcollect_and_unmap();
    GC_disable();
    vox_js_heap_adjust_triggers();
    vox_js_heap_collection_count++;
    if (trace) vox_js_heap_trace_finish(trace);
}

static inline void *vox_js_heap_allocate(int64_t size, int scan) {
    size_t bytes = size > 0 ? (size_t)size : 1;
    if (scan || vox_js_heap_scan_noscan) {
        void *result = GC_MALLOC(bytes);
        if (!result) abort();
        return result;
    }
    void *result = GC_MALLOC_ATOMIC(bytes);
    if (!result) abort();
    /* Keep the zero-fill behavior of the collected allocator. */
    memset(result, 0, bytes);
    return result;
}

static inline void *vox_js_heap_malloc_tracked(int64_t size, int scan) {
    if (vox_js_heap_alloc_trigger.bytes > 0 && vox_js_heap_since_collection >= vox_js_heap_alloc_trigger.bytes) {
        vox_js_heap_collect_locked(!vox_js_heap_retain_allocation_pages);
    }
    vox_js_heap_since_collection += size;
    return vox_js_heap_allocate(size, scan);
}

void *vox_js_heap_malloc(int64_t size) { return vox_js_heap_malloc_tracked(size, 1); }
void *vox_js_heap_malloc_atomic(int64_t size) { return vox_js_heap_malloc_tracked(size, 0); }

int vox_js_heap_collect_scope(void *scope, int64_t reserve) {
    const char *setting = getenv("VOX_JS_HEAP_DOCUMENT");
    if (!scope || (setting && strcmp(setting, "0") == 0) || vox_js_heap_state != 1 || !vox_js_heap_is_main_thread()) return 0;
    for (int index = 0; index < VOX_JS_HEAP_COLLECTED_SCOPES; index++) {
        if (vox_js_heap_collected_scopes[index] == scope) return 1;
    }
    for (int index = 0; index < VOX_JS_HEAP_COLLECTED_SCOPES; index++) {
        if (vox_js_heap_collected_scopes[index] || (vox_js_heap_retired_scopes & (1u << index))) continue;
        vox_js_heap_collected_scopes[index] = scope;
        vox_js_heap_scope_reserve[index] = reserve > 0 ? reserve : 0;
        if (index >= vox_js_heap_scope_limit) vox_js_heap_scope_limit = index + 1;
        return 1;
    }
    return 0;
}

int vox_js_heap_scope_owns(void *scope, void *pointer) {
    if (vox_js_heap_state != 1 || !scope) return 0;
    for (int index = 0; index < vox_js_heap_scope_limit; index++) {
        if (vox_js_heap_collected_scopes[index] != scope) continue;
        void *base = GC_base(pointer);
        return base && vox_js_heap_owner(base) == index + 1;
    }
    return 0;
}

int vox_js_heap_keeps(void *pointer) {
    if (vox_js_heap_state != 1) return 0;
    void *base = GC_base(pointer);
    if (!base) return 0;
    return vox_js_heap_owner(base) == 0;
}

int vox_js_heap_has_retired(void) { return vox_js_heap_retired_scopes != 0; }

/* Collected arena-scope allocations (a document's layout, style and DOM)
 * never collect where they allocate: arena work runs between JavaScript
 * tasks. They count toward the next trigger, the end of a JavaScript task or
 * a JavaScript allocation, so a load's style and layout churn is collected
 * as it goes (VOX_JS_HEAP_COUNT_DOCUMENT=0 counts only JavaScript). */
static int64_t vox_js_heap_stress_interval = -1;
static int64_t vox_js_heap_stress_since;
static int vox_js_heap_count_document = -1;

static inline void *vox_js_heap_malloc_in_scope(int64_t size, int scan) {
    int scope = vox_js_heap_matched_scope; /* a collection below can match another */
    if (vox_js_heap_count_document < 0) {
        const char *value = getenv("VOX_JS_HEAP_COUNT_DOCUMENT");
        vox_js_heap_count_document = !(value && strcmp(value, "0") == 0);
    }
    if (vox_js_heap_count_document) vox_js_heap_since_collection += size;
    /* VOX_JS_HEAP_STRESS_BYTES also collects inside arena work such as layout. */
    if (vox_js_heap_stress_interval < 0) {
        const char *value = getenv("VOX_JS_HEAP_STRESS_BYTES");
        vox_js_heap_stress_interval = value && *value ? strtoll(value, NULL, 10) : 0;
    }
    if (vox_js_heap_stress_interval > 0) {
        vox_js_heap_stress_since += size;
        if (vox_js_heap_stress_since >= vox_js_heap_stress_interval) {
            vox_js_heap_stress_since = 0;
            vox_js_heap_collect_locked(1);
        }
    }
    void *result = vox_js_heap_allocate(size, scan);
    vox_js_heap_set_owner(result, scope + 1);
    return result;
}

void *vox_js_heap_malloc_untracked(int64_t size) { return vox_js_heap_malloc_in_scope(size, 1); }
void *vox_js_heap_malloc_untracked_atomic(int64_t size) { return vox_js_heap_malloc_in_scope(size, 0); }

int64_t vox_js_heap_collect(void) {
    if (vox_js_heap_state != 1 || !vox_js_heap_is_main_thread() || vox_js_heap_depth != 0) return 0;
    /* Blocks are neither mapped nor unmapped by other threads while marking. */
    vox_js_heap_collect_locked(1);
    return vox_js_heap_bytes();
}

int64_t vox_js_heap_bytes(void) {
    if (vox_js_heap_state != 1) return 0;
    /* Both counters exclude unmapped pages. */
    return (int64_t)(GC_get_heap_size() - GC_get_free_bytes());
}

int64_t vox_js_heap_mapped_bytes(void) {
    if (vox_js_heap_state != 1) return 0;
    return (int64_t)GC_get_heap_size();
}

/* Include collected document scopes as well as task allocations. */
int64_t vox_js_heap_allocated_since_gc(void) {
    if (vox_js_heap_state != 1 || !vox_js_heap_is_main_thread()) return 0;
    return (int64_t)GC_get_bytes_since_gc();
}

int64_t vox_js_heap_allocated_total(void) {
    return vox_js_heap_collected_total + vox_js_heap_since_collection;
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

static void vox_js_heap_dump_labels(FILE *out);

static uint64_t vox_js_heap_resident_bytes(char *start, char *end) {
    long page = sysconf(_SC_PAGESIZE);
    uintptr_t lo = ((uintptr_t)start + (uintptr_t)page - 1) & ~((uintptr_t)page - 1);
    uintptr_t hi = (uintptr_t)end & ~((uintptr_t)page - 1);
    if (hi <= lo) return 0;
    size_t pages = (hi - lo) / (uintptr_t)page;
    char *vector = malloc(pages);
    if (!vector) return 0;
    uint64_t resident = 0;
    if (mincore((void *)lo, hi - lo, vector) == 0) {
        for (size_t index = 0; index < pages; index++) {
            if (vector[index] & MINCORE_INCORE) resident += (uint64_t)page;
        }
    }
    free(vector);
    return resident;
}

void vox_js_heap_dump_census(FILE *out); /* js_heap_gc.c */

static const char *vox_js_heap_scope_label(void *scope);
void vox_js_heap_write_root(FILE *out, const char *start, const char *end, const char *name); /* js_heap_gc.c */
void vox_js_heap_write_objects(FILE *out);                                                     /* js_heap_gc.c */

static void vox_js_heap_dump_objects(const char *path) {
    FILE *out = fopen(path, "w");
    if (!out) return;
    vox_js_heap_write_objects(out);
    pthread_mutex_lock(&vox_js_heap_blocks_lock);
    for (size_t index = 0; index < vox_js_heap_block_slots; index++) {
        VoxArenaBlockView *block = vox_js_heap_blocks[index];
        if (!block || block == VOX_JS_HEAP_TOMBSTONE || !block->start) continue;
        char *end = block->current;
        if (end < block->start || end > block->stop) end = block->stop;
        vox_js_heap_write_root(out, block->start, end, block->scope ? vox_js_heap_scope_label(block->scope) : "base arena");
    }
    pthread_mutex_unlock(&vox_js_heap_blocks_lock);
    fclose(out);
}

/* Diagnostic: "block START STOP CURRENT SCOPE RESIDENT_USED RESIDENT_TAIL" per
 * registered arena block; the tail is the part past the bump pointer. */
int vox_js_heap_dump_blocks(const char *path) {
    FILE *out = fopen(path, "w");
    if (!out) return 0;
    pthread_mutex_lock(&vox_js_heap_blocks_lock);
    for (size_t index = 0; index < vox_js_heap_block_slots; index++) {
        VoxArenaBlockView *block = vox_js_heap_blocks[index];
        if (!block || block == VOX_JS_HEAP_TOMBSTONE) continue;
        char *current = block->current;
        if (current < block->start || current > block->stop) current = block->stop;
        fprintf(out, "block %p %p %p %p %llu %llu\n", (void *)block->start, (void *)block->stop, (void *)block->current,
                block->scope, (unsigned long long)vox_js_heap_resident_bytes(block->start, current),
                (unsigned long long)vox_js_heap_resident_bytes(current, block->stop));
    }
    pthread_mutex_unlock(&vox_js_heap_blocks_lock);
    vox_js_heap_dump_labels(out);
    if (vox_js_heap_state == 1) vox_js_heap_dump_census(out);
    fclose(out);
    const char *objects = getenv("VOX_JS_HEAP_OBJECTS");
    if (objects && *objects && vox_js_heap_state == 1) vox_js_heap_dump_objects(objects);
    return 1;
}

/* Diagnostic scope labels (VOX_CAPTURE_ARENA_BLOCKS_PATH): any thread may label
 * a scope it begins; the runtime forgets a scope when it frees it. */
#define VOX_SCOPE_LABEL_SLOTS 16384
typedef struct {
    void *scope;
    char label[56];
} VoxScopeLabel;
static VoxScopeLabel *vox_scope_labels;
static pthread_mutex_t vox_scope_labels_lock = PTHREAD_MUTEX_INITIALIZER;
static int vox_scope_labels_state; /* 0 unknown, 1 on, 2 off */

static int vox_scope_labels_enabled(void) {
    if (vox_scope_labels_state == 0) {
        const char *path = getenv("VOX_CAPTURE_ARENA_BLOCKS_PATH");
        vox_scope_labels_state = path && *path ? 1 : 2;
    }
    return vox_scope_labels_state == 1;
}

static VoxScopeLabel *vox_scope_label_slot(void *scope, int insert) {
    size_t mask = VOX_SCOPE_LABEL_SLOTS - 1;
    size_t index = vox_js_heap_hash(scope, mask);
    for (size_t probe = 0; probe < VOX_SCOPE_LABEL_SLOTS; probe++) {
        VoxScopeLabel *slot = &vox_scope_labels[(index + probe) & mask];
        if (slot->scope == scope) return slot;
        if (!slot->scope) return insert ? slot : NULL;
    }
    return NULL;
}

void vox_js_heap_label_scope(void *scope, const char *label, int length) {
    if (!scope || !vox_scope_labels_enabled()) return;
    pthread_mutex_lock(&vox_scope_labels_lock);
    if (!vox_scope_labels) vox_scope_labels = calloc(VOX_SCOPE_LABEL_SLOTS, sizeof(VoxScopeLabel));
    VoxScopeLabel *slot = vox_scope_labels ? vox_scope_label_slot(scope, 1) : NULL;
    if (slot) {
        slot->scope = scope;
        int copied = length < (int)sizeof(slot->label) - 1 ? length : (int)sizeof(slot->label) - 1;
        memcpy(slot->label, label, (size_t)copied);
        slot->label[copied] = 0;
    }
    pthread_mutex_unlock(&vox_scope_labels_lock);
}

/* Freed scopes keep their slot with an empty label (no tombstone handling). */
void vox_js_heap_forget_scope(void *scope) {
    if (!scope) return;
    for (int index = 0; index < vox_js_heap_scope_limit; index++) {
        if (vox_js_heap_collected_scopes[index] != scope) continue;
        vox_js_heap_collected_scopes[index] = NULL;
        if (vox_js_heap_scope_reserve[index] == 0) vox_js_heap_retired_scopes |= 1u << index;
        vox_js_heap_scope_reserve[index] = 0;
    }
    if (vox_scope_labels_state != 1) return;
    pthread_mutex_lock(&vox_scope_labels_lock);
    VoxScopeLabel *slot = vox_scope_labels ? vox_scope_label_slot(scope, 0) : NULL;
    if (slot) slot->label[0] = 0;
    pthread_mutex_unlock(&vox_scope_labels_lock);
}

static const char *vox_js_heap_scope_label(void *scope) {
    VoxScopeLabel *slot = vox_scope_labels ? vox_scope_label_slot(scope, 0) : NULL;
    return slot && slot->label[0] ? slot->label : "arena";
}

static void vox_js_heap_dump_labels(FILE *out) {
    pthread_mutex_lock(&vox_scope_labels_lock);
    for (size_t index = 0; vox_scope_labels && index < VOX_SCOPE_LABEL_SLOTS; index++) {
        VoxScopeLabel *slot = &vox_scope_labels[index];
        if (slot->scope && slot->label[0]) fprintf(out, "label %p %s\n", slot->scope, slot->label);
    }
    pthread_mutex_unlock(&vox_scope_labels_lock);
}
