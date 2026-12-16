module main

import browserjs
import os

fn restore_jsc_startup_options(previous map[string]string) {
	mut options := jsc_dfg_thresholds.clone()
	options << ['JSC_thresholdForJITAfterWarmUp', 'JSC_thresholdForJITSoon',
		'JSC_thresholdForFTLOptimizeAfterWarmUp',
		'JSC_forceMiniVMMode', 'JSC_miniVMHeapGrowthFactor']
	for option in options {
		if value := previous[option] { os.setenv(option, value, true) }
		else { os.unsetenv(option) }
	}
}

fn test_startup_policy_precedes_a_real_javascript_context() {
	$if macos {
		previous := os.environ()
		defer { restore_jsc_startup_options(previous) }
		for option in jsc_dfg_thresholds { os.unsetenv(option) }
		os.unsetenv('JSC_thresholdForJITAfterWarmUp')
		os.unsetenv('JSC_thresholdForJITSoon')
		os.unsetenv('JSC_thresholdForFTLOptimizeAfterWarmUp')
		configure_browser_javascript_startup()
		configure_browser_javascript_heap()
		assert os.getenv('JSC_thresholdForJITAfterWarmUp') == '2500'
		assert os.getenv_opt('JSC_thresholdForJITSoon') == none
		assert os.getenv('JSC_thresholdForFTLOptimizeAfterWarmUp') == '1000000'
		for option in jsc_dfg_thresholds {
			assert os.getenv_opt(option)? == '10000'
		}
		mut runtime := browserjs.Runtime.create()
		defer { runtime.close() }
		assert runtime.evaluate_host('(()=>{let n=0;for(let i=0;i<100000;i++)n+=i;return n})()')! == '4999950000'
		assert runtime.evaluate_host('new Intl.DateTimeFormat("en-US",{timeZone:"Europe/Paris"}).resolvedOptions().timeZone')! == 'Europe/Paris'
		assert runtime.evaluate_host('new WebAssembly.Instance(new WebAssembly.Module(Uint8Array.of(0,97,115,109,1,0,0,0))) instanceof WebAssembly.Instance')! == 'true'
	}
}

fn test_partial_dfg_override_preserves_the_callers_thresholds() {
	$if macos {
		previous := os.environ()
		defer { restore_jsc_startup_options(previous) }
		for explicit in jsc_dfg_thresholds {
			for option in jsc_dfg_thresholds { os.unsetenv(option) }
			os.setenv(explicit, '5000', true)
			configure_browser_javascript_startup()
			for option in jsc_dfg_thresholds {
				if option == explicit { assert os.getenv_opt(option)? == '5000' }
				else { assert os.getenv_opt(option) == none }
			}
		}
	}
}

fn test_startup_warmup_preserves_explicit_engine_options() {
	$if macos {
		previous := os.environ()
		defer { restore_jsc_startup_options(previous) }
		for value in ['500', '2000', '10000', ''] {
			os.setenv('JSC_thresholdForJITSoon', '50', true)
			os.setenv('JSC_thresholdForJITAfterWarmUp', value, true)
			os.setenv('JSC_thresholdForFTLOptimizeAfterWarmUp', value, true)
			configure_browser_javascript_startup()
			assert os.getenv_opt('JSC_thresholdForJITAfterWarmUp')? == value
			assert os.getenv_opt('JSC_thresholdForJITSoon')? == '50'
			assert os.getenv_opt('JSC_thresholdForFTLOptimizeAfterWarmUp')? == value
		}
	}
}

fn test_browser_javascript_heap_keeps_the_ordinary_policy_unless_mini_vm_is_requested() {
	$if macos {
		previous := os.environ()
		defer {
			for option in jsc_heap_policy_overrides {
				if value := previous[option] { os.setenv(option, value, true) }
				else { os.unsetenv(option) }
			}
			if value := previous['VOX_JSC_MINI_VM_GROWTH'] { os.setenv('VOX_JSC_MINI_VM_GROWTH', value, true) }
			else { os.unsetenv('VOX_JSC_MINI_VM_GROWTH') }
		}
		for option in jsc_heap_policy_overrides {
			os.unsetenv(option)
		}
		// The ordinary generational policy is the default, and 0 keeps it.
		for growth in ['', '0'] {
			os.setenv('VOX_JSC_MINI_VM_GROWTH', growth, true)
			configure_browser_javascript_heap()
			assert os.getenv_opt('JSC_forceMiniVMMode') == none
			assert os.getenv_opt('JSC_miniVMHeapGrowthFactor') == none
		}
		// A requested compact heap uses that growth factor.
		os.setenv('VOX_JSC_MINI_VM_GROWTH', '1.10', true)
		configure_browser_javascript_heap()
		assert os.getenv_opt('JSC_forceMiniVMMode')? == 'true'
		assert os.getenv_opt('JSC_miniVMHeapGrowthFactor')? == '1.10'
		os.unsetenv('JSC_forceMiniVMMode')
		os.unsetenv('JSC_miniVMHeapGrowthFactor')

		for option in jsc_heap_policy_overrides {
			os.setenv(option, '0', true)
			configure_browser_javascript_heap()
			assert os.getenv_opt(option)? == '0'
			if option != 'JSC_forceMiniVMMode' {
				assert os.getenv_opt('JSC_forceMiniVMMode') == none
			}
			if option != 'JSC_miniVMHeapGrowthFactor' {
				assert os.getenv_opt('JSC_miniVMHeapGrowthFactor') == none
			}
			os.unsetenv(option)
		}
		os.setenv('JSC_forceMiniVMMode', 'false', true)
		configure_browser_javascript_heap()
		assert os.getenv_opt('JSC_forceMiniVMMode')? == 'false'
	}
}
