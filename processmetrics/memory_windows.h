#pragma once
#include <stdint.h>
#include <windows.h>
#include <psapi.h>

// Current resident memory, matching the Linux reading. The K32 entry point
// lives in kernel32, so callers need no psapi import library.
static inline int vox_process_memory_bytes(uint64_t *bytes) {
    PROCESS_MEMORY_COUNTERS counters = {0};
    counters.cb = sizeof counters;
    if (!K32GetProcessMemoryInfo(GetCurrentProcess(), &counters, sizeof counters))
        return -1;
    *bytes = counters.WorkingSetSize;
    return 0;
}
