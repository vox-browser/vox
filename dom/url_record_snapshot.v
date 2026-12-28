module dom

import platform
import url as liburl

// Value copies share immutable parsed metadata, while parsed() still returns
// an independent record. Serialized-only URL fields need no inline URL payload.
@[heap]
struct URLRecordSnapshot {
	source string
	record liburl.URL
}

fn (u URL) existing_snapshot() ?&URLRecordSnapshot {
	if u.record_ != unsafe { nil } && u.record_.source == u.value { return u.record_ }
	// Image fetch workers and the document thread share this map. Only
	// immutable snapshots can be read after releasing the lock.
	dom_url_record_cache_mutex.lock()
	defer { dom_url_record_cache_mutex.unlock() }
	if cached := dom_url_record_cache[u.value] { return cached }
	return none
}

fn (u URL) parsed_snapshot() ?&URLRecordSnapshot {
	if existing := u.existing_snapshot() { return existing }
	// A cache entry and every byte it references must outlive a temporary
	// caller. Instance snapshots, including Blob entries, stay instance-owned.
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	owned := u.value.clone()
	parsed := liburl.parse(owned) or { return none }
	snapshot := &URLRecordSnapshot{
		source: url_snapshot_source(parsed, owned)
		record: parsed
	}
	// Parse outside the lock. Another thread may have published this URL
	// while we were parsing it.
	dom_url_record_cache_mutex.lock()
	defer { dom_url_record_cache_mutex.unlock() }
	if cached := dom_url_record_cache[owned] { return cached }
	dom_url_record_cache[owned] = snapshot
	return snapshot
}

// Read-only canonical serialization for a synchronous consumer. An existing
// snapshot supplies its own text. A new parse belongs to the caller's current
// allocation scope and does not enroll a one-shot URL in the shared cache.
pub fn (u URL) serialize_for_read() string {
	if existing := u.existing_snapshot() { return existing.source }
	if parsed := liburl.parse(u.value) { return parsed.serialize(false) }
	return u.value
}

fn url_snapshot_source(record &liburl.URL, reusable ?string) string {
	$if prealloc {
		mut scratch := platform.begin_thread_scratch('URL canonical source')
		serialized := record.serialize(false)
		scratch.leave()
		source := if existing := reusable {
			if existing == serialized { existing } else { serialized.clone() }
		} else {
			serialized.clone()
		}
		scratch.finish()
		return source
	}
	serialized := record.serialize(false)
	if existing := reusable {
		if existing == serialized { return existing }
	}
	return serialized
}

// Serialize a transport URL without passing URL credentials to the client.
pub fn (u URL) serialize_without_credentials() string {
	snapshot := u.parsed_snapshot() or { return u.value }
	if !snapshot.record.includes_credentials() { return snapshot.source.clone() }
	return snapshot.record.serialize_for_display()
}

pub fn (u URL) serialize_without_fragment() string {
	snapshot := u.parsed_snapshot() or { return u.value }
	if snapshot.record.fragment == none { return snapshot.source.clone() }
	return snapshot.record.serialize(true)
}

// Strip the referrer fields in one record before publishing a new snapshot.
pub fn (u URL) strip_referrer_components(origin_only bool) URL {
	snapshot := u.parsed_snapshot() or { return u }
	mut record := snapshot.record.copy()
	if !record.cannot_have_a_username_or_password_or_port() {
		record.username = ''
		record.password = ''
	}
	record.fragment = none
	if origin_only {
		if !record.has_an_opaque_path {
			record.paths = ['']
		}
		record.query = none
	}
	return url_from_record(record)
}
