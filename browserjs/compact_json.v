module browserjs

import strings
import time
import x.json2

// Compact DOM replies are json2.Any trees. json2.encode handles them through
// generic sum-type dispatch, clones every map key, and sorts through a
// comparator closure. That encoding was a third or more of common binding
// calls (setAttribute, createElement, attribute reads). This writes the same
// bytes: object keys in json2's bytewise order, strings with json2's escaping,
// and numbers, times and every non-plain string through json2 itself.
pub fn encode_compact_json(value json2.Any) string {
	mut out := strings.new_builder(128)
	write_compact_json_any(mut out, value)
	return out.str()
}

// encode_compact_json for a map, as json2.encode(map) would write it.
pub fn encode_compact_json_object(value map[string]json2.Any) string {
	mut out := strings.new_builder(128)
	write_compact_json_object(mut out, value)
	return out.str()
}

pub fn write_compact_json_any(mut out strings.Builder, value json2.Any) {
	match value {
		string {
			write_compact_json_string(mut out, value)
		}
		bool {
			out.write_string(if value { 'true' } else { 'false' })
		}
		json2.Null {
			out.write_string('null')
		}
		map[string]json2.Any {
			write_compact_json_object(mut out, value)
		}
		[]json2.Any {
			out.write_u8(`[`)
			for index, item in value {
				if index > 0 { out.write_u8(`,`) }
				write_compact_json_any(mut out, item)
			}
			out.write_u8(`]`)
		}
		int {
			out.write_decimal(i64(value))
		}
		i64 {
			out.write_decimal(value)
		}
		i32 {
			out.write_decimal(i64(value))
		}
		i16 {
			out.write_decimal(i64(value))
		}
		i8 {
			out.write_decimal(i64(value))
		}
		u8 {
			out.write_decimal(i64(value))
		}
		u16 {
			out.write_decimal(i64(value))
		}
		u32 {
			out.write_decimal(i64(value))
		}
		u64 {
			out.write_string(json2.encode(value))
		}
		f64 {
			out.write_string(json2.encode(value))
		}
		f32 {
			out.write_string(json2.encode(value))
		}
		time.Time {
			out.write_string(json2.encode(value))
		}
	}
}

pub fn write_compact_json_object(mut out strings.Builder, value map[string]json2.Any) {
	mut keys := value.keys()
	keys.sort()
	out.write_u8(`{`)
	for index, key in keys {
		if index > 0 { out.write_u8(`,`) }
		write_compact_json_string(mut out, key)
		out.write_u8(`:`)
		write_compact_json_any(mut out, value[key] or { json2.Any(json2.Null{}) })
	}
	out.write_u8(`}`)
}
