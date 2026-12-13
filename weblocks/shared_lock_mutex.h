// SPDX-License-Identifier: BSD-2-Clause
// Only the process mutex lives here; Web Locks policy and records are in V.
#ifndef VOX_WEB_LOCKS_SHARED_MUTEX_H
#define VOX_WEB_LOCKS_SHARED_MUTEX_H
#include "../platform/native_state.h"
#ifdef _WIN32
#include <windows.h>
VOX_NATIVE_STATE SRWLOCK vox_web_locks_mutex VOX_NATIVE_STATE_INIT(SRWLOCK_INIT);
static void vox_web_locks_lock(void) { AcquireSRWLockExclusive(&vox_web_locks_mutex); }
static void vox_web_locks_unlock(void) { ReleaseSRWLockExclusive(&vox_web_locks_mutex); }
#else
#include <pthread.h>
VOX_NATIVE_STATE pthread_mutex_t vox_web_locks_mutex VOX_NATIVE_STATE_INIT(PTHREAD_MUTEX_INITIALIZER);
static void vox_web_locks_lock(void) { pthread_mutex_lock(&vox_web_locks_mutex); }
static void vox_web_locks_unlock(void) { pthread_mutex_unlock(&vox_web_locks_mutex); }
#endif
#endif
