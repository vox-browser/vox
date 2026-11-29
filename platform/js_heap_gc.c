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
#define GC_NO_THREAD_REDIRECTS 1
/* The roots include all arena memory, whose stale words would black-list
 * most freed blocks; with every object scanned, allocation then fails
 * ("Too many retries in GC_allocobj"). */
#define NO_BLACK_LISTING 1
#include "gc.c"
