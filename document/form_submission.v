module main

import browserjs
import dom
import html
import platform

@[heap]
struct NativeLibJSFormSubmissionHost {}

fn (_ &NativeLibJSFormSubmissionHost) submit_form(element &dom.Element, target string, submission html.FormSubmission) ! {
	submit_browser_form(element, target, submission, .libjs)!
}

fn install_libjs_form_submission_host(mut runtime browserjs.Runtime) ! {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	runtime.set_libjs_form_submission_host(&NativeLibJSFormSubmissionHost{})!
}

fn browser_form_document_resource(submission html.FormSubmission) html.DocumentResource {
	if submission.method != .post { return html.EmptyDocumentResource{} }
	return html.POSTResource{
		request_body: submission.body.clone()
		request_content_type: match submission.encoding {
			.url_encoded { .application_x_www_form_urlencoded }
			.multipart { .multipart_form_data }
			.plain_text { .text_plain }
		}
		request_content_type_directives: if submission.encoding == .multipart {
			[html.POSTResourceDirective{type_: 'boundary', value: submission.content_type.all_after('boundary=')}]
		} else { []html.POSTResourceDirective{} }
	}
}

// Use the same navigable and child-document owner as iframe src navigations.
// A form POST retains its body and MIME boundary through the Fetch pipeline.
fn submit_browser_form(element &dom.Element, target string, submission html.FormSubmission, engine browserjs.Engine) ! {
	document := element.document()
	capture_password_from_form_submission(document, submission)
	host := document.navigable() or { return }
	if host.html_model_handle_ == unsafe { nil } { return }
	mut model := unsafe { &html.NavigableModel(host.html_model_handle_) }
	mut manager := browser_child_document_host(document, engine)
	mut messages := []string{}
	// A previous submission's cleanup can remove its frame and create another
	// with the same name in this script task, before the next host poll.
	// Retire the removed context before resolving the new form target.
	for mut child in manager.children {
		if !child.closed && !child.element.as_node().is_connected() { child.close() }
	}
	manager.discover(document, mut messages)
	chosen := model.choose_a_navigable(target, false)!
	mut destination := chosen.navigable or { return }
	// The shell owns top-level URL loads. A direct model navigation would
	// replace its active Document without installing that page in BrowserApp.
	// GET carries its form data in the URL; POST and child navigations keep
	// the typed resource path below.
	if submission.method == .get && destination.is_top_level_traversable() {
		native := destination.host_navigable()
		if native.navigate_callback_ != unsafe { nil } {
			native.navigate(submission.url, document, submission.referrer_policy, match submission.user_involvement {
				.browser_ui { dom.UserNavigationInvolvement.browser_ui }
				.activation { dom.UserNavigationInvolvement.activation }
				.none_ { dom.UserNavigationInvolvement.none }
			})!
			return
		}
	}
	for mut child in manager.children {
		if child.closed || voidptr(child.navigable) != voidptr(destination) { continue }
		// This navigation supersedes the frame's current attributes. A later
		// attribute mutation still starts its own navigation in the host poll.
		child.observed = true
		child.src = child.element.get_attribute_value('src').clone()
		child.srcdoc = if value := child.element.get_attribute('srcdoc') { ?string(value.clone()) } else { none }
		child.hold_load_delay()
	}
	destination.navigate(html.NavigableNavigateParams{
		url: submission.url
		source_document: document
		document_resource: browser_form_document_resource(submission)
		source_element: element
		referrer_policy: html.referrer_policy_from_string(submission.referrer_policy) or { html.ReferrerPolicy.empty_string }
		user_involvement: match submission.user_involvement {
			.browser_ui { .browser_ui }
			.activation { .activation }
			.none_ { .none }
		}
	})!
}
