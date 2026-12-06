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
#include <unistd.h>

static int vox_publish_mapped_code_cache(const char *path, char *temporary,
    const unsigned char *bytes, size_t size, int64_t *replaced, void **mapping)
{
    int fd = mkstemps(temporary, 4);
    if (fd < 0) return errno;

    int failure = 0;
    void *address = MAP_FAILED;
    if (fcntl(fd, F_SETFD, FD_CLOEXEC) < 0) failure = errno;
    for (size_t offset = 0; !failure && offset < size;) {
        ssize_t written = write(fd, bytes + offset, size - offset);
        if (written > 0) offset += (size_t)written;
        else if (written == 0) failure = EIO;
        else if (errno != EINTR) failure = errno;
    }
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
