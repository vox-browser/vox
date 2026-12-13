#!/usr/bin/env python3
"""Compare a single SOCKS-captured ChatGPT homepage using disk-only replay.

Author scripts remain enabled and the archived document is unchanged. An explicit
reviewed policy experiment may suppress performance collection in both engines.
References
are required; this tool never regenerates them. Diagnostic runs may use fewer
than seven pairs, but cannot pass the 5% acceptance gate.
"""
import argparse
import base64
from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import threading
from types import SimpleNamespace

import hacker_news_browser_instructions as measurement
from capture_chatgpt_archive import URL
from measure_browser_instructions import CDP
from check_pixel_equality import compare
from measure_sealed_github_instructions import clean_environment, fingerprint, native_dependencies, require
from measure_sealed_github_instructions import FixtureHTML, text_content
from measure_precise_scroll import runtime_input_paths
from page_archive import Replay, load_archive
import chatgpt_performance_policy as performance_policy

ROOT = Path(__file__).resolve().parents[1]
BOOTSTRAP_SELECTOR = 'html[data-octane-home-behavior-ready="1"]'
SELECTORS = [dict(name='headings', selector='h1', limit=20, attributes=[]),
             dict(name='editors', selector='textarea,[contenteditable=true]', limit=20,
                  attributes=['id', 'placeholder', 'contenteditable']),
             dict(name='buttons', selector='button', limit=200, attributes=['aria-label']),
             dict(name='links', selector='a[href]', limit=200, attributes=['href']),
             dict(name='images', selector='img', limit=100, attributes=['src']),
             dict(name='bootstrap', selector=BOOTSTRAP_SELECTOR,
                  limit=0, attributes=[]),
             dict(name='performance_policy', selector='html[' + performance_policy.MARKER + '="1"]',
                  limit=0, attributes=[])]


def normalized(text):
    return ' '.join(text.split())


def vox_replay_environment(proxy, ca, unfocused):
    return dict(VOX_PROXY=proxy, SSL_CERT_FILE=ca,
                VOX_BLOCK_COOKIE_BANNERS='0', VOX_CAPTURE_DOCUMENT_ACTIVE='0' if unfocused else '1',
                VOX_CAPTURE_READY_SELECTOR=BOOTSTRAP_SELECTOR,
                # The browser's opt-in checks presence, not boolean spelling.
                # Even "0" enables synchronous native snapshot PNG caching.
                LADYBIRD_ENABLE_SNAPSHOT_CACHE='')


def source_expectations(archive, manifest):
    parser = FixtureHTML()
    entry = manifest['responses'][URL]
    parser.feed((archive / 'bodies' / entry['sha256']).read_text())
    return dict(document_sha256=entry['sha256'],
        headings=[normalized(text_content(n)) for n in parser.nodes if n['tag'] == 'h1'],
        links=[(n['attrs']['href'], normalized(text_content(n))) for n in parser.nodes
               if n['tag'] == 'a' and 'href' in n['attrs']],
        buttons=sum(n['tag'] == 'button' for n in parser.nodes),
        editors=sum(n['tag'] == 'textarea' or n['attrs'].get('contenteditable') == 'true'
                    for n in parser.nodes))


def viewport_button_identities(audit):
    group = next((g for g in audit.get('selections', []) if g['name'] == 'buttons'), {})
    require(group.get('count', 0) == len(group.get('elements', [])), 'Truncated button audit')
    identities = []
    for element in group.get('elements', []):
        rect = element.get('rect', {})
        x, y = rect.get('x', 0), rect.get('y', 0)
        width, height = rect.get('width', 0), rect.get('height', 0)
        if width > 0 and height > 0 and x < 1024 and y < 768 and x + width > 0 and y + height > 0:
            identities.append((normalized(element.get('text', '')),
                               element.get('attributes', {}).get('aria-label') or ''))
    return identities


def content_gate(audit, title, expected=None, reference_buttons=None, require_bootstrap=False,
                 require_performance_policy=False):
    require(audit.get('url') == URL and audit.get('title') == title, 'Wrong ChatGPT document')
    require(audit.get('ready') == 'complete', 'Incomplete ChatGPT document')
    require((audit.get('viewport_width'), audit.get('viewport_height')) == (1024, 768),
            'Wrong document viewport')
    groups = {row['name']: row for row in audit.get('selections', [])}
    for name in ['headings', 'editors', 'buttons', 'links']:
        group = groups.get(name, {})
        require(group.get('count', 0) > 0 and group['count'] == len(group.get('elements', [])),
                'Missing or truncated content: ' + name)
    require(any(e.get('rect', {}).get('width', 0) > 0
                and e.get('rect', {}).get('height', 0) > 0
                for e in groups['editors']['elements']), 'ChatGPT editor is not laid out')
    if expected is not None:
        require([normalized(e['text']) for e in groups['headings']['elements']] == expected['headings'],
                'Homepage headings differ from the original source')
        require([(e['attributes'].get('href', ''), normalized(e['text']))
                 for e in groups['links']['elements']] == expected['links'],
                'Full homepage link identity differs from the original source')
        require(groups['editors']['count'] == expected['editors'], 'Incomplete homepage editors')
        if reference_buttons is None:
            require(groups['buttons']['count'] == expected['buttons'], 'Incomplete homepage controls')
    if reference_buttons is not None:
        require(bool(reference_buttons), 'Empty viewport button reference')
        require(viewport_button_identities(audit) == reference_buttons,
                'Rendered homepage button identity differs from its retained Brave reference')
    if require_bootstrap:
        require(groups.get('bootstrap', {}).get('count') == 1,
                'ChatGPT author bootstrap did not complete')
    if require_performance_policy:
        require(groups.get('performance_policy', {}).get('count') == 1,
                'Reviewed performance collector suppression did not execute')
    errors = audit.get('native_reported_errors', []) + audit.get('javascript_diagnostics', [])
    require(not errors, 'ChatGPT script/native errors: ' + repr(errors)[:1500])
    return dict(title=title, counts={name: row['count'] for name, row in groups.items()})


def vox_libjs_gate(audit):
    runtime = audit.get('javascript_runtime', {})
    require(audit.get('configured_javascript_engine') == 'libjs'
            and runtime.get('engine') == 'libjs'
            and runtime.get('native_context_initialized') is False
            and runtime.get('libjs_execution_generation', 0) > 0,
            'Vox did not execute the page with LibJS and without a JavaScriptCore context')
    return dict(engine='libjs', libjs_execution_generation=runtime['libjs_execution_generation'])


def libjs_compiler_helpers(profile, clang, runner_objects=()):
    """Match the pinned compiler, its live browser parent, and its private input."""
    clang = str(clang)
    cache = re.escape(str(profile.resolve() / 'libjs-native-code'))
    abi = rf'{cache}/[0-9a-f]{{64}}'
    job = r'\.compile-[0-9a-f]{32}'
    preamble = r'preamble-[0-9a-f]{64}'
    common = r' -std=c11 -fno-strict-aliasing '
    fast_isel = r'(?: -fintegrated-cc1)? -O0 -mllvm -global-isel=0 -mllvm -fast-isel=1'
    fast = re.escape(clang) + fast_isel + common
    runner_paths = '|'.join(re.escape(str(path)) for path in runner_objects)
    hide_dispatch = r'(?: -Wl,-unexported_symbol,_vox_arm64_bulk_dispatch)?'
    runner_arg = f'(?: (?:{runner_paths}){hide_dispatch})?' if runner_paths else ''
    drivers = [
        re.compile(re.escape(clang) +
            rf'(?: -O2| -O1 -fno-inline-functions| -O0|{fast_isel})'
            + common + rf'-dynamiclib (?P<input>(?P<job>{abi}/{job})/code\.c) -o (?P=job)/code\.dylib'),
        re.compile(fast + rf'-x c-header (?P<input>(?P<abi>{abi})/{preamble}\.h)'
            + rf' -o (?P=abi)/{job}/preamble\.pch'),
        re.compile(fast + rf'-dynamiclib -include-pch (?P<abi>{abi})/{preamble}\.pch'
            + rf' (?P<input>(?P<job>(?P=abi)/{job})/body\.c)' + runner_arg
            + r' -o (?P=job)/code\.dylib'),
    ]
    if runner_paths:
        drivers.append(re.compile(re.escape(clang) + r'(?: -fintegrated-cc1)? -dynamiclib -x assembler'
            + rf' (?P<input>(?P<job>{abi}/{job})/code\.s) -x none (?:{runner_paths})'
            + hide_dispatch + r' -o (?P=job)/code\.dylib'))
        drivers.append(re.compile(re.escape(clang) + r' -dynamiclib'
            + rf' (?P<input>(?P<job>{abi}/{job})/code\.o) (?:{runner_paths})'
            + hide_dispatch + r' -o (?P=job)/code\.dylib'))

    def verify(members, root_pid):
        if not any(row['pid'] == root_pid and row['accepted'] for row in members):
            return set()
        compiler_inputs = {}
        for row in members:
            if row['parent'] == root_pid and row['executable'] == clang:
                for driver in drivers:
                    if match := driver.fullmatch(row['command']):
                        compiler_inputs[row['pid']] = match['input']
                        break
        def owns_frontend(row):
            private_input = compiler_inputs.get(row['parent'])
            if not private_input or private_input.endswith('/code.o') or row['executable'] != clang:
                return False
            role = ' -cc1as ' if private_input.endswith('/code.s') else ' -cc1 '
            return (row['command'].startswith(clang + role)
                    and row['command'].endswith(' ' + private_input))

        return set(compiler_inputs) | {row['pid'] for row in members if owns_frontend(row)}

    return verify


class ChatGPTCDP(CDP):
    """Retain author exceptions; audit collection still follows the PNG endpoint."""
    def __init__(self, url):
        super().__init__(url)
        self.author_exceptions = []

    def receive(self):
        result = super().receive()
        if result.get('method') == 'Runtime.exceptionThrown':
            self.author_exceptions.append(result.get('params', {}).get('exceptionDetails', {}))
        return result

    def call(self, method, params=None):
        result = super().call(method, params)
        if method == 'Page.enable':
            super().call('Runtime.enable')
        if method == 'Runtime.evaluate' and params and params.get('expression') == audit_expression():
            value = result.get('result', {}).get('value')
            if isinstance(value, dict):
                value['javascript_diagnostics'] = [json.dumps(e, sort_keys=True) for e in self.author_exceptions]
        return result


def audit_expression():
    return """(() => ({url:location.href,title:document.title,ready:document.readyState,
      viewport_width:innerWidth,viewport_height:innerHeight,
      selections:SELECTORS.map(s=>{const nodes=[...document.querySelectorAll(s.selector)];
        return {name:s.name,count:nodes.length,elements:nodes.slice(0,s.limit).map(e=>{
          const r=e.getBoundingClientRect();return {text:e.textContent,
          rect:{x:r.x,y:r.y,width:r.width,height:r.height},
          attributes:Object.fromEntries(s.attributes.map(a=>[a,e.getAttribute(a)]))}})}})}))()""".replace(
              'SELECTORS', json.dumps(SELECTORS))


def summarize(pairs):
    summary = measurement.evaluate_pairs(pairs, .95, 'launch')
    summary['minimum_pairs'] = 7
    summary['diagnostic_only'] = len(pairs) < 7
    summary['passed'] = summary['passed'] and len(pairs) >= 7
    return summary


def browser_cleanup_confirmed(row):
    status = row.get('kernel_exit_status', row.get('cleanup_kernel_exit_status'))
    return status == 0 and not row.get('cleanup_error')


@contextmanager
def clean_observer_environment():
    previous = dict(os.environ)
    cleaned = clean_environment()
    os.environ.clear()
    os.environ.update(cleaned)
    try:
        yield
    finally:
        os.environ.clear()
        os.environ.update(previous)


class MissingBenchmarkInput(ValueError):
    """A retained fixture/reference is unavailable; never recapture implicitly."""


def preflight_inputs(args):
    archive = args.archive.resolve()
    required = [('sealed page manifest', archive / 'manifest.json'),
                ('Brave pixel reference', args.expected), ('pixel comparison executable', args.diff_tool)]
    if getattr(args, 'expected_vox', None):
        required.append(('Vox pixel reference', args.expected_vox))
    if getattr(args, 'reference_audit', None):
        required += [('retained content audit', args.reference_audit),
                     ('audit pixel reference', args.reference_audit.parent / 'document.png')]
    missing = [f'{label}: {path}' for label, path in required if not path.is_file()]
    if missing:
        raise MissingBenchmarkInput('Retained benchmark inputs are missing:\n  ' +
            '\n  '.join(missing) + '\nRestore the captured fixture and its references before measuring.')
    if not os.access(args.diff_tool, os.X_OK):
        raise MissingBenchmarkInput('Pixel comparison tool is not executable: ' + str(args.diff_tool))
    try:
        # Verify every body before creating a run directory, copying profiles,
        # starting a replay server or launching either measured application.
        return load_archive(archive)
    except (OSError, ValueError, KeyError, TypeError) as error:
        raise MissingBenchmarkInput('Retained page archive cannot be verified: ' + str(error)) from error


def run(args):
    manifest = preflight_inputs(args)
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    archive = args.archive.resolve()
    policy = None
    if getattr(args, 'script_policy', None):
        policy = performance_policy.prepare_archive(archive, out / 'policy-archive',
            diagnostic=getattr(args, 'policy_diagnostics', False))
        archive = out / 'policy-archive'
        manifest = load_archive(archive)
    elif manifest.get('script_policy') or not manifest.get('author_scripts', '').startswith('original'):
        raise RuntimeError('Changed author-script policy requires an explicit reviewed experiment')
    require(manifest['url'] == URL, 'Archive is not the ChatGPT homepage')
    require(manifest['responses'][URL]['status'] == 200, 'Unsuccessful homepage response')
    expected_content = source_expectations(archive, manifest)
    measurement.write_json(out / 'source-expectations.json', expected_content)
    apps = measurement.reference_browser_apps(out, [
        ('vox', ROOT / 'Build/v/Vox.app'), ('brave', Path('/Applications/Brave Browser.app'))])
    reference = args.expected.resolve(strict=True)
    native_reference = args.expected_vox.resolve(strict=True) if args.expected_vox else reference
    reference_buttons = None
    reference_audit_paths = set()
    if args.reference_audit:
        retained_audit = args.reference_audit.resolve(strict=True)
        retained_png = retained_audit.parent / 'document.png'
        verdict = compare(reference, retained_png, out / 'retained-brave-reference.diff.png',
                          args.diff_tool.resolve())
        require(verdict['exact'], 'Retained Brave audit does not belong to the unchanged pixel reference')
        retained = json.loads(retained_audit.read_text())
        content_gate(retained, args.title, expected_content)
        reference_buttons = viewport_button_identities(retained)
        require(reference_buttons, 'No buttons in retained reference viewport')
        reference_audit_paths.update([retained_audit, retained_png])
        measurement.write_json(out / 'reference-buttons.json', reference_buttons)
    audit_config = out / 'audit-config.json'
    measurement.write_json(audit_config, dict(selectors=SELECTORS, describe_native_errors=True))
    def validate(audit):
        return content_gate(audit, args.title, expected_content,
            reference_buttons=reference_buttons, require_bootstrap=True,
            require_performance_policy=bool(policy and policy['diagnostic']))

    def validate_vox(audit):
        result = validate(audit)
        if args.vox_js_engine == 'libjs':
            result.update(vox_libjs_gate(audit))
        return result

    settings = SimpleNamespace(url=URL, scale=2, instruction_scope='launch', timeout=args.timeout,
        settle_seconds=args.settle_seconds, audit_config=audit_config,
        memory_guard_registry=args.memory_guard_registry.resolve(),
        vox_arguments=['--screenshot-viewport-height', '768', '--js-engine=' + args.vox_js_engine],
        expected=reference, diff_tool=args.diff_tool.resolve(),
        expected_vox=native_reference,
        audit_vox_capture_ownership=True,
        content_validator=validate, vox_content_validator=validate_vox,
        audit_expression=audit_expression(), brave_emulated_viewport=True,
        brave_capture_explicit_viewport=True,
        brave_focus_emulation=not args.unfocused)
    settings.readiness_expression = """location.href===URL && document.title===TITLE
        && document.readyState==='complete' && document.fonts.status==='loaded'
        && document.documentElement.dataset.octaneHomeBehaviorReady==='1'
        && innerWidth===1024 && innerHeight===768 && devicePixelRatio===2
        && [...document.querySelectorAll('textarea,[contenteditable=true]')].some(e=>{
            const r=e.getBoundingClientRect();return r.width>0&&r.height>0&&!e.disabled})""".replace(
            'URL', json.dumps(URL)).replace('TITLE', json.dumps(args.title))
    if args.unfocused:
        settings.readiness_expression += ' && !document.hasFocus()'
    paths = {reference, native_reference, audit_config, settings.diff_tool, out / 'source-expectations.json'}
    if args.vox_js_engine == 'libjs':
        clang = Path(subprocess.check_output(['/usr/bin/xcrun', '--find', 'clang'], text=True).strip()).resolve()
        paths.add(clang)
        resources = apps['vox'] / 'Contents/Resources'
        runner_objects = tuple(sorted(path for path in resources.glob('libjs-bulk-runner-*.o')
                                      if re.fullmatch(r'libjs-bulk-runner-[0-9a-f]{64}\.o', path.name)))
        settings.vox_coalition_helpers = lambda profile: libjs_compiler_helpers(profile, clang, runner_objects)
    paths.update(reference_audit_paths)
    paths.update(p for p in archive.rglob('*') if p.is_file())
    paths.update(Path(__file__).parent / name for name in [
        'chatgpt_browser_instructions.py', 'capture_chatgpt_archive.py',
        'hacker_news_browser_instructions.py', 'coalition_instruction_counts.py',
        'process_instruction_counts.py', 'measure_browser_instructions.py',
        'measure_sealed_github_instructions.py', 'run_memory_bounded.py',
        'page_archive.py', 'check_pixel_equality.py', 'capture_brave_reference.py',
        'chatgpt_performance_policy.py'])
    if policy:
        paths.update(p for p in Path(policy['source_archive']).rglob('*') if p.is_file())
    paths.update(runtime_input_paths(apps['vox'] / 'Contents/MacOS/Vox', {}))
    paths.update(native_dependencies(apps['vox'] / 'Contents/MacOS/Vox'))
    # Pin both application bundles, including renderer/utility executables.
    for app in apps.values():
        paths.update(p for p in app.rglob('*') if p.is_file())
    pins = fingerprint(paths)
    measurement.write_json(out / 'inputs.json', dict(files=pins, scope=measurement.LAUNCH_SCOPE,
        policy=dict(url=URL, viewport=[1024, 768], scale=2,
            brave_screenshot_parameters=measurement.brave_screenshot_parameters(settings),
            author_scripts=manifest['author_scripts'], script_policy=policy, vox_js_engine=args.vox_js_engine,
            vox_libjs_native_cache='Empty private profile default' if args.vox_js_engine == 'libjs' else None,
            network='Original-origin sealed replay, no forwarding or downloads during trials',
            caches='Empty private profiles/caches each trial; OS filesystem/shader caches retained',
            native_snapshot_cache='Disabled with an empty LADYBIRD_ENABLE_SNAPSHOT_CACHE value',
            reference=str(reference), title=args.title, settle_seconds=args.settle_seconds,
            native_reference=str(native_reference),
            button_audit='Exact viewport identities from retained Brave audit' if reference_buttons else 'Exact SSR button count',
            author_readiness='ChatGPT home-behavior marker required in both engines',
            document_focus='Unfocused in both engines' if args.unfocused else 'Focused in both engines; native caret blink suppressed',
            gate='100 * max(Vox upper) <= 95 * min(Brave lower), at least seven pairs')))
    cross_engine = compare(reference, native_reference, out / 'cross-engine-reference.diff.png',
                           settings.diff_tool)
    measurement.write_json(out / 'cross-engine-reference.json', cross_engine)
    replay = Replay(archive, out / 'replay')
    worker = threading.Thread(target=replay.server.serve_forever, daemon=True)
    worker.start()
    pairs = []
    try:
        public = subprocess.check_output(['openssl', 'x509', '-in', replay.ready['ca'], '-pubkey', '-noout'])
        der = subprocess.check_output(['openssl', 'pkey', '-pubin', '-outform', 'der'], input=public)
        spki = base64.b64encode(hashlib.sha256(der).digest()).decode()
        settings.vox_environment = vox_replay_environment(
            replay.ready['proxy'], replay.ready['ca'], args.unfocused)
        settings.brave_proxy_argument = '--proxy-server=' + replay.ready['proxy'].replace('socks5h:', 'socks5:')
        settings.brave_arguments = ['--ignore-certificate-errors-spki-list=' + spki,
                                   '--force-device-scale-factor=2', '--disable-backgrounding-occluded-windows']
        measurement.write_json(out / 'replay.json', replay.ready)
        original_cdp = measurement.CDP
        measurement.CDP = ChatGPTCDP
        with clean_observer_environment():
            for index in range(args.repeat):
                pair = {}
                for engine in (['vox', 'brave'] if index % 2 == 0 else ['brave', 'vox']):
                    require(fingerprint(paths) == pins, 'Inputs changed before trial')
                    row = measurement.run_browser(engine, apps[engine], out / f'pair-{index+1}-{engine}', settings)
                    pair[engine] = row
                    measurement.write_json(out / 'pairs.json', pairs + [pair])
                    print(json.dumps(measurement.progress_record(index+1, engine, row, 'launch')), flush=True)
                    require(fingerprint(paths) == pins, 'Inputs changed during trial')
                pairs.append(pair)
                # Keep collecting the planned pairs after a rejected capture
                # with a clean kernel exit. Every rejection still invalidates
                # the cohort. Stop if browser cleanup is uncertain.
                if any(row['exit'] and not browser_cleanup_confirmed(row) for row in pair.values()):
                    break
        summary = summarize(pairs)
    except Exception as error:
        summary = dict(passed=False, error=str(error), pairs=len(pairs),
            observation_errors=[dict(engine=engine, error=row.get('error'),
                                      kernel_exit_status=row.get('kernel_exit_status'))
                                for pair in pairs for engine, row in pair.items() if row.get('exit')])
    finally:
        if 'original_cdp' in locals():
            measurement.CDP = original_cdp
        replay.server.shutdown()
        replay.server.server_close()
        worker.join()
    summary.update(optimization_credit=False, author_scripts=manifest['author_scripts'],
                   vox_js_engine=args.vox_js_engine,
                   script_policy=policy, instrumented_diagnostic=bool(policy and policy['diagnostic']),
                   scope=measurement.LAUNCH_SCOPE)
    if policy and policy['diagnostic']:
        summary['passed'] = False
    measurement.write_json(out / 'summary.json', summary)
    print(json.dumps(summary), flush=True)
    return 0 if summary['passed'] else 1


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--archive', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--expected', type=Path, required=True)
    parser.add_argument('--expected-vox', type=Path,
                        help='Existing native control reference; cross-engine differences remain reported')
    parser.add_argument('--reference-audit', type=Path,
                        help='Retained Brave audit beside its document.png; fixes viewport button identities')
    parser.add_argument('--unfocused', action='store_true',
                        help='Match unfocused documents in both engines; prevents a blinking reference caret')
    parser.add_argument('--title', required=True)
    parser.add_argument('--vox-js-engine', choices=['javascriptcore', 'libjs'],
                        default='javascriptcore', help='Vox backend. Brave runs V8.')
    parser.add_argument('--memory-guard-registry', type=Path, required=True)
    parser.add_argument('--diff-tool', type=Path, required=True)
    parser.add_argument('--repeat', type=int, default=7)
    parser.add_argument('--timeout', type=float, default=120)
    parser.add_argument('--settle-seconds', type=float, default=5)
    parser.add_argument('--script-policy', choices=[performance_policy.POLICY],
                        help='Opt-in frozen-page experiment, applied identically to Vox and Brave')
    parser.add_argument('--policy-diagnostics', action='store_true',
                        help='Require a separate instrumented proof that suppression executed; no acceptance')
    args = parser.parse_args()
    if args.repeat < 2 or not 0 <= args.settle_seconds < args.timeout:
        parser.error('Need at least two pairs and settlement below the timeout')
    if args.policy_diagnostics and not args.script_policy:
        parser.error('--policy-diagnostics requires --script-policy')
    try:
        return run(args)
    except MissingBenchmarkInput as error:
        print('ChatGPT benchmark input error: ' + str(error), file=sys.stderr)
        return 2


if __name__ == '__main__':
    sys.exit(main())
