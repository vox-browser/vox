#ifndef VOX_FIXED_FILE_MAPPING_H
#define VOX_FIXED_FILE_MAPPING_H

#include <stdint.h>

#ifdef _WIN32
static inline void *vox_map_file_at(const char *path, uint64_t address, uint64_t *size, int writable) {
    (void)writable; (void)path; (void)address; (void)size;
    return 0;
}
static inline void vox_unmap_file(void *start, uint64_t size) { (void)start; (void)size; }
#else
#include <fcntl.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

/* A private mapping of a whole file at exactly `address`, or NULL. The address
 * is only a hint to the system, so an existing mapping is never replaced. */
static inline void *vox_map_file_at(const char *path, uint64_t address, uint64_t *size, int writable) {
    int file = open(path, O_RDONLY | O_CLOEXEC);
    if (file < 0) return 0;
    struct stat info;
    void *start = 0;
    if (fstat(file, &info) == 0 && S_ISREG(info.st_mode) && info.st_size > 0) {
        *size = (uint64_t)info.st_size;
        start = mmap((void *)(uintptr_t)address, (size_t)info.st_size, PROT_READ | (writable ? PROT_WRITE : 0), MAP_PRIVATE, file, 0);
        if (start == MAP_FAILED) {
            start = 0;
        } else if ((uint64_t)(uintptr_t)start != address) {
            munmap(start, (size_t)info.st_size);
            start = 0;
        }
    }
    close(file);
    return start;
}

static inline void vox_unmap_file(void *start, uint64_t size) { munmap(start, (size_t)size); }
#endif

#endif
