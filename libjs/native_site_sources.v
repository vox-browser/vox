module libjs

import crypto.rand
import os
import platform

const native_site_source_limit = 512
const native_site_retained_source_bytes = 4 * 1024 * 1024
const native_site_total_source_bytes = 32 * 1024 * 1024
const native_site_metadata_bytes = 512 * 1024

struct NativeSiteSourceRecord {
	source NativeWarmupSource
	bytes  int
	path   string
}

struct NativeSiteSources {
mut:
	records    []NativeSiteSourceRecord
	retained   int
	metadata   int
	total      int
	directory  string
	seen       map[string]bool
	omitted    int
	omission   string
}

fn (mut sources NativeSiteSources) collect(source NativeWarmupSource) {
	if source.code.len == 0 { return }
	if source.code.len > native_site_retained_source_bytes {
		sources.omit('individual source byte limit')
		return
	}
	if source.filename.len > native_site_metadata_bytes {
		sources.omit('source metadata byte limit')
		return
	}
	scratch := platform.begin_thread_scratch('LibJS site source fingerprint')
	defer { scratch.finish() }
	key := '${source.kind}:${source.line}:${native_cache_digest_string(source.code)}:${native_cache_digest_string(source.filename)}'
	if key in sources.seen { return }
	scratch.leave()
	if sources.records.len >= native_site_source_limit {
		sources.omit('source count limit')
		return
	}
	if source.filename.len > native_site_metadata_bytes - sources.metadata {
		sources.omit('source metadata byte limit')
		return
	}
	size := source.code.len + source.filename.len
	if size > native_site_total_source_bytes - sources.total {
		sources.omit('total source byte limit')
		return
	}
	if source.code.len <= native_site_retained_source_bytes - sources.retained {
		sources.records << NativeSiteSourceRecord{
			source: NativeWarmupSource{...source, filename: source.filename.clone(), code: source.code.clone()}
			bytes: source.code.len
		}
		sources.retained += source.code.len
	} else {
		path := sources.spool(source.code) or {
			sources.omit('source spool write failed: ' + err.msg())
			return
		}
		sources.records << NativeSiteSourceRecord{
			source: NativeWarmupSource{...source, filename: source.filename.clone(), code: ''}
			bytes: source.code.len
			path: path
		}
	}
	sources.metadata += source.filename.len
	sources.total += size
	sources.seen[key.clone()] = true
}

fn (mut sources NativeSiteSources) spool(code string) !string {
	if sources.directory == '' {
		directory := os.join_path(os.temp_dir(), 'vox-libjs-site-' + rand.bytes(16)!.hex())
		os.mkdir(directory, mode: 0o700)!
		sources.directory = directory
	}
	path := os.join_path(sources.directory, '${sources.records.len}.js')
	os.write_file(path, code) or {
		os.rm(path) or {}
		return err
	}
	return path
}

fn (mut sources NativeSiteSources) omit(reason string) {
	sources.omitted++
	if sources.omission == '' { sources.omission = reason }
}

fn (sources &NativeSiteSources) remove_spool() {
	if sources.directory != '' { os.rmdir_all(sources.directory) or {} }
}

fn (record &NativeSiteSourceRecord) load() !NativeWarmupSource {
	if record.path == '' { return record.source }
	if os.file_size(record.path) != u64(record.bytes) {
		return error('Native site spool record size changed')
	}
	code := os.read_file(record.path)!
	if code.len != record.bytes { return error('Native site spool record size changed') }
	return NativeWarmupSource{...record.source, code: code}
}
