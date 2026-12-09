module buildtools

import os
import time

struct PruneReport {
mut:
	removed int
	failed  int
	dry     bool
	verbose bool
}

fn scan(path string) !(i64, i64) {
	if !exists(path) { return i64(0), i64(0) }
	stat := os.lstat(path)!
	mut newest := stat.mtime
	mut size := stat.size
	if os.is_dir(path) && !os.is_link(path) {
		for entry in listing(path)! {
			mtime, bytes := scan(entry)!
			if mtime > newest { newest = mtime }
			size += bytes
		}
	}
	return newest, size
}

fn prune_remove(path string) ! {
	if os.is_dir(path) && !os.is_link(path) {
		// Sealed compiler inputs can contain read-only directories. Change only
		// directories being removed; never traverse a module or bundle symlink.
		os.chmod(path, 0o755) or {}
		mut first_failure := ?IError(none)
		for entry in listing(path)! {
			prune_remove(entry) or {
				if first_failure == none { first_failure = err }
			}
		}
		if err := first_failure { return err }
		os.rmdir(path)!
	} else if exists(path) {
		os.rm(path)!
	}
}

const lsregister = '/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister'

// app_bundles lists the .app directories at or below path without descending
// into a bundle or following a symlink.
fn app_bundles(path string) []string {
	if !os.is_dir(path) || os.is_link(path) { return []string{} }
	if path.ends_with('.app') { return [path] }
	mut bundles := []string{}
	for entry in listing(path) or { return bundles } {
		bundles << app_bundles(entry)
	}
	return bundles
}

// Deleting a bundle leaves its LaunchServices record behind. AppKit's launch-time
// lookups of Vox's own bundle compare every same-identifier record; ~300 deleted
// staging copies added ~240M instructions to each launch. Unregister bundles
// once they are gone; paths that still exist keep their records.
fn unregister_deleted_bundles(bundles []string) {
	$if macos {
		for bundle in bundles {
			if exists(bundle) { continue }
			execute(['sh', '-c', 'exec "$@" >/dev/null 2>&1', 'sh', lsregister, '-u', bundle])
		}
	}
}

const vox_bundle_identifier = 'org.ladybirdbrowser.vox'

// registered_bundles yields (path, identifier) for each record of an
// `lsregister -dump Bundle` listing.
fn registered_bundles(listing_text string) [][]string {
	mut bundles := [][]string{}
	for record in listing_text.split('-'.repeat(80)) {
		mut path := ''
		mut identifier := ''
		for line in record.split_into_lines() {
			if line.starts_with('path:') {
				value := line.all_after('path:').trim_space()
				suffix := value.last_index(' (0x') or { -1 }
				path = if suffix > 0 && value.ends_with(')') { value[..suffix] } else { value }
			} else if line.starts_with('identifier:') {
				identifier = line.all_after('identifier:').trim_space()
			}
		}
		if path.len > 0 { bundles << [path, identifier] }
	}
	return bundles
}

fn stale_bundle_paths(listing_text string, identifier string, present fn (string) bool) []string {
	mut stale := []string{}
	for bundle in registered_bundles(listing_text) {
		path := bundle[0]
		if bundle[1] != identifier || path in stale || present(path) { continue }
		stale << path
	}
	return stale
}

// Other tools stage Vox copies under /tmp, $TMPDIR or disk images and delete
// them without unregistering. Sweep every missing Vox record after a build;
// the bundle table dumps in about 2 s, unlike the full database's 30 s.
fn unregister_stale_vox_bundles(dry bool) !int {
	$if macos {
		bundles := capture([lsregister, '-dump', 'Bundle'])!
		stale := stale_bundle_paths(bundles, vox_bundle_identifier, exists)
		if !dry { unregister_deleted_bundles(stale) }
		return stale.len
	}
	return 0
}

// remove_unregistering deletes path and the LaunchServices records of the app
// bundles it contained.
fn remove_unregistering(path string, removal fn (string) !) ! {
	bundles := app_bundles(path)
	defer { unregister_deleted_bundles(bundles) }
	removal(path)!
}

fn retire(path string, dry bool) ! {
	if dry { return }
	remove_unregistering(path, retire_files)!
}

fn retire_files(path string) ! {
	prune_remove(path) or {
		$if macos {
			// App Management can reject deletion even after immutable flags have
			// been cleared. Keep that failure local to this entry and quiet the
			// recursive utility, which otherwise emits one error per bundle file.
			execute(['sh', '-c', 'exec "$@" >/dev/null 2>&1', 'sh', 'chflags', '-R', 'nouchg,nouappnd',
				path])
		}
		prune_remove(path)!
	}
}

fn (mut report PruneReport) retire_entry(path string, reason string) {
	retire(path, report.dry) or {
		report.failed++
		eprintln('Not removed: ${path}: ${err}')
		return
	}
	report.removed++
	if report.verbose { println('${reason}: ${path}') }
}

fn prune_receipts_report(build string, held []string, mut report PruneReport) ! {
	state := join(build, 'production-build')
	receipts := (listing(join(state, 'receipts'))!).filter(os.is_dir(it))
	latest := read(join(state, 'latest.json')) or { '' }
	for i, receipt in receipts {
		// A compiler or guard can outlive the worker that created its receipt.
		if i == receipts.len - 1 || held.any(it == receipt || it.starts_with(receipt + '/'))
			|| (latest.len > 0 && (read(join(receipt, 'result.json')) or { '' }) == latest) {
			continue
		}
		if i < receipts.len - 20 {
			report.retire_entry(receipt, 'old production receipt')
			continue
		}
		for name in ['generated', 'frozen-compiler-inputs'] {
			path := join(receipt, name)
			if exists(path) { report.retire_entry(path, 'receipt payload') }
		}
	}
}

fn prune_receipts(build string, dry bool) ! {
	mut report := PruneReport{ dry: dry }
	prune_receipts_report(build, build_held_paths(build)!, mut report)!
}

fn build_held_paths(build string) ![]string {
	mut process := os.new_process('lsof')
	process.set_args(['-nP', '-Fn'])
	process.set_redirect_stdio()
	process.run()
	output := process.stdout_slurp()
	process.stderr_slurp()
	process.wait()
	process.close()
	if output.len == 0 {
		return error('lsof unavailable; cannot tell which Build/ entries are in use')
	}
	mut held := []string{}
	for line in output.split_into_lines() {
		if line.starts_with('n' + build + '/') { held << line[1..] }
	}
	return held
}

fn prune_build(root string, idle_hours f64, dry bool, verbose bool) ! {
	build := join(root, 'Build')
	if !os.is_dir(build) { return }
	held := build_held_paths(build)!
	mut report := PruneReport{ dry: dry, verbose: verbose }
	mut candidates := (listing(build)!).filter(os.file_name(it) !in ['v', 'deps', 'libregex', 'linux',
		'production-build', 'pixel-tools', 'release.lock', '.DS_Store'])
	for path in listing(join(build, 'v'))! {
		if os.file_name(path).starts_with('compiler-output.') || os.file_name(path) in [
			'Vox-profile',
			'Vox-profile.c',
			'address-bar-tests',
			'settings-tests',
		] {
			candidates << path
		}
	}
	for path in candidates {
		newest, _ := scan(path) or {
			eprintln('Cannot scan ${path}: ${err}')
			continue
		}
		if f64(time.now().unix() - newest) < idle_hours * 3600 || held.any(it == path || it.starts_with(path + '/')) {
			continue
		}
		report.retire_entry(path, 'idle job output')
	}
	prune_receipts_report(build, held, mut report)!
	for cache in ['prealloc-runtime', 'font-runtime', 'native-gg-runtime'] {
		base := join(build, 'v', cache)
		mut digests := (listing(base)!).filter(os.is_dir(it))
		digests.sort_with_compare(fn (a &string, b &string) int {
			return int(os.file_last_mod_unix(*b) - os.file_last_mod_unix(*a))
		})
		for i, path in digests {
			if i < 2 || f64(time.now().unix() - os.file_last_mod_unix(path)) < idle_hours * 3600 || held.any(it == path || it.starts_with(path + '/') || it == path + '.lock') {
				continue
			}
			report.retire_entry(path, 'unused runtime')
			if exists(path + '.lock') { report.retire_entry(path + '.lock', 'unused runtime lock') }
		}
	}
	println('${if dry { 'Would remove' } else { 'Removed' }} ${report.removed} Build/ entries')
	stale := unregister_stale_vox_bundles(dry) or {
		eprintln('LaunchServices sweep skipped: ${err}')
		0
	}
	if stale > 0 {
		println('${if dry { 'Would unregister' } else { 'Unregistered' }} ${stale} deleted Vox bundle(s) from LaunchServices')
	}
	if report.failed > 0 { return error('${report.failed} Build/ entries could not be removed') }
}
