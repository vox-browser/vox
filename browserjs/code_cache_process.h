// SPDX-License-Identifier: BSD-2-Clause
#ifndef VOX_BROWSERJS_CODE_CACHE_PROCESS_H
#define VOX_BROWSERJS_CODE_CACHE_PROCESS_H

#include <errno.h>
#include <fcntl.h>
#include <spawn.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>

enum { VOX_CODE_CACHE_LOCK_FD = 3 };

// The producer keeps its flock until posix_spawn has duplicated the same
// open file description into the child. Closing the producer's copy then
// leaves the child holding the lock, even before its first instruction.
static int vox_code_cache_spawn(const char *executable, const char *role,
                                const char *directory, const char *lock_argument,
                                int lock_fd)
{
    int source = fcntl(lock_fd, F_DUPFD_CLOEXEC, VOX_CODE_CACHE_LOCK_FD + 1);
    if (source < 0) return -1;
    posix_spawn_file_actions_t actions;
    int result = posix_spawn_file_actions_init(&actions);
    if (result) { close(source); return -1; }
    result = posix_spawn_file_actions_adddup2(&actions, source, VOX_CODE_CACHE_LOCK_FD);
    for (int fd = STDIN_FILENO; !result && fd <= STDERR_FILENO; ++fd) {
        if (fd != lock_fd && fcntl(fd, F_GETFD) >= 0)
            result = posix_spawn_file_actions_adddup2(&actions, fd, fd);
        else
            result = posix_spawn_file_actions_addopen(&actions, fd, "/dev/null",
                                                       fd == STDIN_FILENO ? O_RDONLY : O_WRONLY, 0);
    }
    posix_spawnattr_t attributes;
    int have_attributes = 0;
#ifdef __APPLE__
    if (!result) {
        result = posix_spawnattr_init(&attributes);
        have_attributes = !result;
    }
    if (!result) result = posix_spawnattr_setflags(&attributes, POSIX_SPAWN_CLOEXEC_DEFAULT);
#else
    if (!result) result = posix_spawn_file_actions_addclosefrom_np(&actions, VOX_CODE_CACHE_LOCK_FD + 1);
#endif
    pid_t pid = -1;
    extern char **environ;
    char *const args[] = {(char *)executable, (char *)role, (char *)directory, (char *)lock_argument, NULL};
    if (!result) result = posix_spawn(&pid, executable, &actions, have_attributes ? &attributes : NULL,
                                      args, environ);
    if (have_attributes) posix_spawnattr_destroy(&attributes);
    posix_spawn_file_actions_destroy(&actions);
    close(source);
    return result ? -1 : pid;
}

static int vox_code_cache_verify_inherited_lock(const char *path)
{
    const int fd = VOX_CODE_CACHE_LOCK_FD;
    struct stat expected, held;
    if (stat(path, &expected) || fstat(fd, &held) || !S_ISREG(held.st_mode)
        || held.st_dev != expected.st_dev || held.st_ino != expected.st_ino
        || flock(fd, LOCK_EX | LOCK_NB) || fcntl(fd, F_SETFD, FD_CLOEXEC) < 0) return -1;
    return fd;
}

static int vox_code_cache_wait(int pid)
{
    int status;
    pid_t result;
    do { result = waitpid(pid, &status, 0); }
    while (result < 0 && errno == EINTR);
    return result == pid && WIFEXITED(status) ? WEXITSTATUS(status) : -1;
}

#endif
