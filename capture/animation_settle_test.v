module main

import animations
import dom
import html
import math

fn settle_test_animation(iterations f64) !&animations.Animation {
	mut animatable := animations.Animatable.new(none)
	return animatable.animate([
		animations.BaseKeyframe{
			offset: 0
			properties: {
				'opacity': '0'
			}
		},
		animations.BaseKeyframe{
			offset: 1
			properties: {
				'opacity': '0.3'
			}
		},
	], animations.KeyframeAnimationOptions{
		KeyframeEffectOptions: animations.KeyframeEffectOptions{
			timing: animations.OptionalEffectTiming{
				duration:   animations.IterationDuration(200.0)
				iterations: iterations
			}
		}
	})
}

// A fade such as YouTube's consent backdrop holds the capture; an infinite
// spinner or a cancelled animation does not.
fn test_only_running_finite_animations_hold_the_capture() {
	mut fade := settle_test_animation(1)!
	assert capture_animation_holds_capture(fade)
	fade.cancel()
	assert !capture_animation_holds_capture(fade)
	spinner := settle_test_animation(math.inf(1))!
	assert !capture_animation_holds_capture(spinner)
}

// The capture runs two further rendering updates, then stops waiting; the
// whole settle is capped.
fn test_settle_waits_for_two_rendering_updates_and_is_capped() {
	previous := capture_settle_animations
	defer {
		capture_settle_animations = previous
		capture_animation_settle = CaptureAnimationSettle{}
	}
	mut document := html.parse_document_with_url('<!doctype html><body>settle</body>', dom.URL{value: 'https://settle.example/'})
	_ = html.WindowModel.create_top_level(document, none, 'capture-settle')!
	capture_settle_animations = false
	assert capture_animation_settle_reason(document) == ''
	capture_settle_animations = true
	assert capture_animation_settle_reason(document) == 'settling animation frames'
	assert capture_settles_animations(document)
	// Two rendering updates have run since the page became ready.
	capture_animation_settle.updates -= 2
	assert capture_animation_settle_reason(document) == ''
	capture_animation_settle.updates += 2
	assert capture_animation_settle_reason(document) == 'settling animation frames'
	capture_animation_settle.started_ns -= capture_settle_limit_ns
	assert capture_animation_settle_reason(document) == ''
}
