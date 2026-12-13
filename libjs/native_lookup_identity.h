#ifndef VOX_LIBJS_NATIVE_LOOKUP_IDENTITY_H
#define VOX_LIBJS_NATIVE_LOOKUP_IDENTITY_H
#include <stdint.h>

#if !defined(_WIN32)
#include <dirent.h>
#include <errno.h>
#include <limits.h>
#include <string.h>
#include <strings.h>
#include <sys/stat.h>

// Device, inode, size and nanosecond modification/status-change times of a
// file. Returns 0 on success. Used to recognize an already verified library.
static inline int vox_libjs_native_file_identity(const char *path, uint64_t out[7]) {
	struct stat info;
	if (stat(path, &info) != 0) return -1;
	out[0] = (uint64_t)info.st_dev;
	out[1] = (uint64_t)info.st_ino;
	out[2] = (uint64_t)info.st_size;
#if defined(__APPLE__)
	out[3] = (uint64_t)info.st_mtimespec.tv_sec;
	out[4] = (uint64_t)info.st_mtimespec.tv_nsec;
	out[5] = (uint64_t)info.st_ctimespec.tv_sec;
	out[6] = (uint64_t)info.st_ctimespec.tv_nsec;
#else
	out[3] = (uint64_t)info.st_mtim.tv_sec;
	out[4] = (uint64_t)info.st_mtim.tv_nsec;
	out[5] = (uint64_t)info.st_ctim.tv_sec;
	out[6] = (uint64_t)info.st_ctim.tv_nsec;
#endif
	return 0;
}

// The caller owns an absolute cache directory and a separator-free key.
// Return -1 if the ordinary path helper has to handle a long path.
static inline int vox_libjs_native_record_exists(const char *directory, size_t directory_length,
		const char *key, size_t key_length) {
	char path[PATH_MAX];
	const char suffix[] = ".json";
	if (directory_length == 0 || directory_length >= sizeof(path) - sizeof(suffix)
			|| key_length >= sizeof(path) - sizeof(suffix) - directory_length) return -1;
	memcpy(path, directory, directory_length);
	if (path[directory_length - 1] != '/') path[directory_length++] = '/';
	memcpy(path + directory_length, key, key_length);
	memcpy(path + directory_length + key_length, suffix, sizeof(suffix));
	struct stat info;
	return stat(path, &info) == 0 && !S_ISDIR(info.st_mode);
}

// Check names only. A directory or symlink with a record name still
// requires the normal per-key stat to decide whether a record exists.
static inline int vox_libjs_native_directory_has_records(const char *path) {
	DIR *directory = opendir(path);
	if (directory == NULL) return -1;
	int result;
	for (;;) {
		errno = 0;
		const struct dirent *entry = readdir(directory);
		if (entry == NULL) {
			result = errno == 0 ? 0 : -1;
			break;
		}
		const char *name = entry->d_name;
		// A case-insensitive volume also resolves this name through ".json".
		if (strlen(name) == 69 && strcasecmp(name + 64, ".json") == 0) {
			result = 1;
			break;
		}
	}
	closedir(directory);
	return result;
}
#endif

// The main executable's identity. V's os.executable() reports dyld image 0,
// which is an inserted library when DYLD_INSERT_LIBRARIES is set (profiling).
#if defined(__APPLE__)
#include <mach-o/dyld.h>
#include <stdlib.h>
static inline int vox_libjs_native_executable_identity(uint64_t out[7]) {
	char path[PATH_MAX];
	uint32_t size = sizeof(path);
	if (_NSGetExecutablePath(path, &size) != 0) return -1;
	char resolved[PATH_MAX];
	if (realpath(path, resolved) == NULL) return -1;
	return vox_libjs_native_file_identity(resolved, out);
}
#elif defined(__linux__)
static inline int vox_libjs_native_executable_identity(uint64_t out[7]) {
	return vox_libjs_native_file_identity("/proc/self/exe", out);
}
#else
static inline int vox_libjs_native_executable_identity(uint64_t out[7]) {
	(void)out;
	return -1;
}
#endif
#endif
