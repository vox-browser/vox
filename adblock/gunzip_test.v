module adblock

import compress.deflate
import hash.crc32
import os

// The bundled engine source and snapshot metadata are single gzip members that
// V inflates; their CRC-32, declared size and exact extent are all checked.
fn test_gunzip_single_member_checks_crc_size_and_extent() {
	text := 'adblock engine source '.repeat(500).bytes()
	member := deflate.compress_gzip(text)!
	assert gunzip_single_member(member)! == text
	mut corrupt := member.clone()
	corrupt[corrupt.len - 8] ^= 1
	if _ := gunzip_single_member(corrupt) { assert false } else { assert err.msg().contains('crc32') }
	corrupt = member.clone()
	corrupt[corrupt.len - 4] ^= 1
	if _ := gunzip_single_member(corrupt) { assert false } else { assert err.msg().contains('size') }
	mut doubled := member.clone()
	doubled << member
	if _ := gunzip_single_member(doubled) { assert false }
	if _ := gunzip_single_member(member[..12]) { assert false }
}

fn test_bundled_gzip_assets_inflate_in_v() {
	source := decompress_engine_source(os.read_bytes(os.join_path(@DIR, 'engine.js.gz'))!)!
	assert source.len > 100_000
	metadata := gunzip_single_member(os.read_bytes(os.join_path(@DIR, 'engine.snapshot.json.gz'))!)!
	assert metadata.len > 0 && metadata[0] == `{`
}

// A gzip member of stored deflate blocks, `block` bytes each, as Node's
// gzipSync writes at level 0.
fn stored_gzip_member(text []u8, block int) []u8 {
	mut member := [u8(0x1f), 0x8b, 8, 0, 0, 0, 0, 0, 0, 3]
	mut offset := 0
	for {
		length := if text.len - offset < block { text.len - offset } else { block }
		final := offset + length == text.len
		member << u8(if final { 1 } else { 0 })
		member << [u8(length & 0xff), u8(length >> 8), u8(~length & 0xff), u8((~length >> 8) & 0xff)]
		member << text[offset..offset + length]
		offset += length
		if final { break }
	}
	checksum := crc32.sum(text)
	for shift in [0, 8, 16, 24] { member << u8(checksum >> u32(shift)) }
	for shift in [0, 8, 16, 24] { member << u8(u32(text.len) >> u32(shift)) }
	return member
}

// The bundled members are stored: the worker copies their blocks instead of
// inflating them, with the same CRC-32, size and extent checks.
fn test_stored_gzip_members_copy_blocks_with_the_same_checks() {
	text := 'stored adblock engine source '.repeat(5000).bytes()
	member := stored_gzip_member(text, 65535)
	raw := member[10..member.len - 8]
	assert copy_stored_deflate_blocks(raw, text.len)? == text
	assert gunzip_single_member(member)! == text
	assert gunzip_single_member(stored_gzip_member(text, 4096))! == text
	assert gunzip_single_member(stored_gzip_member([]u8{}, 65535))!.len == 0
	mut corrupt := member.clone()
	corrupt[corrupt.len - 8] ^= 1
	if _ := gunzip_single_member(corrupt) { assert false } else { assert err.msg().contains('crc32') }
	corrupt = member.clone()
	corrupt[20] ^= 1
	if _ := gunzip_single_member(corrupt) { assert false } else { assert err.msg().contains('crc32') }
	// A length that disagrees with its complement is left to vlib, which rejects it.
	corrupt = member.clone()
	corrupt[11] ^= 1
	assert copy_stored_deflate_blocks(corrupt[10..corrupt.len - 8], text.len) == none
	if _ := gunzip_single_member(corrupt) { assert false }
	// Declared sizes and the stream extent are exact.
	assert copy_stored_deflate_blocks(raw, text.len - 1) == none
	corrupt = member.clone()
	corrupt[corrupt.len - 4] ^= 1
	if _ := gunzip_single_member(corrupt) { assert false } else { assert err.msg().contains('size') }
	mut trailing := raw.clone()
	trailing << u8(0)
	assert copy_stored_deflate_blocks(trailing, text.len) == none
	// Compressed members still inflate in V.
	assert copy_stored_deflate_blocks(deflate.compress_gzip(text)![10..], text.len) == none
	for name in ['engine.js.gz', 'engine.snapshot.json.gz'] {
		bundled := os.read_bytes(os.join_path(@DIR, name))!
		header := deflate.validate_gzip_header(bundled)!
		declared := int(u32(bundled[bundled.len - 4]) | (u32(bundled[bundled.len - 3]) << 8) | (u32(bundled[bundled.len - 2]) << 16) | (u32(bundled[bundled.len - 1]) << 24))
		assert copy_stored_deflate_blocks(bundled[header.payload_start..bundled.len - 8], declared) != none, '${name} is not stored'
	}
}
