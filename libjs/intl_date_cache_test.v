// SPDX-License-Identifier: BSD-2-Clause
module libjs

fn intl_cache_eval(mut vm VM, source string) !string {
	mut script := Script.parse(source, vm.realm(), 'intl-date-cache.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{max_instructions: 300000})!.as_string().str()
}

fn test_repeated_date_formats_reuse_selected_patterns_and_zones() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	source := '[new Intl.DateTimeFormat("en-US",{month:"short",day:"numeric",year:"numeric",timeZone:"UTC"}).format(0),
		new Intl.DateTimeFormat("en-US",{month:"short",day:"numeric",year:"numeric",timeZone:"UTC",timeZoneName:"short"}).format(0),
		new Intl.DateTimeFormat("en-US",{hour:"numeric",minute:"2-digit",timeZone:"UTC"}).format(0),
		new Intl.DateTimeFormat("en-US",{hour:"numeric",minute:"2-digit",hour12:false,timeZone:"UTC"}).format(0)].join("|")'
	first := intl_cache_eval(mut vm, source)!
	patterns := vm.realm().intl_date_patterns.len
	assert patterns > 0 && vm.realm().intl_time_zone_locations.len > 0
	// The cached lists come back as copies: appending a zone name to one
	// format leaves the next format of the same fields unchanged.
	assert intl_cache_eval(mut vm, source)! == first
	assert vm.realm().intl_date_patterns.len == patterns
	assert first.starts_with('Jan 1, 1970|Jan 1, 1970') && first.ends_with('UTC|12:00 AM|00:00')
	local := intl_cache_eval(mut vm, 'new Date(0).toLocaleString("en-US") === new Date(0).toLocaleString("en-US") ? "same" : "different"')!
	assert local == 'same'
	assert 'Local' in vm.realm().intl_time_zone_locations
}
