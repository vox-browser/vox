#!/usr/bin/env python3
"""Real Metal ordering/pixel checks. Run under run_memory_bounded.py (3 GiB)."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shlex
import subprocess

from prepare_gg_metal import prepare_sokol_metal


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--v-root', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    vroot = args.v_root.resolve()
    staged = prepare_sokol_metal(output / 'modules', vroot / 'vlib', output / 'runtime')
    paths = [Path(__file__), root / 'tools/prepare_gg_metal.py', root / 'tools/prepare_ui2.py',
             root / 'native/include/native_gg_metal_transfer.h',
             root / 'native/include/native_gg_metal_host_transfer.h',
             root / 'native/include/native_gg_metal_shaders.h',
             root / 'native/include/native_gg_metal_pipelines.h',
             root / 'cpuraster/scan_workers.h',
             root / 'tools/native_gg_metal_transfer_test.m',
             staged / 'sokol_gfx.h', staged / 'manifest.json',
             vroot / 'thirdparty/sokol/sokol_gfx.h']
    def hashes():
        return {str(p.resolve()): hashlib.sha256(p.read_bytes()).hexdigest() for p in paths}
    pins = hashes()
    (output / 'inputs.json').write_text(json.dumps(pins, indent=2) + '\n')
    worker_env = dict(os.environ, VOX_PARALLEL_GG_METAL_PIPELINES='1',
                      VOX_PARALLEL_GG_METAL_DEPTH_STATES='1',
                      VOX_PARALLEL_GG_METAL_SHADER_LIBRARIES='1')
    worker_env.pop('VOX_SERIAL_GG_METAL_SHADERS', None)
    records = []
    try:
        for mode, flags in [('optimized', ['-O2']),
                            ('sanitized', ['-O1', '-g', '-fsanitize=address,undefined'])]:
            binary = output / mode
            command = ['clang', '-std=c11', '-fobjc-arc', *flags,
                       '-DVOX_SOKOL_HEADER=' + json.dumps(str(staged / 'sokol_gfx.h')),
                       str(root / 'tools/native_gg_metal_transfer_test.m'),
                       '-framework', 'Metal', '-framework', 'Foundation', '-o', str(binary)]
            for step in [command, [str(binary)]]:
                assert hashes() == pins, 'inputs changed before ' + mode
                print(shlex.join(step), flush=True)
                result = subprocess.run(step, env=worker_env, text=True,
                                        stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
                print(result.stdout, flush=True)
                records.append({'command': step,
                                'env': {'VOX_PARALLEL_GG_METAL_PIPELINES': '1',
                                        'VOX_PARALLEL_GG_METAL_DEPTH_STATES': '1',
                                        'VOX_PARALLEL_GG_METAL_SHADER_LIBRARIES': '1'},
                                'exit': result.returncode, 'output': result.stdout})
                assert hashes() == pins, 'inputs changed during ' + mode
                if result.returncode:
                    raise SystemExit(result.returncode)
        env = dict(worker_env, VOX_GG_READBACK_DIAGNOSTICS='1',
                   VOX_GG_METAL_SHADER_DIAGNOSTICS='1', VOX_GG_METAL_PIPELINE_DIAGNOSTICS='1')
        step = [str(output / 'optimized')]
        result = subprocess.run(step, env=env, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        records.append({'command': step, 'env': {'VOX_GG_READBACK_DIAGNOSTICS': '1',
                                                 'VOX_GG_METAL_SHADER_DIAGNOSTICS': '1',
                                                 'VOX_GG_METAL_PIPELINE_DIAGNOSTICS': '1',
                                                 'VOX_PARALLEL_GG_METAL_PIPELINES': '1',
                                                 'VOX_PARALLEL_GG_METAL_DEPTH_STATES': '1',
                                                 'VOX_PARALLEL_GG_METAL_SHADER_LIBRARIES': '1'},
                        'exit': result.returncode, 'output': result.stdout})
        assert result.returncode == 0 and hashes() == pins
        assert result.stdout.count('VOX_GG_READBACK ') == 128, 'diagnostics must be bounded'
        pairs = [line for line in result.stdout.splitlines() if line.startswith('VOX_GG_METAL_SHADER_PAIR ')]
        assert len(pairs) == 4 and all('off_thread=1' in line for line in pairs), pairs
        assert sum('vertex=1 fragment=1' in line for line in pairs) == 2, pairs
        print('Both passing and failing fragment compiles ran on a worker', flush=True)
        libraries = [line for line in result.stdout.splitlines()
                     if line.startswith('VOX_GG_METAL_SHADER_LIBRARIES ')]
        assert len(libraries) == 2 and all(
            'submitted=2 off_thread=2 valid=1 reused=5 ' in line for line in libraries), libraries
        print('Queued shader libraries matched owned sources and compile options', flush=True)
        batches = [line for line in result.stdout.splitlines()
                   if line.startswith('VOX_GG_METAL_PIPELINE_BATCH ')]
        assert len(batches) == 2 and all('submitted=3' in line and 'valid=1' in line
                                         and 'depth_off_thread=3' in line for line in batches), batches
        print('Metal pipeline batches built depth states off-thread and rejected failed and retired slots',
              flush=True)
        print('Bounded readback diagnostics: 128 markers', flush=True)

        del env['VOX_PARALLEL_GG_METAL_DEPTH_STATES']
        result = subprocess.run(step, env=env, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        records.append({'command': step, 'env': {'VOX_PARALLEL_GG_METAL_PIPELINES': '1',
                                                 'VOX_GG_METAL_PIPELINE_DIAGNOSTICS': '1'},
                        'exit': result.returncode, 'output': result.stdout})
        assert result.returncode == 0 and hashes() == pins
        batches = [line for line in result.stdout.splitlines()
                   if line.startswith('VOX_GG_METAL_PIPELINE_BATCH ')]
        assert len(batches) == 2 and all('depth_off_thread=0' in line for line in batches), batches

        env['VOX_SERIAL_GG_METAL_SHADERS'] = '1'
        del env['VOX_PARALLEL_GG_METAL_PIPELINES']
        result = subprocess.run(step, env=env, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        records.append({'command': step, 'env': {'VOX_SERIAL_GG_METAL_SHADERS': '1'},
                        'exit': result.returncode, 'output': result.stdout})
        assert result.returncode == 0 and hashes() == pins
        assert 'VOX_GG_METAL_SHADER_PAIR ' not in result.stdout
        assert 'VOX_GG_METAL_SHADER_LIBRARIES ' not in result.stdout
        assert 'VOX_GG_METAL_PIPELINE_BATCH ' not in result.stdout
        print('Serial shader and pipeline control passed the same pixel and failure checks', flush=True)
    finally:
        (output / 'results.json').write_text(json.dumps(records, indent=2) + '\n')


if __name__ == '__main__':
    main()
