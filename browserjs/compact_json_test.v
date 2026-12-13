module browserjs

import rand
import time
import x.json2

fn compact_json_test_string(seed int) string {
	pieces := ['', 'plain', 'a"b', 'back\\slash', 'tab\t', 'line\n', 'é', '😀', 'Ελληνικά',
		[u8(0x01)].bytestr(), [u8(0xed), 0xa0, 0x80].bytestr(), 'Z', 'aa', 'a', '_', '-']
	return pieces[seed % pieces.len] + pieces[(seed / pieces.len) % pieces.len]
}

fn compact_json_test_value(depth int) json2.Any {
	kind := rand.intn(if depth > 3 { 13 } else { 15 }) or { 0 }
	return match kind {
		0 { json2.Any(compact_json_test_string(rand.intn(1000) or { 0 })) }
		1 { json2.Any(rand.intn(2) or { 0 } == 1) }
		2 { json2.Any(json2.Null{}) }
		3 { json2.Any(rand.intn(1000000) or { 0 } - 500000) }
		4 { json2.Any(i64(rand.i64())) }
		5 { json2.Any(rand.f64() * 1000.0 - 500.0) }
		6 { json2.Any(f64(rand.intn(100) or { 0 })) }
		7 { json2.Any(f32(rand.f32())) }
		8 { json2.Any(u64(rand.u64())) }
		9 { json2.Any(u8(rand.intn(256) or { 0 })) }
		10 { json2.Any(i16(rand.intn(60000) or { 0 } - 30000)) }
		11 { json2.Any(u32(rand.u32())) }
		12 { json2.Any(-0.0) }
		13 {
			mut items := []json2.Any{}
			for _ in 0 .. rand.intn(5) or { 0 } { items << compact_json_test_value(depth + 1) }
			json2.Any(items)
		}
		else {
			mut object := map[string]json2.Any{}
			for _ in 0 .. rand.intn(7) or { 0 } {
				object[compact_json_test_string(rand.intn(1000) or { 0 })] = compact_json_test_value(depth + 1)
			}
			json2.Any(object)
		}
	}
}

// Compact replies switch from json2.encode to this writer; it must keep the
// exact bytes for every value json2.Any can hold.
fn test_compact_json_matches_json2_encoding() {
	rand.seed([u32(7), 11])
	for _ in 0 .. 4000 {
		value := compact_json_test_value(0)
		assert encode_compact_json(value) == json2.encode(value)
		if value is map[string]json2.Any {
			assert encode_compact_json_object(value) == json2.encode(value)
		}
	}
	for value in [json2.Any(f64(1e21)), json2.Any(1e-7), json2.Any(f64(2.5)), json2.Any(f32(0.1)),
		json2.Any(time.unix(1700000000)), json2.Any(u64(18446744073709551615)),
		json2.Any(map[string]json2.Any{}), json2.Any([]json2.Any{})] {
		assert encode_compact_json(value) == json2.encode(value)
	}
}
