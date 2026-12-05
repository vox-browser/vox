module libjs

import os
import platform

const empty_identifier_name = &Utf16String{}
const parser_name_array_walk = os.getenv('VOX_LIBJS_PARSER_NAME_ARRAY_WALK') == '1'

// Identifier names interned per parse. Every occurrence of a name shares one
// copy of its code units and its UTF-8 key for the scope collector's maps, so
// an identifier no longer copies its name and converts it to UTF-8 again.
// Names are never modified after parsing.
struct InternedName {
	text &Utf16String = empty_identifier_name
	key  string
}

struct ParserNames {
mut:
	entries []InternedName
	// Open addressing: entry index + 1, 0 when empty; a power-of-two length.
	slots []u32
}

@[direct_array_access]
fn parser_name_hash(units []u16) u64 {
	if parser_name_array_walk {
		mut hash := utf16_lookup_hash_offset
		for unit in units {
			hash = (hash ^ u64(unit)) * 1099511628211
		}
		return hash
	}
	return utf16_fnv1a(unsafe { &u16(units.data) }, units.len)
}

// The entry by value: a later intern() may reallocate the entry list.
@[direct_array_access]
fn (mut names ParserNames) intern(units []u16) InternedName {
	if names.slots.len == 0 {
		names.slots = []u32{len: 256}
	}
	mask := u64(names.slots.len - 1)
	mut slot := int(parser_name_hash(units) & mask)
	for {
		entry := names.slots[slot]
		if entry == 0 {
			break
		}
		candidate := &names.entries[int(entry) - 1]
		if candidate.text.count == units.len
			&& utf16_spans_equal(candidate.text.units, unsafe { &u16(units.data) }, units.len) {
			return *candidate
		}
		slot = int((u64(slot) + 1) & mask)
	}
	// Executables and environments keep sharing these units after
	// release_syntax() frees the parse arena; the UTF-8 key is parse-only.
	persistent := platform.enter_persistent()
	text := ast_text(Utf16String.from_slice(units))
	platform.leave_persistent(persistent)
	names.entries << InternedName{
		text: text
		key:  string_from_utf16_lossy(units)
	}
	index := names.entries.len - 1
	names.slots[slot] = u32(index + 1)
	if names.entries.len * 2 > names.slots.len {
		names.grow()
	}
	return names.entries[index]
}

@[direct_array_access]
fn (mut names ParserNames) grow() {
	mut slots := []u32{len: names.slots.len * 2}
	mask := u64(slots.len - 1)
	for index, entry in names.entries {
		mut slot := int(parser_name_hash(entry.text.as_slice()) & mask)
		for slots[slot] != 0 {
			slot = int((u64(slot) + 1) & mask)
		}
		slots[slot] = u32(index + 1)
	}
	names.slots = slots
}
