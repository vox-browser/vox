module browsersettings

import json2
import os
import platform
import processlock
import url

// Per-site permission decisions live in their own profile file, like zoom
// levels, so a tab in another process can merge them without rewriting
// settings.json. A site is keyed by its origin: scheme, host and non-default
// port all partition a decision.
pub enum SitePermission {
	camera
	microphone
	location
	notifications
	autoplay
	popups
}

pub enum SitePermissionDecision {
	ask
	allow
	block
}

struct SavedSitePermissions {
	sites map[string]string
}

pub fn all_site_permissions() []SitePermission {
	return [SitePermission.camera, .microphone, .location, .notifications, .autoplay, .popups]
}

pub fn site_permission_from(value string) ?SitePermission {
	if value == 'camera' { return .camera }
	if value == 'microphone' { return .microphone }
	if value == 'location' { return .location }
	if value == 'notifications' { return .notifications }
	if value == 'autoplay' { return .autoplay }
	if value == 'popups' { return .popups }
	return none
}

pub fn site_permission_decision_from(value string) ?SitePermissionDecision {
	if value == 'ask' { return .ask }
	if value == 'allow' { return .allow }
	if value == 'block' { return .block }
	return none
}

// Ask grants nothing, so the prompt returns to the user instead of a stored
// entry silently allowing or blocking the next request.
pub fn next_site_permission_decision(current SitePermissionDecision) SitePermissionDecision {
	return match current {
		.ask { .allow }
		.allow { .block }
		.block { .ask }
	}
}

// Shared by tabs and retained outside document allocation scopes.
@[heap]
pub struct SitePermissions {
mut:
	profile_hash [32]u8
	path         string
	decisions    map[string]SitePermissionDecision
}

pub fn site_permissions_path() string {
	return os.join_path(os.dir(default_path()), 'permissions.json')
}

// Schemes, hosts and non-default ports partition permissions. Internal pages
// and local files have no origin to store a decision for.
pub fn permission_origin(address string) string {
	parsed := url.parse(address) or { return '' }
	if parsed.scheme !in ['http', 'https'] { return '' }
	origin := parsed.origin().serialize()
	if origin == '' || origin == 'null' { return '' }
	return origin
}

pub fn open_site_permissions(path string) !&SitePermissions {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	$if prealloc {
		_ = json2.encode(SavedSitePermissions{})
	}
	mut store := &SitePermissions{ path: path.clone() }
	if path != '' && os.exists(path) {
		contents := os.read_file(path)!
		store.profile_hash = processlock.fingerprint(contents)
		saved := json2.decode[SavedSitePermissions](contents)!
		for key, value in saved.sites {
			origin := key.all_before('|')
			kind := site_permission_from(key.all_after('|')) or { continue }
			decision := site_permission_decision_from(value) or { continue }
			if decision == .ask || permission_origin(origin) != origin { continue }
			store.decisions['${origin}|${kind.str()}'] = decision
		}
	}
	return store
}

pub fn (store &SitePermissions) decision(origin string, kind SitePermission) SitePermissionDecision {
	return store.decisions['${origin}|${kind.str()}'] or { SitePermissionDecision.ask }
}

pub fn (store &SitePermissions) origins() []string {
	mut origins := []string{}
	for key in store.decisions.keys() {
		origin := key.all_before('|')
		if origin != '' && origin !in origins { origins << origin }
	}
	origins.sort()
	return origins
}

pub fn (mut store SitePermissions) set_decision(origin string, kind SitePermission, decision SitePermissionDecision) ! {
	mut changes := map[string]SitePermissionDecision{}
	changes[kind.str()] = decision
	store.update_site(origin, changes)!
}

// Clearing a site removes every stored decision for it, returning the site to
// the ask state.
pub fn (mut store SitePermissions) clear_site(origin string) ! {
	mut changes := map[string]SitePermissionDecision{}
	for kind in all_site_permissions() {
		changes[kind.str()] = SitePermissionDecision.ask
	}
	store.update_site(origin, changes)!
}

fn (mut store SitePermissions) update_site(origin string, changes map[string]SitePermissionDecision) ! {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	guard := processlock.acquire(store.path)!
	defer { guard.release() }
	store.reload()!
	if origin == '' || permission_origin(origin) != origin { return error('Invalid site origin.') }
	mut next := store.decisions.clone()
	mut changed := false
	for kind, decision in changes {
		key := '${origin}|${kind}'
		current := next[key] or { SitePermissionDecision.ask }
		if current == decision {
			continue
		}
		changed = true
		if decision == .ask {
			next.delete(key)
		} else {
			next[key] = decision
		}
	}
	if !changed { return }
	mut scratch := platform.begin_thread_scratch('site permissions update')
	defer { scratch.finish() }
	store.write_decisions(next) or {
		scratch.leave()
		return error(err.msg().clone())
	}
	scratch.leave()
	store.decisions = next
}

fn (mut store SitePermissions) write_decisions(decisions map[string]SitePermissionDecision) ! {
	if store.path == '' { return }
	os.mkdir_all(os.dir(store.path))!
	temporary := '${store.path}.tmp-${os.getpid()}'
	mut file := os.open_file(temporary, 'w', 0o600)!
	defer { os.rm(temporary) or {} }
	mut saved := map[string]string{}
	for key, decision in decisions {
		saved[key] = decision.str()
	}
	encoded := json2.encode(SavedSitePermissions{ sites: saved })
	file.write_string(encoded) or {
		file.close()
		return err
	}
	file.close()
	platform.atomic_replace_file(temporary, store.path)!
	store.profile_hash = processlock.fingerprint(encoded)
}

pub fn (mut store SitePermissions) reload() ! {
	if store.path == '' || !os.exists(store.path) { return }
	scratch := platform.begin_thread_scratch('site permissions refresh')
	defer { scratch.finish() }
	contents := os.read_file(store.path) or {
		scratch.leave()
		return error(err.msg().clone())
	}
	hash := processlock.fingerprint(contents)
	if hash == store.profile_hash { return }
	fresh := open_site_permissions(store.path) or {
		scratch.leave()
		return error(err.msg().clone())
	}
	store.decisions = fresh.decisions
	store.profile_hash = fresh.profile_hash
}
