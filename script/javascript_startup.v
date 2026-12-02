module main

import os

const jsc_heap_policy_overrides = [
	'JSC_forceMiniVMMode',
	'JSC_miniVMHeapGrowthFactor',
	'JSC_aggressiveHeapThresholdInMB',
	'JSC_heapGrowthMaxIncrease',
	'JSC_heapGrowthSteepnessFactor',
	'JSC_smallHeapGrowthFactor',
	'JSC_mediumHeapGrowthFactor',
	'JSC_largeHeapGrowthFactor',
	'JSC_smallHeapRAMFraction',
	'JSC_mediumHeapRAMFraction',
	'JSC_useUnlinkedCodeBlockJettisoning',
]

// Short host/bootstrap functions often finish before baseline compilation pays
// for itself. Keep every JIT tier enabled, but give the macOS runtime a longer
// initial warm-up. Explicit engine options continue to belong to the caller.
fn configure_browser_javascript_startup() {
	$if macos {
		if os.getenv_opt('JSC_thresholdForJITAfterWarmUp') == none {
			os.setenv('JSC_thresholdForJITAfterWarmUp', '10000', false)
		}
	}
}

// Choose the compact heap growth and bytecode retirement policy for the
// browser's JavaScriptCore VM. The engine still controls its JIT tiers.
fn configure_browser_javascript_heap() {
	$if macos {
		for option in jsc_heap_policy_overrides {
			if os.getenv_opt(option) != none { return }
		}
		os.setenv('JSC_forceMiniVMMode', 'true', false)
		os.setenv('JSC_miniVMHeapGrowthFactor', '1.10', false)
	}
}
