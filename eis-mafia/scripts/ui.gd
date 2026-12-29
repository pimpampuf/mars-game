class_name Ui
# Gemeinsames Aussehen: Schriften, Farben, Knöpfe.
const INK := Color("2b1420"); const CREAM := Color("fff3da"); const PINK := Color("ff5f9e"); const GOLD := Color("ffd23c"); const MINT := Color("63e0b0")
static var F: Font; static var B: Font
static func fonts() -> void:
	if F: return
	F = load("res://fonts/LilitaOne-Regular.ttf"); var v := FontVariation.new(); v.base_font = load("res://fonts/Nunito.ttf"); v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 850}; B = v
static func box(c: Color, r := 14, bw := 0, bc := INK, m := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(r); s.set_border_width_all(bw); s.border_color = bc; s.set_content_margin_all(m); s.anti_aliasing_size = 1.2; return s
static func button(t: String, c := CREAM, size := 26) -> Button:
	fonts(); var b := Button.new(); b.text = t; b.add_theme_font_override("font", F); b.add_theme_font_size_override("font_size", size); b.focus_mode = Control.FOCUS_NONE; var dark := c.get_luminance() < 0.45
	for k in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(k, CREAM if dark else INK)
	b.add_theme_color_override("font_disabled_color", Color(0.4, 0.33, 0.35))
	var n := box(c, 16, 4, INK, 12); n.shadow_color = Color(INK, 0.55); n.shadow_size = 1; n.shadow_offset = Vector2(0, 5); b.add_theme_stylebox_override("normal", n); var h := n.duplicate(); h.bg_color = c.lightened(0.25); b.add_theme_stylebox_override("hover", h); var p := n.duplicate(); p.bg_color = c.darkened(0.12); p.shadow_offset = Vector2(0, 1); b.add_theme_stylebox_override("pressed", p); var d := n.duplicate(); d.bg_color = Color("b8a8a0"); b.add_theme_stylebox_override("disabled", d)
	return b
static func label(t: String, size := 22, c := INK, head := false) -> Label:
	fonts(); var l := Label.new(); l.text = t; l.add_theme_font_override("font", F if head else B); l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", c); return l
static func panel(m := 24) -> PanelContainer: var p := PanelContainer.new(); var s := box(CREAM, 26, 5, INK, m); s.shadow_color = Color(0, 0, 0, 0.35); s.shadow_size = 14; s.shadow_offset = Vector2(0, 8); p.add_theme_stylebox_override("panel", s); return p
