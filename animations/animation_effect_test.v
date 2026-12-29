module animations

import dom
import html
import math

fn test_animation_effect_timing_validation_and_computed_timing() {
	mut effect := AnimationEffect.new()
	effect.update_timing(OptionalEffectTiming{
		delay:           100
		end_delay:       50
		fill:            .both
		iteration_start: 0.25
		iterations:      2
		duration:        IterationDuration(500.0)
		direction:       .alternate
		easing:          'ease-in'
	})!
	timing := effect.get_timing()
	assert timing.delay == 100
	assert timing.end_delay == 50
	assert timing.fill == .both
	assert timing.iterations == 2
	assert timing.easing == 'ease-in'
	assert effect.active_duration().value == 1000
	assert effect.end_time().value == 1150

	if _ := effect.update_timing(OptionalEffectTiming{ iteration_start: -1 }) {
		assert false
	} else {
		assert err.msg() == 'Invalid iteration start value'
	}
	if _ := effect.update_timing(OptionalEffectTiming{ iterations: math.nan() }) {
		assert false
	} else {
		assert err.msg() == 'Invalid iteration count value'
	}
	if _ := effect.update_timing(OptionalEffectTiming{ duration: IterationDuration('1s') }) {
		assert false
	} else {
		assert err.msg() == 'Invalid duration value'
	}
	if _ := effect.update_timing(OptionalEffectTiming{ easing: 'not-an-easing' }) {
		assert false
	} else {
		assert err.msg() == 'Invalid easing function'
	}
}

fn test_animation_effect_phase_iteration_and_direction() {
	mut timeline := AnimationTimeline.new()
	timeline.set_current_time(TimeValue.milliseconds(0))
	mut effect := AnimationEffect.new()
	effect.update_timing(OptionalEffectTiming{
		fill:       .both
		iterations: 2
		duration:   IterationDuration(1000.0)
		direction:  .alternate
	})!
	mut animation := Animation.create(effect, timeline)

	animation.set_current_time(TimeValue.milliseconds(-10))!
	assert effect.phase() == .before
	assert (effect.active_time() or { TimeValue.milliseconds(-1) }).value == 0

	animation.set_current_time(TimeValue.milliseconds(250))!
	assert effect.phase() == .active
	assert (effect.current_iteration() or { -1.0 }) == 0
	assert (effect.simple_iteration_progress() or { -1.0 }) == 0.25
	assert (effect.directed_progress() or { -1.0 }) == 0.25

	animation.set_current_time(TimeValue.milliseconds(1250))!
	assert (effect.current_iteration() or { -1.0 }) == 1
	assert effect.current_direction() == .backwards
	assert (effect.directed_progress() or { -1.0 }) == 0.75

	animation.set_current_time(TimeValue.milliseconds(2000))!
	assert effect.phase() == .after
	assert (effect.simple_iteration_progress() or { -1.0 }) == 1
	assert (effect.current_iteration() or { -1.0 }) == 1
}

fn test_progress_timeline_rejects_infinite_iterations_before_changing_timing() {
	mut effect := AnimationEffect.new()
	mut animation := Animation.create(effect, new_scroll_timeline(.block))
	effect.update_timing(OptionalEffectTiming{ iterations: 2, delay: 25 })!
	if _ := effect.update_timing(OptionalEffectTiming{ iterations: math.inf(1), delay: 50 }) {
		assert false
	} else {
		assert err.msg().contains('progress-based timeline')
	}
	assert effect.get_timing().iterations == 2
	assert effect.get_timing().delay == 25
	animation.set_timeline(AnimationTimeline.new())
	effect.update_timing(OptionalEffectTiming{ iterations: math.inf(1) })!
	assert math.is_inf(effect.get_timing().iterations, 1)
}

fn test_progress_timeline_normalizes_timing_to_percentages() {
	mut timeline := new_scroll_timeline(.block)
	timeline.set_current_time(TimeValue.percentage(25))
	mut effect := AnimationEffect.new()
	effect.update_timing(OptionalEffectTiming{
		delay:      100
		end_delay:  100
		iterations: 2
		duration:   IterationDuration(400.0)
	})!
	_ = Animation.create(effect, timeline)
	assert effect.start_delay_.type_ == .percentage
	assert effect.start_delay_.value == 10
	assert effect.iteration_duration_.value == 40
	assert effect.end_delay_.value == 10
}

fn test_animation_effect_forwards_realm_and_style_updates_to_its_animation() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_browsing_context(&dom.BrowsingContext{})
	_ := html.WindowModel.create_top_level(document, none, 'effect-global')!
	target := document.create_element('div')!
	mut effect := KeyframeEffect.create()
	effect.set_target(target)
	preparation_generation := effect.animation_preparation_generation()
	mut timeline := new_document_timeline(document, 0, 0)
	mut animation := Animation.create(effect.as_animation_effect(), timeline)
	animation.set_owning_element(dom.AbstractElement.new(target, none))
	assert effect.animation_preparation_generation() > preparation_generation

	global_object := effect.AnimationEffect.relevant_global_impl() or {
		panic('missing relevant global')
	}
	assert global_object == (animation.relevant_global_impl() or { panic('missing animation global') })
	document.set_needs_animated_style_update()
	assert document.element_needs_style_update(target)
	effect.AnimationEffect.update_style_if_needed()
	assert !document.element_needs_style_update(target)
}
