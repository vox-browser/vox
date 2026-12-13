module platform

import os
import time

struct CacheFile {
	path string
	size i64
	used i64
}

// Cache files are named by a digest in hexadecimal, in folders named by its
// first two digits.
pub fn is_cache_file_name(name string, digits int) bool {
	digest := name.all_before('.')
	return digest.len == digits && digest.bytes().all((it >= `0` && it <= `9`) || (it >= `a` && it <= `f`))
}

// Deletes the least recently used files when the directory holds more than
// `limit` bytes, down to three quarters of it, and interrupted writes over an
// hour old. Only the cache's own file names are touched. Returns what is left.
pub fn prune_cache_files(directory string, extension string, digits int, limit i64) i64 {
	mut files := []CacheFile{}
	mut total := i64(0)
	now := time.now().unix()
	for part in os.ls(directory) or { return 0 } {
		if part.len != 2 { continue }
		for name in os.ls(os.join_path(directory, part)) or { continue } {
			if !is_cache_file_name(name, digits) { continue }
			path := os.join_path(directory, part, name)
			info := os.lstat(path) or { continue }
			if info.get_filetype() != .regular { continue }
			if name.ends_with('.tmp') {
				if now - info.mtime > 3600 { os.rm(path) or {} }
				continue
			}
			if !name.ends_with(extension) { continue }
			files << CacheFile{path, i64(info.size), info.mtime}
			total += i64(info.size)
		}
	}
	if total <= limit { return total }
	files.sort(a.used < b.used)
	for file in files {
		if total <= limit / 4 * 3 { break }
		os.rm(file.path) or { continue }
		total -= file.size
	}
	return total
}
