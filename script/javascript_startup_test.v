module main

import browserjs
import os

fn test_startup_policy_precedes_a_real_javascript_context() {
	$if macos {
		previous := os.getenv_opt('JSC_thresholdForJITAfterWarmUp')
		previous_mini := os.getenv_opt('JSC_forceMiniVMMode')
		previous_growth := os.getenv_opt('JSC_miniVMHeapGrowthFactor')
		defer {
			if value := previous { os.setenv('JSC_thresholdForJITAfterWarmUp', value, true) }
			else { os.unsetenv('JSC_thresholdForJITAfterWarmUp') }
			if value := previous_mini { os.setenv('JSC_forceMiniVMMode', value, true) }
			else { os.unsetenv('JSC_forceMiniVMMode') }
			if value := previous_growth { os.setenv('JSC_miniVMHeapGrowthFactor', value, true) }
			else { os.unsetenv('JSC_miniVMHeapGrowthFactor') }
		}
		os.unsetenv('JSC_thresholdForJITAfterWarmUp')
		configure_browser_javascript_startup()
		configure_browser_javascript_heap()
		assert os.getenv('JSC_thresholdForJITAfterWarmUp') == '10000'
		mut runtime := browserjs.Runtime.create()
		defer { runtime.close() }
		assert runtime.evaluate_host('(()=>{let n=0;for(let i=0;i<100000;i++)n+=i;return n})()')! == '4999950000'
		assert runtime.evaluate_host('new Intl.DateTimeFormat("en-US",{timeZone:"Europe/Paris"}).resolvedOptions().timeZone')! == 'Europe/Paris'
		assert runtime.evaluate_host('new WebAssembly.Instance(new WebAssembly.Module(Uint8Array.of(0,97,115,109,1,0,0,0))) instanceof WebAssembly.Instance')! == 'true'
	}
}

fn test_startup_warmup_preserves_explicit_engine_options() {
	$if macos {
		previous := os.getenv_opt('JSC_thresholdForJITAfterWarmUp')
		defer {
			if value := previous { os.setenv('JSC_thresholdForJITAfterWarmUp', value, true) }
			else { os.unsetenv('JSC_thresholdForJITAfterWarmUp') }
		}
		for value in ['500', '2000', '10000', ''] {
			os.setenv('JSC_thresholdForJITAfterWarmUp', value, true)
			configure_browser_javascript_startup()
			assert os.getenv_opt('JSC_thresholdForJITAfterWarmUp')? == value
		}
	}
}

fn test_browser_javascript_heap_defaults_to_mini_vm_without_overriding_policy() {
	$if macos {
		previous := os.environ()
		defer {
			for option in jsc_heap_policy_overrides {
				if value := previous[option] { os.setenv(option, value, true) }
				else { os.unsetenv(option) }
			}
		}
		for option in jsc_heap_policy_overrides {
			os.unsetenv(option)
		}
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
