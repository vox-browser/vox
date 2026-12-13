// SPDX-License-Identifier: BSD-2-Clause
#ifndef VOX_LIBJS_CODE_CACHE_PUBLISH_H
#define VOX_LIBJS_CODE_CACHE_PUBLISH_H

#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/uio.h>
#include <unistd.h>

typedef struct {
    const unsigned char *data;
    size_t size;
} VoxCodeCachePart;

static int vox_write_code_cache_parts(int fd, const VoxCodeCachePart *parts, size_t count)
{
    // Use the POSIX minimum vector limit and keep
    // the array bounded. Advance the live vector on partial writes.
    struct iovec vectors[16];
    for (size_t first = 0; first < count;) {
        int length = 0;
        for (; first < count && length < 16; ++first) {
            if (!parts[first].size) continue;
            vectors[length++] = (struct iovec){(void *)parts[first].data, parts[first].size};
        }
        struct iovec *next = vectors;
        while (length) {
            ssize_t written = length == 1 ? write(fd, next->iov_base, next->iov_len)
                                          : writev(fd, next, length);
            if (written < 0) {
                if (errno == EINTR) continue;
                return errno;
            }
            if (written == 0) return EIO;
            size_t consumed = (size_t)written;
            while (length && consumed >= next->iov_len) {
                consumed -= next->iov_len;
                next++;
                length--;
            }
            if (length && consumed) {
                next->iov_base = (unsigned char *)next->iov_base + consumed;
                next->iov_len -= consumed;
            }
        }
    }
    return 0;
}

static int vox_publish_mapped_code_cache(const char *path, char *temporary,
    const VoxCodeCachePart *parts, size_t count, size_t size, int64_t *replaced, void **mapping)
{
    int fd = mkstemps(temporary, 4);
    if (fd < 0) return errno;

    int failure = 0;
    void *address = MAP_FAILED;
    if (fcntl(fd, F_SETFD, FD_CLOEXEC) < 0) failure = errno;
    if (!failure) failure = vox_write_code_cache_parts(fd, parts, count);
    if (!failure) address = mmap(NULL, size, PROT_READ, MAP_PRIVATE, fd, 0);
    if (close(fd) < 0 && !failure) failure = errno;

    if (!failure) {
        struct stat previous;
        *replaced = stat(path, &previous) == 0 ? previous.st_size : 0;
        if (rename(temporary, path) < 0) failure = errno;
    }
    if (failure) {
        unlink(temporary);
        if (address != MAP_FAILED) munmap(address, size);
        return failure;
    }
    // A failed mmap does not undo publication. The caller can keep the
    // original bytes without reopening a path another writer may replace.
    *mapping = address == MAP_FAILED ? NULL : address;
    return 0;
}

#endif
