/* SPDX-License-Identifier: BSD-2-Clause */
/* V's bundled libgc (thirdparty/libgc/gc.c), configured for the collected
 * JavaScript heap (js_heap.c). The defines live here so that changing them
 * rebuilds this object. */
#define GC_THREADS 1
#define THREAD_LOCAL_ALLOC 1
#define PARALLEL_MARK 1
#define USE_MMAP 1
#define USE_MUNMAP 1
#define ALL_INTERIOR_POINTERS 1
#define GC_BUILTIN_ATOMIC 1
#define HBLKSIZE 16384
/* Parallel marking otherwise keeps a mark byte per 16-byte granule in each
 * block header, 1/16 of the heap; bits set atomically need 1/128. */
#define USE_MARK_BITS 1
/* Interior pointers keep objects alive, but objects are not padded by a byte
 * for pointers just past their end: with 16-byte granules that padding added
 * a granule to every object whose size is a multiple of 16. A V pointer at an
 * object's end belongs to an empty slice or string and is never followed. */
#define DONT_ADD_BYTE_AT_END 1
#define GC_NO_THREAD_REDIRECTS 1
/* The roots include all arena memory, whose stale words would black-list
 * most freed blocks; with every object scanned, allocation then fails
 * ("Too many retries in GC_allocobj"). */
#define NO_BLACK_LISTING 1
#include "gc.c"

/* Diagnostic, for vox_js_heap_dump_blocks(): "gcclass SIZE BLOCKS OBJECTS MARKED"
 * per small size class and kind of block, and "gclarge OBJECTS MARKED BYTES
 * BLOCK_BYTES" for objects above half a block, by the last collection's marks.
 * The collector maps whole blocks, so what a class's blocks hold beyond its
 * marked objects is memory nothing uses. */
#include <stdio.h>
typedef struct {
    size_t blocks, objects, marked;
} VoxHeapClass;

typedef struct {
    VoxHeapClass classes[MAXOBJGRANULES + 1];
    size_t large_objects, large_marked, large_bytes, large_marked_bytes, large_block_bytes;
} VoxHeapCensus;

static void GC_CALLBACK vox_js_heap_census_block(struct hblk *block, void *data) {
    VoxHeapCensus *census = data;
    hdr *header = HDR(block);
    size_t size = header->hb_sz;
    if (size > MAXOBJBYTES) {
        census->large_objects++;
        census->large_bytes += size;
        census->large_block_bytes += HBLKSIZE * OBJ_SZ_TO_BLOCKS(size);
        if (header->hb_n_marks) {
            census->large_marked++;
            census->large_marked_bytes += size;
        }
        return;
    }
    VoxHeapClass *entry = &census->classes[BYTES_TO_GRANULES(size)];
    entry->blocks++;
    entry->objects += HBLKSIZE / size;
    entry->marked += header->hb_n_marks;
}

void vox_js_heap_dump_census(FILE *out) {
    static VoxHeapCensus census;
    BZERO(&census, sizeof(census));
    LOCK();
    GC_apply_to_all_blocks(vox_js_heap_census_block, &census);
    UNLOCK();
    for (size_t granules = 1; granules <= MAXOBJGRANULES; granules++) {
        VoxHeapClass *entry = &census.classes[granules];
        if (!entry->blocks) continue;
        fprintf(out, "gcclass %zu %zu %zu %zu\n", (size_t)GRANULES_TO_BYTES(granules), entry->blocks, entry->objects, entry->marked);
    }
    fprintf(out, "gclarge %zu %zu %zu %zu %zu\n", census.large_objects, census.large_marked, census.large_bytes,
            census.large_marked_bytes, census.large_block_bytes);
    fprintf(out, "gcmeta markstack %zu header %zu markers %d sects %zu\n", GC_mark_stack_size * sizeof(mse), sizeof(hdr),
            (int)GC_markers_m1 + 1, (size_t)GC_n_heap_sects);
    for (size_t index = 0; index < GC_n_heap_sects; index++) {
        fprintf(out, "gcsect %p %zu\n", (void *)GC_heap_sects[index].hs_start, (size_t)GC_heap_sects[index].hs_bytes);
    }
    fprintf(out, "gctotals %zu %zu %zu %zu\n", GC_get_heap_size(), GC_get_free_bytes(), GC_get_unmapped_bytes(),
            (size_t)GC_our_mem_bytes);
}

/* Diagnostic: VOX_JS_HEAP_OBJECTS=PATH makes vox_js_heap_dump_blocks() also
 * write every marked object and root range with its words, for
 * tools/js_heap_retainers.c. Records are "kind address size" (three 64-bit
 * words) and the bytes: kind 1 an object, 2 an object without pointers, 3 a
 * root, whose 56-byte name comes before the bytes. */
static void vox_js_heap_write_record(FILE *out, uint64_t kind, const char *start, size_t size, const char *name) {
    uint64_t head[3] = {kind, (uint64_t)(uintptr_t)start, (uint64_t)size};
    fwrite(head, sizeof(head), 1, out);
    if (kind == 3) {
        char label[56] = {0};
        strncpy(label, name, sizeof(label) - 1);
        fwrite(label, sizeof(label), 1, out);
    }
    fwrite(start, 1, size, out);
}

static void GC_CALLBACK vox_js_heap_write_block(struct hblk *block, void *data) {
    hdr *header = HDR(block);
    size_t size = header->hb_sz;
    uint64_t kind = header->hb_descr == 0 ? 2 : 1;
    if (size > MAXOBJBYTES) {
        if (header->hb_n_marks) vox_js_heap_write_record(data, kind, (const char *)block, size, NULL);
        return;
    }
    for (size_t index = 0; index < HBLKSIZE / size; index++) {
        if (mark_bit_from_hdr(header, MARK_BIT_NO(index * size, size))) {
            vox_js_heap_write_record(data, kind, (const char *)block + index * size, size, NULL);
        }
    }
}

void vox_js_heap_write_root(FILE *out, const char *start, const char *end, const char *name) {
    if (end > start) vox_js_heap_write_record(out, 3, start, (size_t)(end - start), name);
}

void vox_js_heap_write_objects(FILE *out) {
    LOCK();
    GC_apply_to_all_blocks(vox_js_heap_write_block, out);
    for (size_t index = 0; index < n_root_sets; index++) {
        /* The collector does not scan its own tables. */
        const char *start = GC_static_roots[index].r_start, *end = GC_static_roots[index].r_end;
        const char *own = (const char *)&GC_arrays, *own_end = own + sizeof(GC_arrays);
        vox_js_heap_write_root(out, start, end < own || start > own_end ? end : start > own ? start : own, "data");
        if (end >= own && start <= own_end) vox_js_heap_write_root(out, start > own_end ? start : own_end, end, "data");
    }
    UNLOCK();
    struct GC_stack_base base;
    char here = 0;
    if (GC_get_stack_base(&base) == GC_SUCCESS) {
        vox_js_heap_write_root(out, (const char *)(((uintptr_t)&here) & ~(uintptr_t)7), base.mem_base, "stack");
    }
}

int vox_js_heap_object_kind(void *base) { return HDR(base)->hb_obj_kind; }

typedef struct {
    unsigned kinds;
    int poison;
} VoxHeapClear;

static void GC_CALLBACK vox_js_heap_clear_block(struct hblk *block, void *data) {
    VoxHeapClear *clear = data;
    hdr *header = HDR(block);
    if (!(clear->kinds & (1u << header->hb_obj_kind))) return;
    GC_clear_hdr_marks(header);
    if (!clear->poison) return;
    size_t size = header->hb_sz;
    memset(block, 0xa5, size > MAXOBJBYTES ? size : HBLKSIZE / size * size);
}

/* Within a collection, after marking: forget the marks of these kinds. Their
 * free objects are on the kind's own lists, never on a thread's. */
void vox_js_heap_clear_kinds(unsigned kinds, int poison) {
    VoxHeapClear clear = {kinds, poison};
    for (unsigned kind = 0; kind < GC_n_kinds; kind++) {
        if (!(kinds & (1u << kind))) continue;
        for (size_t granules = 0; granules <= MAXOBJGRANULES; granules++) GC_obj_kinds[kind].ok_freelist[granules] = NULL;
    }
    GC_apply_to_all_blocks(vox_js_heap_clear_block, &clear);
}

/* For tests: the static ranges the collector scans. */
int64_t vox_js_heap_root_ranges(void) { return (int64_t)n_root_sets; }
