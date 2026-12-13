// Allocation-site sampler for -prealloc builds. A V runtime with the
// allocator hook calls v_prealloc_base_alloc_hook() for every allocation from
// a thread's base arena (memory that is never reset) when the program is built
// with `-d prealloc_alloc_hook`. `VOX_PREALLOC_SAMPLER=1 LADYBIRD_V_GC=prealloc
// sh build-prod-browser.sh` compiles this file and links it into the browser.
//
// Environment:
//   VOX_PREALLOC_SAMPLE_OUT       report path, written at exit or on SIGTERM
//                                 (required)
//   VOX_PREALLOC_SAMPLE_INTERVAL  bytes between samples (default 16384)
//   VOX_PREALLOC_SAMPLE_TRIGGER   only sample while this file exists
//   VOX_PREALLOC_SAMPLE_RETAINED  with the collected JavaScript heap
//                                 (`-d vox_js_heap`), the base report's third
//                                 column is the sampled bytes since collected,
//                                 for gc_allocation_report.py --mode retained
//   VOX_PREALLOC_SAMPLE_SCOPED_OUT  also sample scoped allocations into this
//                                 report; its third column is the allocation's
//                                 scope address (decimal), so the samples of one
//                                 long-lived scope, such as the document arena
//                                 the capture audit names, can be selected.
//                                 With VOX_PREALLOC_SAMPLE_RETAINED it samples
//                                 only the collected document arena and the
//                                 third column is the sampled bytes since
//                                 collected, like the base report
//   VOX_PREALLOC_SAMPLE_UNCOLLECTED_OUT  with VOX_PREALLOC_SAMPLE_RETAINED,
//                                 base allocations outside the collected
//                                 heap (other threads, the main thread
//                                 outside JavaScript) go to this report
//                                 instead; prealloc never frees them
//
// The report uses the tools/gc_allocation_sampler.c format (`bytes samples 0
// frame...` after `# image BASE PATH` lines); summarize it with
// tools/gc_allocation_report.py.
#include <execinfo.h>
#include <fcntl.h>
#include <mach-o/dyld.h>
#include <pthread.h>
#include <stdarg.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <signal.h>
#include <sys/stat.h>
#include <unistd.h>

#define VOX_SAMPLE_DEPTH 28
#define VOX_SAMPLE_SLOTS 65536

typedef struct {
    uint64_t hash, bytes, count;
    uintptr_t scope;
    int depth;
    void *frames[VOX_SAMPLE_DEPTH];
} VoxSampleSite;

// libgc symbols, present only in builds with the collected JavaScript heap.
extern void *GC_base(void *) __attribute__((weak));
extern int GC_general_register_disappearing_link(void **, const void *) __attribute__((weak));

// One per sample in the collected heap; libgc clears `object` when the
// sampled object is reclaimed. Chunks keep the link addresses stable.
typedef struct {
    void *object;
    uint64_t bytes;
    uint32_t site;
    uint32_t scoped;
} VoxRetainedSample;
#define VOX_RETAINED_CHUNK 4096
static VoxRetainedSample **vox_retained_chunks;
static size_t vox_retained_count, vox_retained_capacity;
static int vox_sample_retained;

static VoxSampleSite *vox_sample_sites;
static VoxSampleSite *vox_scoped_sites;
static VoxSampleSite *vox_uncollected_sites;
static _Atomic uint64_t vox_sample_since;
static _Atomic uint64_t vox_scoped_since;
static _Atomic uint64_t vox_uncollected_since;
static pthread_mutex_t vox_sample_lock = PTHREAD_MUTEX_INITIALIZER;
static uint64_t vox_sample_interval = 16384;
static const char *vox_sample_trigger;
static int vox_sample_state; // 0 uninitialized, 1 ready, 2 disabled
static __thread int vox_sample_busy;

// Writes with open/write and a stack buffer so that the SIGTERM handler can use
// it: a terminated browser never reaches atexit.
static void vox_sample_print(int fd, const char *format, ...) __attribute__((format(printf, 2, 3)));
static void vox_sample_print(int fd, const char *format, ...) {
    char line[1024];
    va_list arguments;
    va_start(arguments, format);
    int length = vsnprintf(line, sizeof(line), format, arguments);
    va_end(arguments);
    if (length > 0) write(fd, line, length < (int)sizeof(line) ? (size_t)length : sizeof(line) - 1);
}

static void vox_sample_write_sites(const char *path, VoxSampleSite *sites) {
    if (!path || !sites) return;
    uint64_t *freed = NULL;
    if (vox_sample_retained && sites != vox_uncollected_sites) {
        int scoped = sites == vox_scoped_sites;
        freed = calloc(VOX_SAMPLE_SLOTS, sizeof(uint64_t));
        for (size_t index = 0; freed && index < vox_retained_count; index++) {
            VoxRetainedSample *sample = &vox_retained_chunks[index / VOX_RETAINED_CHUNK][index % VOX_RETAINED_CHUNK];
            if (!sample->object && sample->scoped == scoped) freed[sample->site] += sample->bytes;
        }
    }
    int fd = open(path, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (fd < 0) return;
    for (uint32_t i = 0; i < _dyld_image_count(); i++)
        vox_sample_print(fd, "# image %p %s\n", (void *)_dyld_get_image_header(i), _dyld_get_image_name(i));
    for (int i = 0; i < VOX_SAMPLE_SLOTS; i++) {
        VoxSampleSite *site = &sites[i];
        if (!site->count) continue;
        vox_sample_print(fd, "%llu %llu %llu", (unsigned long long)site->bytes, (unsigned long long)site->count,
                         (unsigned long long)(freed ? freed[i] : site->scope));
        for (int frame = 0; frame < site->depth; frame++) vox_sample_print(fd, " %p", site->frames[frame]);
        vox_sample_print(fd, "\n");
    }
    close(fd);
    free(freed);
}

// Called with vox_sample_lock held, on the main thread (the only thread that
// allocates from the collected heap).
static void vox_sample_track_retained(void *pointer, uint64_t bytes, uint32_t site, uint32_t scoped) {
    if (!vox_sample_retained || !GC_base || !GC_general_register_disappearing_link) return;
    void *base = GC_base(pointer);
    if (!base) return;
    if (vox_retained_count == vox_retained_capacity) {
        size_t chunks = vox_retained_capacity / VOX_RETAINED_CHUNK;
        VoxRetainedSample **grown = realloc(vox_retained_chunks, sizeof(*grown) * (chunks + 1));
        if (!grown) return;
        vox_retained_chunks = grown;
        grown[chunks] = calloc(VOX_RETAINED_CHUNK, sizeof(VoxRetainedSample));
        if (!grown[chunks]) return;
        vox_retained_capacity += VOX_RETAINED_CHUNK;
    }
    VoxRetainedSample *sample = &vox_retained_chunks[vox_retained_count / VOX_RETAINED_CHUNK][vox_retained_count % VOX_RETAINED_CHUNK];
    // The chunk is not scanned, so the link does not keep the object alive.
    sample->object = base;
    sample->bytes = bytes;
    sample->site = site;
    sample->scoped = scoped;
    if (GC_general_register_disappearing_link(&sample->object, base) != 0) {
        sample->object = NULL;
        return;
    }
    vox_retained_count++;
}

static void vox_sample_write_report(void) {
    vox_sample_write_sites(getenv("VOX_PREALLOC_SAMPLE_OUT"), vox_sample_sites);
    vox_sample_write_sites(getenv("VOX_PREALLOC_SAMPLE_SCOPED_OUT"), vox_scoped_sites);
    vox_sample_write_sites(getenv("VOX_PREALLOC_SAMPLE_UNCOLLECTED_OUT"), vox_uncollected_sites);
}

static void vox_sample_terminated(int signal_number) {
    (void)signal_number;
    vox_sample_write_report();
    _exit(143);
}

static int vox_sample_ready(void) {
    if (vox_sample_state == 0) {
        pthread_mutex_lock(&vox_sample_lock);
        if (vox_sample_state == 0) {
            const char *value = getenv("VOX_PREALLOC_SAMPLE_INTERVAL");
            if (value && strtoull(value, 0, 10)) vox_sample_interval = strtoull(value, 0, 10);
            vox_sample_trigger = getenv("VOX_PREALLOC_SAMPLE_TRIGGER");
            if (getenv("VOX_PREALLOC_SAMPLE_OUT")) {
                vox_sample_sites = calloc(VOX_SAMPLE_SLOTS, sizeof(VoxSampleSite));
            }
            vox_sample_retained = getenv("VOX_PREALLOC_SAMPLE_RETAINED") != NULL;
            if (vox_sample_sites && vox_sample_retained && getenv("VOX_PREALLOC_SAMPLE_UNCOLLECTED_OUT")) {
                vox_uncollected_sites = calloc(VOX_SAMPLE_SLOTS, sizeof(VoxSampleSite));
            }
            if (vox_sample_sites && getenv("VOX_PREALLOC_SAMPLE_SCOPED_OUT")) {
                vox_scoped_sites = calloc(VOX_SAMPLE_SLOTS, sizeof(VoxSampleSite));
            }
            if (vox_sample_sites) {
                atexit(vox_sample_write_report);
                signal(SIGTERM, vox_sample_terminated);
            }
            vox_sample_state = vox_sample_sites ? 1 : 2;
        }
        pthread_mutex_unlock(&vox_sample_lock);
    }
    return vox_sample_state == 1;
}

void v_prealloc_base_alloc_hook(void *pointer, int64_t size, void *scope) {
    if (vox_sample_busy || size == 0 || !vox_sample_ready()) return;
    // Scoped allocations arrive with a negative size.
    VoxSampleSite *sites = vox_sample_sites;
    _Atomic uint64_t *since = &vox_sample_since;
    uintptr_t owner = 0;
    if (size < 0) {
        if (!vox_scoped_sites) return;
        sites = vox_scoped_sites;
        since = &vox_scoped_since;
        owner = (uintptr_t)scope;
        size = -size;
        // Retained mode follows only the collected document arena: reset
        // arenas free their samples without telling the sampler.
        if (vox_sample_retained && (!GC_base || !GC_base(pointer))) return;
    } else if (vox_uncollected_sites && (!GC_base || !GC_base(pointer))) {
        sites = vox_uncollected_sites;
        since = &vox_uncollected_since;
    }
    uint64_t previous = atomic_fetch_add(since, (uint64_t)size);
    uint64_t crossings = (previous + (uint64_t)size) / vox_sample_interval - previous / vox_sample_interval;
    if (!crossings) return;
    if (vox_sample_trigger) {
        struct stat info;
        if (stat(vox_sample_trigger, &info) != 0) return;
    }
    vox_sample_busy = 1;
    // frames[0] is this hook. The allocator's fast path is inlined into its
    // callers, so frames[1] can already be the allocating function.
    void *frames[VOX_SAMPLE_DEPTH + 1];
    int depth = backtrace(frames, VOX_SAMPLE_DEPTH + 1) - 1;
    if (depth > 0) {
        uint64_t hash = (1469598103934665603ULL ^ (uint64_t)owner) * 1099511628211ULL;
        for (int i = 0; i < depth; i++) hash = (hash ^ (uint64_t)frames[i + 1]) * 1099511628211ULL;
        pthread_mutex_lock(&vox_sample_lock);
        for (uint64_t probe = 0; probe < VOX_SAMPLE_SLOTS; probe++) {
            VoxSampleSite *site = &sites[(hash + probe) % VOX_SAMPLE_SLOTS];
            if (!site->count) {
                site->hash = hash;
                site->scope = owner;
                site->depth = depth;
                memcpy(site->frames, frames + 1, sizeof(void *) * (size_t)depth);
            }
            if (site->hash == hash) {
                site->bytes += vox_sample_interval * crossings;
                site->count++;
                vox_sample_track_retained(pointer, vox_sample_interval * crossings,
                                          (uint32_t)((hash + probe) % VOX_SAMPLE_SLOTS), owner != 0);
                break;
            }
        }
        pthread_mutex_unlock(&vox_sample_lock);
    }
    vox_sample_busy = 0;
}
