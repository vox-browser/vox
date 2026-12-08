// SPDX-License-Identifier: BSD-2-Clause
module libjs

import dl
import encoding.binary
import os
import platform
import strings

const native_arm64_image_extension = '.voxjit'
const native_arm64_image_version = u32(0x31584a56) // VJX1
const native_arm64_image_header_size = 8
const native_arm64_image_entry_size = 12
const native_arm64_image_max_tables = 8 * 1024 * 1024
const native_arm64_image_max_bytes = native_arm64_image_header_size +
	native_batch_receipt_limit * native_arm64_image_entry_size + native_arm64_image_max_tables
const native_arm64_image_input = 'code' + native_arm64_image_extension
const native_arm64_jit_enabled = os.getenv('VOX_LIBJS_NATIVE_ARM64_JIT') != '0'
const native_arm64_lazy_staging = os.getenv('VOX_LIBJS_NATIVE_ARM64_LAZY_STAGING') != '0'
const reuse_prepared_arm64_image_digest = os.getenv('VOX_LIBJS_REUSE_PREPARED_ARM64_IMAGE_DIGEST') != '0'

$if macos && arm64 {
	#include "@VMODROOT/libjs/native_arm64_jit.h"
	fn C.vox_libjs_arm64_map(entries &u8, count u32, tables &u8, table_bytes u64,
		dispatch voidptr) voidptr
	fn C.vox_libjs_arm64_unmap(image voidptr)
	fn C.vox_libjs_arm64_entry(image voidptr, index u32) voidptr
}

fn packaged_native_arm64_runner(preamble string) string {
	$if macos && arm64 {
		executable := native_cache_executable() or { return '' }
		directory := os.dir(executable)
		if os.file_name(directory) != 'MacOS' { return '' }
		// A running process can open the runner after the app was updated.
		// Bind the lookup to the generated ABI rather than a fixed filename.
		name := native_bulk_runner_filename(preamble)
		path := os.join_path(directory, name.all_before_last('.o') + dl.dl_ext)
		return if os.is_file(path) { path } else { '' }
	} $else {
		return ''
	}
}

// The headers, ABI-derived filenames and bundle paths come from the running
// executable. Check whether the files still exist when each batch uses them.
struct PackagedNativeCompiler {
	preamble   string
	object     string
	arm64      string
}

fn packaged_native_compiler_for(executable string) PackagedNativeCompiler {
	directory := os.dir(executable)
	if os.file_name(directory) != 'MacOS' { return PackagedNativeCompiler{} }
	mut header := strings.new_builder(16384)
	write_native_preamble(mut header, true, true)
	preamble := header.str()
	name := native_bulk_runner_filename(preamble)
	return PackagedNativeCompiler{
		preamble: preamble
		object:   os.join_path(os.dir(directory), 'Resources', name)
		arm64:    os.join_path(directory, name.all_before_last('.o') + dl.dl_ext)
	}
}

fn packaged_native_compiler() PackagedNativeCompiler {
	$if macos && arm64 {
		mut scratch := platform.begin_thread_scratch('LibJS packaged compiler assets')
		defer { scratch.finish() }
		executable := native_cache_executable() or { return PackagedNativeCompiler{} }
		compiler := packaged_native_compiler_for(executable)
		scratch.leave()
		return PackagedNativeCompiler{
			preamble: compiler.preamble.clone()
			object: compiler.object.clone()
			arm64: compiler.arm64.clone()
		}
	}
	return PackagedNativeCompiler{}
}

fn existing_native_compiler_asset(path string) string {
	return if path != '' && os.is_file(path) { path } else { '' }
}

// The cache stores only operand tables and entry metadata. Each process
// regenerates the fixed machine instructions and resolves the signed runner.
fn write_native_arm64_image(path string, entries []NativeArm64BulkEntry, tables []u8) ! {
	os.write_file_array(path, encode_native_arm64_image(entries, tables)!)!
}

fn encode_native_arm64_image(entries []NativeArm64BulkEntry, tables []u8) ![]u8 {
	if entries.len == 0 || entries.len > native_batch_receipt_limit
		|| tables.len == 0 || tables.len > native_arm64_image_max_tables {
		return error('Native arm64 image exceeds its limits')
	}
	mut bytes := []u8{cap: native_arm64_image_header_size +
		native_arm64_image_entry_size * entries.len + tables.len}
	native_key_u32(mut bytes, native_arm64_image_version)
	native_key_u32(mut bytes, u32(entries.len))
	for entry in entries {
		native_key_u32(mut bytes, entry.length)
		native_key_u32(mut bytes, u32(entry.steps_offset))
		native_key_u32(mut bytes, u32(entry.property_offset))
	}
	bytes << tables
	return bytes
}

struct NativeArm64ImageLayout {
	count        int
	table_offset int
}

fn native_arm64_image_layout(bytes []u8) !NativeArm64ImageLayout {
	if bytes.len < native_arm64_image_header_size || bytes.len > native_arm64_image_max_bytes
		|| binary.little_endian_u32(bytes) != native_arm64_image_version {
		return error('Invalid native arm64 image header')
	}
	count := int(binary.little_endian_u32(bytes[4..]))
	if count <= 0 || count > native_batch_receipt_limit {
		return error('Invalid native arm64 image entry count')
	}
	table_offset := native_arm64_image_header_size + count * native_arm64_image_entry_size
	table_size := bytes.len - table_offset
	if table_size <= 0 || table_size > native_arm64_image_max_tables || table_size % 4 != 0 {
		return error('Invalid native arm64 image table size')
	}
	mut step_offset := 0
	for index in 0 .. count {
		position := native_arm64_image_header_size + index * native_arm64_image_entry_size
		length := int(binary.little_endian_u32(bytes[position..]))
		steps := int(binary.little_endian_u32(bytes[position + 4..]))
		properties := binary.little_endian_u32(bytes[position + 8..])
		end := if index + 1 == count { table_size }
			else { int(binary.little_endian_u32(bytes[position + native_arm64_image_entry_size + 4..])) }
		if steps != step_offset || length <= 0 || end > table_size || end <= steps
			|| length > (end - steps) / 24 {
			return error('Invalid native arm64 image step table')
		}
		step_end := steps + length * 24
		if properties == 0xffff_ffff {
			if step_end != end { return error('Unexpected native arm64 property table') }
		} else if int(properties) != step_end || end <= step_end
			|| (end - step_end) % (4 * native_property_plan_words) != 0 {
			return error('Invalid native arm64 image property table')
		}
		step_offset = end
	}
	return NativeArm64ImageLayout{count, table_offset}
}

struct NativeArm64Image {
	handle voidptr
	mapping voidptr
	digest string
	count int
}

// Verify the actual bytes the mapper consumes, independently of the index's
// file identity shortcut for dynamic libraries.
fn open_native_arm64_image(path string, expected string, runner string) !NativeArm64Image {
	mut scratch := platform.begin_thread_scratch('LibJS mapped native image')
	defer { scratch.finish() }
	image := open_native_arm64_image_in_workspace(path, expected, runner) or {
		scratch.leave()
		return error_with_code(err.msg().clone(), err.code())
	}
	scratch.leave()
	return NativeArm64Image{...image, digest: image.digest.clone()}
}

fn open_native_arm64_image_in_workspace(path string, expected string, runner string) !NativeArm64Image {
	if os.file_size(path) > native_arm64_image_max_bytes {
		return error('Native arm64 image is too large')
	}
	return map_native_arm64_image(os.read_bytes(path)!, runner, expected: expected)
}

@[params]
struct NativeArm64ImageDigests {
	expected string
	// From the build that owns these bytes, or its byte-identical worker copy.
	prepared string
}

fn map_native_arm64_image(bytes []u8, runner string, digests NativeArm64ImageDigests) !NativeArm64Image {
	$if macos && arm64 {
		if runner == '' { return error('Packaged LibJS arm64 runner is unavailable') }
		layout := native_arm64_image_layout(bytes)!
		digest := if reuse_prepared_arm64_image_digest && digests.prepared != '' && digests.expected == '' {
			digests.prepared
		} else {
			native_cache_digest_bytes(bytes)
		}
		if digests.expected != '' && digest != digests.expected { return error('Native arm64 image digest mismatch') }
		handle := dl.open_opt(runner, dl.rtld_now | dl.rtld_local)!
		dispatch := dl.sym_opt(handle, native_arm64_bulk_dispatch_symbol[1..]) or {
			dl.close(handle)
			return err
		}
		entries := bytes[native_arm64_image_header_size..layout.table_offset]
		tables := bytes[layout.table_offset..]
		mapping := C.vox_libjs_arm64_map(entries.data, u32(layout.count), tables.data, u64(tables.len), dispatch)
		if mapping == unsafe { nil } {
			dl.close(handle)
			return error('Could not map native arm64 code and operands')
		}
		return NativeArm64Image{handle, mapping, digest, layout.count}
	} $else {
		return error('Native arm64 image is unsupported on this platform')
	}
}

// The compiler has released the VM's bytecode by this point. Reconstruct the
// linker inputs from the same immutable rows if the memory mapping fails.
fn split_native_arm64_image(bytes []u8) !([]NativeArm64BulkEntry, NativeBulkTables) {
	layout := native_arm64_image_layout(bytes)!
	mut entries := []NativeArm64BulkEntry{cap: layout.count}
	mut offsets := []int{cap: layout.count * 2}
	for index in 0 .. layout.count {
		position := native_arm64_image_header_size + index * native_arm64_image_entry_size
		length := binary.little_endian_u32(bytes[position..])
		steps := int(binary.little_endian_u32(bytes[position + 4..]))
		raw_properties := binary.little_endian_u32(bytes[position + 8..])
		properties := if raw_properties == 0xffff_ffff { -1 } else { int(raw_properties) }
		entries << NativeArm64BulkEntry{length, steps, properties}
		offsets << steps
		if properties >= 0 { offsets << properties }
	}
	return entries, NativeBulkTables{binary: true, data: bytes[layout.table_offset..].clone(), offsets: offsets}
}

fn native_mapped_entry(mapping voidptr, index int) !NativeEntry {
	$if macos && arm64 {
		if index >= 0 && index < native_batch_receipt_limit {
			symbol := C.vox_libjs_arm64_entry(mapping, u32(index))
			if symbol != unsafe { nil } { return unsafe { NativeEntry(symbol) } }
		}
	}
	return error('Native arm64 image has no entry ${index}')
}

fn close_native_image(handle voidptr, mapping voidptr) {
	$if macos && arm64 {
		if mapping != unsafe { nil } { C.vox_libjs_arm64_unmap(mapping) }
	}
	dl.close(handle)
}
