#ifndef VOX_LOCAL_LINK_FILE_H
#define VOX_LOCAL_LINK_FILE_H
#include <stdint.h>
#if defined(__APPLE__) || defined(__linux__)
#include <sys/stat.h>
#endif

static inline int vox_local_sheet_stamp(const char *path, uint64_t *stamp) {
#if defined(__APPLE__) || defined(__linux__)
    struct stat s;
    if (stat(path, &s) != 0 || !S_ISREG(s.st_mode)) return 0;
    stamp[0] = s.st_dev;
    stamp[1] = s.st_ino;
    stamp[2] = s.st_size;
#if defined(__APPLE__)
    stamp[3] = s.st_mtimespec.tv_sec;
    stamp[4] = s.st_mtimespec.tv_nsec;
    stamp[5] = s.st_ctimespec.tv_sec;
    stamp[6] = s.st_ctimespec.tv_nsec;
#else
    stamp[3] = s.st_mtim.tv_sec;
    stamp[4] = s.st_mtim.tv_nsec;
    stamp[5] = s.st_ctim.tv_sec;
    stamp[6] = s.st_ctim.tv_nsec;
#endif
    return 1;
#else
    return 0;
#endif
}
#endif
