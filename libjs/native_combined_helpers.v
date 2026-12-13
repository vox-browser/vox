module libjs

import os
import strings

const use_native_combined_helpers = os.getenv('VOX_LIBJS_NATIVE_COMBINED_HELPERS') != '0'
const native_combined_first_property = 2
const native_combined_max_properties = 256 - native_combined_first_property

// A route of zero is a native instruction, one calls the VM step, and the
// remaining byte values index this function's property plans. A failed fast
// instruction may enter the loop at route zero and take one VM step first.
// A nonsequential result must return to the VM with the original next PC.
const native_combined_helper_steps = 'static int combined_helper_steps(void *state,Slow slow,PropertyRead property,
 const uint32_t plans[][${native_property_plan_words}],const unsigned char routes[],uint32_t *next) {
 do {
  uint32_t current=*next;
  unsigned char route=routes[current];
  *next=route>=${native_combined_first_property} ? property(state,(void*)plans[route-${native_combined_first_property}]) : slow(state,current);
  if(*next!=current+1) return 0;
 } while(routes[*next]);
 return 1;
}'

fn write_native_combined_routes(mut source strings.Builder, routes &strings.Builder, property_table string) {
	source.writeln('static const unsigned char helper_routes[]=')
	for offset := 0; offset < routes.len; offset += native_word_literal_chunk_bytes {
		limit := offset + native_word_literal_chunk_bytes
		end := if limit < routes.len { limit } else { routes.len }
		source.write_byte(34)
		for index in offset .. end {
			write_native_literal_byte(mut source, unsafe { (&u8(routes.data))[index] })
		}
		source.writeln('"')
	}
	// The string terminator covers the bytecode-end position.
	source.writeln('; fallback: if(combined_helper_steps(state,slow,property,${property_table},helper_routes,&next)) goto dispatch; return next;')
}
