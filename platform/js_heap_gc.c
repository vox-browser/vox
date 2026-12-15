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
#include <string.h>

#if defined(__aarch64__) && defined(__ARM_NEON) && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__ \
    && !defined(NEED_FIXUP_POINTER) && !defined(CHERI_PURECAP)
#  include <arm_neon.h>
#  define VOX_JS_HEAP_VECTOR_ROOTS 1
#endif

static uint64_t vox_js_heap_arena_root_bytes;
static uint64_t vox_js_heap_arena_root_trimmed_bytes;
static uint64_t vox_js_heap_arena_root_vector_bytes;

#ifdef VOX_JS_HEAP_VECTOR_ROOTS
/* Reuse the header cache across a larger bounded scan. An 8 KiB chunk
 * considers at most 1024 pointers and needs at most one continuation. */
enum { vox_root_group_bytes = 64, vox_root_scan_chunk_bytes = 8192, vox_root_small_chunk_bytes = 2048 };
enum {
    vox_root_section_shift = 20,
    vox_root_section_words = 64,
    vox_root_section_bits = 64 * vox_root_section_words,
};
static unsigned vox_js_heap_arena_root_proc;
static int vox_js_heap_filter_arena_sections;
static int vox_js_heap_pair_arena_scan;
static int vox_js_heap_bound_arena_scan;
static int vox_js_heap_vector_sections;
static int vox_js_heap_vector_subsections;
static int vox_js_heap_combined_sections;
static unsigned char vox_js_heap_coarse_sections[64];
static int vox_js_heap_trace_bounds;
/* Exclusive limits shared by the trim and mark passes. The section table
 * and these limits are refreshed together before pushing any arena roots. */
static uintptr_t vox_js_heap_section_low;
static uintptr_t vox_js_heap_section_high;
static size_t vox_js_heap_arena_chunk_bytes = vox_root_scan_chunk_bytes;
static int vox_js_heap_trace_arena_scan;
static uint64_t vox_js_heap_arena_aliases;
static uint64_t vox_js_heap_arena_section_rejections;
static uint64_t vox_js_heap_arena_sections[vox_root_section_words];

static inline unsigned vox_js_heap_root_section(uintptr_t address) {
    return (unsigned)(address >> vox_root_section_shift) & (vox_root_section_bits - 1);
}

static inline int vox_js_heap_root_section_present(ptr_t candidate) {
    unsigned section = vox_js_heap_root_section((uintptr_t)candidate);
    return (vox_js_heap_arena_sections[section / 64] >> (section % 64)) & 1;
}

static inline __attribute__((always_inline)) mse *
vox_js_heap_push_arena_candidate(ptr_t candidate, mse *top, mse *limit, ptr_t source,
                                hdr_cache_entry *hdr_cache, int filter_sections, int check_offset,
                                uint64_t *section_rejections) {
    if (!filter_sections) {
        PUSH_CONTENTS(candidate, top, limit, source);
        return top;
    }
    /* Like HC_GET_HDR, with the section check only on header-cache misses.
     * Header-cache hits still represent the same valid blocks. */
    hdr_cache_entry *entry = HCE(candidate);
    hdr *header;
    if (LIKELY(HCE_VALID_FOR(entry, candidate))) {
        HC_HIT();
        header = entry->hce_hdr;
    } else {
        if (!vox_js_heap_root_section_present(candidate)) {
            (*section_rejections)++;
            return top;
        }
        header = HEADER_CACHE_MISS(candidate, entry, source);
        if (header == NULL) return top;
    }
    return GC_push_contents_hdr(candidate, top, limit, source, header, check_offset);
}

static inline uint8x8_t vox_js_heap_range_lanes(uint8x16x4_t words, uint64x2_t first, uint64x2_t span) {
    uint64x2_t a = vreinterpretq_u64_u8(words.val[0]);
    uint64x2_t b = vreinterpretq_u64_u8(words.val[1]);
    uint64x2_t c = vreinterpretq_u64_u8(words.val[2]);
    uint64x2_t d = vreinterpretq_u64_u8(words.val[3]);
    /* Comparisons fill each lane with identical bits. Keep one byte from
     * each lane in address order. */
    uint8x16x4_t matches = {{
        vreinterpretq_u8_u64(vcltq_u64(vsubq_u64(a, first), span)),
        vreinterpretq_u8_u64(vcltq_u64(vsubq_u64(b, first), span)),
        vreinterpretq_u8_u64(vcltq_u64(vsubq_u64(c, first), span)),
        vreinterpretq_u8_u64(vcltq_u64(vsubq_u64(d, first), span)),
    }};
    const uint8x8_t lane_starts = {0, 8, 16, 24, 32, 40, 48, 56};
    return vqtbl4_u8(matches, lane_starts);
}

static inline uint64_t vox_js_heap_root_group_flags(const unsigned char *group,
                                                    uint64x2_t first, uint64x2_t span) {
    uint8x8_t flags = vox_js_heap_range_lanes(vld1q_u8_x4(group), first, span);
    return vget_lane_u64(vreinterpret_u64_u8(flags), 0);
}

/* The high six bits of byte three select a 64 MiB bucket modulo 4 GiB.
 * Its low two bits select a 16 MiB subdivision within the bucket.
 * Each lookup returns 0xff or zero in the same lane as the bounds check.
 * Aliases still go through the fine section bitmap and Boehm's header check. */
static inline uint64_t vox_js_heap_filtered_group(const unsigned char *group,
                                                 uint64x2_t first, uint64x2_t span,
                                                 uint8x16x4_t table) {
    uint8x16x4_t words = vld1q_u8_x4(group);
    const uint8x8_t bytes = {3, 11, 19, 27, 35, 43, 51, 59};
    uint8x8_t buckets = vqtbl4_u8(words, bytes);
    uint8x8_t occupied = vqtbl4_u8(table, vshr_n_u8(buckets, 2));
    if (vox_js_heap_vector_subsections) {
        uint8x8_t shifts = vand_u8(buckets, vdup_n_u8(3));
        occupied = vtst_u8(occupied, vshl_u8(vdup_n_u8(1), vreinterpret_s8_u8(shifts)));
    }
    uint8x8_t flags = vand_u8(vox_js_heap_range_lanes(words, first, span), occupied);
    return vget_lane_u64(vreinterpret_u64_u8(flags), 0);
}

/* One byte per pointer lets both adjacent groups share the same table
 * lookup and subdivision test. Low and high halves stay in address order. */
static inline uint64x2_t vox_js_heap_filtered_pair(const unsigned char *group,
                                                  uint64x2_t first, uint64x2_t span,
                                                  uint8x16x4_t table) {
    uint8x16x4_t a = vld1q_u8_x4(group);
    uint8x16x4_t b = vld1q_u8_x4(group + vox_root_group_bytes);
    const uint8x8_t bytes = {3, 11, 19, 27, 35, 43, 51, 59};
    uint8x16_t buckets = vcombine_u8(vqtbl4_u8(a, bytes), vqtbl4_u8(b, bytes));
    uint8x16_t occupied = vqtbl4q_u8(table, vshrq_n_u8(buckets, 2));
    if (vox_js_heap_vector_subsections) {
        int8x16_t shifts = vreinterpretq_s8_u8(vandq_u8(buckets, vdupq_n_u8(3)));
        occupied = vtstq_u8(occupied, vshlq_u8(vdupq_n_u8(1), shifts));
    }
    uint8x16_t ranges = vcombine_u8(vox_js_heap_range_lanes(a, first, span),
                                   vox_js_heap_range_lanes(b, first, span));
    return vreinterpretq_u64_u8(vandq_u8(ranges, occupied));
}

static inline __attribute__((always_inline)) mse *
vox_js_heap_mark_arena_group(ptr_t group, uint64_t candidates, mse *top, mse *limit,
                            hdr_cache_entry *hdr_cache, int filter_sections, int check_offset,
                            uint64_t *section_rejections) {
    for (; candidates; candidates &= candidates - 1) {
        ptr_t source = group + __builtin_ctzll(candidates);
        top = vox_js_heap_push_arena_candidate(*(ptr_t *)source, top, limit, source,
                                              hdr_cache, filter_sections, check_offset,
                                              section_rejections);
    }
    return top;
}

static inline __attribute__((always_inline)) GC_ATTR_NO_SANITIZE_ADDR_MEM_THREAD mse *
vox_js_heap_scan_arena_range(word *start, mse *mark_stack_top, mse *mark_stack_limit,
                            word bytes, int coalesce_aliases, int filter_sections, int check_offset) {
    ptr_t cursor = (ptr_t)start;
    ptr_t end = cursor + bytes;
    size_t chunk = vox_js_heap_arena_chunk_bytes;
    if (bytes > chunk) {
        end = cursor + chunk;
        /* Reuse the popped entry for the remainder before marking can push
         * more work. If the stack overflows, Boehm rescans the roots. */
        mark_stack_top = GC_custom_push_proc(
            GC_MAKE_PROC(vox_js_heap_arena_root_proc, bytes - chunk),
            end, mark_stack_top, mark_stack_limit);
    }

    uintptr_t low = (uintptr_t)GC_least_plausible_heap_addr;
    uintptr_t high = (uintptr_t)GC_greatest_plausible_heap_addr;
    if (low < vox_js_heap_section_low) low = vox_js_heap_section_low;
    if (high > vox_js_heap_section_high) high = vox_js_heap_section_high;
    uint64x2_t first = vdupq_n_u64(low + 1);
    uint64x2_t span = vdupq_n_u64(high - low - 1);
    DECLARE_HDR_CACHE;
    INIT_HDR_CACHE;
    uint64_t aliases = 0;
    uint64_t section_rejections = 0;
    /* Scan the same aligned words as a Boehm length descriptor. Arena
     * blocks stay fixed while the world is stopped, including when a
     * parallel marker reads the words selected by the vector scan. */
    if (!coalesce_aliases && vox_js_heap_pair_arena_scan) {
        /* Test both groups for emptiness together, then visit candidates
         * in the original address order with their reference locations. */
        const uint64_t lane_bits = UINT64_C(0x0101010101010101);
        for (; end - cursor >= 2 * vox_root_group_bytes; cursor += 2 * vox_root_group_bytes) {
            ptr_t next = cursor + vox_root_group_bytes;
            uint64_t left, right;
            if (filter_sections && vox_js_heap_vector_sections) {
                uint8x16x4_t table = vld1q_u8_x4(vox_js_heap_coarse_sections);
                if (vox_js_heap_combined_sections) {
                    uint64x2_t flags = vox_js_heap_filtered_pair((const unsigned char *)cursor,
                                                                first, span, table);
                    left = vgetq_lane_u64(flags, 0);
                    right = vgetq_lane_u64(flags, 1);
                } else {
                    left = vox_js_heap_filtered_group((const unsigned char *)cursor, first, span, table);
                    right = vox_js_heap_filtered_group((const unsigned char *)next, first, span, table);
                }
            } else {
                left = vox_js_heap_root_group_flags((const unsigned char *)cursor, first, span);
                right = vox_js_heap_root_group_flags((const unsigned char *)next, first, span);
            }
            if (!(left | right)) continue;
            mark_stack_top = vox_js_heap_mark_arena_group(cursor, left & lane_bits, mark_stack_top,
                mark_stack_limit, hdr_cache, filter_sections, check_offset, &section_rejections);
            mark_stack_top = vox_js_heap_mark_arena_group(next, right & lane_bits, mark_stack_top,
                mark_stack_limit, hdr_cache, filter_sections, check_offset, &section_rejections);
        }
    }
    for (; end - cursor >= vox_root_group_bytes; cursor += vox_root_group_bytes) {
        /* Each low bit directly names the pointer's byte offset. */
        uint64_t candidates = vox_js_heap_root_group_flags((const unsigned char *)cursor, first, span)
                              & UINT64_C(0x0101010101010101);
        ptr_t previous_candidate = NULL;
        if (coalesce_aliases && candidates) {
            /* The first candidate takes the ordinary path, including groups
             * with only one pointer. */
            ptr_t source = cursor + __builtin_ctzll(candidates);
            previous_candidate = *(ptr_t *)source;
            mark_stack_top = vox_js_heap_push_arena_candidate(previous_candidate,
                mark_stack_top, mark_stack_limit, source, hdr_cache, filter_sections, check_offset,
                &section_rejections);
            candidates &= candidates - 1;
        }
        for (; candidates; candidates &= candidates - 1) {
            ptr_t source = cursor + __builtin_ctzll(candidates);
            ptr_t candidate = *(ptr_t *)source;
            if (coalesce_aliases) {
                /* An identical address has the same heap object and mark bit.
                 * No objects move or change allocation state during marking. */
                if (candidate == previous_candidate) {
                    aliases++;
                    continue;
                }
                previous_candidate = candidate;
            }
            mark_stack_top = vox_js_heap_push_arena_candidate(candidate, mark_stack_top,
                mark_stack_limit, source, hdr_cache, filter_sections, check_offset, &section_rejections);
        }
    }
    for (; cursor < end; cursor += sizeof(ptr_t)) {
        ptr_t candidate = *(ptr_t *)cursor;
        if (ADDR_LT((ptr_t)low, candidate) && ADDR_LT(candidate, (ptr_t)high)) {
            mark_stack_top = vox_js_heap_push_arena_candidate(candidate, mark_stack_top,
                mark_stack_limit, cursor, hdr_cache, filter_sections, check_offset, &section_rejections);
        }
    }
    if (coalesce_aliases && vox_js_heap_trace_arena_scan && aliases)
        __atomic_fetch_add(&vox_js_heap_arena_aliases, aliases, __ATOMIC_RELAXED);
    if (filter_sections && vox_js_heap_trace_arena_scan && section_rejections)
        __atomic_fetch_add(&vox_js_heap_arena_section_rejections, section_rejections, __ATOMIC_RELAXED);
    return mark_stack_top;
}

static GC_ATTR_NO_SANITIZE_ADDR_MEM_THREAD mse *GC_CALLBACK
vox_js_heap_mark_arena_range(word *start, mse *top, mse *limit, word bytes) {
    return vox_js_heap_scan_arena_range(start, top, limit, bytes, 0, 0, TRUE);
}

static GC_ATTR_NO_SANITIZE_ADDR_MEM_THREAD mse *GC_CALLBACK
vox_js_heap_mark_arena_range_with_aliases(word *start, mse *top, mse *limit, word bytes) {
    return vox_js_heap_scan_arena_range(start, top, limit, bytes, 1, 0, TRUE);
}

static GC_ATTR_NO_SANITIZE_ADDR_MEM_THREAD mse *GC_CALLBACK
vox_js_heap_mark_arena_range_with_sections(word *start, mse *top, mse *limit, word bytes) {
    return vox_js_heap_scan_arena_range(start, top, limit, bytes, 0, 1, TRUE);
}

static GC_ATTR_NO_SANITIZE_ADDR_MEM_THREAD mse *GC_CALLBACK
vox_js_heap_mark_arena_range_with_interiors(word *start, mse *top, mse *limit, word bytes) {
    /* Boehm fills GC_valid_offsets with true in all-interior mode. Its
     * header lookup still validates candidates, including large objects. */
    if (!GC_all_interior_pointers) {
        return vox_js_heap_mark_arena_range_with_sections(start, top, limit, bytes);
    }
    return vox_js_heap_scan_arena_range(start, top, limit, bytes, 0, 1, FALSE);
}

static GC_ATTR_NO_SANITIZE_ADDR_MEM_THREAD mse *GC_CALLBACK
vox_js_heap_mark_arena_range_with_sections_and_aliases(word *start, mse *top, mse *limit, word bytes) {
    return vox_js_heap_scan_arena_range(start, top, limit, bytes, 1, 1, TRUE);
}
#endif

void vox_js_heap_enable_arena_root_scan(void) {
#ifdef VOX_JS_HEAP_VECTOR_ROOTS
    if (sizeof(ptr_t) == sizeof(uint64_t) && ALIGNMENT == sizeof(ptr_t) && GC_DS_TAGS < ALIGNMENT) {
        const char *setting = getenv("VOX_JS_HEAP_COALESCE_ARENA_ALIASES");
        int coalesce = setting && strcmp(setting, "1") == 0;
        const char *sections = getenv("VOX_JS_HEAP_FILTER_ARENA_SECTIONS");
        vox_js_heap_filter_arena_sections = !sections || strcmp(sections, "0") != 0;
        const char *vector_sections = getenv("VOX_JS_HEAP_VECTOR_SECTION_LANES");
        vox_js_heap_vector_sections = !vector_sections || strcmp(vector_sections, "0") != 0;
        const char *combined = getenv("VOX_JS_HEAP_COMBINED_SECTIONS");
        vox_js_heap_combined_sections = !combined || strcmp(combined, "0") != 0;
        const char *subsections = getenv("VOX_JS_HEAP_VECTOR_SUBSECTIONS");
        vox_js_heap_vector_subsections = !subsections || strcmp(subsections, "0") != 0;
        const char *bounds = getenv("VOX_JS_HEAP_BOUND_ARENA_SCAN");
        vox_js_heap_bound_arena_scan = !bounds || strcmp(bounds, "0") != 0;
        vox_js_heap_trace_bounds = getenv("VOX_JS_HEAP_TRACE_BOUNDS") != NULL;
        const char *paired = getenv("VOX_JS_HEAP_PAIR_ARENA_SCAN");
        vox_js_heap_pair_arena_scan = !paired || strcmp(paired, "0") != 0;
        const char *chunk = getenv("VOX_JS_HEAP_LARGE_ARENA_SCAN_CHUNKS");
        vox_js_heap_arena_chunk_bytes = chunk && strcmp(chunk, "0") == 0
            ? vox_root_small_chunk_bytes : vox_root_scan_chunk_bytes;
        const char *offsets = getenv("VOX_JS_HEAP_CHECK_ARENA_OFFSETS");
        int check_offsets = offsets && strcmp(offsets, "1") == 0;
        vox_js_heap_trace_arena_scan = getenv("VOX_ARENA_BLOCKS_AT") != NULL;
        GC_mark_proc mark_range = vox_js_heap_filter_arena_sections
            ? (coalesce ? vox_js_heap_mark_arena_range_with_sections_and_aliases
                        : vox_js_heap_mark_arena_range_with_sections)
            : (coalesce ? vox_js_heap_mark_arena_range_with_aliases : vox_js_heap_mark_arena_range);
        if (!check_offsets && vox_js_heap_filter_arena_sections && !coalesce) {
            mark_range = vox_js_heap_mark_arena_range_with_interiors;
        }
        vox_js_heap_arena_root_proc = GC_new_proc(mark_range);
    }
#endif
}

/* Called before pushing arena roots, with the collector owning its heap
 * sections. Include every bucket touched by a section so a large object's
 * interior is eligible in every bucket it reaches. Folding addresses into
 * this table can admit extra candidates. Boehm still checks them normally. */
void vox_js_heap_prepare_arena_root_scan(void) {
#ifdef VOX_JS_HEAP_VECTOR_ROOTS
    vox_js_heap_section_low = 0;
    vox_js_heap_section_high = UINTPTR_MAX;
    // Keep every lane for incremental marking or an unrepresentable section.
    memset(vox_js_heap_coarse_sections, 0xff, sizeof(vox_js_heap_coarse_sections));
    if (!vox_js_heap_filter_arena_sections) return;
    // An incremental mark can carry arena entries past heap growth.
    if (GC_incremental) {
        memset(vox_js_heap_arena_sections, 0xff, sizeof(vox_js_heap_arena_sections));
        return;
    }
    memset(vox_js_heap_arena_sections, 0, sizeof(vox_js_heap_arena_sections));
    uintptr_t first = UINTPTR_MAX, last_byte = 0;
    for (size_t index = 0; index < GC_n_heap_sects; index++) {
        uintptr_t start = (uintptr_t)GC_heap_sects[index].hs_start;
        size_t size = GC_heap_sects[index].hs_bytes;
        if (!size) continue;
        uintptr_t end = start + size - 1;
        if (end < start || (end >> vox_root_section_shift) - (start >> vox_root_section_shift) >= vox_root_section_bits - 1) {
            memset(vox_js_heap_arena_sections, 0xff, sizeof(vox_js_heap_arena_sections));
            return;
        }
        if (start < first) first = start;
        if (end > last_byte) last_byte = end;
        uintptr_t last = end >> vox_root_section_shift;
        for (uintptr_t number = start >> vox_root_section_shift; number <= last; number++) {
            unsigned section = (unsigned)number & (vox_root_section_bits - 1);
            vox_js_heap_arena_sections[section / 64] |= UINT64_C(1) << (section % 64);
        }
    }
    if (vox_js_heap_vector_sections) {
        unsigned occupied = 0, subdivisions = 0;
        /* Pack each group of sixteen 1 MiB sections into one bit. The
         * all-ones fallback above still admits every possible interior. */
        for (unsigned i = 0; i < vox_root_section_words; i++) {
            uint64_t sections = vox_js_heap_arena_sections[i];
            unsigned mask = 0;
            for (unsigned part = 0; part < 4; part++) {
                if ((sections >> (16 * part)) & UINT64_C(0xffff)) mask |= 1u << part;
            }
            vox_js_heap_coarse_sections[i] = vox_js_heap_vector_subsections ? mask : (sections ? 0xff : 0);
            occupied += sections != 0;
            subdivisions += __builtin_popcount(mask);
        }
        if (vox_js_heap_trace_bounds)
            fprintf(stderr, "VOX_VECTOR_SECTIONS occupied=%u subdivisions=%u enabled=%d combined=%d\n",
                    occupied, subdivisions, vox_js_heap_vector_subsections, vox_js_heap_combined_sections);
    }
    /* The collector also allows headroom for future heap expansion. During
     * stopped marking, only existing sections can contain live objects.
     * Include the first and last byte, even for unaligned interior roots. */
    if (vox_js_heap_bound_arena_scan && first <= last_byte && first && last_byte < UINTPTR_MAX) {
        vox_js_heap_section_low = first - 1;
        vox_js_heap_section_high = last_byte + 1;
        if (vox_js_heap_trace_bounds) {
            fprintf(stderr, "VOX_HEAP_BOUNDS plausible=%zu sections=%zu\n",
                    (size_t)((uintptr_t)GC_greatest_plausible_heap_addr -
                             (uintptr_t)GC_least_plausible_heap_addr - 1),
                    (size_t)(last_byte - first + 1));
        }
    }
#endif
}

/* Use the collector's alignment and its strict plausible-heap bounds.
 * A range needs at most one initial mark-stack entry. */
void vox_js_heap_push_arena_range(void *start, void *end, int trim) {
    unsigned char *bottom = (unsigned char *)PTR_ALIGN_UP(start, ALIGNMENT);
    unsigned char *top = (unsigned char *)PTR_ALIGN_DOWN(end, ALIGNMENT);
    if ((uintptr_t)top <= (uintptr_t)bottom) return;
    size_t bytes = (size_t)(top - bottom);
    vox_js_heap_arena_root_bytes += bytes;
#ifdef VOX_JS_HEAP_VECTOR_ROOTS
    uintptr_t low = (uintptr_t)GC_least_plausible_heap_addr;
    uintptr_t high = (uintptr_t)GC_greatest_plausible_heap_addr;
    if (low < vox_js_heap_section_low) low = vox_js_heap_section_low;
    if (high > vox_js_heap_section_high) high = vox_js_heap_section_high;
    if (trim && sizeof(ptr_t) == sizeof(uint64_t) && ALIGNMENT == sizeof(ptr_t) && GC_DS_TAGS < ALIGNMENT
        && bytes >= 4 * vox_root_group_bytes && high > low && high - low > 1) {
        uint64x2_t first = vdupq_n_u64(low + 1);
        uint64x2_t span = vdupq_n_u64(high - low - 1);
        while ((size_t)(top - bottom) >= vox_root_group_bytes
               && !vox_js_heap_root_group_flags(bottom, first, span)) {
            bottom += vox_root_group_bytes;
        }
        while ((size_t)(top - bottom) >= vox_root_group_bytes
               && !vox_js_heap_root_group_flags(top - vox_root_group_bytes, first, span)) {
            top -= vox_root_group_bytes;
        }
    }
#else
    (void)trim;
#endif
    size_t remaining = (size_t)(top - bottom);
    vox_js_heap_arena_root_trimmed_bytes += bytes - remaining;
#ifdef VOX_JS_HEAP_VECTOR_ROOTS
    if (trim && vox_js_heap_arena_root_proc && remaining >= 4 * vox_root_group_bytes && remaining <= MAX_ENV
        && high > low && high - low > 1) {
        vox_js_heap_arena_root_vector_bytes += remaining;
        GC_push_proc(GC_MAKE_PROC(vox_js_heap_arena_root_proc, remaining), bottom);
        return;
    }
#endif
    if (remaining) GC_push_all(bottom, top);
}

/* The census reports all ownership passes and the ordinary cleanup subset. */
static size_t vox_js_heap_fast_owner_passes;
static size_t vox_js_heap_owner_passes;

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
    size_t owner_passes = vox_js_heap_owner_passes;
    size_t fast_owner_passes = vox_js_heap_fast_owner_passes;
    uint64_t arena_root_bytes = vox_js_heap_arena_root_bytes;
    uint64_t arena_root_trimmed_bytes = vox_js_heap_arena_root_trimmed_bytes;
    uint64_t arena_root_vector_bytes = vox_js_heap_arena_root_vector_bytes;
#ifdef VOX_JS_HEAP_VECTOR_ROOTS
    uint64_t arena_aliases = __atomic_load_n(&vox_js_heap_arena_aliases, __ATOMIC_RELAXED);
    uint64_t arena_section_rejections = __atomic_load_n(&vox_js_heap_arena_section_rejections, __ATOMIC_RELAXED);
    int arena_elides_offset_checks = vox_js_heap_arena_root_proc && GC_all_interior_pointers
        && GC_mark_procs[vox_js_heap_arena_root_proc] == vox_js_heap_mark_arena_range_with_interiors;
#endif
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
    fprintf(out, "gcowners %zu %zu\n", owner_passes, fast_owner_passes);
    fprintf(out, "gcarena_roots %llu %llu\n",
            (unsigned long long)arena_root_bytes, (unsigned long long)arena_root_trimmed_bytes);
    fprintf(out, "gcarena_vector_roots %llu\n", (unsigned long long)arena_root_vector_bytes);
#ifdef VOX_JS_HEAP_VECTOR_ROOTS
    if (vox_js_heap_trace_arena_scan) {
        fprintf(out, "gcarena_aliases %llu\n", (unsigned long long)arena_aliases);
        fprintf(out, "gcarena_section_rejections %llu\n", (unsigned long long)arena_section_rejections);
        fprintf(out, "gcarena_elides_offset_checks %d\n", arena_elides_offset_checks);
        fprintf(out, "gcarena_chunk_bytes %zu\n", vox_js_heap_arena_chunk_bytes);
    }
#endif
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

/* Which collected scope an object belongs to: a byte per object of the blocks
 * that hold any, 0 for none or the scope's slot + 1. Pages and JavaScript
 * share blocks; with a kind of object per page both leave theirs partly
 * empty, 14 MB on the GitHub page. A byte is cleared when a collection finds
 * its object unmarked, so every unallocated object has none. Written on the
 * main thread and while the world is stopped. */
typedef struct {
    struct hblk *block;
    size_t count;
    unsigned char *owners;
} VoxHeapOwners;
static VoxHeapOwners *vox_heap_owners; /* open addressing, at most half full */
static size_t vox_heap_owner_slots, vox_heap_owner_used;

static VoxHeapOwners *vox_js_heap_owner_entry(struct hblk *block) {
    size_t mask = vox_heap_owner_slots - 1;
    uint64_t value = (uint64_t)(uintptr_t)block / HBLKSIZE * 0x9e3779b97f4a7c15ULL;
    size_t index = (size_t)(value >> 32) & mask;
    while (vox_heap_owners[index].block && vox_heap_owners[index].block != block) index = (index + 1) & mask;
    return &vox_heap_owners[index];
}

static void vox_js_heap_grow_owners(void) {
    VoxHeapOwners *previous = vox_heap_owners;
    size_t slots = vox_heap_owner_slots;
    vox_heap_owner_slots = slots ? slots * 2 : 4096;
    vox_heap_owners = calloc(vox_heap_owner_slots, sizeof(VoxHeapOwners));
    if (!vox_heap_owners) abort();
    for (size_t index = 0; index < slots; index++) {
        if (previous[index].block) *vox_js_heap_owner_entry(previous[index].block) = previous[index];
    }
    free(previous);
}

static size_t vox_js_heap_block_objects(size_t size) { return size > MAXOBJBYTES ? 1 : HBLKSIZE / size; }

void vox_js_heap_set_owner(void *base, int owner) {
    struct hblk *block = HBLKPTR(base);
    size_t size = HDR(block)->hb_sz, count = vox_js_heap_block_objects(size);
    if (vox_heap_owner_used * 2 >= vox_heap_owner_slots) vox_js_heap_grow_owners();
    VoxHeapOwners *entry = vox_js_heap_owner_entry(block);
    if (entry->count != count) { /* the block's first use, or with this size */
        if (!entry->block) vox_heap_owner_used++;
        entry->block = block;
        entry->count = count;
        free(entry->owners);
        entry->owners = calloc(count, 1);
        if (!entry->owners) abort();
    }
    entry->owners[count == 1 ? 0 : (size_t)((char *)base - (char *)block) / size] = (unsigned char)owner;
}

/* `base` is an object's start. */
int vox_js_heap_owner(void *base) {
    struct hblk *block = HBLKPTR(base);
    if (!vox_heap_owner_slots) return 0;
    VoxHeapOwners *entry = vox_js_heap_owner_entry(block);
    size_t size = HDR(block)->hb_sz;
    if (!entry->block || entry->count != vox_js_heap_block_objects(size)) return 0;
    return entry->owners[entry->count == 1 ? 0 : (size_t)((char *)base - (char *)block) / size];
}

static inline void vox_js_heap_clear_dead_owner_range(unsigned char *owners, const hdr *header,
                                                      size_t first, size_t end) {
    size_t size = header->hb_sz;
    for (size_t index = first; index < end; index++) {
        if (owners[index] && !mark_bit_from_hdr(header, MARK_BIT_NO(index * size, size))) {
            owners[index] = 0;
        }
    }
}

static void vox_js_heap_clear_dead_owners(VoxHeapOwners *entry, const hdr *header) {
    if (GC_block_empty(header)) {
        memset(entry->owners, 0, entry->count);
        return;
    }
    size_t index = 0;
    for (; entry->count - index >= sizeof(size_t); index += sizeof(size_t)) {
        size_t owners;
        memcpy(&owners, entry->owners + index, sizeof(owners));
        if (owners) {
            vox_js_heap_clear_dead_owner_range(entry->owners, header, index, index + sizeof(owners));
        }
    }
    vox_js_heap_clear_dead_owner_range(entry->owners, header, index, entry->count);
}

/* Within a collection, after marking: forget the owners of objects about to be
 * swept, and the marks of those whose owner is in `retired` (a bit per slot). */
void vox_js_heap_clear_owners(unsigned retired, int poison, int skip_unowned) {
    int clear_dead_only = !retired && skip_unowned;
    vox_js_heap_owner_passes++;
    vox_js_heap_fast_owner_passes += clear_dead_only;
    for (size_t slot = 0; slot < vox_heap_owner_slots; slot++) {
        VoxHeapOwners *entry = &vox_heap_owners[slot];
        if (!entry->block) continue;
        hdr *header = HDR(entry->block);
        if (IS_FORWARDING_ADDR_OR_NIL(header) || HBLK_IS_FREE(header)
            || vox_js_heap_block_objects(header->hb_sz) != entry->count) {
            memset(entry->owners, 0, entry->count);
            continue;
        }
        if (clear_dead_only) {
            vox_js_heap_clear_dead_owners(entry, header);
            continue;
        }
        size_t size = header->hb_sz, marked = 0;
        int changed = 0;
        for (size_t index = 0; index < entry->count; index++) {
            size_t bit = MARK_BIT_NO(index * size, size);
            int is_marked = mark_bit_from_hdr(header, bit) != 0;
            int owner = entry->owners[index];
            if (owner && is_marked && (retired & (1u << (owner - 1)))) {
                clear_mark_bit_from_hdr(header, bit);
                is_marked = 0;
                changed = 1;
                if (poison) memset((char *)entry->block + index * size, 0xa5, size);
            }
            if (!is_marked) entry->owners[index] = 0;
            marked += (size_t)is_marked;
        }
        /* The mark count is approximate, but zero only for a block to free. */
        if (changed) header->hb_n_marks = marked;
    }
}

/* For tests: the static ranges the collector scans. */
int64_t vox_js_heap_root_ranges(void) { return (int64_t)n_root_sets; }
