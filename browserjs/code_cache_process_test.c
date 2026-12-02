// SPDX-License-Identifier: BSD-2-Clause
#define _GNU_SOURCE 1
#include "code_cache_process.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int main(int argc, char **argv)
{
    if (argc == 4 && !strcmp(argv[1], "--test-helper")) {
        assert(vox_code_cache_verify_inherited_lock("/dev/null") == -1);
        assert(vox_code_cache_verify_inherited_lock(argv[2]) == VOX_CODE_CACHE_LOCK_FD);
        alarm(15);
        while (access(argv[3], F_OK) != 0) usleep(10000);
        return 0;
    }

    char path[] = "/tmp/vox-code-cache-lock-XXXXXX";
    int owner = mkstemp(path);
    assert(owner >= 0);
    assert(fcntl(owner, F_SETFD, FD_CLOEXEC) == 0);
    assert(flock(owner, LOCK_EX | LOCK_NB) == 0);
    int contender = open(path, O_RDWR | O_CLOEXEC);
    assert(contender >= 0);

    assert(vox_code_cache_spawn("/nonexistent-vox-code-cache-helper", "--test-helper",
                                path, "unused", owner) == -1);
    assert(flock(contender, LOCK_EX | LOCK_NB) == -1 && errno == EWOULDBLOCK);

    char release[sizeof path + sizeof ".release"];
    snprintf(release, sizeof release, "%s.release", path);
    int child = vox_code_cache_spawn(argv[0], "--test-helper", path, release, owner);
    assert(child > 0);
    close(owner);
    // The child inherits ownership atomically. This requires no wait for it
    // to execute its first instruction or reopen the lock file.
    assert(flock(contender, LOCK_EX | LOCK_NB) == -1 && errno == EWOULDBLOCK);
    int marker = open(release, O_WRONLY | O_CREAT | O_EXCL, 0600);
    assert(marker >= 0);
    close(marker);
    assert(vox_code_cache_wait(child) == 0);
    assert(flock(contender, LOCK_EX | LOCK_NB) == 0);
    close(contender);
    assert(unlink(release) == 0);
    assert(unlink(path) == 0);
    return 0;
}
