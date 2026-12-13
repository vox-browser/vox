// Copyright (c) 2018-2026, Ladybird contributors
//
// SPDX-License-Identifier: BSD-2-Clause

// Translation of HTMLImageElement.{h,cpp}. Fetching/decoding is supplied by a
// host hook; source selection, request state, dimensions, promises, events,
// animation state, lazy-size rules, and request replacement live here.
@[has_globals]
module html

import aria
import css
import dom
import platform
import webidl
import os

// Same-binary control: every animation frame lays the image out again.
const relayout_on_every_image_decode = os.getenv('VOX_RELAYOUT_ON_EVERY_IMAGE_DECODE') != ''

pub enum ImageLoadingAttribute {
	eager
	lazy
}

pub type HTMLImageFetchHook = fn (dom.URL) !DecodedImageData

// The owning thread supplies the completion after network I/O, without
// changing the image's pending state into a spurious decode failure.
pub type HTMLImageFetchCompletion = fn (?DecodedImageData)

pub type HTMLImageAsyncFetchHook = fn (dom.URL, HTMLImageFetchCompletion)

// These hooks receive the requesting model instead of capturing it, so one
// embedder hook serves every image. A closure installed per image stays
// registered with the image it captured after that image's document is gone.
pub type HTMLImageModelFetchHook = fn (&HTMLImageElementModel, dom.URL) !DecodedImageData

// The hook owns the completion: it calls it at most once, then releases it.
pub type HTMLImageModelAsyncFetchHook = fn (&HTMLImageElementModel, dom.URL, HTMLImageFetchCompletion)

@[heap]
struct BatchingDispatcher {
mut:
	queue     []&Task
	scheduled bool
}

__global html_image_batching_dispatcher &BatchingDispatcher

fn process_image_batch() {
	mut dispatcher := batching_dispatcher()
	dispatcher.process()
}

fn batching_dispatcher() &BatchingDispatcher {
	if html_image_batching_dispatcher == unsafe { nil } {
		persistent := platform.enter_persistent()
		html_image_batching_dispatcher = &BatchingDispatcher{}
		platform.leave_persistent(persistent)
	}
	return html_image_batching_dispatcher
}

fn (mut dispatcher BatchingDispatcher) enqueue(callback fn ()) {
	dispatcher.enqueue_for_document(none, callback)
}

fn (mut dispatcher BatchingDispatcher) enqueue_for_document(document ?&dom.Document, callback fn ()) {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	dispatcher.queue << Task.create(.networking, document, callback)
	if dispatcher.queue.len >= 16 {
		dispatcher.process()
		return
	}
	if !dispatcher.scheduled {
		dispatcher.scheduled = true
		queue_a_task(.networking, main_thread_event_loop(), none, process_image_batch)
	}
}

fn (mut dispatcher BatchingDispatcher) process() {
	queue := dispatcher.queue.clone()
	dispatcher.queue.clear()
	dispatcher.scheduled = false
	for callback in queue {
		callback.execute()
	}
}

// HTMLImageElement.cpp: image_element_dimensions_may_depend_on_intrinsic_size().
// Upstream also counts an `auto` minimum size, the initial value, as possibly
// natural-size dependent. Its automatic minimum size depends on content only
// for flex and grid items (CSS Sizing 3, section 4.5) and is zero elsewhere,
// so an image outside those containers keeps the repaint-only path.
fn image_element_dimensions_may_depend_on_intrinsic_size(element &dom.Element, layout_node &dom.LayoutNode) bool {
	computed := css.computed_properties_for_element(element) or { return true }
	size_is_definite := fn (size css.Size) bool {
		return size.is_length() || (size.is_calculated() && !size.contains_percentage())
	}
	size_constraint_is_definite_or_none := fn [size_is_definite] (size css.Size) bool {
		return size.is_none() || size_is_definite(size)
	}
	automatic_minimum_is_zero := if parent := layout_node.parent_ {
		!parent.display_.is_flex_inside() && !parent.display_.is_grid_inside()
	} else {
		true
	}
	minimum_is_definite := fn [size_is_definite, automatic_minimum_is_zero] (size css.Size) bool {
		return (automatic_minimum_is_zero && size.is_auto()) || size_is_definite(size)
	}
	if !size_is_definite(computed.size_value(.width)) || !size_is_definite(computed.size_value(.height)) {
		return true
	}
	if !minimum_is_definite(computed.size_value(.min_width))
		|| !minimum_is_definite(computed.size_value(.min_height)) {
		return true
	}
	if !size_constraint_is_definite_or_none(computed.size_value(.max_width))
		|| !size_constraint_is_definite_or_none(computed.size_value(.max_height)) {
		return true
	}
	return false
}

// HTMLImageElement::set_needs_layout_update_or_repaint_after_image_data_change().
// The translated paint transport retains the image box's source and natural
// size from layout; when it cannot take the provider's new contents, the image
// is laid out again as before.
fn (mut image HTMLImageElementModel) set_needs_layout_update_or_repaint_after_image_data_change(reason dom.SetNeedsLayoutReason) {
	image.update_alt_text_shadow_tree()
	element := image.element_ or { return }
	dom_element := image_dom_element(element)
	mut node := unsafe { &dom.Node(dom_element.as_node()) }
	// Without a layout node, there is no box to lay out or repaint.
	layout_node := node.unsafe_layout_node() or { return }
	is_image_box := layout_node.is_replaced_box_
	// The request state change may have flipped which kind of layout node the
	// element produces (an image box or a non-replaced alt text container); if
	// the existing node no longer matches, it has to be rebuilt.
	if is_image_box == (image.renders_as_alt_text() && image.alt() != '') {
		node.set_needs_layout_tree_update(true, .html_image_element_update_the_image_data)
		return
	}
	updated_without_layout := if !is_image_box {
		false
	} else if image_element_dimensions_may_depend_on_intrinsic_size(dom_element, layout_node) {
		node.try_repaint_image_with_unchanged_geometry()
	} else {
		node.image_provider_contents_changed()
	}
	if !updated_without_layout {
		node.set_needs_layout_update(reason)
	}
}

// The current decoded data advanced its animation. Its frames share one
// natural size, so the box keeps its geometry: the paint transport takes the
// new frame, as ImagePaintable repaints upstream. The box is laid out again
// only when the transport cannot.
fn html_image_decoded_data_did_update(target voidptr) {
	mut image := unsafe { &HTMLImageElementModel(target) }
	element := image.element_ or { return }
	mut node := unsafe { &dom.Node(image_dom_element(element).as_node()) }
	if relayout_on_every_image_decode || !node.image_provider_contents_changed() {
		node.set_needs_layout_update(.html_image_element_update_the_image_data)
	}
}

@[heap]
pub struct HTMLImageElementModel {
mut:
	element_                   ?&dom.HTMLImageElement
	document_                  &dom.Document = unsafe { nil }
	base_url_                  dom.URL
	event_target_              &dom.EventTarget = unsafe { nil }
	src_                       ?string
	srcset_                    ?string
	sizes_                     ?string
	alt_                       ?string
	width_                     ?u32
	height_                    ?u32
	loading_                   ImageLoadingAttribute
	cors_setting_              CORSSettingAttribute
	source_set_                SourceSet
	last_selected_source_      ?string
	current_request_           &ImageRequest = unsafe { nil }
	pending_request_           ?&ImageRequest
	decoded_data_              ?SharedResourceImageData
	fetch_hook_                ?HTMLImageFetchHook
	async_fetch_hook_          ?HTMLImageAsyncFetchHook
	model_fetch_hook_          ?HTMLImageModelFetchHook
	model_async_fetch_hook_    ?HTMLImageModelAsyncFetchHook
	embedder_response_url_     string
	embedder_response_bytes_   []u8
	current_frame_index_       uint
	loops_completed_           uint
	animation_stopped_         bool
	visible_in_viewport_       bool = true
	update_count_              u64
	event_counts_              map[string]int
	dimension_attribute_source ?&dom.Element
	last_seen_viewport_size_   [2]f64
	image_document_zoom_level_ ?f64
	form_control_              ?&FormAssociatedElement
	load_event_delayer_        ?dom.DocumentLoadEventDelayer
	alt_text_node_             ?&dom.Text
}

pub fn HTMLImageElementModel.create(document &dom.Document, base_url dom.URL) &HTMLImageElementModel {
	return &HTMLImageElementModel{
		document_: document
		base_url_: base_url
		event_target_: dom.EventTarget.new()
		current_request_: ImageRequest.create(document)
	}
}

fn (mut image HTMLImageElementModel) replace_decoded_data(data ?SharedResourceImageData) {
	if previous := image.decoded_data_ {
		decoded_image_data_unregister_client(previous.data, u64(voidptr(&image)))
	}
	image.decoded_data_ = data
	if current := data {
		if current.data is AnimatedDecodedImageData {
			current.data.observe_document(image.document_)
		}
		image_pointer := voidptr(&image)
		decoded_image_data_register_client(current.data, u64(image_pointer), fn [image_pointer] () {
			html_image_decoded_data_did_update(image_pointer)
		})
	}
}

pub fn (image &HTMLImageElementModel) event_target() &dom.EventTarget {
	return image.event_target_
}

fn (mut image HTMLImageElementModel) fire_event(name string) {
	image.event_counts_[name]++
	if element := image.element_ {
		// Source selection may complete inside an IDL setter or layout. Image
		// events run as element tasks, after that native algorithm returns.
		// Retain the selected request so a superseding source cannot deliver
		// the old load/error event to the replacement image.
		document := image.document_
		request := image.current_request_
		request_url := request.current_url()
		request_state := request.state()
		image_pointer := &image
		queue_a_task(.dom_manipulation, image_decode_event_loop(document), document,
			fn [image_pointer, element, document, request, request_url, request_state, name] () {
				if voidptr(image_pointer.document_) != voidptr(document)
					|| voidptr(image_pointer.current_request_) != voidptr(request)
					|| request.current_url() != request_url || request.state() != request_state
					|| !document.is_fully_active() { return }
				unsafe { &dom.EventTarget(element) }.dispatch_event(dom.Event.create(name, dom.EventInit{}))
			})
	} else {
		image.event_target_.dispatch_event(dom.Event.create(name, dom.EventInit{}))
	}
}

fn image_dom_element(element &dom.HTMLImageElement) &dom.Element {
	return unsafe { &dom.Element(element) }
}

fn html_image_viewport_client_did_set_rect(target voidptr, viewport_rect dom.Rect) {
	mut image := unsafe { &HTMLImageElementModel(target) }
	image.did_set_viewport_rect(viewport_rect)
}

fn image_viewport_client(image &HTMLImageElementModel) dom.ViewportClient {
	return dom.ViewportClient{
		target: voidptr(image)
		did_set_viewport_rect: html_image_viewport_client_did_set_rect
	}
}

fn html_image_element_adopted_from_callback(target voidptr, old_document &dom.Document) {
	mut image := unsafe { &HTMLImageElementModel(target) }
	image.adopted_from(old_document)
}

fn attach_html_image_element_model(element &dom.HTMLImageElement, model &HTMLImageElementModel) {
	mut mutable_model := unsafe { &HTMLImageElementModel(model) }
	mutable_model.element_ = element
	mut mutable_element := unsafe { &dom.HTMLImageElement(element) }
	mutable_element.image_element_model_ = voidptr(model)
	mut node := image_dom_element(element).as_node()
	node.set_adopted_from_hook(dom.NodeAdoptedFromHook{
		target: voidptr(model)
		callback: html_image_element_adopted_from_callback
	})
}

// Return the translated HTMLImageElement state associated with a concrete DOM
// image, materializing the state on first use just as initialize() does in C++.
pub fn html_image_element_model_for_dom_element(element &dom.HTMLImageElement) &HTMLImageElementModel {
	if element.image_element_model_ != unsafe { nil } {
		model := unsafe { &HTMLImageElementModel(element.image_element_model_) }
		attach_html_image_element_model(element, model)
		return model
	}
	dom_element := image_dom_element(element)
	mut model := HTMLImageElementModel.create(dom_element.document(), dom_element.document().base_url())
	model.src_ = dom_element.get_attribute('src')
	model.srcset_ = dom_element.get_attribute('srcset')
	model.sizes_ = dom_element.get_attribute('sizes')
	model.alt_ = dom_element.get_attribute('alt')
	model.loading_ = if ascii_lowercase_string(dom_element.get_attribute_value('loading')) == 'lazy' {
		.lazy
	} else {
		.eager
	}
	model.cors_setting_ = cors_setting_attribute_from_keyword(dom_element.get_attribute_ns(none, 'crossorigin'))
	model.form_control_ = FormAssociatedElement.create(dom_element)
	attach_html_image_element_model(element, model)
	model.update_alt_text_shadow_tree()
	mut document := unsafe { &dom.Document(dom_element.document()) }
	document.register_viewport_client(image_viewport_client(model))
	if element.is_image_document_image_ { model.update_image_document_zoom() }
	return model
}

pub fn (image &HTMLImageElementModel) image_element() ?&dom.HTMLImageElement {
	return image.element_
}

pub fn (image &HTMLImageElementModel) event_count(name string) int {
	return image.event_counts_[name]
}

pub fn (mut image HTMLImageElementModel) set_fetch_hook(hook ?HTMLImageFetchHook) {
	image.clear_fetch_hooks()
	image.fetch_hook_ = hook
}

pub fn (mut image HTMLImageElementModel) set_async_fetch_hook(hook HTMLImageAsyncFetchHook) {
	image.clear_fetch_hooks()
	image.async_fetch_hook_ = hook
}

pub fn (mut image HTMLImageElementModel) set_model_fetch_hook(hook HTMLImageModelFetchHook) {
	image.clear_fetch_hooks()
	image.model_fetch_hook_ = hook
}

pub fn (mut image HTMLImageElementModel) set_model_async_fetch_hook(hook HTMLImageModelAsyncFetchHook) {
	image.clear_fetch_hooks()
	image.model_async_fetch_hook_ = hook
}

// Bytes the embedder already fetched for one URL, which its model fetch hook
// can decode instead of requesting them again.
pub fn (mut image HTMLImageElementModel) set_embedder_response(url string, bytes []u8) {
	image.embedder_response_url_ = url
	image.embedder_response_bytes_ = bytes
}

pub fn (image &HTMLImageElementModel) embedder_response_url() string {
	return image.embedder_response_url_
}

pub fn (image &HTMLImageElementModel) embedder_response_bytes() []u8 {
	return image.embedder_response_bytes_
}

fn (mut image HTMLImageElementModel) clear_fetch_hooks() {
	image.fetch_hook_ = none
	image.async_fetch_hook_ = none
	image.model_fetch_hook_ = none
	image.model_async_fetch_hook_ = none
}

pub fn (image &HTMLImageElementModel) has_pending_request() bool {
	return image.pending_request_ != none
}

pub fn (image &HTMLImageElementModel) has_fetch_hook() bool {
	return image.fetch_hook_ != none || image.async_fetch_hook_ != none
		|| image.model_fetch_hook_ != none || image.model_async_fetch_hook_ != none
}

pub fn (mut image HTMLImageElementModel) set_src(value ?string) {
	image.src_ = value
}

pub fn (image &HTMLImageElementModel) src() string {
	return image.src_ or { '' }
}

pub fn (mut image HTMLImageElementModel) set_srcset(value ?string) {
	image.srcset_ = value
}

pub fn (mut image HTMLImageElementModel) set_sizes(value ?string) {
	image.sizes_ = value
}

pub fn (mut image HTMLImageElementModel) set_alt(value ?string) {
	image.alt_ = value
}

pub fn (image &HTMLImageElementModel) alt() string {
	return image.alt_ or { '' }
}

pub fn (image &HTMLImageElementModel) alternative_text() ?string {
	return image.alt_
}

pub fn (mut image HTMLImageElementModel) set_width(value u64) {
	image.width_ = if value > 2147483647 { u32(0) } else { u32(value) }
}

pub fn (mut image HTMLImageElementModel) set_height(value u64) {
	image.height_ = if value > 2147483647 { u32(0) } else { u32(value) }
}

pub fn (mut image HTMLImageElementModel) set_loading(value ImageLoadingAttribute) {
	image.loading_ = value
}

pub fn (mut image HTMLImageElementModel) set_crossorigin(value ?string) {
	image.cors_setting_ = cors_setting_attribute_from_keyword(value)
}

pub fn (image &HTMLImageElementModel) crossorigin() CORSSettingAttribute {
	return image.cors_setting_
}

fn image_response_is_cors_cross_origin(image &HTMLImageElementModel, url dom.URL) bool {
	if image.cors_setting_ != .no_cors || url.scheme() !in ['http', 'https'] {
		return false
	}
	document_origin := if image.document_.origin().value == '' {
		image.document_.url.origin()
	} else {
		image.document_.origin()
	}
	return !url.origin().is_same_origin(document_origin)
}

pub fn (image &HTMLImageElementModel) uses_srcset_or_picture() bool {
	if image.srcset_ != none {
		return true
	}
	if element := image.element_ {
		if parent := image_dom_element(element).as_node().parent_element() {
			return parent.is_html_element() && parent.local_name() == 'picture'
		}
	}
	return false
}

pub fn (mut image HTMLImageElementModel) update_source_set() {
	if element := image.element_ {
		dom_element := image_dom_element(element)
		if parent := dom_element.as_node().parent_element() {
			if parent.is_html_element() && parent.local_name() == 'picture' {
				for child_node in parent.as_node().children_as_vector() {
					child := child_node.as_element() or { continue }
					if voidptr(child) == voidptr(dom_element) {
						break
					}
					if !child.is_html_element() || child.local_name() != 'source' || !child.has_attribute('srcset') {
						continue
					}
					mut source_set := parse_a_srcset_attribute(child.get_attribute_value('srcset'))
					if source_set.is_empty() {
						continue
					}
					if child.has_attribute('media') {
						media_query := css.parse_media_query(css.ParsingParams{
							document: dom_element.document()
						}, child.get_attribute_value('media')) or { continue }
						if !media_query.evaluate(dom_element.document()) {
							continue
						}
					}
					source_size := parse_a_sizes_attribute_style_value(dom_element, child.get_attribute_value('sizes'), element)
					source_set.source_size = source_size
					if child.has_attribute('type')
						&& !is_supported_image_type(child.get_attribute_value('type')) {
						continue
					}
					source_set.normalize_source_densities(dom_element)
					image.source_set_ = source_set
					if child.has_attribute('width') || child.has_attribute('height') {
						image.set_dimension_attribute_source(child)
					} else {
						image.set_dimension_attribute_source(none)
					}
					return
				}
			}
		}
		image.src_ = dom_element.get_attribute('src')
		image.srcset_ = dom_element.get_attribute('srcset')
		image.sizes_ = dom_element.get_attribute('sizes')
	}
	image.set_dimension_attribute_source(none)
	if element := image.element_ {
		dom_element := image_dom_element(element)
		image.source_set_ = SourceSet.create(dom_element, image.src_ or { '' }, image.srcset_ or { '' }, image.sizes_ or { '' }, element)
		return
	}
	image.source_set_ = create_source_set(image.src_ or { '' }, image.srcset_ or { '' }, 100.0)
}

// https://html.spec.whatwg.org/multipage/images.html#update-the-source-set
fn update_the_source_set(element &dom.Element) {
	if !element.is_html_element() {
		return
	}
	if element.local_name() == 'img' {
		image_element := unsafe { &dom.HTMLImageElement(element) }
		mut model := html_image_element_model_for_dom_element(image_element)
		model.update_source_set()
	}
	// The upstream link-element branch remains a specification TODO.
}

pub fn (mut image HTMLImageElementModel) select_an_image_source() ?ImageSourceAndPixelDensity {
	if element := image.element_ {
		update_the_source_set(image_dom_element(element))
	} else {
		image.update_source_set()
	}
	if image.source_set_.is_empty() {
		return none
	}
	// 3. Return the result of selecting an image from el's source set, using
	//    the window's device pixel ratio.
	return image.source_set_.select_an_image_source(html_display_device_pixel_ratio)
}

pub fn (image &HTMLImageElementModel) source_set() SourceSet {
	return image.source_set_
}

pub fn (mut image HTMLImageElementModel) update_the_image_data(restart_animations bool, maybe_omit_events bool) {
	image.update_count_++
	image.update_the_image_data_impl(restart_animations, maybe_omit_events, image.update_count_)
}

pub fn (mut image HTMLImageElementModel) update_the_image_data_impl(restart_animations bool, maybe_omit_events bool, update_the_image_data_count u64) {
	if update_the_image_data_count != image.update_count_ || (image.element_ != none && !image.document_.is_fully_active()) {
		return
	}
	previous_url := image.current_request_.current_url()
	selection := image.select_an_image_source() or {
		abort_the_image_request(image.current_request_)
		abort_the_image_request(image.pending_request_)
		image.pending_request_ = none
		image.stop_delaying_document_load_event()
		image.current_request_.set_state(.broken)
		image.current_request_.set_current_url('')
		image.replace_decoded_data(none)
		image.update_alt_text_shadow_tree()
		if (image.src_ != none || image.srcset_ != none) && (!maybe_omit_events || previous_url != '') {
			image.fire_event('error')
		}
		return
	}
	image.last_selected_source_ = selection.source.url
	url := dom.dom_url_parse(selection.source.url, image.base_url_, 'UTF-8') or {
		abort_the_image_request(image.current_request_)
		abort_the_image_request(image.pending_request_)
		image.current_request_.set_state(.broken)
		image.pending_request_ = none
		image.stop_delaying_document_load_event()
		image.update_alt_text_shadow_tree()
		if !maybe_omit_events || previous_url != '' {
			image.fire_event('error')
		}
		return
	}
	if image.document_.is_svg_image_document() && url.scheme() != 'data' {
		image.handle_failed_fetch()
		return
	}
	// A repeated source selection leaves the in-flight request responsible
	// for completion, even though the update algorithm generation advanced.
	if pending := image.pending_request_ {
		if !pending.was_aborted() && pending.current_url() == url.serialize() { return }
	}
	if previous_url == url.serialize() && image.current_request_.state() == .completely_available {
		abort_the_image_request(image.pending_request_)
		image.pending_request_ = none
		image.stop_delaying_document_load_event()
		image.update_alt_text_shadow_tree()
		if restart_animations {
			image.restart_the_animation()
		}
		return
	}
	abort_the_image_request(image.pending_request_)
	mut request := ImageRequest.create(image.document_)
	request.set_current_url(url.serialize())
	request.set_current_pixel_density(f32(selection.pixel_density))
	request.set_state(.partially_available)
	image.pending_request_ = request
	image.update_alt_text_shadow_tree()
	if image.loading_ == .eager {
		image.begin_delaying_document_load_event()
	}
	if image.async_fetch_hook_ != none || image.model_async_fetch_hook_ != none {
		image_pointer := unsafe { &image }
		request_document := image.document_
		url_string := url.serialize()
		opaque := image_response_is_cors_cross_origin(image, url)
		complete := fn [image_pointer, request, request_document, url_string, previous_url,
			maybe_omit_events, restart_animations, opaque] (decoded ?DecodedImageData) {
			mut image := unsafe { &HTMLImageElementModel(image_pointer) }
			if voidptr(image.document_) != voidptr(request_document) || !image.owns_live_image_request(request)
				|| request.state() != .partially_available {
				return
			}
			mut mutable_request := unsafe { &ImageRequest(request) }
			if data := decoded {
				data.set_is_cors_cross_origin(data.is_cors_cross_origin() || opaque)
				mutable_request.set_image_data(SharedResourceImageData{data: data})
			}
			image.image_request_finished(request, maybe_omit_events, url_string, previous_url)
			if decoded != none && restart_animations && image.owns_live_image_request(request) {
				image.restart_the_animation()
			}
		}
		if fetch_async := image.model_async_fetch_hook_ {
			fetch_async(image, url, complete)
		} else if fetch_async := image.async_fetch_hook_ {
			fetch_async(url, complete)
		}
		return
	}
	if fetch := image.model_fetch_hook_ {
		image.complete_synchronous_fetch(request, url, previous_url, maybe_omit_events, restart_animations,
			image_model_fetch_hook_result(fetch, image, url))
		return
	}
	fetch := image.fetch_hook_ or {
		request.set_state(.broken)
		image.pending_request_ = none
		image.current_request_ = request
		image.stop_delaying_document_load_event()
		image.update_alt_text_shadow_tree()
		if !maybe_omit_events || previous_url != url.serialize() {
			image.fire_event('error')
		}
		return
	}

	image.complete_synchronous_fetch(request, url, previous_url, maybe_omit_events, restart_animations,
		image_fetch_hook_result(fetch, url))
}

fn image_fetch_hook_result(fetch HTMLImageFetchHook, url dom.URL) ?DecodedImageData {
	return fetch(url) or { return none }
}

fn image_model_fetch_hook_result(fetch HTMLImageModelFetchHook, image &HTMLImageElementModel, url dom.URL) ?DecodedImageData {
	return fetch(image, url) or { return none }
}

fn (mut image HTMLImageElementModel) complete_synchronous_fetch(request &ImageRequest, url dom.URL, previous_url string,
	maybe_omit_events bool, restart_animations bool, result ?DecodedImageData) {
	if !image.owns_live_image_request(request) { return }
	mut request_ := unsafe { &ImageRequest(request) }
	decoded := result or {
		request_.set_state(.broken)
		image.pending_request_ = none
		image.current_request_ = request
		image.replace_decoded_data(none)
		image.stop_delaying_document_load_event()
		image.update_alt_text_shadow_tree()
		image.invalidate_after_synchronous_image_data_change()
		if !maybe_omit_events || previous_url != url.serialize() {
			image.fire_event('error')
		}
		return
	}
	decoded.set_is_cors_cross_origin(decoded.is_cors_cross_origin()
		|| image_response_is_cors_cross_origin(image, url))
	data := SharedResourceImageData{
		data: decoded
	}
	request_.set_image_data(data)
	request_.set_state(.completely_available)
	image.pending_request_ = none
	image.current_request_ = request
	image.replace_decoded_data(data)
	image.current_frame_index_ = 0
	image.loops_completed_ = 0
	image.animation_stopped_ = false
	image.stop_delaying_document_load_event()
	image.update_alt_text_shadow_tree()
	image.invalidate_after_synchronous_image_data_change()
	if restart_animations {
		image.restart_the_animation()
	}
	if !maybe_omit_events || previous_url != url.serialize() {
		image.fire_event('load')
	}
}

// The compact host's fetch hook completes the request inside update the image
// data, where upstream's fetch completion records the element's style input
// change and then lays out or repaints it.
fn (mut image HTMLImageElementModel) invalidate_after_synchronous_image_data_change() {
	if element := image.element_ {
		mut node := unsafe { &dom.Node(image_dom_element(element).as_node()) }
		node.set_needs_style_update(true)
	}
	image.set_needs_layout_update_or_repaint_after_image_data_change(.html_image_element_update_the_image_data)
}

pub fn (image &HTMLImageElementModel) complete() bool {
	if image.src_ == none && image.srcset_ == none {
		return true
	}
	if image.srcset_ == none && image.src_ or { '' } == '' {
		return true
	}
	return image.pending_request_ == none && image.current_request_.state() in [
		.completely_available,
		.broken,
	]
}

pub fn (image &HTMLImageElementModel) current_src() string {
	return image.current_request_.current_url()
}

pub fn (image &HTMLImageElementModel) decoded_image_data() ?DecodedImageData {
	data := image.decoded_data_ or { return none }
	return data.data
}

pub fn (image &HTMLImageElementModel) current_image_frame() ?&dom.DecodedImageFrame_ {
	data := image.decoded_data_ or { return none }
	frame_index := decoded_image_data_current_frame_index(data.data)
	return data.data.frame(if frame_index == 0 { image.current_frame_index_ } else { frame_index })
}

pub fn (image &HTMLImageElementModel) natural_width() u32 {
	width := image.intrinsic_width() or { return 0 }
	return if width > 0 { u32(width) } else { 0 }
}

pub fn (image &HTMLImageElementModel) natural_height() u32 {
	height := image.intrinsic_height() or { return 0 }
	return if height > 0 { u32(height) } else { 0 }
}

pub fn (image &HTMLImageElementModel) width() u32 {
	return image.width_ or { image.natural_width() }
}

pub fn (image &HTMLImageElementModel) height() u32 {
	return image.height_ or { image.natural_height() }
}

pub fn (image &HTMLImageElementModel) x() int {
	element := image.element_ or { return 0 }
	return html_image_element_x(element)
}

pub fn (image &HTMLImageElementModel) y() int {
	element := image.element_ or { return 0 }
	return html_image_element_y(element)
}

fn image_decode_event_loop(document &dom.Document) &EventLoop {
	settings_pointer := document.relevant_settings_object()
	if settings_pointer != unsafe { nil } {
		settings := unsafe { &EnvironmentSettingsObject(settings_pointer) }
		return settings.responsible_event_loop()
	}
	return main_thread_event_loop()
}

fn reject_image_decode(promise &dom.Promise, message string, document &dom.Document) {
	context := document.begin_temporary_execution_context()
	defer { document.end_temporary_execution_context(context) }
	mut mutable_promise := unsafe { &dom.Promise(promise) }
	mutable_promise.reject(dom.js_webidl_value(webidl.dom_exception_value_for_record(webidl.DOMException.create_record('EncodingError', message))))
}

fn queue_image_decode_resolution(image &HTMLImageElementModel, promise &dom.Promise, owner &EventLoop, document &dom.Document) {
	queue_a_task(.dom_manipulation, owner, document, fn [image, promise] () {
		context := image.document_.begin_temporary_execution_context()
		defer { image.document_.end_temporary_execution_context(context) }
		mut mutable_promise := unsafe { &dom.Promise(promise) }
		mutable_promise.resolve(dom.js_undefined())
	})
}

fn queue_image_decode_rejection(image &HTMLImageElementModel, promise &dom.Promise, message string, owner &EventLoop, document &dom.Document) {
	queue_a_task(.dom_manipulation, owner, document, fn [image, promise, message] () {
		reject_image_decode(promise, message, image.document_)
	})
}

// HTMLImageElement.cpp: decode always begins in a microtask, including images
// that are already available or broken when the method is called.
pub fn (image &HTMLImageElementModel) decode() &dom.Promise {
	settings_pointer := image.document_.relevant_settings_object()
	context := if settings_pointer != unsafe { nil } {
		unsafe { &EnvironmentSettingsObject(settings_pointer) }.stream_promise_context()
	} else { webidl.PromiseContext{} }
	promise := dom.Promise.from_webidl(webidl.create_promise_for(context))
	owner := image_decode_event_loop(image.document_)
	queue_a_task(.microtask, owner, image.document_, fn [image, promise] () {
		image.begin_decode(promise)
	})
	return promise
}

fn (image &HTMLImageElementModel) begin_decode(promise &dom.Promise) {
	if !image.document_.is_fully_active() {
		reject_image_decode(promise, 'Node document not fully active', image.document_)
		return
	}
	if image.current_request_.state() == .broken {
		reject_image_decode(promise, 'Current request state is broken', image.document_)
		return
	}
	owner := image_decode_event_loop(image.document_)
	settlement_document := image.document_
	expected_request := image.current_request_
	if expected_request.state() == .completely_available {
		queue_image_decode_resolution(image, promise, owner, settlement_document)
		return
	}
	if expected_request.shared_resource_request() == none {
		queue_image_decode_rejection(image, promise, 'Current request changed or was mutated', owner, settlement_document)
		return
	}
	image_pointer := image
	mut request := unsafe { &ImageRequest(expected_request) }
	request.add_callbacks(fn [image_pointer, expected_request, promise, owner, settlement_document] () {
		mut dispatcher := batching_dispatcher()
		dispatcher.enqueue_for_document(image_pointer.document_, fn [image_pointer, expected_request, promise, owner, settlement_document] () {
			if !image_pointer.document_.is_fully_active() {
				queue_image_decode_rejection(image_pointer, promise, 'Node document not fully active', owner, settlement_document)
				return
			}
			if voidptr(image_pointer.current_request_) != voidptr(expected_request) {
				queue_image_decode_rejection(image_pointer, promise, 'Current request changed or was mutated', owner, settlement_document)
				return
			}
			if image_pointer.current_request_.state() == .broken {
				queue_image_decode_rejection(image_pointer, promise, 'Current request state is broken', owner, settlement_document)
				return
			}
			queue_image_decode_resolution(image_pointer, promise, owner, settlement_document)
		})
	}, fn [image_pointer, expected_request, promise, owner, settlement_document] () {
		if !image_pointer.document_.is_fully_active() {
			queue_image_decode_rejection(image_pointer, promise, 'Node document not fully active', owner, settlement_document)
			return
		}
		if voidptr(image_pointer.current_request_) != voidptr(expected_request) {
			queue_image_decode_rejection(image_pointer, promise, 'Current request changed or was mutated', owner, settlement_document)
			return
		}
		queue_image_decode_rejection(image_pointer, promise, 'Current request state is broken', owner, settlement_document)
	}) or {
		queue_image_decode_rejection(image_pointer, promise, 'Current request changed or was mutated', owner, settlement_document)
	}
}

pub fn (mut image HTMLImageElementModel) restart_the_animation() {
	if data := image.decoded_data_ {
		decoded_image_data_restart_animation(data.data)
	}
	image.current_frame_index_ = 0
	image.loops_completed_ = 0
	image.animation_stopped_ = false
}

pub fn (mut image HTMLImageElementModel) animate() {
	if image.animation_stopped_ || image.document_.hidden() {
		return
	}
	data := image.decoded_data_ or { return }
	if decoded_image_data_advance_animation(data.data) {
		return
	}
	frame_count := data.data.frame_count()
	if frame_count <= 1 {
		return
	}
	image.current_frame_index_ = (image.current_frame_index_ + 1) % frame_count
	if image.current_frame_index_ == frame_count - 1 {
		image.loops_completed_++
		loop_count := data.data.loop_count()
		if loop_count > 0 && image.loops_completed_ >= loop_count {
			image.animation_stopped_ = true
		}
	}
}

pub fn (image &HTMLImageElementModel) current_frame_index() uint {
	if data := image.decoded_data_ {
		if state := decoded_image_animation_state(data.data) {
			return uint(state.frame_index)
		}
	}
	return image.current_frame_index_
}

pub fn (image &HTMLImageElementModel) to_html_element() ?&dom.Element {
	element := image.element_ or { return none }
	return image_dom_element(element)
}

pub fn (image &HTMLImageElementModel) is_html_image_element() bool {
	_ = image
	return true
}

pub fn (image &HTMLImageElementModel) supports_dimension_attributes() bool {
	_ = image
	return true
}

pub fn (mut image HTMLImageElementModel) set_visible_in_viewport(visible bool) {
	image.visible_in_viewport_ = visible
}

pub fn (image &HTMLImageElementModel) allows_auto_sizes() bool {
	if image.loading_ != .lazy {
		return false
	}
	sizes := ascii_lowercase_string((image.sizes_ or { '' }).trim_space())
	return sizes == 'auto' || sizes.starts_with('auto,')
}

pub fn (image &HTMLImageElementModel) current_request() &ImageRequest {
	return image.current_request_
}

pub fn (image &HTMLImageElementModel) pending_request() ?&ImageRequest {
	return image.pending_request_
}

pub fn (mut image HTMLImageElementModel) set_dimension_attribute_source(source ?&dom.Element) {
	if voidptr(image.dimension_attribute_source or { unsafe { nil } }) == voidptr(source or {
		unsafe { nil }
	}) {
		return
	}
	image.dimension_attribute_source = source
	if element := image.element_ {
		mut dom_image := unsafe { &dom.HTMLImageElement(element) }
		dom_image.dimension_attribute_source_ = source
		mut node := unsafe { &dom.Node(image_dom_element(element).as_node()) }
		node.set_needs_style_update(true)
	}
}

pub fn (image &HTMLImageElementModel) dimension_attribute_source() ?&dom.Element {
	return image.dimension_attribute_source
}

pub fn (mut image HTMLImageElementModel) set_source_set(source_set SourceSet) {
	image.source_set_ = source_set
}

pub fn (image &HTMLImageElementModel) default_image_frame_sized(_ int, _ int) ?&dom.DecodedImageFrame_ {
	data := image.current_request_.image_data() or { return none }
	return data.data.frame(0)
}

pub fn (image &HTMLImageElementModel) default_image_frame() ?&dom.DecodedImageFrame_ {
	return image.default_image_frame_sized(0, 0)
}

pub fn (image &HTMLImageElementModel) is_image_available() bool {
	return image.current_request_.is_available()
}

pub fn (image &HTMLImageElementModel) renders_as_alt_text() bool {
	return !image.is_image_available() && !image.is_image_pending()
}

fn (mut image HTMLImageElementModel) create_alt_text_shadow_tree() {
	element := image.element_ or { return }
	mut dom_element := image_dom_element(element)
	if dom_element.shadow_root() != none {
		return
	}
	shadow := dom_element.attach_a_user_agent_shadow_root(.named)
	mut wrapper := dom.create_element(dom_element.document(), 'div', ns_html, none, none,
		false) or { return }
	wrapper.set_attribute_value('style', 'display: inline; unicode-bidi: normal;')
	text := dom_element.document().create_text_node(image.alt())
	mut wrapper_node := wrapper.as_node()
	wrapper_node.append_child(text.as_node()) or { return }
	mut shadow_node := unsafe { &dom.Node(shadow) }
	shadow_node.append_child(wrapper.as_node()) or { return }
	image.alt_text_node_ = text
	// Attaching the shadow tree already invalidates this host. Preserve the
	// normal subtree invalidation so unrelated layout branches remain reusable.
}

fn (mut image HTMLImageElementModel) remove_alt_text_shadow_tree() {
	if image.alt_text_node_ == none {
		return
	}
	element := image.element_ or { return }
	mut dom_element := image_dom_element(element)
	dom_element.set_shadow_root(none)
	image.alt_text_node_ = none
}

pub fn (mut image HTMLImageElementModel) update_alt_text_shadow_tree() {
	alt_text := image.alt()
	if !image.renders_as_alt_text() || alt_text == '' {
		image.remove_alt_text_shadow_tree()
		return
	}
	if image.alt_text_node_ == none {
		image.create_alt_text_shadow_tree()
		return
	}
	if text := image.alt_text_node_ {
		if text.data() == alt_text {
			return
		}
		mut mutable_text := unsafe { text }
		mutable_text.set_data(alt_text)
		if element := image.element_ {
			mut node := image_dom_element(element).as_node()
			node.set_needs_layout_tree_update(true, .html_image_element_update_the_image_data)
		}
	}
}

// ImageProvider::is_image_pending(). A request that is fetching, waiting in
// the pending slot, or still unavailable despite a concrete source is expected
// to produce pixels later and must render as blank space instead of alt text.
pub fn (image &HTMLImageElementModel) is_image_pending() bool {
	if image.pending_request_ != none { return true }
	if image.current_request_.state() == .broken {
		return false
	}
	if image.current_request_.is_fetching() || image.current_request_.state() == .partially_available
		|| image.pending_request_ != none {
		return true
	}
	if image.current_request_.state() != .unavailable {
		return false
	}
	if src := image.src_ {
		if src != '' {
			return true
		}
	}
	return image.srcset_ != none
}

fn (image &HTMLImageElementModel) current_pixel_density_or_default() f64 {
	density := image.current_request_.current_pixel_density()
	return if density > 0 { f64(density) } else { f64(1) }
}

pub fn (image &HTMLImageElementModel) intrinsic_width() ?f64 {
	density := image.current_pixel_density_or_default()
	if dimensions := image.current_request_.preferred_density_corrected_dimensions() {
		return dimensions.width / density
	}
	data := image.current_request_.image_data() or { return none }
	width := data.data.intrinsic_width() or { return none }
	return width / density
}

pub fn (image &HTMLImageElementModel) intrinsic_height() ?f64 {
	density := image.current_pixel_density_or_default()
	if dimensions := image.current_request_.preferred_density_corrected_dimensions() {
		return dimensions.height / density
	}
	data := image.current_request_.image_data() or { return none }
	height := data.data.intrinsic_height() or { return none }
	return height / density
}

pub fn (image &HTMLImageElementModel) intrinsic_aspect_ratio() ?f64 {
	if dimensions := image.current_request_.preferred_density_corrected_dimensions() {
		if dimensions.width > 0 && dimensions.height > 0 {
			return dimensions.width / dimensions.height
		}
		return none
	}
	data := image.current_request_.image_data() or { return none }
	return data.data.intrinsic_aspect_ratio()
}

pub fn (image &HTMLImageElementModel) current_image_frame_sized(_ int, _ int) ?&dom.DecodedImageFrame_ {
	data := image.current_request_.image_data() or { return none }
	frame_index := decoded_image_data_current_frame_index(data.data)
	return data.data.frame(if frame_index == 0 { image.current_frame_index_ } else { frame_index })
}

// https://html.spec.whatwg.org/multipage/images.html#upgrade-the-pending-request-to-the-current-request
pub fn (mut image HTMLImageElementModel) upgrade_pending_request_to_current_request() {
	pending := image.pending_request_ or { return }
	image.current_request_ = pending
	image.pending_request_ = none
	image.replace_decoded_data(pending.image_data())
}

pub fn (mut image HTMLImageElementModel) handle_failed_fetch() {
	image.fire_event('error')
}

// Fetch completion belongs to a request, not to an invocation of the image
// selection algorithm. Shared fetches can outlive aborted element requests.
fn (image &HTMLImageElementModel) owns_live_image_request(request &ImageRequest) bool {
	if request.was_aborted() || voidptr(request.document) != voidptr(image.document_) { return false }
	if voidptr(image.current_request_) == voidptr(request) { return true }
	if pending := image.pending_request_ { return voidptr(pending) == voidptr(request) }
	return false
}

// This is the translated completion boundary used by asynchronous hosts. The
// compact host hook completes synchronously, while SharedResourceRequest users
// register this callback before starting the fetch.
fn (mut image HTMLImageElementModel) image_request_finished(image_request &ImageRequest, maybe_omit_events bool, url_string string, previous_url string) {
	if !image.owns_live_image_request(image_request) { return }
	if image.element_ != none && !image.document_.is_fully_active() {
		image.stop_delaying_document_load_event()
		return
	}
	if data := image_request.image_data() {
		mut request := unsafe { &ImageRequest(image_request) }
		request.set_state(.completely_available)
		pending_is_request := if pending := image.pending_request_ {
			voidptr(pending) == voidptr(image_request)
		} else {
			false
		}
		if pending_is_request {
			image.upgrade_pending_request_to_current_request()
		} else {
			image.current_request_ = image_request
		}
		image.replace_decoded_data(data)
		image.current_frame_index_ = 0
		image.loops_completed_ = 0
		image.animation_stopped_ = false
		image.stop_delaying_document_load_event()
		image.update_alt_text_shadow_tree()
		if !maybe_omit_events || previous_url != url_string {
			image.fire_event('load')
		}
		if element := image.element_ {
			mut node := unsafe { &dom.Node(image_dom_element(element).as_node()) }
			node.set_needs_style_update(true)
		}
		image.set_needs_layout_update_or_repaint_after_image_data_change(.html_image_element_update_the_image_data)
		return
	}
	mut request := unsafe { &ImageRequest(image_request) }
	request.set_state(.broken)
	pending_is_request := if pending := image.pending_request_ {
		voidptr(pending) == voidptr(image_request)
	} else {
		false
	}
	if pending_is_request {
		image.upgrade_pending_request_to_current_request()
	}
	image.stop_delaying_document_load_event()
	image.update_alt_text_shadow_tree()
	if !maybe_omit_events || previous_url != url_string {
		image.handle_failed_fetch()
	}
	if element := image.element_ {
		mut node := unsafe { &dom.Node(image_dom_element(element).as_node()) }
		node.set_needs_style_update(true)
	}
	image.set_needs_layout_update_or_repaint_after_image_data_change(.html_image_element_update_the_image_data)
}

pub fn (mut image HTMLImageElementModel) add_callbacks_to_image_request(image_request &ImageRequest, maybe_omit_events bool, url_string string, previous_url string, _ u64) {
	image_pointer := unsafe { &image }
	mut request := unsafe { &ImageRequest(image_request) }
	request.add_callbacks(fn [image_pointer, image_request, maybe_omit_events, url_string, previous_url] () {
		if !image_pointer.owns_live_image_request(image_request) { return }
		if shared_request := image_request.shared_resource_request() {
			if data := shared_request.image_data() {
				mut mutable_request := unsafe { &ImageRequest(image_request) }
				mutable_request.set_image_data(data)
			}
		}
		mut dispatcher := batching_dispatcher()
		dispatcher.enqueue_for_document(image_pointer.document_, fn [image_pointer, image_request, maybe_omit_events, url_string, previous_url] () {
			mut mutable_image := unsafe { &HTMLImageElementModel(image_pointer) }
			mutable_image.image_request_finished(image_request, maybe_omit_events, url_string, previous_url)
		})
	}, fn [image_pointer, image_request, maybe_omit_events, url_string, previous_url] () {
		mut mutable_image := unsafe { &HTMLImageElementModel(image_pointer) }
		mutable_image.image_request_finished(image_request, maybe_omit_events, url_string, previous_url)
	}) or {
		image.image_request_finished(image_request, maybe_omit_events, url_string, previous_url)
	}
}

pub fn (mut image HTMLImageElementModel) did_set_viewport_rect(viewport_rect dom.Rect) {
	if zoom := image.image_document_zoom_level_ {
		current_zoom := if image.document_.has_page() { image.document_.page().page_zoom_level() } else { f64(1) }
		if zoom != current_zoom { image.update_image_document_zoom() }
	}
	if viewport_rect.size() == image.last_seen_viewport_size_ {
		return
	}
	image.last_seen_viewport_size_ = viewport_rect.size()
	image.react_to_changes_in_the_environment()
}

fn (mut image HTMLImageElementModel) update_image_document_zoom() {
	element := image.element_ or { return }
	zoom := if image.document_.has_page() { image.document_.page().page_zoom_level() } else { f64(1) }
	image.image_document_zoom_level_ = zoom
	style := css.inline_style(image_dom_element(element))
	style.set_property('max-width', '${100 * zoom}vw')
	style.set_property('max-height', '${100 * zoom}vh')
}

// https://html.spec.whatwg.org/multipage/images.html#img-environment-changes
pub fn (mut image HTMLImageElementModel) react_to_changes_in_the_environment() {
	if !image.uses_srcset_or_picture() || image.pending_request_ != none {
		return
	}
	if image.element_ != none && !image.document_.is_fully_active() {
		return
	}
	selected := image.select_an_image_source() or { return }
	last_source := image.last_selected_source_ or { '' }
	if selected.source.url == last_source && f32(selected.pixel_density) == image.current_request_.current_pixel_density() {
		return
	}
	image.update_the_image_data(false, false)
	if element := image.element_ {
		mut node := unsafe { &dom.Node(image_dom_element(element).as_node()) }
		node.set_needs_style_update(true)
	}
	image.set_needs_layout_update_or_repaint_after_image_data_change(.html_image_element_react_to_changes_in_the_environment)
}

pub fn (mut image HTMLImageElementModel) adopted_from(old_document &dom.Document) {
	image.image_document_zoom_level_ = none
	if element := image.element_ {
		mut native_image := unsafe { &dom.HTMLImageElement(element) }
		native_image.is_image_document_image_ = false
	}
	old_document_mut := unsafe { &dom.Document(old_document) }
	mut mutable_old_document := unsafe { old_document_mut }
	mutable_old_document.unregister_viewport_client(image_viewport_client(&image))
	if element := image.element_ {
		image.document_ = image_dom_element(element).document()
		image.base_url_ = image.document_.base_url()
	}
	mut document := unsafe { &dom.Document(image.document_) }
	document.register_viewport_client(image_viewport_client(&image))
	mut was_delaying := false
	if mut delayer := image.load_event_delayer_ {
		delayer.finish()
		was_delaying = true
	}
	if was_delaying {
		image.load_event_delayer_ = dom.DocumentLoadEventDelayer.new(mut document)
	}
	if mut form_control := image.form_control_ {
		form_control.reset_form_owner()
	}
	if (image.async_fetch_hook_ != none || image.model_async_fetch_hook_ != none)
		&& image.pending_request_ != none {
		// The old response belongs to the previous owner and base URL. Start
		// the replacement request before accepting any completion for this host.
		abort_the_image_request(image.pending_request_)
		image.pending_request_ = none
		image.update_the_image_data(false, false)
	}
}

fn (mut image HTMLImageElementModel) begin_delaying_document_load_event() {
	if mut delayer := image.load_event_delayer_ {
		delayer.finish()
	}
	mut document := unsafe { &dom.Document(image.document_) }
	image.load_event_delayer_ = dom.DocumentLoadEventDelayer.new(mut document)
}

fn (mut image HTMLImageElementModel) stop_delaying_document_load_event() {
	if mut delayer := image.load_event_delayer_ {
		delayer.finish()
	}
	image.load_event_delayer_ = none
}

pub fn html_image_element_adopted_from(element &dom.HTMLImageElement, old_document &dom.Document) {
	_ = html_image_element_model_for_dom_element(element)
	mut node := unsafe { &dom.Node(image_dom_element(element).as_node()) }
	node.adopted_from(old_document)
}

pub fn html_image_element_alternative_text(element &dom.HTMLImageElement) ?string {
	return image_dom_element(element).get_attribute('alt')
}

pub fn html_image_element_form_associated_element_attribute_changed(element &dom.HTMLImageElement, name string, old_value ?string, value ?string, namespace_ ?string) {
	html_element_attribute_changed(unsafe { &dom.HTMLElement(element) }, name, old_value, value, namespace_)
	if namespace_ != none {
		return
	}
	mut model := html_image_element_model_for_dom_element(element)
	match name.to_lower() {
		'crossorigin' { model.set_crossorigin(value) }
		'src' {
			model.set_src(value)
			model.update_the_image_data(true, false)
			model.update_alt_text_shadow_tree()
		}
		'srcset' {
			model.set_srcset(value)
			model.update_the_image_data(true, false)
			model.update_alt_text_shadow_tree()
		}
		'sizes' { model.set_sizes(value) }
		'alt' {
			model.set_alt(value)
			model.update_alt_text_shadow_tree()
		}
		'loading' {
			model.set_loading(if ascii_lowercase_string(value or { '' }) == 'lazy' {
				.lazy
			} else {
				.eager
			})
		}
		'form' {
			if mut form_control := model.form_control_ {
				form_control.form_node_attribute_changed(name)
			}
		}
		else {}
	}
}

pub fn html_image_element_dimension_attribute_source(element &dom.HTMLImageElement) &dom.Element {
	model := html_image_element_model_for_dom_element(element)
	return model.dimension_attribute_source() or { image_dom_element(element) }
}

pub fn html_image_element_set_dimension_attribute_source(element &dom.HTMLImageElement, source ?&dom.Element) {
	mut model := html_image_element_model_for_dom_element(element)
	model.set_dimension_attribute_source(source)
}

pub fn html_image_element_default_image_frame_sized(element &dom.HTMLImageElement, width int, height int) ?&dom.DecodedImageFrame_ {
	return html_image_element_model_for_dom_element(element).default_image_frame_sized(width, height)
}

pub fn html_image_element_is_image_available(element &dom.HTMLImageElement) bool {
	return html_image_element_model_for_dom_element(element).is_image_available()
}

pub fn html_image_element_intrinsic_width(element &dom.HTMLImageElement) ?f64 {
	return html_image_element_model_for_dom_element(element).intrinsic_width()
}

pub fn html_image_element_intrinsic_height(element &dom.HTMLImageElement) ?f64 {
	return html_image_element_model_for_dom_element(element).intrinsic_height()
}

pub fn html_image_element_intrinsic_aspect_ratio(element &dom.HTMLImageElement) ?f64 {
	return html_image_element_model_for_dom_element(element).intrinsic_aspect_ratio()
}

pub fn html_image_element_current_image_frame_sized(element &dom.HTMLImageElement, width int, height int) ?&dom.DecodedImageFrame_ {
	return html_image_element_model_for_dom_element(element).current_image_frame_sized(width, height)
}

pub fn html_image_element_set_visible_in_viewport(element &dom.HTMLImageElement, visible bool) {
	mut model := html_image_element_model_for_dom_element(element)
	model.set_visible_in_viewport(visible)
}

pub fn html_image_element_width(element &dom.HTMLImageElement) u32 {
	dom_element := image_dom_element(element)
	mut document := unsafe { &dom.Document(dom_element.document()) }
	document.update_layout_if_needed_for_node(dom_element.as_node(), .html_image_element_width)
	if layout_node := dom_element.as_node().layout_node() {
		if layout_node.has_geometry_ {
			return u32(layout_node.content_width_ / document.layout_coordinate_scale())
		}
	}
	if width := parse_non_negative_integer(dom_element.get_attribute_value('width')) {
		if width <= 2147483647 {
			return width
		}
	}
	return html_image_element_model_for_dom_element(element).natural_width()
}

pub fn html_image_element_set_width(element &dom.HTMLImageElement, width u64) {
	actual := if width > 2147483647 { u64(0) } else { width }
	mut dom_element := image_dom_element(element)
	old_value := dom_element.get_attribute('width')
	dom_element.set_attribute_value('width', actual.str())
	html_image_element_form_associated_element_attribute_changed(element, 'width', old_value, actual.str(), none)
	mut model := html_image_element_model_for_dom_element(element)
	model.set_width(actual)
}

pub fn html_image_element_height(element &dom.HTMLImageElement) u32 {
	dom_element := image_dom_element(element)
	mut document := unsafe { &dom.Document(dom_element.document()) }
	document.update_layout_if_needed_for_node(dom_element.as_node(), .html_image_element_height)
	if layout_node := dom_element.as_node().layout_node() {
		if layout_node.has_geometry_ {
			return u32(layout_node.content_height_ / document.layout_coordinate_scale())
		}
	}
	if height := parse_non_negative_integer(dom_element.get_attribute_value('height')) {
		if height <= 2147483647 {
			return height
		}
	}
	return html_image_element_model_for_dom_element(element).natural_height()
}

pub fn html_image_element_set_height(element &dom.HTMLImageElement, height u64) {
	actual := if height > 2147483647 { u64(0) } else { height }
	mut dom_element := image_dom_element(element)
	old_value := dom_element.get_attribute('height')
	dom_element.set_attribute_value('height', actual.str())
	html_image_element_form_associated_element_attribute_changed(element, 'height', old_value, actual.str(), none)
	mut model := html_image_element_model_for_dom_element(element)
	model.set_height(actual)
}

pub fn html_image_element_natural_width(element &dom.HTMLImageElement) u32 {
	return html_image_element_model_for_dom_element(element).natural_width()
}

pub fn html_image_element_natural_height(element &dom.HTMLImageElement) u32 {
	return html_image_element_model_for_dom_element(element).natural_height()
}

pub fn html_image_element_x(element &dom.HTMLImageElement) int {
	dom_element := image_dom_element(element)
	mut document := unsafe { &dom.Document(dom_element.document()) }
	document.update_layout_if_needed_for_node(dom_element.as_node(), .html_image_element_x)
	layout_node := dom_element.as_node().layout_node() or { return 0 }
	if !layout_node.has_geometry_ {
		return 0
	}
	// The accumulated visual context supplies scroll-frame state used by the
	// coordinate calculation. Do not resolve it until a committed box exists.
	document.update_paint_and_hit_testing_properties_if_needed()
	return int(layout_node.border_box_.x / document.layout_coordinate_scale())
}

pub fn html_image_element_y(element &dom.HTMLImageElement) int {
	dom_element := image_dom_element(element)
	mut document := unsafe { &dom.Document(dom_element.document()) }
	document.update_layout_if_needed_for_node(dom_element.as_node(), .html_image_element_y)
	layout_node := dom_element.as_node().layout_node() or { return 0 }
	if !layout_node.has_geometry_ {
		return 0
	}
	document.update_paint_and_hit_testing_properties_if_needed()
	return int(layout_node.border_box_.y / document.layout_coordinate_scale())
}

pub fn html_image_element_complete(element &dom.HTMLImageElement) bool {
	return html_image_element_model_for_dom_element(element).complete()
}

pub fn html_image_element_current_src(element &dom.HTMLImageElement) string {
	return html_image_element_model_for_dom_element(element).current_src()
}

pub fn html_image_element_decode(element &dom.HTMLImageElement) &dom.Promise {
	return html_image_element_model_for_dom_element(element).decode()
}

pub fn html_image_element_default_role(element &dom.HTMLImageElement) aria.Role {
	image := image_dom_element(element)
	if image.get_attribute_value('alt') != '' { return .image }
	// An ARIA name restores the image role of an otherwise decorative image.
	// A title or a whitespace-only aria-label does not override an empty alt.
	if label := image.get_attribute('aria-label') {
		if label.trim(' \t\n\r\f').len > 0 { return .image }
	}
	if labelled_by := image.get_attribute('aria-labelledby') {
		if dom.Node.first_valid_id(labelled_by, image.document()) != none { return .image }
	}
	return .none_
}

pub fn html_image_element_uses_srcset_or_picture(element &dom.HTMLImageElement) bool {
	return html_image_element_model_for_dom_element(element).uses_srcset_or_picture()
}

pub fn html_image_element_update_the_image_data(element &dom.HTMLImageElement, restart_animations bool, maybe_omit_events bool) {
	mut model := html_image_element_model_for_dom_element(element)
	model.update_the_image_data(restart_animations, maybe_omit_events)
}

pub fn html_image_element_update_the_image_data_impl(element &dom.HTMLImageElement, restart_animations bool, maybe_omit_events bool, update_the_image_data_count u64) {
	mut model := html_image_element_model_for_dom_element(element)
	model.update_the_image_data_impl(restart_animations, maybe_omit_events, update_the_image_data_count)
}

pub fn html_image_element_add_callbacks_to_image_request(element &dom.HTMLImageElement, image_request &ImageRequest, maybe_omit_events bool, url_string string, previous_url string, update_the_image_data_count u64) {
	mut model := html_image_element_model_for_dom_element(element)
	model.add_callbacks_to_image_request(image_request, maybe_omit_events, url_string, previous_url, update_the_image_data_count)
}

pub fn html_image_element_did_set_viewport_rect(element &dom.HTMLImageElement, viewport_rect dom.Rect) {
	mut model := html_image_element_model_for_dom_element(element)
	model.did_set_viewport_rect(viewport_rect)
}

pub fn html_image_element_react_to_changes_in_the_environment(element &dom.HTMLImageElement) {
	mut model := html_image_element_model_for_dom_element(element)
	model.react_to_changes_in_the_environment()
}

pub fn html_image_element_upgrade_pending_request_to_current_request(element &dom.HTMLImageElement) {
	mut model := html_image_element_model_for_dom_element(element)
	model.upgrade_pending_request_to_current_request()
}

pub fn html_image_element_handle_failed_fetch(element &dom.HTMLImageElement) {
	mut model := html_image_element_model_for_dom_element(element)
	model.handle_failed_fetch()
}

pub fn html_image_element_restart_the_animation(element &dom.HTMLImageElement) {
	mut model := html_image_element_model_for_dom_element(element)
	model.restart_the_animation()
}

pub fn html_image_element_select_an_image_source(element &dom.HTMLImageElement) ?ImageSourceAndPixelDensity {
	mut model := html_image_element_model_for_dom_element(element)
	return model.select_an_image_source()
}

pub fn html_image_element_set_source_set(element &dom.HTMLImageElement, source_set SourceSet) {
	mut model := html_image_element_model_for_dom_element(element)
	model.set_source_set(source_set)
}

pub fn html_image_element_animate(element &dom.HTMLImageElement) {
	mut model := html_image_element_model_for_dom_element(element)
	model.animate()
}

pub fn html_image_element_allows_auto_sizes(element &dom.HTMLImageElement) bool {
	return html_image_element_model_for_dom_element(element).allows_auto_sizes()
}

pub fn html_image_element_decoded_image_data(element &dom.HTMLImageElement) ?DecodedImageData {
	return html_image_element_model_for_dom_element(element).decoded_image_data()
}
