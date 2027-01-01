#ifndef VOX_PROCESS_MEMORY_WINDOWS_H
#define VOX_PROCESS_MEMORY_WINDOWS_H

#include <windows.h>
#include <psapi.h>
#include <stdint.h>

static int vox_process_memory_bytes(uint64_t *bytes)
{
    if (!bytes)
        return -1;
    PROCESS_MEMORY_COUNTERS_EX usage = {0};
    usage.cb = sizeof(usage);
    if (!GetProcessMemoryInfo(GetCurrentProcess(), (PROCESS_MEMORY_COUNTERS *)&usage, sizeof(usage)))
        return -1;
    // PrivateUsage matches PagefileUsage (commit charge) on Windows; fall back
    // to PagefileUsage when a compatibility layer leaves PrivateUsage zero.
    *bytes = (uint64_t)(usage.PrivateUsage ? usage.PrivateUsage : usage.PagefileUsage);
    return 0;
}

#endif
