// SPDX-License-Identifier: BSD-2-Clause
#ifndef VOX_LIBJS_CODE_CACHE_READ_H
#define VOX_LIBJS_CODE_CACHE_READ_H

#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

// Keep the descriptor until the caller validates the contents. An LRU update
// then applies to the file actually read, even if its path was replaced.
static int vox_open_code_cache(const char *path, void **bytes, size_t *length,
    int *mapped)
{
    // Most cold lookups miss. Keep their inexpensive metadata-only check.
    struct stat info;
    if (stat(path, &info) < 0 || !S_ISREG(info.st_mode)) return -1;

    int fd = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0) return -1;
    // Validate the inode we opened in case the name changed after stat.
    if (fstat(fd, &info) < 0 || !S_ISREG(info.st_mode) || info.st_size <= 0
        || (uintmax_t)info.st_size > INTPTR_MAX) {
        close(fd);
        return -1;
    }

    size_t size = (size_t)info.st_size;
    void *address = mmap(NULL, size, PROT_READ, MAP_PRIVATE, fd, 0);
    *mapped = address != MAP_FAILED;
    if (address == MAP_FAILED) {
        unsigned char *buffer = malloc(size);
        if (!buffer) {
            close(fd);
            return -1;
        }
        size_t offset = 0;
        while (offset < size) {
            ssize_t count = read(fd, buffer + offset, size - offset);
            if (count > 0) offset += (size_t)count;
            else if (count == 0 || errno != EINTR) break;
        }
        if (offset != size) {
            free(buffer);
            close(fd);
            return -1;
        }
        address = buffer;
    }
    *bytes = address;
    *length = size;
    return fd;
}

static void vox_discard_code_cache(void *address, size_t size, int mapped)
{
    if (mapped) munmap(address, size);
    else free(address);
}

#endif
