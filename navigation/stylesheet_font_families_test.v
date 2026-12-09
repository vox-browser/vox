module main

fn test_stylesheet_font_families_follow_declarations_and_shorthands() {
	mut families := []string{}
	stylesheet_font_families('body { font-family:Verdana, Geneva, sans-serif; font-size:10pt; }
.x{font: italic bold 12px/30px "Lucida Grande", Arial, serif !important} pre{font-family: monospace}
a:hover{color:red} .y{font-family:inherit} .z{font-family: var(--face)} .w{FONT-FAMILY:\'Verdana\'}
.v{font:10pt Georgia}', mut families)
	assert families == ['Verdana', 'Geneva', 'sansserif', 'Lucida Grande', 'Arial', 'serif', 'monospace', 'Georgia']
	mut capped := []string{}
	mut many := ''
	for index in 0 .. 20 { many += 'p{font-family:F${index}}' }
	stylesheet_font_families(many, mut capped)
	assert capped.len == max_warmed_stylesheet_font_families
}
