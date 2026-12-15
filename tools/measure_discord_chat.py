#!/usr/bin/env python3
"""Local saved Discord chat, launch through PNG write. See docs/DISCORD_LOADING.md.

Run inside run_memory_bounded. CHROME is the Google Chrome for Testing binary.
PW can point at an installed Node playwright package. Output contains private
screenshots. Use a fresh Build directory and remove it after visual review.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import statistics
import struct
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]
VOX = ROOT / 'Build/v/Vox.app/Contents/MacOS/Vox'
RECEIPT = ROOT / 'Build/production-build/latest.json'
CHAT_HASH = 'e29742cc5ac0dbd1d24d4664ee5827a29c27506bbdc2e0f9ed8eaa870ab32a0d'
CACHE_HASH = '572461f9a213ac92bc35c73bc18c27a5876b4244f0a379a10866e212b6664bbf'
PROXY = 'socks5://127.0.0.1:1'
CHROME_CAPTURE = """
const { chromium } = require(process.env.PW || 'playwright');
(async () => {
    const start = Date.now();
    const browser = await chromium.launch({
        executablePath: process.env.CHROME,
        proxy: {server: process.env.VOX_PROXY}
    });
    try {
        const page = await browser.newPage({
            javaScriptEnabled: false, viewport: {width: 1280, height: 800}, deviceScaleFactor: 1
        });
        await page.goto(process.env.CHAT, {timeout: 90000});
        await page.screenshot({path: process.env.PNG});
        const counts = await page.evaluate(() => [
            document.styleSheets.length,
            document.querySelectorAll('[id^=message-content-]').length
        ]);
        if (counts[0] !== 723 || counts[1] !== 20) throw Error('Incomplete saved chat');
        console.log(JSON.stringify({start, version: browser.version(), counts}));
    } finally { await browser.close(); }
})().catch(error => { console.error(error); process.exitCode = 1; });
"""


def require(condition, message):
    if not condition:
        raise ValueError(message)


def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def group_hash(files):
    hashes = ''.join(digest(path) for path in sorted(files) if path.is_file())
    return hashlib.sha256(hashes.encode()).hexdigest()


def prepare(cache, output):
    source, = cache.glob('*.html')
    assets = source.with_name(source.stem + '_files')
    require(assets.is_dir(), 'Missing saved resource directory')
    # The literal # otherwise becomes the start of a fragment. The export
    # also lost the scroll position past the initial loading skeleton.
    html = source.read_bytes().replace((assets.name + '/').encode(), b'assets/')
    html = html.replace(b'height: 1729px;"', b'height: 1729px;display:none;"')
    require(hashlib.sha256(html).hexdigest() == CHAT_HASH, 'Unexpected Discord export')
    output.mkdir(mode=0o700)
    (output / 'assets').symlink_to(assets.resolve())
    chat = output / 'chat.html'
    chat.write_bytes(html)
    return chat


def identity(chat, chrome):
    receipt = json.loads(RECEIPT.read_bytes())
    require(receipt['exit'] == 0 and digest(VOX) == receipt['executable_sha256'],
            'Published Vox differs from its build receipt')
    require(digest(chat) == CHAT_HASH and group_hash((ROOT / 'cached').rglob('*')) == CACHE_HASH,
            'Saved chat inputs changed')
    return dict(vox=receipt['executable_sha256'], inputs=receipt['verified_inputs'],
                mode=receipt['c_compile']['mode'], libraries=group_hash(VOX.parents[3].glob('*.dylib')),
                chrome=digest(chrome), chat=CHAT_HASH, cache=CACHE_HASH)


def png_ms(path, engine, start):
    with path.open('rb') as stream:
        header = stream.read(24)
    expected = (1280, 884 if engine == 'vox' else 800)
    require(header[:8] == b'\x89PNG\r\n\x1a\n' and struct.unpack('>II', header[16:]) == expected,
            'Invalid PNG or unexpected capture scale')
    elapsed = path.stat().st_mtime_ns / 1e6 - start
    require(elapsed > 0, 'Invalid launch or capture timestamp')
    return round(elapsed)


PROFILE_STAGES = {
    'initial_resource_preload', 'html_font_loading_task', 'css_parsing', 'style_update',
    'document_layout', 'absolute_positioned_layout', 'paint_command_recording',
    'native_raster_replay', 'cookie_banner_survey', 'style_recursive_update',
}


THREAD_STAGES = PROFILE_STAGES | {
    'compiled_stylesheet_encode', 'compiled_stylesheet_publish',
    'style_rule_cache', 'style_rule_matching', 'style_computed_properties',
    'style_declaration_inputs', 'style_custom_properties', 'style_logical_mapping',
    'style_pseudo_element_recompute', 'style_construction', 'style_cascade',
    'paint_leaf_border', 'native_frame_presentation', 'browser_chrome',
}


def profile_counts(log, profile_thread=False):
    """Count process and optional main-thread intervals separately through PNG encoding."""
    starts = {}
    spans = {}
    clocks = {}
    times = {}
    invalidations = 0
    total = None
    for line in log.splitlines():
        if profile_thread and line.startswith('Vox thread stage time:'):
            fields = line.split()[4:]
            require(len(fields) == 5, 'Malformed thread stage time')
            pid, stage_id, edge, cpu, wall = fields
            key = True, pid, stage_id
            if key not in starts:
                continue
            edges = clocks.setdefault(key, {})
            require(edge == ('end' if edges else 'begin') and edge not in edges,
                    'Invalid thread time edge')
            edges[edge] = int(cpu), int(wall)
            continue
        thread = line.startswith('Vox thread instruction stage ')
        if thread and not profile_thread:
            continue
        if thread or line.startswith('Vox instruction stage '):
            fields = line.split()[3 + int(thread):]
            require(len(fields) >= 4 and fields[0] in ('begin:', 'end:'),
                    'Unavailable or malformed instruction stage')
            event, pid, stage_id, count = fields[:4]
            key = thread, pid, stage_id
            if event == 'begin:':
                require(len(fields) == 5, 'Missing instruction stage name')
                if fields[4] in (THREAD_STAGES if thread else PROFILE_STAGES):
                    require(key not in starts, 'Duplicate instruction stage')
                    starts[key] = fields[4], int(count)
            elif key in starts:
                name, begin = starts.pop(key)
                end = int(count)
                require(end >= begin, 'Instruction counter regressed')
                spans.setdefault((thread, pid, name), []).append((begin, end))
                if key in clocks:
                    edges = clocks.pop(key)
                    require(len(edges) == 2, 'Incomplete thread stage time')
                    for metric, first, last in zip(('cpu_ns', 'wall_ns'), edges['begin'], edges['end']):
                        require(0 <= first <= last, 'Thread stage clock regressed')
                        times.setdefault((pid, name, metric), []).append((first, last))
        elif line.startswith('Vox instructions cumulative: capture_encoded '):
            total = int(line.split()[-1])
            break
        elif line.startswith('Vox font display invalidation:'):
            invalidations += 1
    require(total and not starts, 'Incomplete instruction trace')

    # Nested or concurrent work of the same kind shares a counter within each stream.
    # Count each interval once per stage, keeping the number of invocations.
    def covered_length(intervals):
        covered = length = 0
        for begin, end in sorted(intervals):
            length += max(0, end - max(covered, begin))
            covered = max(covered, end)
        return length

    stages = {}
    thread_stages = {}
    for (thread, pid, name), intervals in spans.items():
        stats = (thread_stages if thread else stages).setdefault(name, dict(calls=0, instructions=0))
        stats['calls'] += len(intervals)
        stats['instructions'] += covered_length(intervals)
        if thread and times:
            for metric in ('cpu_ns', 'wall_ns'):
                samples = times.get((pid, name, metric), [])
                require(len(samples) == len(intervals), 'Missing thread stage time')
                stats[metric] = stats.get(metric, 0) + covered_length(samples)
    fonts = stages.get('html_font_loading_task', {}).get('instructions', 0)
    result = dict(instructions=total, font_task_instructions=fonts,
                  display_invalidations=invalidations, inclusive_stages=stages)
    if profile_thread:
        require(thread_stages, 'Missing main-thread instruction trace')
        result['main_thread_inclusive_stages'] = thread_stages
    return result


def capture(chat, engine, index, profile, profile_thread=False, *, profile_total=False):
    if profile_total:
        require(engine == 'vox' and not (profile or profile_thread),
                'Total-only counting requires Vox with stage profiling disabled')
    prefix = chat.parent / f'{index}-{engine}'
    png = prefix.with_suffix('.png')
    env = {k: v for k, v in os.environ.items()
           if not k.startswith(('VOX_', 'LADYBIRD_')) and not k.lower().endswith('_proxy')}
    env.update(VOX_PROFILE_DIR=str(prefix) + '-profile', LADYBIRD_CACHE_DIR=str(prefix) + '-cache',
               VOX_PROXY=PROXY, LADYBIRD_SCREENSHOT_DELAY_SECONDS='0', CHAT=chat.as_uri(), PNG=str(png))
    if profile_total:
        env['VOX_PROFILE_INSTRUCTIONS'] = '1'
    if profile_thread:
        require(profile and engine == 'vox', 'Thread profiling requires a Vox profile')
        env['VOX_DIAGNOSTIC_THREAD_LOAD_STAGES'] = '1'
    if profile:
        env.update(VOX_DIAGNOSTIC_LOAD_STAGES='1', VOX_PROFILE_INSTRUCTIONS='1',
                   VOX_FONT_DISPLAY_INVALIDATION_DIAGNOSTICS='1', VOX_DIAGNOSTIC_STYLE_REASONS='1')
    cmd = ([VOX, '--disable-javascript', '--headless=screenshot', '--window-width', '1280',
            '--window-height', '884', '--screenshot', png, chat] if engine == 'vox'
           else ['node', '-e', CHROME_CAPTURE])
    with prefix.with_suffix('.log').open('wb') as log:
        load = os.getloadavg()
        start = time.time_ns() / 1e6
        result = subprocess.run(cmd, env=env, stderr=log, stdout=log if engine == 'vox'
                                else subprocess.PIPE, timeout=150, check=True)
    extra = {}
    if engine == 'chrome':
        extra = json.loads(result.stdout)
        start = extra.pop('start')
    if profile or profile_total:
        log = prefix.with_suffix('.log').read_text(errors='replace')
        if profile_total:
            require('Vox instruction stage ' not in log and 'Vox thread instruction stage ' not in log,
                    'Unexpected stage tracing in total-only run')
            extra = dict(profile='total', instructions=profile_counts(log)['instructions'])
        else:
            extra = profile_counts(log, profile_thread)
    return dict(engine=engine, start=start, load=load, ms=png_ms(png, engine, start),
                exit=result.returncode, **extra)


def timing_summary(timings):
    """Pair by trial index even when the launch order alternates."""
    vox, chrome = timings['vox'], timings['chrome']
    require(vox and len(vox) == len(chrome), 'Expected complete browser pairs')
    gaps = [v - c for v, c in zip(vox, chrome)]
    return {
        'median_ms': {k: statistics.median(v) for k, v in timings.items()},
        'max_ms': {k: max(v) for k, v in timings.items()},
        'pairs': len(gaps),
        'wins': {'vox': sum(g < 0 for g in gaps), 'chrome': sum(g > 0 for g in gaps)},
        'ties': gaps.count(0),
        'median_paired_vox_minus_chrome_ms': statistics.median(gaps),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path)
    parser.add_argument('--pairs', type=int, default=3)
    parser.add_argument('--profile', action='store_true', help='one instrumented Vox run only')
    parser.add_argument('--profile-thread', action='store_true',
                        help='one Vox profile with inclusive main-thread instructions and available CPU and wall times')
    parser.add_argument('--profile-total', action='store_true',
                        help='one Vox instruction count through PNG encoding without stage tracing')
    parser.add_argument('--require-commit', help='reject published builds predating this change')
    args = parser.parse_args()
    args.profile = args.profile or args.profile_thread
    if args.profile_total and args.profile:
        parser.error('--profile-total cannot be combined with stage profiling')
    vox_only = args.profile or args.profile_total
    require(args.pairs > 0, 'Expected positive pair count')
    chrome = Path(os.environ['CHROME'])
    chat = prepare(ROOT / 'cached', args.output.resolve())
    pinned = identity(chat, chrome)
    print(json.dumps(pinned), flush=True)
    if args.require_commit:
        subprocess.run(['git', 'merge-base', '--is-ancestor', args.require_commit,
                        pinned['inputs']['head']], cwd=ROOT, check=True)
    timings = {'vox': [], 'chrome': []}
    for i in range(1 if vox_only else args.pairs):
        engines = ['vox'] if vox_only else ['vox', 'chrome']
        for engine in engines[::-1] if i % 2 else engines:
            require(identity(chat, chrome) == pinned, 'Benchmark input changed before launch')
            trial = capture(chat, engine, i, args.profile, args.profile_thread,
                            profile_total=args.profile_total)
            print(json.dumps(trial), flush=True)
            require(identity(chat, chrome) == pinned, 'Benchmark input changed during capture')
            timings[engine].append(trial['ms'])
    if not vox_only:
        print(json.dumps(timing_summary(timings)))


if __name__ == '__main__':
    main()
