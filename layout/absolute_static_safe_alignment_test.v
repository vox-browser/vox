module layout

import html

fn test_abspos_flex_safe_static_position_falls_back_to_container_start() {
 for writing_mode in ['horizontal-tb', 'vertical-rl', 'vertical-lr'] {
  for direction in ['ltr', 'rtl'] {
   for flex_direction in ['row', 'column'] {
    for alignment in ['safe center', 'safe end'] {
     mut document := html.parse_document('<!doctype html><style>body{margin:0}
      #container{position:relative;display:flex;flex-direction:${flex_direction};width:40px;height:40px;writing-mode:${writing_mode};direction:${direction};align-items:${alignment}}
      #item{position:absolute;width:60px;height:60px}</style><div id="container"><div id="item"></div></div>')
     run_document_layout(document, 200, 200) or { panic('layout') }
     rect := (document.get_element_by_id('item') or { panic('item') }).get_bounding_client_rect()
     horizontal_cross := (flex_direction == 'column') == (writing_mode == 'horizontal-tb')
     low := if horizontal_cross { if writing_mode == 'horizontal-tb' { direction == 'ltr' } else { writing_mode == 'vertical-lr' } } else { writing_mode == 'horizontal-tb' || direction == 'ltr' }
     actual := if horizontal_cross { rect.x } else { rect.y }
     assert actual == if low { 0.0 } else { -20.0 }, '${writing_mode} ${direction} ${flex_direction} ${alignment}: ${actual}'
     document.finalize()
    }
   }
  }
 }
}

fn test_abspos_grid_safe_static_position_preserves_center_when_it_fits() {
 for direction in ['ltr', 'rtl'] {
  for size in [20, 60] {
   mut document := html.parse_document('<!doctype html><style>body{margin:0}
    #container{position:relative;display:grid;width:40px;height:40px;direction:${direction};place-items:safe center}
    #item{position:absolute;width:${size}px;height:${size}px}</style><div id="container"><div id="item"></div></div>')
   run_document_layout(document, 200, 200) or { panic('layout') }
   rect := (document.get_element_by_id('item') or { panic('item') }).get_bounding_client_rect()
   assert rect.x == if size == 20 { 10.0 } else if direction == 'ltr' { 0.0 } else { -20.0 }
   assert rect.y == if size == 20 { 10.0 } else { 0.0 }
   document.finalize()
  }
 }
}
