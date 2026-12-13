module layout

import dom
import html

fn fixed_pct_norm_content_width(source string, policy dom.FontRenderingPolicy, ids []string) []f64 {
	mut document := html.parse_document(source)
	document.set_font_rendering_policy(policy)
	result := run_document_layout(document, 800, 600) or { panic('layout') }
	mut widths := []f64{}
	for id in ids {
		element := document.get_element_by_id(id) or { panic(id) }
		bridge := element.as_node().layout_node() or { panic('bridge') }
		node := unsafe { &Node(bridge.layout_handle) }
		used := result.used_values_for(node.as_node_with_style() or { panic('style') }) or {
			panic('used')
		}
		widths << used.content_width().to_double()
	}
	document.finalize()
	return widths
}

fn fixed_pct_norm_source(mode string) string {
	return '<!doctype html><style>body{margin:0}table{width:300px;border-spacing:0;table-layout:${mode}}td{border:0;padding:0;width:80%}</style><table><tr><td id="first"><div style="width:1px;height:10px"></div></td><td id="second"><div style="width:1px;height:10px"></div></td></tr></table>'
}

// table-layout:fixed: two 80% columns sum to 160%, so each is scaled by
// 100/160 and both get half of the 300px table. Before 967a5ff53 the fixed
// path used the ordered clamp (80% then the remaining 20%) and gave 240/60.
fn test_fixed_table_scales_percentage_columns_above_one_hundred_percent() {
	for policy in [dom.FontRenderingPolicy.libweb, .chromium] {
		widths := fixed_pct_norm_content_width(fixed_pct_norm_source('fixed'), policy,
			['first', 'second'])
		assert widths == [150.0, 150.0]
	}
}

// Automatic layout keeps the ordered clamp: the first column takes its 80%
// and the second only the remaining 20%.
fn test_auto_table_keeps_ordered_percentage_clamping() {
	for policy in [dom.FontRenderingPolicy.libweb, .chromium] {
		widths := fixed_pct_norm_content_width(fixed_pct_norm_source('auto'), policy,
			['first', 'second'])
		assert widths == [240.0, 60.0]
	}
}
