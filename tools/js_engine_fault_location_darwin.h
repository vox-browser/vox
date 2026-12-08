// SPDX-License-Identifier: BSD-2-Clause
#ifndef VOX_JS_ENGINE_FAULT_LOCATION_DARWIN_H
#define VOX_JS_ENGINE_FAULT_LOCATION_DARWIN_H

#include <mach-o/dyld.h>
#include <signal.h>
#include <stdbool.h>
#include <stdatomic.h>
#include <stdint.h>
#include <string.h>
#include <sys/ucontext.h>
#include <unistd.h>

static atomic_uintptr_t js_fault_text_start, js_fault_text_span, js_fault_image_slide;

// A linked address can be read against the pinned executable with its symbol
// tools. Use only stack-owned buffers and write() in the fault handler.
static void js_engine_record_fault_location(int signal_number, siginfo_t *info, void *context)
{
    (void)info;
    ucontext_t *state = context;
#if defined(__arm64__)
    uintptr_t pc = state->uc_mcontext->__ss.__pc;
#elif defined(__x86_64__)
    uintptr_t pc = state->uc_mcontext->__ss.__rip;
#endif
    char signal_line[] = "VOX_NATIVE_FAULT signal=00\n";
    signal_line[sizeof signal_line - 4] += signal_number / 10;
    signal_line[sizeof signal_line - 3] += signal_number % 10;
    write(STDERR_FILENO, signal_line, sizeof signal_line - 1);
    if (pc - js_fault_text_start < js_fault_text_span) {
        char location[] = "VOX_NATIVE_FAULT linked_pc=0000000000000000\n";
        char *digits = location + sizeof("VOX_NATIVE_FAULT linked_pc=") - 1;
        uintptr_t linked_pc = pc - js_fault_image_slide;
        for (unsigned index = 0; index < 16; ++index)
            digits[index] = "0123456789abcdef"[(linked_pc >> ((15 - index) * 4)) & 15];
        write(STDERR_FILENO, location, sizeof location - 1);
    } else {
        const char location[] = "VOX_NATIVE_FAULT outside main executable\n";
        write(STDERR_FILENO, location, sizeof location - 1);
    }
    _exit(128 + signal_number);
}

static bool js_engine_install_fault_location(void)
{
    for (uint32_t image = 0; image < _dyld_image_count(); ++image) {
        const struct mach_header *header = _dyld_get_image_header(image);
        if (!header || header->filetype != MH_EXECUTE) continue;
        const struct load_command *command = (const void *)((const struct mach_header_64 *)header + 1);
        for (uint32_t index = 0; index < header->ncmds; ++index) {
            if (command->cmd == LC_SEGMENT_64) {
                const struct segment_command_64 *segment = (const void *)command;
                if (!strcmp(segment->segname, "__TEXT")) {
                    js_fault_image_slide = _dyld_get_image_vmaddr_slide(image);
                    js_fault_text_start = segment->vmaddr + js_fault_image_slide;
                    js_fault_text_span = segment->vmsize;
                    break;
                }
            }
            command = (const void *)((const char *)command + command->cmdsize);
        }
        break;
    }
    if (!js_fault_text_span) return false;

    struct sigaction previous;
    struct sigaction action = {0};
    action.sa_sigaction = js_engine_record_fault_location;
    action.sa_flags = SA_SIGINFO;
    if (sigaction(SIGSEGV, &action, &previous)) return false;
    if (!sigaction(SIGBUS, &action, NULL)) return true;
    sigaction(SIGSEGV, &previous, NULL);
    return false;
}

#endif
