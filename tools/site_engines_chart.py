#!/usr/bin/env python3
"""Render site_engines_instructions.py results as a PNG chart.

Usage: python3 tools/site_engines_chart.py RESULTS_DIR OUTPUT.png
Draws one panel per site (each with its own zero-based scale): median retired
instructions per browser as a bar, the min-max range of trials as a whisker.
The HTML is rasterized by headless Chromium at 2x.
"""
import html
import json
import math
from pathlib import Path
import statistics
import subprocess
import sys
import tempfile

SITES = [('chatgpt', 'chatgpt.com', 'via SOCKS5 proxy'), ('hn', 'news.ycombinator.com', ''),
         ('old-reddit', 'old.reddit.com', 'logged out: Reddit serves its login wall'), ('github-vlang', 'github.com/vlang/v', '')]
BROWSERS = [('vox', 'Vox', '#257de0'), ('brave', 'Brave', '#f47230'),
            ('ungoogled', 'Ungoogled Chromium', '#00b894'), ('firefox', 'Firefox', '#f2a600')]
CHROMIUM = '/Applications/Chromium.app/Contents/MacOS/Chromium'
PANEL_W, PANEL_H, LABEL_W, VALUE_W = 560, 236, 150, 92
BAR_H, ROW_H, TOP = 20, 38, 62


def nice_step(maximum):
    raw = maximum / 4
    power = 10 ** math.floor(math.log10(raw))
    return next(m * power for m in (1, 2, 2.5, 5, 10) if m * power >= raw)


def billions(value):
    value /= 1e9
    return f'{value:.1f} B' if value < 100 else f'{value:.0f} B'


def panel(site, title, note, cells, x0, y0):
    values = [v for cell in cells.values() for v in cell]
    step = nice_step(max(values, default=1e9))
    values = values or [step]
    top = step * math.ceil(max(values) / step)
    plot_w = PANEL_W - LABEL_W - VALUE_W
    scale = plot_w / top
    out = [f'<g transform="translate({x0},{y0})">',
           f'<text x="0" y="22" class="title">{html.escape(title)}</text>']
    if note:
        out.append(f'<text x="{PANEL_W}" y="22" class="note" text-anchor="end">{html.escape(note)}</text>')
    axis_y = TOP + ROW_H * len(BROWSERS) - 6
    tick = 0
    while tick <= top + 1:
        x = LABEL_W + tick * scale
        out.append(f'<line x1="{x:.1f}" x2="{x:.1f}" y1="{TOP - 12}" y2="{axis_y}" class="grid"/>')
        out.append(f'<text x="{x:.1f}" y="{axis_y + 16}" class="tick" text-anchor="middle">'
                   f'{tick / 1e9:g}</text>')
        tick += step
    out.append(f'<text x="{LABEL_W + plot_w}" y="{axis_y + 32}" class="tick" text-anchor="end">'
               'billion instructions</text>')
    for index, (key, name, color) in enumerate(BROWSERS):
        y = TOP + index * ROW_H
        trials = cells.get(key, [])
        out.append(f'<text x="{LABEL_W - 10}" y="{y + BAR_H / 2 + 5}" class="label" '
                   f'text-anchor="end">{html.escape(name)}</text>')
        if not trials:
            out.append(f'<text x="{LABEL_W + 4}" y="{y + BAR_H / 2 + 5}" class="tick">no data</text>')
            continue
        median = statistics.median(trials)
        w = max(median * scale, 2)
        r = 4
        # Square at the baseline, 4px rounded data end.
        out.append(f'<path d="M{LABEL_W},{y} h{w - r:.1f} a{r},{r} 0 0 1 {r},{r} v{BAR_H - 2 * r} '
                   f'a{r},{r} 0 0 1 {-r},{r} h{-(w - r):.1f} z" fill="{color}"/>')
        lo, hi = LABEL_W + min(trials) * scale, LABEL_W + max(trials) * scale
        mid = y + BAR_H / 2
        out.append(f'<line x1="{lo:.1f}" x2="{hi:.1f}" y1="{mid}" y2="{mid}" class="whisker"/>')
        for x in (lo, hi):
            out.append(f'<line x1="{x:.1f}" x2="{x:.1f}" y1="{mid - 5}" y2="{mid + 5}" class="whisker"/>')
        label_x = max(LABEL_W + w, hi) + 8
        out.append(f'<text x="{label_x:.1f}" y="{mid + 5}" class="value">{billions(median)}</text>')
    out.append('</g>')
    return '\n'.join(out)


def main():
    folder, output = Path(sys.argv[1]), Path(sys.argv[2]).resolve()
    rows = [json.loads(line) for line in (folder / 'results.jsonl').read_text().splitlines()]
    good = [row for row in rows if 'instructions' in row]
    data = {}
    for row in good:
        data.setdefault(row['site'], {}).setdefault(row['browser'], []).append(row['instructions'])
    trials = max((len(v) for s in data.values() for v in s.values()), default=0)
    gap_x, gap_y, margin = 48, 34, 40
    width = margin * 2 + PANEL_W * 2 + gap_x
    header = 96
    height = header + PANEL_H * 2 + gap_y + 104
    panels = []
    for index, (site, title, note) in enumerate(SITES):
        x = margin + (index % 2) * (PANEL_W + gap_x)
        y = header + (index // 2) * (PANEL_H + gap_y)
        panels.append(panel(site, title, note, data.get(site, {}), x, y))
    legend, lx = [], margin
    for key, name, color in BROWSERS:
        legend.append(f'<rect x="{lx}" y="70" width="12" height="12" rx="3" fill="{color}"/>'
                      f'<text x="{lx + 18}" y="81" class="legend">{html.escape(name)}</text>')
        lx += 18 + len(name) * 7.6 + 26
    failures = len(rows) - len(good)
    capped = sum(row.get('capped', False) for row in good)
    footer = (f'Median of {trials} fresh launches per browser and site (whisker = min–max). Retired CPU '
              'instructions of the browser\'s whole macOS resource coalition (all processes, incl. exited '
              'helpers) from launch until')
    footer2 = ('the load settles (rate < 100M instr/s for 3 s; 45 s cap). Live sites, logged-out private profiles, '
               'empty caches; GPU and out-of-coalition system services excluded.')
    footer3 = (f'Each panel has its own scale. Runs hitting the cap: {capped}; failed runs: {failures}. '
               + (sys.argv[4] if len(sys.argv) > 4 else ''))
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">
<style>
text {{ font-family: -apple-system, "SF Pro Text", "Helvetica Neue", sans-serif; fill: #191919; }}
.h1 {{ font-size: 22px; font-weight: 650; }}
.sub {{ font-size: 13px; fill: #666; }}
.title {{ font-size: 15px; font-weight: 600; }}
.note {{ font-size: 12px; fill: #666; }}
.label {{ font-size: 13px; }}
.legend {{ font-size: 13px; }}
.value {{ font-size: 12.5px; font-weight: 600; font-variant-numeric: tabular-nums; }}
.tick {{ font-size: 11px; fill: #666; font-variant-numeric: tabular-nums; }}
.foot {{ font-size: 11px; fill: #666; }}
.grid {{ stroke: #e6e6e6; stroke-width: 1; }}
.whisker {{ stroke: #191919; stroke-width: 1.5; opacity: .7; }}
</style>
<rect width="100%" height="100%" fill="#ffffff"/>
<text x="{margin}" y="38" class="h1">CPU instructions to launch a browser and load a page</text>
<text x="{margin}" y="58" class="sub">Lower is better · macOS, Apple silicon · {html.escape(sys.argv[3] if len(sys.argv) > 3 else '')}</text>
{''.join(legend)}
{''.join(panels)}
<text x="{margin}" y="{height - 62}" class="foot">{html.escape(footer)}</text>
<text x="{margin}" y="{height - 46}" class="foot">{html.escape(footer2)}</text>
<text x="{margin}" y="{height - 30}" class="foot">{html.escape(footer3)}</text>
</svg>'''
    with tempfile.TemporaryDirectory() as temporary:
        page = Path(temporary) / 'chart.html'
        page.write_text('<!doctype html><html><body style="margin:0">' + svg + '</body></html>')
        (output.with_suffix('.svg')).write_text(svg)
        subprocess.run([CHROMIUM, '--headless=new', '--disable-gpu', '--hide-scrollbars',
                        f'--user-data-dir={temporary}/profile', '--force-device-scale-factor=2',
                        f'--window-size={width},{height}', f'--screenshot={output}', page.as_uri()],
                       check=True, capture_output=True)
    print(output)


if __name__ == '__main__':
    main()
