"""Create a separate BBC benchmark fixture with a fixed JavaScript wall clock."""
import argparse
from email.utils import parsedate_to_datetime
import json
from pathlib import Path
import time

from bbc_browser_instructions import URL
from page_archive import checked_response_body, digest, load_archive


def clock_script(epoch_ms):
    # Forward explicit Date arguments and subclass constructors. Leave the
    # original Date.prototype, static parse/UTC and performance clock intact.
    return b"""<script>(() => {
const Native = Date, fixed = %d;
const now = () => fixed;
globalThis.Date = new Proxy(Native, {
  apply() { return new Native(fixed).toString(); },
  construct(target, args, cls) {
    return Reflect.construct(target, args.length ? args : [fixed], cls);
  },
  get(target, key, receiver) {
    return key === "now" ? now : Reflect.get(target, key, receiver);
  }
});
})();</script>""" % epoch_ms


def freeze(archive, output):
    source = archive / 'manifest.json'
    identity = digest(source.read_bytes())
    manifest = load_archive(archive)
    if manifest['url'] != URL or manifest.get('benchmark_clock'):
        raise ValueError('Expected an unmodified BBC homepage archive')
    main = manifest['responses'][URL]
    dates = [h['value'] for h in main['headers'] if h['name'].lower() == 'date']
    if len(dates) != 1:
        raise ValueError('Expected one HTTP Date header')
    epoch = int(parsedate_to_datetime(dates[0]).timestamp() * 1000)
    body = checked_response_body(archive, URL, main)
    if body.count(b'<head>') != 1:
        raise ValueError('Expected one literal BBC head element')
    modified = body.replace(b'<head>', b'<head>' + clock_script(epoch), 1)
    output.mkdir(parents=True, exist_ok=False)
    bodies = output / 'bodies'
    bodies.mkdir()
    for url, entry in manifest['responses'].items():
        if url != URL:
            (bodies / entry['sha256']).write_bytes(checked_response_body(archive, url, entry))
    if digest(source.read_bytes()) != identity:
        raise ValueError('Source archive changed during preparation')
    manifest['benchmark_clock'] = dict(epoch_ms=epoch, source_manifest_sha256=identity,
                                       source_document_sha256=main['sha256'])
    main.update(sha256=digest(modified), bytes=len(modified))
    (bodies / main['sha256']).write_bytes(modified)
    manifest.update(sealed_unix=time.time(), workload='BBC homepage with Date fixed to the HTTP response date')
    (output / 'manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
    load_archive(output)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('archive', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    freeze(args.archive, args.output)
