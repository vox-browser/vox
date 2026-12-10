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

// The browser's JavaScriptCore VM keeps the engine's ordinary generational
// heap policy. The compact Mini VM policy (VOX_JSC_MINI_VM_GROWTH=FACTOR, for
// example 1.10) saves memory, but every Mini VM collection is a full one: a
// YouTube load ran 26-35 full collections that each re-marked a ~105 MB heap
// to free under 1 MB, against 8 mostly eden collections, and used about 40%
// more CPU for about 100 MiB less peak memory. Setting the JSC_ variables in
// the launch environment is not equivalent; use this variable instead.
// Explicit JSC_ heap policy settings still take precedence.
fn configure_browser_javascript_heap() {
	$if macos {
		for option in jsc_heap_policy_overrides {
			if os.getenv_opt(option) != none { return }
		}
		growth := os.getenv('VOX_JSC_MINI_VM_GROWTH')
		if growth == '' || growth == '0' { return }
		os.setenv('JSC_forceMiniVMMode', 'true', false)
		os.setenv('JSC_miniVMHeapGrowthFactor', growth, false)
	}
}
