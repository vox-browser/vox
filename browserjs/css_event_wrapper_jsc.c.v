module browserjs

import dom
import css

// CSS TransitionEvent and AnimationEvent are dispatched as base Events that
// carry their members; script sees them through the realm's TransitionEvent
// and AnimationEvent interfaces.
pub fn (mut runtime Runtime) install_css_event_wrappers() ! {
	owner := voidptr(&runtime)
	runtime.install_event_wrapper_provider(EventWrapperProvider{
		owner:  owner
		create: fn [owner] (event &dom.Event) !voidptr {
			members := event.css_event_members_
			if members == unsafe { nil } { return unsafe { nil } }
			name := match event.interface_ {
				.transition_event { 'TransitionEvent' }
				.animation_event { 'AnimationEvent' }
				else { return unsafe { nil } }
			}
			mut runtime := unsafe { &Runtime(owner) }
			global := C.JSContextGetGlobalObject(runtime.context)
			constructor := runtime.binding_property(global, name)!
			if !C.JSValueIsObject(runtime.context, constructor) { return unsafe { nil } }
			prototype := runtime.binding_property(constructor, 'prototype')!
			adopt := runtime.binding_property(global, '__compactAdoptEventMembers')!
			if !C.JSValueIsObject(runtime.context, adopt) { return unsafe { nil } }
			events := runtime.event_binding()!
			wrapper := runtime.call_javascript_function(events.factory, C.vox_jsc_JSValueMakeUndefined(runtime.context),
				[runtime.binding_string('event'), prototype])!
			mut animation_wrapper := C.vox_jsc_JSValueMakeNull(runtime.context)
			if animation := members.animation {
				mut wrapper_name := ''
				mut animation_name := ''
				mut animation_play_state := ''
				mut animation_effect := ?&css.KeyframeEffect(none)
				if animation.concrete_handle_ != unsafe { nil } {
					if event.interface_ == .transition_event && animation.concrete_kind_ == .css_transition {
						transition := unsafe { &css.CSSTransition(animation.concrete_handle_) }
						wrapper_name = '__compactWrapCSSTransition'
						animation_name = transition.transition_property()
						animation_play_state = transition.play_state_.str()
						animation_effect = transition.effect()
					} else if event.interface_ == .animation_event && animation.concrete_kind_ == .css_animation {
						css_animation := unsafe { &css.CSSAnimation(animation.concrete_handle_) }
						wrapper_name = '__compactWrapCSSAnimation'
						animation_name = css_animation.animation_name()
						animation_play_state = css_animation.play_state_.str()
						animation_effect = css_animation.effect()
					}
				}
				if wrapper_name != '' {
					wrap := runtime.binding_property(global, wrapper_name)!
					if C.JSValueIsObject(runtime.context, wrap) {
						mut target_wrapper := C.vox_jsc_JSValueMakeNull(runtime.context)
						if effect := animation_effect {
							if target := effect.target_ {
								target_wrapper = runtime.javascript_event_target(unsafe { &dom.EventTarget(target.element().as_node()) }, none)!
							}
						}
						animation_wrapper = runtime.call_javascript_function(wrap, C.vox_jsc_JSValueMakeUndefined(runtime.context), [
							runtime.binding_string('__css_${u64(animation.concrete_handle_):x}'),
							runtime.binding_string(animation_name),
							runtime.binding_string(animation_play_state),
							target_wrapper,
							runtime.binding_string(members.pseudo_element),
						])!
					}
				}
			}
			runtime.call_javascript_function(adopt, C.vox_jsc_JSValueMakeUndefined(runtime.context), [
				wrapper,
				runtime.binding_string(members.name),
				C.vox_jsc_JSValueMakeNumber(runtime.context, members.elapsed_time),
				runtime.binding_string(members.pseudo_element),
				animation_wrapper,
			])!
			return wrapper
		}
	})!
}
