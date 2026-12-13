module layout

import html

fn test_flex_main_auto_margin_survives_cross_size_relayout() {
 document := html.parse_document('<!doctype html><style>
 #flex { display:flex; width:300px; height:100px }
 #one, #two { flex:none; width:50px }
 #two { margin-left:auto }
 </style><div id="flex"><div id="one"></div><div id="two"></div></div>')
 result := run_document_layout(document, 800, 600) or { panic('layout failed') }
 two := used_for_id(result, 'two')
 assert two.offset.x().to_double() == 250
 assert two.margin_left.to_double() == 200
 assert two.content_height().to_double() == 100
}

fn test_wrapping_column_flex_preserves_used_auto_margins() {
 document := html.parse_document('<!doctype html><style>
 #flex { display:flex; flex-flow:column wrap; width:200px; height:100px }
 #one, #two { flex:none; width:40px; height:30px }
 #two { margin-top:auto; margin-left:auto; margin-right:auto }
 </style><div id="flex"><div id="one"></div><div id="two"></div></div>')
 result := run_document_layout(document, 800, 600) or { panic('layout failed') }
 two := used_for_id(result, 'two')
 assert two.offset.x().to_double() == 80
 assert two.offset.y().to_double() == 70
 assert two.margin_top.to_double() == 40
 assert two.margin_left.to_double() == 80
 assert two.margin_right.to_double() == 80
}
