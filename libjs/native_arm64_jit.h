// SPDX-License-Identifier: BSD-2-Clause
#ifndef VOX_LIBJS_NATIVE_ARM64_JIT_H
#define VOX_LIBJS_NATIVE_ARM64_JIT_H

#include <libkern/OSCacheControl.h>
#include <pthread.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>

enum { vox_libjs_arm64_stub_size = 48 };

struct vox_libjs_arm64_image {
    unsigned char *code;
    unsigned char *tables;
    size_t table_bytes;
    uint32_t count;
};

static inline void vox_libjs_arm64_unmap(struct vox_libjs_arm64_image *image)
{
    munmap(image->code, image->count * vox_libjs_arm64_stub_size);
    munmap(image->tables, image->table_bytes);
    free(image);
}

static inline void *vox_libjs_arm64_map(const unsigned char *entries, uint32_t count,
                                        const unsigned char *bytes, size_t table_bytes,
                                        const void *dispatch)
{
#if defined(__arm64e__)
    // The emitted stubs use the arm64 ABI, including its indirect branch.
    return NULL;
#endif
    if (!pthread_jit_write_protect_supported_np())
        return NULL;
    struct vox_libjs_arm64_image *image = malloc(sizeof(*image));
    if (!image)
        return NULL;
    const size_t code_bytes = count * vox_libjs_arm64_stub_size;
    unsigned char *tables = mmap(NULL, table_bytes, PROT_READ | PROT_WRITE,
                                 MAP_PRIVATE | MAP_ANON, -1, 0);
    if (tables == MAP_FAILED) {
        free(image);
        return NULL;
    }
    memcpy(tables, bytes, table_bytes);
    if (mprotect(tables, table_bytes, PROT_READ) != 0) {
        munmap(tables, table_bytes);
        free(image);
        return NULL;
    }
    unsigned char *code = mmap(NULL, code_bytes, PROT_READ | PROT_WRITE | PROT_EXEC,
                               MAP_PRIVATE | MAP_ANON | MAP_JIT, -1, 0);
    if (code == MAP_FAILED) {
        munmap(tables, table_bytes);
        free(image);
        return NULL;
    }

    // Only this thread can write the JIT mapping in this interval. The stub
    // tail-branches to the signed dispatch function, which owns the frame.
    // No instructions or absolute addresses are read from the cache file.
    pthread_jit_write_protect_np(0);
    for (uint32_t index = 0; index < count; ++index) {
        uint32_t entry[3];
        memcpy(entry, entries + index * sizeof(entry), sizeof(entry));
        const uint32_t stub[] = {
            0x52800008u | ((entry[0] & 0xffffu) << 5), // movz w8, low16
            0x72a00008u | ((entry[0] >> 16) << 5), // movk w8, high16, lsl #16
            0x58000089u, // ldr x9,  [pc, #16] (steps)
            0x580000aau, // ldr x10, [pc, #20] (properties)
            0x580000d0u, // ldr x16, [pc, #24] (dispatch)
            0xd61f0200u, // br x16
        };
        unsigned char *destination = code + index * vox_libjs_arm64_stub_size;
        const uintptr_t addresses[] = {
            (uintptr_t)(tables + entry[1]),
            entry[2] == UINT32_MAX ? 0 : (uintptr_t)(tables + entry[2]),
            (uintptr_t)dispatch,
        };
        memcpy(destination, stub, sizeof(stub));
        memcpy(destination + sizeof(stub), addresses, sizeof(addresses));
    }
    pthread_jit_write_protect_np(1);
    sys_icache_invalidate(code, code_bytes);
    *image = (struct vox_libjs_arm64_image){code, tables, table_bytes, count};
    return image;
}

static inline void *vox_libjs_arm64_entry(struct vox_libjs_arm64_image *image, uint32_t index)
{
    if (index >= image->count)
        return NULL;
    return image->code + (size_t)index * vox_libjs_arm64_stub_size;
}

#endif
