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
// initial warm-up. With DFG delayed, an earlier baseline than the optimizing
// tier avoids spending the entire warm-up in the interpreter. Leave JITSoon
// and any explicit engine options to the caller.
const browser_baseline_warm_up_threshold = '2500'

// FTL starts ten times later than JavaScriptCore's default (100,000). A
// YouTube load compiled about 1.1 B instructions of FTL code on the JIT
// threads for functions that run only while the page loads; with the later
// threshold the load retires about 1.3 B fewer instructions in total and the
// same on the main thread. Code that stays hot still reaches FTL.
const browser_ftl_warm_up_threshold = '1000000'

// Many page-load functions become hot briefly. Give the baseline code
// more time to run before compiling an optimized version. These three
// DFG thresholds form one policy, so leave the whole group alone if the
// caller tunes any member.
const browser_dfg_warm_up_threshold = '10000'
const jsc_dfg_thresholds = [
	'JSC_thresholdForOptimizeAfterWarmUp',
	'JSC_thresholdForOptimizeAfterLongWarmUp',
	'JSC_thresholdForOptimizeSoon',
]

fn configure_browser_javascript_startup() {
	$if macos {
		if os.getenv_opt('JSC_thresholdForJITAfterWarmUp') == none {
			os.setenv('JSC_thresholdForJITAfterWarmUp', browser_baseline_warm_up_threshold, false)
		}
		if os.getenv_opt('JSC_thresholdForFTLOptimizeAfterWarmUp') == none {
			os.setenv('JSC_thresholdForFTLOptimizeAfterWarmUp', browser_ftl_warm_up_threshold, false)
		}
		for option in jsc_dfg_thresholds {
			if os.getenv_opt(option) != none { return }
		}
		for option in jsc_dfg_thresholds {
			os.setenv(option, browser_dfg_warm_up_threshold, false)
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
