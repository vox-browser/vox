#!/usr/bin/env python3
"""Print a main-thread phase timeline from a mainsample.c dump.

usage: timeline.py DUMP EXECUTABLE [MIN_MS]
       timeline.py DUMP EXECUTABLE --inclusive START_MS END_MS [TOP]

Times are milliseconds since the process started. A phase is the first
pattern found in a sample's stack; consecutive samples with the same phase
are merged, and phases shorter than MIN_MS join their predecessor. `run` is
the share of samples whose thread state was running; the rest were waiting.
--inclusive lists the functions on the most samples in a time range.
"""
import bisect
import collections
import subprocess
import sys

PHASES = [
    ('GC_init', 'Vox!GC_init'), ('_vinit', 'Vox!_vinit'),
    ('tcc', 'TCCAccessLaunchDisclosure'), ('NSApp.init', '-[NSApplication init]'),
    ('finishLaunching', 'applicationDidFinishLaunching'),
    ('svg_gpu_wait', 'waitUntilCompleted'), ('gpu_init', 'ggshape__GpuState__initialize'),
    ('png', 'native_snapshot'), ('adblock_wait', 'vox_adblock_worker_'),
    ('js_init', 'initialize_document_script_runtime'), ('js', 'Vox!browserjs__'),
    ('style', 'Vox!dom__Document__update_style'), ('layout', 'Vox!dom__Document__update_layout'),
    ('paint', 'Vox!BrowserApp__draw'), ('idle', '__CFRunLoopServiceMachPort'),
]


def load(dump, executable):
    symbols = []
    for line in subprocess.run(['nm', '-n', executable], capture_output=True, text=True).stdout.splitlines():
        parts = line.split()
        if len(parts) >= 3 and parts[1] in 'tT':
            symbols.append((int(parts[0], 16), parts[2].lstrip('_')))
    addresses = [address for address, _ in symbols]
    images, samples, dynamic = [], [], {}
    for line in open(dump):
        if line.startswith('I '):
            _, header, slide, name = line.rstrip('\n').split(' ', 3)
            images.append((int(header, 16), int(slide, 16), name))
        elif line.startswith('S '):
            p = line.split()
            samples.append((float(p[1]), int(p[3]), [int(x, 16) for x in p[4:]]))
        elif line.startswith('D '):
            p = line.rstrip('\n').split(' ', 3)
            dynamic[int(p[1], 16)] = p[2] + '!' + p[3].rsplit('+', 1)[0]
    # mainsample.dylib is image 0 when injected; the executable follows it.
    slide = next(s for _, s, name in images if name.endswith('/' + executable.rsplit('/', 1)[-1]))

    def symbol(pc):
        if pc in dynamic:
            return dynamic[pc]
        index = bisect.bisect_right(addresses, pc - slide) - 1
        return 'Vox!' + symbols[index][1] if index >= 0 else hex(pc)

    def frames(sample):
        out = []
        for pc in sample[2]:
            name = symbol(pc)
            if not out or out[-1] != name:
                out.append(name)
        return out
    return samples, frames


def main():
    dump, executable = sys.argv[1], sys.argv[2]
    samples, frames = load(dump, executable)
    if len(sys.argv) > 3 and sys.argv[3] == '--inclusive':
        start, end = float(sys.argv[4]), float(sys.argv[5])
        top = int(sys.argv[6]) if len(sys.argv) > 6 else 50
        counts, total = collections.Counter(), 0
        for sample in samples:
            if start <= sample[0] < end:
                total += 1
                for name in set(frames(sample)):
                    counts[name] += 1
        for name, count in counts.most_common(top):
            print('%5d %5.1f%% %s' % (count, 100 * count / max(total, 1), name))
        return
    minimum = float(sys.argv[3]) if len(sys.argv) > 3 else 3
    phases = []
    for sample in samples:
        stack = '|'.join(frames(sample))
        phase = next((name for name, pattern in PHASES if pattern in stack), 'other')
        if phases and phases[-1][2] == phase:
            phases[-1][1] = sample[0]
            phases[-1][3] += sample[1] == 1
            phases[-1][4] += 1
        else:
            phases.append([sample[0], sample[0], phase, int(sample[1] == 1), 1])
    merged = []
    for phase in phases:
        if merged and phase[1] - phase[0] < minimum:
            merged[-1][1] = phase[1]
            merged[-1][3] += phase[3]
            merged[-1][4] += phase[4]
        else:
            merged.append(phase)
    for start, end, name, running, count in merged:
        print('%7.1f-%7.1f %6.1f  %-16s run=%3.0f%%' % (start, end, end - start, name, 100 * running / count))


if __name__ == '__main__':
    main()
