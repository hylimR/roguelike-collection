extends Control
## Konbini Empire UI: builds every control in code, runs the sim in real time (pausing for cards and reports) and
## turns clicks and keys into sim actions.

const Sim := preload("res://sim.gd")
const StoreView := preload("res://store_view.gd")
const Audio := preload("res://audio.gd")

# island-life palette: cream bubbles, cocoa text, mint tags, a yellow highlight under the pointer
const INK := Color("6b5236")
const PAPER := Color("fffaea")
const GROUND := Color("f3e9cc")
const LINE := Color("e6d7b0")
const GREEN := Color("3f9e4a")
const ORANGE := Color("e98a1d")
const RED := Color("e05a4e")
const BLUE := Color("1f9e8e")
const MUTED := Color("a08c69")
const MINT := Color("4fc4ab")
const YELLOW := Color("fbe27c")
const SHADOW := Color(0.42, 0.3, 0.15, 0.25)
const RARITY_COLOR := {"common": Color("a08c69"), "rare": Color("3a9bd9"), "epic": Color("a36fd6"), "legendary": Color("e8a317")}
const DISTRICT_COLOR := {"sakura": Color("d9708f"), "campus": Color("3a9bd9"), "onsen": Color("e0903a"), "ekimae": Color("1f9e8e"), "neon": Color("8a5cc8")}
const ABILITY_KEYS := ["flyer", "timeSale", "counter", "influencer", "truck"]
const ABILITY_ICON := {"flyer": 1, "timeSale": 11, "counter": "torn_sale", "influencer": "live_phone", "truck": 7}  # perks.png frames, or a picture drawn in code
const CARD_ICON := {  # [sheet, frame] for each card's picture (a "walk" row: that person off the street, "drawn" one drawn in code); product lines use their product, abilities their key
	"charm": ["perks", 0], "premium": ["drawn", "premium_tag"], "swift": ["drawn", "scan_gun"], "learner": ["decor", 8], "spirit": ["walk", 21],
	"bulk": ["drawn", "bulk_cases"], "bow": ["drawn", "polite_bow"], "impulse": ["walk", 0], "maneki": ["perks", 9], "nightOwl": ["decor", 9],
	"earlyBird": ["perks", 3], "upsell": ["drawn", "upsell_basket"], "pointCard": ["perks", 4], "comboMaster": ["drawn", "combo_meter"], "thickSkin": ["drawn", "shield"],
	"hotStreak": ["perks", 5], "negotiator": ["drawn", "lease_deal"], "hr": ["drawn", "pay_packet"], "teamSpirit": ["drawn", "team_trio"], "spotless": ["drawn", "wet_sign"],
	"investor": ["drawn", "piggy_bank"], "goldenHour": ["decor", 4], "omotenashi": ["walk", 5], "cat": ["drawn", "store_cat"],
	"floor": ["drawn", "wall_through"], "neon": ["drawn", "neon_board"], "register2": ["drawn", "second_till"], "bigShelves": ["perks", 2], "vending": ["decor", 2],
	"gacha": ["decor", 3], "atm": ["decor", 6], "bench": ["drawn", "bench_planters"], "camera": ["perks", 6], "delivery": ["drawn", "delivery_bike"],
	"r_franchise": ["drawn", "fame_sign"], "r_warchest": ["drawn", "war_chest"], "r_killer": ["drawn", "knockout_glove"], "r_express": ["drawn", "bullet_train"], "r_scholar": ["drawn", "mortarboard"],
	"r_hq": ["drawn", "head_office"], "r_logistics": ["drawn", "warehouse"], "r_brand": ["drawn", "tv_ad"], "r_academy": ["walk", 10],
}
const ROLE_ICON := {"cashier": "TILL", "stocker": "STOCK", "cleaner": "CLEAN", "guard": "GUARD", "promoter": "PROMO"}
const ROLE_COLOR := {"cashier": Color("e98a1d"), "stocker": Color("3f9e4a"), "cleaner": Color("3a9bd9"), "guard": Color("7a68c8"), "promoter": Color("e0609a")}
const BUST_H := 58  # a person on a card stands in a frame from the chest up
const CARD_W := 232  # the store card in the top-right corner

var sim := Sim.new()
var tex := {}
var view: StoreView
var speed := 1
var held := false  # paused with Space
var focused := true
var modal: Control
var modal_keys := {}
var modal_kind := ""
var report := {}  # the night's report on screen, to lay it out again when the screen turns
var over_prev := 0  # the best score before this run's, so the bankrupt card laid out again still calls a new best
var best := ConfigFile.new()
var audio: Audio
var sound_btn: Button
var bold: FontVariation
var toasts: Array = []  # [text, color, seconds left]
var ui_t := 0.0
var shelf_sig := ""

var lbl_cash: Label
var lbl_level: Label
var xp_bar: ProgressBar
var lbl_rating: Label
var lbl_bills: Label
var bills_chip: PanelContainer
var speed_btn: Button
var pause_btn: Button
var seed_btn: Button
var seed_code: Label  # the seed on its sunken tag in the seed button
var tabs: HFlowContainer
var ability_row: HBoxContainer
var pick_btn: Button
var well_style: StyleBoxTexture
var pick_badge: Label
var info: RichTextLabel
var info_lines: Array = []
var info_face: TextureRect
var face_cut := [[], 0.0]  # [lines, text width] the face was last dropped at, so the relayout that follows keeps it off
var cap_tex := {}  # key -> a keycap drawn once in its own small viewport, inlined in the bubble's text
var head: Label
var kind_chip: PanelContainer
var kind_lbl: Label
var quirk_lbl: Label
var card_stats := {}  # stat name -> its row on the store card's well
var event_tag: PanelContainer
var event_lbl: Label
var rival_chip: PanelContainer
var rival_name: Label
var rival_tier: Label
var rival_lbl: Label
var rival_bar: ProgressBar
var shelf_box: GridContainer
var store_card: PanelContainer
var staff_btn: Button
var grow_btn: Button
var store_btn: Button
var city_btn: Button
var banner: PanelContainer
var banner_text := ""
var transport_icons: Array[ImageTexture] = []  # the pause button's pause and play glyphs
var sound_icons: Array[ImageTexture] = []  # the sound button's speaker: two waves, one (music off), crossed out
var top_row: HFlowContainer
var clock_keys: HBoxContainer  # pause, speed, sound and seed under the clock
var news_line: HBoxContainer  # on a portrait screen the bubble and the dock each take a line of their own
var dock_line: HBoxContainer
var bubble: PanelContainer
var dock: HBoxContainer
var hud_rows: Array[Container] = []  # the HUD's rows over the view, whose chips the map's labels keep clear of
var dev_js: JavaScriptObject  # keeps the web build's dev hook alive


func _ready() -> void:
	for n in ["products", "perks", "decor", "outdoor", "vehicles", "walk", "storefronts", "landmarks", "tokyo", "bg_konbini", "props"]:
		tex[n] = load("res://art/%s.png" % n)
	theme = make_theme()
	best.load("user://best.cfg")
	audio = Audio.new()
	add_child(audio)
	build()
	get_window().size_changed.connect(fit_hud)
	resized.connect(fit_modal)
	fit_hud()
	new_run("")
	if OS.has_feature("web") and "dev" in str(JavaScriptBridge.eval("location.search")):
		dev_js = JavaScriptBridge.create_callback(dev_eval)
		JavaScriptBridge.get_interface("window").konbiniEval = dev_js


## Web build opened with ?dev: window.konbiniEval(code) runs GDScript as the body of
## func run(main) and leaves its return value, as a string, in window.konbiniResult.
func dev_eval(args: Array) -> void:
	var s := GDScript.new()
	s.source_code = "extends RefCounted\nfunc run(main):\n\t" + str(args[0]).replace("\n", "\n\t")
	var out = "compile error"
	if s.reload() == OK:
		out = s.new().run(self)
	JavaScriptBridge.get_interface("window").konbiniResult = str(out)


# ---------- theme & widget helpers ----------

## A rounded bubble: `lip` darkens the bottom edge like a pressable key, `shadow` lifts it off the page.
func box(bg: Color, radius := 12, pad := 6, lip := 0, shadow := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.border_width_bottom = lip
	s.border_color = bg.darkened(0.16)
	s.shadow_size = shadow
	s.shadow_offset = Vector2(0, shadow / 2.0)
	s.shadow_color = SHADOW
	return s


func pill_box(bg: Color, lip := 3, shadow := 2) -> StyleBoxFlat:
	var s := box(bg, 14, 4, lip, shadow)
	s.content_margin_left = 12
	s.content_margin_right = 12
	return s


func make_theme() -> Theme:
	var th := Theme.new()
	var f: FontFile = load("res://fonts/Nunito.ttf")
	f.fallbacks = [load("res://fonts/NotoSans-Regular.ttf"), load("res://fonts/NotoSansMath-Symbols.ttf")]  # ō ū ∞, then ★ ♪ ▾ (no system fonts on the web)
	var wght := TextServerManager.get_primary_interface().name_to_tag("wght")  # a "wght" string key is ignored
	var regular := FontVariation.new()
	regular.base_font = f
	regular.variation_opentype = {wght: 700}
	bold = FontVariation.new()
	bold.base_font = f
	bold.variation_opentype = {wght: 900}
	th.default_font = regular
	th.default_font_size = 13
	th.set_font("font", "Button", bold)
	th.set_stylebox("normal", "Button", pill_box(PAPER))
	th.set_stylebox("hover", "Button", pill_box(YELLOW))
	th.set_stylebox("pressed", "Button", pill_box(YELLOW.darkened(0.06), 1, 1))
	th.set_stylebox("disabled", "Button", pill_box(Color("f1e8d2"), 0, 0))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		th.set_color(c, "Button", INK)
	th.set_color("font_disabled_color", "Button", Color("cdbd9a"))
	th.set_color("icon_disabled_color", "Button", Color(1, 1, 1, 0.35))
	th.set_stylebox("panel", "PanelContainer", box(PAPER, 20, 12, 0, 5))
	th.set_color("font_color", "Label", INK)
	th.set_constant("line_spacing", "Label", -2)  # Nunito's own line gap is already loose; Godot's +3 made wrapped text read double-spaced
	var field := box(Color.WHITE, 14, 8)
	field.content_margin_left = 16  # clear of the rounded corner, so text doesn't hug the rim
	field.content_margin_right = 16
	field.set_border_width_all(2)
	field.border_width_top = 4  # a heavier top rim reads as the field sunk into its tile
	field.border_color = LINE.darkened(0.06)
	th.set_stylebox("normal", "LineEdit", field)
	var focus: StyleBoxFlat = field.duplicate()
	focus.border_color = MINT
	th.set_stylebox("focus", "LineEdit", focus)
	th.set_color("font_color", "LineEdit", INK)
	th.set_color("font_placeholder_color", "LineEdit", MUTED)
	th.set_color("caret_color", "LineEdit", MINT.darkened(0.2))
	th.set_constant("caret_width", "LineEdit", 2)
	th.set_color("selection_color", "LineEdit", Color(MINT, 0.35))
	th.set_color("font_selected_color", "LineEdit", INK)
	th.set_stylebox("panel", "TooltipPanel", box(INK, 10, 6))
	th.set_color("font_color", "TooltipLabel", PAPER)
	th.set_stylebox("background", "ProgressBar", box(Color("ece0c0"), 4, 0))
	th.set_stylebox("fill", "ProgressBar", box(MINT, 4, 0))
	th.set_stylebox("scroll", "VScrollBar", box(Color("f1e8d2"), 4, 0))
	for k in ["grabber", "grabber_highlight", "grabber_pressed"]:
		th.set_stylebox(k, "VScrollBar", box(LINE.darkened(0.1), 4, 0))
	return th


func label(text: String, color := INK, px := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	if px > 0:
		l.add_theme_font_size_override("font_size", px)
	if px >= 15:
		l.add_theme_font_override("font", bold)
	return l


func para(text: String, color := MUTED, w := 270) -> Label:
	var l := label(text, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = w
	return l


func button(text: String, cb: Callable, tip := "") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	b.pressed.connect(audio.play.bind("click"))
	b.pressed.connect(cb)
	return b


## A button filled in the given colour with white text, for the one action a modal leads to.
## A trailing "  [Key]" becomes a cream keycap after the label, like the intro's key legend.
func primary(b: Button, c := MINT) -> Button:
	for k in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(k, pill_box(c.lightened(0.12) if k == "hover" else c, 1 if k == "pressed" else 3, 1 if k == "pressed" else 2))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	var s := box(PAPER, 7, 0, 2)
	s.border_color = c.darkened(0.3)
	s.content_margin_left = 8
	s.content_margin_right = 8
	var words := key_face(b, Color.WHITE, 17, s, c.darkened(0.4), 44)
	if words:
		words.add_theme_color_override("font_shadow_color", c.darkened(0.3))
		words.add_theme_constant_override("shadow_offset_y", 2)
		words.add_theme_constant_override("shadow_offset_x", 0)
	return b


## A cream button's trailing "  [Key]" as a white keycap after its label, like the intro's key legend. Set `disabled`
## first: an unaffordable button keeps its label readable in muted ink over a sunken cap.
func keyed(b: Button) -> Button:
	var off := b.disabled
	var s := box(LINE.lerp(Color.WHITE, 0.45) if off else Color.WHITE, 7, 0, 2)
	s.set_border_width_all(1)
	s.border_width_bottom = 1 if off else 3
	s.border_color = LINE.darkened(0.18)
	s.content_margin_left = 8
	s.content_margin_right = 8
	key_face(b, MUTED if off else INK, 15, s, MUTED if off else INK, 34)
	return b


## Swaps a button's "Label  [Key]" text for the label in `px` beside the key on a cap styled `cap_box`, centred on the
## face above its lip. Returns the label, or null when the text has no key.
func key_face(b: Button, color: Color, px: int, cap_box: StyleBox, key_color: Color, h: int) -> Label:
	var at := b.text.rfind("  [")
	if at < 0 or not b.text.ends_with("]"):
		return null
	var key := b.text.substr(at + 3, b.text.length() - at - 4)
	var words := label(b.text.substr(0, at), color, px)
	var cap := PanelContainer.new()
	cap.add_theme_stylebox_override("panel", cap_box)
	var kl := label(key, key_color, 12)
	kl.add_theme_font_override("font", bold)
	cap.add_child(kl)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.add_child(words)
	hb.add_child(cap)
	var mid := CenterContainer.new()
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mid.offset_bottom = -2  # centred on the face, above the lip
	mid.add_child(hb)
	for n in [mid, hb, words, cap, kl]:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.text = ""
	b.custom_minimum_size = Vector2(maxf(b.custom_minimum_size.x, bold.get_string_size(words.text, 0, -1, px).x + bold.get_string_size(key, 0, -1, 12).x + 66), h)
	b.add_child(mid)
	return words


## The seed button's face: a small SEED over to the left of the seed in bold ink on a sunken tag, then New run in teal.
func seed_face(b: Button) -> void:
	var cap := label("SEED", MUTED, 10)
	seed_code = label("", INK, 13)
	seed_code.add_theme_font_override("font", bold)
	var tag := PanelContainer.new()
	var ts := box(GROUND.darkened(0.04), 7, 0)
	ts.border_width_top = 1  # sunk under its top edge
	ts.border_color = LINE.darkened(0.12)
	ts.content_margin_left = 7
	ts.content_margin_right = 7
	tag.add_theme_stylebox_override("panel", ts)
	tag.add_child(seed_code)
	var go := label("New run", BLUE, 11)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	for c in [cap, tag, go]:
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(c)
	var mid := CenterContainer.new()
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mid.offset_bottom = -2  # centred on the face, above the lip
	mid.add_child(hb)
	for n in [mid, hb, cap, tag, seed_code, go]:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(mid)


func progress(color: Color, h := 8) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.custom_minimum_size.y = h
	p.max_value = 1.0
	p.add_theme_stylebox_override("fill", box(color, roundi(h / 2.0), 0))
	p.add_theme_stylebox_override("background", box(Color("ece0c0"), roundi(h / 2.0), 0))
	return p


## The rival's takings gauge, as on its plate over the roof: a gloss along the fill and a notch at each quarter on a sunken brown track.
func rival_gauge(color: Color, h: int) -> ProgressBar:
	var p := progress(color, h)
	p.add_theme_stylebox_override("background", box(Color(0.42, 0.3, 0.15, 0.3), roundi(h / 2.0), 0))
	p.draw.connect(func():
		var r := Rect2(Vector2.ZERO, p.size)
		if p.value > 0.0:
			var fw := maxf(r.size.y, r.size.x * float(p.value))
			p.draw_style_box(box(Color(1, 1, 1, 0.35), 2, 0), Rect2(Vector2(4, 1.5), Vector2(fw - 8, 2.5)))
		for q in [0.25, 0.5, 0.75]:
			p.draw_rect(Rect2(Vector2(roundf(r.size.x * q) - 0.5, 1.5), Vector2(1, r.size.y - 3)), Color(0.3, 0.2, 0.1, 0.35)))
	return p


## A cream tag holding a few widgets, for the floating HUD.
func chip(parts: Array, bg := PAPER) -> PanelContainer:
	var p := PanelContainer.new()
	var s := pill_box(bg, 0, 3)
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in parts:
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(c)
	p.add_child(h)
	return p


## A fight card's VS: bold white on a round badge in `bg`, ringed in cream on its own drop shadow, tilted a little.
func vs_badge(bg: Color) -> Control:
	var p := PanelContainer.new()
	var s := box(bg, 15, 0, 0, 3)
	s.set_border_width_all(2)
	s.border_color = PAPER
	p.add_theme_stylebox_override("panel", s)
	p.custom_minimum_size = Vector2(30, 30)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label("VS", Color.WHITE, 12)
	l.add_theme_font_override("font", bold)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.pivot_offset = Vector2(15, 15)
	p.rotation = deg_to_rad(-8)
	return p


## A store tab's alert: a white glyph on a small disc in `bg`, ringed in cream on its own drop shadow, breaking the tab's
## top edge at its right end.
func alert_badge(bg: Color, glyph: String) -> Control:
	var p := PanelContainer.new()
	var s := box(bg, 9, 0, 0, 2)
	s.set_border_width_all(2)
	s.border_color = PAPER
	p.add_theme_stylebox_override("panel", s)
	p.custom_minimum_size = Vector2(18, 18)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(glyph, Color.WHITE, 11)
	l.add_theme_font_override("font", bold)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.visible = false
	return p


## A name tag: a label on a colored pill, tilted a little.
func tag(l: Label, bg: Color) -> PanelContainer:
	var p := chip([l], bg)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.rotation = deg_to_rad(-2.5)
	return p


func frame(sheet: String, i: int, cell: int) -> AtlasTexture:
	var t := AtlasTexture.new()
	t.atlas = tex[sheet]
	t.region = Rect2(i * cell, 0, cell, cell)
	return t


## The pending-card key's picture: three cards fanned out from their foot, cream with an amber band, the front one starred.
func card_fan() -> ImageTexture:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var bands := [MINT, ORANGE, Color("e57fa4")]
	for y in n:
		for x in n:
			var c := Color(0, 0, 0, 0)
			for i in [0, 2, 1]:  # the middle card last, in front
				var a := deg_to_rad((i - 1) * 20.0)
				var q := Vector2(x + 0.5 - 32, y + 0.5 - 58).rotated(-a) + Vector2(0, 26)  # the card's own frame, its centre at 0
				var d := Vector2(absf(q.x) - 11, absf(q.y) - 17)
				var sd := Vector2(maxf(d.x, 0), maxf(d.y, 0)).length() + minf(maxf(d.x, d.y), 0.0) - 3.0  # rounded box, r 3
				var cov := clampf(0.5 - sd, 0.0, 1.0)
				if cov <= 0.0:
					continue
				var f: Color = INK if sd > -2.0 else (bands[i] if q.y < -8 else PAPER)
				if i == 1 and q.y >= -8 and sd <= -2.0 and absf(q.x) + absf(q.y - 6) * 0.9 < 6:
					f = ORANGE
				c = c.blend(Color(f, cov))
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


## The city key's picture: a map folded in three, its panels shaded by the folds, a river and a park on it under a red pin.
func folded_map() -> ImageTexture:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var pin := Vector2(42, 19)
	for y in n:
		for x in n:
			var px := Vector2(x + 0.5, y + 0.5)
			var k := clampi(int((px.x - 6.0) / 17.34), 0, 2)
			var f := fposmod(px.x - 6.0, 17.34) / 17.34
			var v := px.y - (f if k % 2 == 0 else 1.0 - f) * 5.0  # accordion folds: each panel tilts the other way
			var d := Vector2(absf(px.x - 32) - 26, absf(v - 34.5) - 16)
			var sd := Vector2(maxf(d.x, 0), maxf(d.y, 0)).length() + minf(maxf(d.x, d.y), 0.0) - 2.0
			var c := Color(0, 0, 0, 0)
			var cov := clampf(0.5 - sd, 0.0, 1.0)
			if cov > 0.0:
				var m := Color("f3e7c4")
				if absf(px.x + v * 0.55 - 44) < 3.2:
					m = Color("6fb4e0")
				elif Vector2((px.x - 18) * 0.8, v - 42).length() < 6.5:
					m = Color("8cc86a")
				elif absf(v - 27) < 0.8 or absf(px.x - 0.4 * v - 38) < 0.8:
					m = Color("dcc79a")
				m = m.darkened(0.16 if k == 1 else 0.0).lightened(0.12 * (1.0 - f) if k != 1 else 0.0)
				if sd > -2.0 or k > 0 and f < 0.07:
					m = INK
				c = Color(m, cov)
			var sh := Vector2((px.x - pin.x) / 6.0, (px.y - 35.5) / 2.0).length()
			if sh < 1.0 and cov > 0.0 and sd <= -2.0:
				c = c.blend(Color(0.2, 0.12, 0.05, 0.35 * (1.0 - sh)))
			var q := px - pin
			var tear := q.length() - 8.0
			if q.y > 0.0:
				tear = minf(tear, maxf(absf(q.x) - 8.0 * (1.0 - q.y / 16.0), q.y - 16.0))
			var pc := clampf(0.5 - tear, 0.0, 1.0)
			if pc > 0.0:
				var fill: Color = INK if tear > -2.0 else (PAPER if q.length() < 3.2 else RED.lightened(0.25 if q.x + q.y < -5.0 else 0.0))
				c = c.blend(Color(fill, pc))
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


## A key with its icon over a short caption: cream for abilities and shelves, colored (white caption) for the app dock.
func key_button(cb: Callable, tip: String, ic: Texture2D, w: int, h: int, radius: int, c := PAPER) -> Button:
	var b := button("", cb, tip)
	b.custom_minimum_size = Vector2(w, h)
	b.size_flags_vertical = Control.SIZE_SHRINK_END
	b.icon = ic
	b.expand_icon = true  # otherwise the 80 px frame sets the key's height
	b.add_theme_constant_override("icon_max_width", 26)
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size", 11)
	for k in ["normal", "hover", "pressed", "disabled"]:
		var s: StyleBoxFlat = theme.get_stylebox(k, "Button").duplicate()
		if c != PAPER:
			if k == "disabled":  # a faded, flat key in its own color, so the dock keeps its colors
				s = box(c.lerp(Color("f1e8d2"), 0.55), radius, 4, 2, 0)
			else:
				s = box(c.lightened(0.15) if k == "hover" else c, radius, 4, 1 if k == "pressed" else 3, 1 if k == "pressed" else 2)
		s.set_corner_radius_all(radius)
		s.set_content_margin_all(4)
		b.add_theme_stylebox_override(k, s)
	if c != PAPER:
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(k, Color.WHITE)
		b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.85))
		b.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.6))
	return b


## A locked ability key sinks into a well with its art pressed in one tone; one cooling down keeps its art and counts down
## in orange under the wipe, so the two no longer look the same.
func ability_look(a: Button, state: String) -> void:
	if a.get_meta("look", "") == state:
		return
	a.set_meta("look", state)
	if not a.has_meta("art"):
		a.set_meta("art", a.icon)
		a.set_meta("shape", silhouette(a.icon))
	if not a.has_node("Lock"):
		if not tex.has("padlock"):
			tex["padlock"] = padlock()
		var l := TextureRect.new()
		l.name = "Lock"
		l.texture = tex.padlock
		l.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		l.offset_left = -19
		l.offset_top = -21
		l.offset_right = 1
		l.offset_bottom = -1
		a.add_child(l)
	a.get_node("Lock").visible = state == "locked"
	var off: StyleBox
	if state == "locked":
		off = well_box()
		a.icon = a.get_meta("shape")
		a.add_theme_color_override("icon_disabled_color", Color("dcc797"))
		a.add_theme_color_override("font_disabled_color", Color("a99062"))
	else:
		off = box(PAPER, 27, 4, 1, 1)
		a.icon = a.get_meta("art")
		a.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.8))
		a.add_theme_color_override("font_disabled_color", ORANGE if state == "cooling" else MUTED)
	a.add_theme_stylebox_override("disabled", off)


## The locked ability key's badge: a brass padlock on a steel shackle, a dark keyhole in its body, edged in ink.
func padlock() -> ImageTexture:
	var n := 40
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var o := Vector2(20, 14)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var q := p - o
			var arc := absf(q.length() - 7.5) if q.y < 0.0 else absf(absf(q.x) - 7.5)
			var shackle := maxf(arc - 1.9, q.y - 10.0)
			var d := Vector2(absf(p.x - 20) - 12.0, absf(p.y - 27) - 9.0)
			var body := Vector2(maxf(d.x, 0), maxf(d.y, 0)).length() + minf(maxf(d.x, d.y), 0.0) - 3.0
			var sd := minf(shackle, body)
			var cov := clampf(1.6 - sd, 0.0, 1.0)  # the ink edge, round the fill
			if cov <= 0.0:
				continue
			var c := Color(Color("4a3826"), cov)
			var f := clampf(0.5 - sd, 0.0, 1.0)
			if body < 0.5:
				var brass := Color("e6b54a").lerp(Color("b5832c"), clampf((p.y - 19.0) / 16.0, 0.0, 1.0))
				if p.y < 21.0 and absf(p.x - 20) < 9.0:
					brass = brass.lightened(0.25)
				var k := Vector2(p.x - 20, p.y - 25)
				var hole := minf(k.length() - 2.6, maxf(absf(k.x) - 1.3 - k.y * 0.15, maxf(-k.y, k.y - 7.0)))
				c = c.blend(Color(brass.lerp(Color("4a3826"), clampf(0.5 - hole, 0.0, 1.0)), clampf(0.5 - body, 0.0, 1.0)))
			elif f > 0.0:
				var steel := Color("cfc6b4").lerp(Color("8f8676"), clampf((q.x + q.y * 0.4 + 6.0) / 12.0, 0.0, 1.0))
				c = c.blend(Color(steel, f))
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


## A cream key like the ready ones, rim, lip and shadow, with its face sunk into a well shaded under its top edge,
## so a locked key still stands off light paving.
func well_box() -> StyleBoxTexture:
	if well_style == null:
		var img := Image.create(116, 120, false, Image.FORMAT_RGBA8)  # drawn at twice the key's size, as the HUD scales up
		var c0 := Vector2(29, 29)
		for y in 120:
			for x in 116:
				var p := Vector2(x + 0.5, y + 0.5) / 2.0
				var cov := func(o: Vector2, r: float) -> float: return clampf((r - (p - o - c0).length()) * 2.0 + 0.5, 0.0, 1.0)
				var c := Color(SHADOW, SHADOW.a * clampf((28.5 - (p - c0 - Vector2(0, 2)).length()) / 2.0, 0.0, 1.0))
				c = c.blend(Color(PAPER.darkened(0.16), cov.call(Vector2(0, 1), 27.0)))
				c = c.blend(Color(PAPER, cov.call(Vector2.ZERO, 27.0)))
				var well := Color("eee1bd").lerp(Color("d3bd8a"), maxf(1.0 - cov.call(Vector2(0, 3), 23.0), 0.6 * (1.0 - cov.call(Vector2.ZERO, 22.0))))
				c = c.blend(Color(well, cov.call(Vector2.ZERO, 23.0)))
				img.set_pixel(x, y, c)
		well_style = StyleBoxTexture.new()
		well_style.texture = ImageTexture.create_from_image(img)
		well_style.set_expand_margin_all(2)
		well_style.expand_margin_bottom = 4
		well_style.set_content_margin_all(4)
	return well_style


## The art in one tone, its shading kept as light and dark of white for a modulate to tint, its soft halo cut off.
func silhouette(t: Texture2D) -> ImageTexture:
	var img: Image = (t as AtlasTexture).atlas.get_image().get_region(Rect2i((t as AtlasTexture).region)) if t is AtlasTexture else t.get_image()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var v := lerpf(0.7, 1.0, c.get_luminance())
			img.set_pixel(x, y, Color(v, v, v, smoothstep(0.35, 0.65, c.a)))
	return ImageTexture.create_from_image(img)


## Anchors a HUD group to a screen edge or corner; `o` holds the left, top, right and bottom offsets.
func pin(c: Control, preset: Control.LayoutPreset, o: Rect2) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = o.position.x
	c.offset_top = o.position.y
	c.offset_right = o.size.x
	c.offset_bottom = o.size.y
	c.grow_horizontal = Control.GROW_DIRECTION_BEGIN if c.anchor_left == 1.0 else Control.GROW_DIRECTION_END
	c.grow_vertical = Control.GROW_DIRECTION_BEGIN if c.anchor_top == 1.0 else Control.GROW_DIRECTION_END


func picture(sheet: String, i: int, cell: int, min_size: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = frame(sheet, i, cell)
	r.custom_minimum_size = min_size
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return r


## A picture drawn in code, made once and kept.
func drawn(id: String, min_size: Vector2) -> TextureRect:
	var r := picture("perks", 0, 80, min_size)
	if not tex.has(id):
		tex[id] = call(id)
	r.texture = tex[id]
	return r


func ability_art(id: String) -> Texture2D:
	var ic = ABILITY_ICON[id]
	if ic is int:
		return frame("perks", ic, 80)
	if not tex.has(ic):
		tex[ic] = call(ic)
	return tex[ic]


func product_frame(pid: String) -> AtlasTexture:
	var ic: Array = Sim.PRODUCTS[pid].icon
	return frame(ic[0], ic[1], {"products": 64, "perks": 80, "decor": 96}[ic[0]])


func icon(pid: String, px: float) -> TextureRect:
	var r := picture("products", 0, 64, Vector2(px, px))
	r.texture = product_frame(pid)
	return r


func yen(v: int) -> String:
	return ("-¥" if v < 0 else "¥") + Sim.money(absi(v))


func stars(r: float) -> String:
	return "%.1f★" % r


# ---------- layout ----------

## The street fills the screen and the HUD floats over it in bubbles: money and level up top, a small store card
## under them, store tabs, abilities, a speech bubble and the app dock at the bottom. The view draws the clock.
func build() -> void:
	var bg := ColorRect.new()
	bg.color = GROUND
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	view = StoreView.new()
	view.tex = tex
	view.bold = bold
	view.set_anchors_preset(Control.PRESET_FULL_RECT)  # wider or taller windows see more street
	view.clip_contents = true
	view.sim = sim
	view.act_requested.connect(do_act)
	view.lot_clicked.connect(on_lot)
	add_child(view)

	var top := HFlowContainer.new()  # wraps onto a second line on a portrait screen
	pin(top, Control.PRESET_TOP_WIDE, Rect2(214, 8, -8, 38))
	top.alignment = FlowContainer.ALIGNMENT_END
	top.add_theme_constant_override("h_separation", 6)
	top.add_theme_constant_override("v_separation", 4)
	top_row = top
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	lbl_cash = label("", INK, 16)
	lbl_level = label("", INK, 15)
	xp_bar = progress(MINT)
	xp_bar.custom_minimum_size.x = 56
	lbl_rating = label("", INK, 15)
	lbl_bills = label("", INK)
	bills_chip = chip([lbl_bills])
	for c in [chip([picture("perks", 11, 80, Vector2(22, 22)), lbl_cash]), chip([lbl_level, xp_bar]), chip([lbl_rating]), bills_chip]:
		c.custom_minimum_size.y = 30  # a flow line doesn't stretch its chips to one height as a box row does
		top.add_child(c)
	var clock_row := HBoxContainer.new()  # under the clock the view draws
	clock_row.position = Vector2(16, 92)
	clock_keys = clock_row
	clock_row.add_theme_constant_override("separation", 6)
	clock_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clock_row)
	pause_btn = button("", toggle_hold, "Pause  [Space]")
	transport_icons = [transport_glyph(false, INK), transport_glyph(true, INK)]
	pause_btn.icon = transport_icons[0]
	pause_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_btn = button("1x", cycle_speed, "Game speed  [F]")
	sound_btn = button("", cycle_sound, "Sound: on, music off, muted  [V]")
	sound_icons = [sound_glyph(0, INK), sound_glyph(1, INK), sound_glyph(2, INK)]
	sound_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seed_btn = button("", show_new_run, "Start a new run (you can type a seed)")
	seed_face(seed_btn)
	for b in [pause_btn, speed_btn, sound_btn, seed_btn]:
		b.custom_minimum_size = Vector2(40, 28)
		clock_row.add_child(b)
	cycle_sound(best.get_value("settings", "sound", 0))
	banner = PanelContainer.new()
	var plate := pill_box(INK, 0, 4)
	plate.set_border_width_all(2)
	plate.border_color = PAPER
	plate.content_margin_left = 14
	plate.content_margin_right = 14
	plate.content_margin_top = 6
	plate.content_margin_bottom = 6
	banner.add_theme_stylebox_override("panel", plate)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.position.y = 48
	banner.visible = false
	add_child(banner)

	var bottom := VBoxContainer.new()
	pin(bottom, Control.PRESET_BOTTOM_WIDE, Rect2(10, -140, -10, -10))  # contents sit at its bottom, 10 px off the edge
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_theme_constant_override("separation", 6)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bottom)
	tabs = HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 6)
	tabs.add_theme_constant_override("v_separation", 6)
	tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(tabs)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(row)
	news_line = HBoxContainer.new()
	dock_line = HBoxContainer.new()
	dock_line.alignment = BoxContainer.ALIGNMENT_END
	for l in [news_line, dock_line]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.visible = false
		bottom.add_child(l)
		bottom.move_child(l, -2)
	hud_rows = [top, clock_row, tabs, row, news_line, dock_line]
	ability_row = HBoxContainer.new()
	ability_row.add_theme_constant_override("separation", 6)
	ability_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ability_row)
	var disc := Image.create(54, 54, false, Image.FORMAT_RGBA8)
	for y in 54:
		for x in 54:
			disc.set_pixel(x, y, Color(INK, 0.3 * clampf(26.5 - Vector2(x - 26.5, y - 26.5).length(), 0.0, 1.0)))
	var wipe_tex := ImageTexture.create_from_image(disc)
	for i in ABILITY_KEYS.size():
		var k := key_button(do_act.bind({"type": "useAbility", "id": ABILITY_KEYS[i]}), "", ability_art(ABILITY_KEYS[i]), 54, 54, 27)
		var wipe := TextureProgressBar.new()  # the cooldown still to run, shrinking round the key like a clock hand
		wipe.texture_progress = wipe_tex
		wipe.fill_mode = TextureProgressBar.FILL_COUNTER_CLOCKWISE
		wipe.step = 0.0
		wipe.nine_patch_stretch = true
		wipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wipe.set_anchors_preset(Control.PRESET_FULL_RECT)
		k.add_child(wipe)
		ability_row.add_child(k)
	pick_btn = key_button(open_pick, "Choose your level-up skill or reward  [P]", card_fan(), 70, 54, 18, Color("ffc94a"))
	pick_btn.add_theme_constant_override("icon_max_width", 32)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		pick_btn.add_theme_color_override(k, Color("6b4512"))
	pick_btn.text = "New card"
	pick_badge = label("", Color.WHITE, 11)
	pick_badge.add_theme_font_override("font", bold)
	pick_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bs := box(RED, 10, 0, 0, 2)
	bs.set_border_width_all(2)
	bs.border_color = PAPER
	pick_badge.add_theme_stylebox_override("normal", bs)
	pick_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pick_badge.set_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE)
	pick_badge.offset_left = -14
	pick_badge.offset_right = 7
	pick_badge.offset_top = -7
	pick_badge.offset_bottom = 14
	pick_btn.add_child(pick_badge)
	row.add_child(pick_btn)
	bubble = PanelContainer.new()
	bubble.add_theme_stylebox_override("panel", box(PAPER, 20, 8, 0, 4))
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bubble.size_flags_vertical = Control.SIZE_SHRINK_END
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bubble)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 8)
	bh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_child(bh)
	info_face = picture("perks", 0, 80, Vector2(38, 38))
	bh.add_child(info_face)
	info = RichTextLabel.new()
	info.scroll_active = false
	info.tab_size = 2
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_theme_color_override("default_color", INK)
	info.add_theme_font_size_override("normal_font_size", 11)
	info.add_theme_constant_override("line_separation", -3)
	bh.add_child(info)
	info.custom_minimum_size = Vector2(150, info.get_theme_font("normal_font").get_height(11) * 3 - 6)  # always three lines tall, so the tabs above never jump
	info.resized.connect(fit_info)
	dock = HBoxContainer.new()
	dock.add_theme_constant_override("separation", 6)
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(dock)
	staff_btn = key_button(show_staff, "", frame("perks", 0, 80), 62, 54, 18, Color("ee9234"))
	grow_btn = key_button(act_open.bind("openExpansion"), "", frame("perks", 2, 80), 62, 54, 18, Color("5aae55"))
	store_btn = key_button(act_open.bind("openListings"), "", frame("perks", 10, 80), 62, 54, 18, Color("4a9fdc"))
	tex["folded_map"] = folded_map()
	tex["shop_key"] = frame("storefronts", 0, 256)
	tex.shop_key.region = Rect2(60, 62, 130, 130)  # square, so the caption sits where City's does
	city_btn = key_button(toggle_city, "", tex.folded_map, 62, 54, 18, Color("e57fa4"))
	staff_btn.text = "Staff"
	grow_btn.text = "Expand"
	store_btn.text = "Store"
	for b in [staff_btn, grow_btn, store_btn, city_btn]:
		dock.add_child(b)

	# the store card: only as tall as its content, so the street keeps the rest of the screen
	store_card = PanelContainer.new()
	store_card.add_theme_stylebox_override("panel", box(PAPER, 20, 10, 0, 5))
	pin(store_card, Control.PRESET_TOP_RIGHT, Rect2(-8 - CARD_W, 46, -8, 46))
	add_child(store_card)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 4)
	store_card.add_child(sv)
	head = label("", Color.WHITE, 16)
	# the day's event rides beside the branch's name, amber like the clock's rush tag, wrapping under it when both don't fit
	var heads := HFlowContainer.new()
	heads.add_theme_constant_override("h_separation", 6)
	heads.add_theme_constant_override("v_separation", 4)
	heads.add_child(tag(head, MINT))
	event_lbl = label("", Color("6b4512"), 12)
	event_lbl.add_theme_font_override("font", bold)
	event_tag = tag(event_lbl, Color("ffc94a"))
	event_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heads.add_child(event_tag)
	sv.add_child(heads)
	# the lot's neighbourhood and quirk as tags, like its card in the listings, over a well of the day's numbers
	var kinds := HFlowContainer.new()
	kinds.add_theme_constant_override("h_separation", 6)
	kinds.add_theme_constant_override("v_separation", 4)
	kind_lbl = label("", Color.WHITE, 11)
	kind_chip = chip([kind_lbl])
	kinds.add_child(kind_chip)
	quirk_lbl = label("", INK, 11)
	kinds.add_child(chip([quirk_lbl], GROUND))
	for c in kinds.get_children():
		var cs: StyleBoxFlat = c.get_theme_stylebox("panel")
		cs.content_margin_left = 8
		cs.content_margin_right = 8
	sv.add_child(kinds)
	var stats := GridContainer.new()
	stats.columns = 2
	stats.add_theme_constant_override("h_separation", 14)
	stats.add_theme_constant_override("v_separation", -2)
	for k in ["Rent", "Served", "Wages", "Lost", "Regulars"]:
		var r := roll_line(k, "", INK, 11)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_stats[k] = r
		stats.add_child(r)
	var well := sunken(stats)
	var ws: StyleBoxFlat = well.get_theme_stylebox("panel")
	ws.set_corner_radius_all(12)
	ws.content_margin_left = 10
	ws.content_margin_right = 10
	ws.content_margin_top = 4
	ws.content_margin_bottom = 4
	sv.add_child(well)
	rival_name = label("", Color.WHITE, 12)
	rival_tier = label("", Color(1, 1, 1, 0.8), 11)
	rival_chip = chip([rival_name, rival_tier], RED)
	rival_chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sv.add_child(rival_chip)
	var rrow := HBoxContainer.new()
	rrow.add_theme_constant_override("separation", 6)
	rival_bar = rival_gauge(RED, 10)
	rival_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rival_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rrow.add_child(rival_bar)
	rival_lbl = label("", MUTED, 11)
	rival_lbl.size_flags_horizontal = Control.SIZE_SHRINK_END
	rrow.add_child(rival_lbl)
	sv.add_child(rrow)
	shelf_box = GridContainer.new()
	shelf_box.columns = 4
	shelf_box.add_theme_constant_override("h_separation", 4)
	shelf_box.add_theme_constant_override("v_separation", 4)
	sv.add_child(shelf_box)


# ---------- run flow ----------

func new_run(seed_str: String) -> void:
	seed_str = seed_str.strip_edges()
	if seed_str == "":
		const CH := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
		for i in 6:
			seed_str += CH[randi() % CH.length()]
	sim.start(seed_str)
	held = false
	speed = 1
	toasts.clear()
	shelf_sig = ""
	close_modal()
	view.set_mode("store")
	view.show_branch(0)
	refresh_ui()
	show_intro()


## The host loop: real time, x1-x3, halted by cards, reports, the staff panel, Space and losing focus.
func _process(delta: float) -> void:
	var running := sim.phase == "playing" and modal == null and not held and focused
	if running:
		sim.tick(minf(0.05, delta) * speed)
	drain()
	view.hud_card = Rect2(store_card.global_position - view.global_position, store_card.size) if store_card.visible else Rect2()
	view.hud_keep.clear()
	view.hud_dock.clear()
	view.hud_top.clear()
	for i in hud_rows.size():
		for c in hud_rows[i].get_children():
			if c is Control and c.visible:
				(view.hud_keep if view.mode == "city" else (view.hud_dock if i >= 2 else view.hud_top)).append(Rect2(c.global_position - view.global_position, c.size).grow(3.0))
	if banner.visible and view.mode == "city":
		view.hud_keep.append(Rect2(banner.global_position - view.global_position, banner.size).grow(3.0))
	for t in toasts:
		t[2] -= delta
	toasts = toasts.filter(func(t): return t[2] > 0.0)
	ui_t -= delta
	if ui_t <= 0.0:
		ui_t = 0.1
		refresh_ui()


func drain() -> void:
	if sim.events.is_empty():
		return
	var evs: Array = sim.events
	sim.events = []
	view.add_events(evs)
	var mine: int = sim.branches[sim.active].id if sim.active < sim.branches.size() else -1
	var day_end = null
	for e in evs:
		var where := ""
		for b in sim.branches:
			if b.id == e.get("branch", -1) and b.id != mine:
				where = b.name + ": "
		sound(e, where == "")
		match e.type:
			"levelUp":
				toast("Level %d! Pick a skill  [P]" % e.level, BLUE)
			"rivalDefeated":
				toast("%s%s closed for good! Reward waiting  [P]" % [where, Sim.RIVALS[e.rival].name], GREEN)
			"rivalArrives":
				toast("%s%s moved in next door (tier %d)." % [where, Sim.RIVALS[e.rival].name, e.tier], RED)
			"attack":
				if e.attack == "priceWar" or where == "":
					toast("%s%s!" % [where, Sim.ATTACKS[e.attack].name], RED)
			"blocked":
				toast(where + "The camera blocked a fake review.", GREEN)
			"caught":
				toast(where + "The camera caught a shoplifter: +¥200.", GREEN)
			"streetEvent":
				toast("%s%s today: %s" % [where, Sim.EVENTS[e.event].name, Sim.EVENTS[e.event].desc], ORANGE)
			"inspection":
				toast(where + ("Health inspection passed: +0.2★." if e.passed else "Health inspection: fined ¥%s for mess." % Sim.money(e.fine)), GREEN if e.passed else RED)
			"milestone":
				toast("Milestone: %s! Reward waiting  [P]" % Sim.MILESTONES[e.id].name, GREEN)
			"storeOpened":
				toast("%s opened. %s is next door." % [e.name, Sim.RIVALS[e.rival].name], GREEN)
			"foreclosed":
				toast("The bank took %s (paid back %s)." % [e.name, yen(e.value)], RED)
			"hired":
				toast("Hired %s (%s) for %s." % [e.name, Sim.ROLES[e.role].name, yen(e.fee)], GREEN)
			"roleFull":
				toast("No room for another %s." % Sim.ROLES[e.role].name.to_lower(), RED)
			"cantAffordHire", "cantAffordStore", "cantAffordExpansion":
				toast("Need %s more." % yen(e.short), RED)
			"cantAfford":
				if where == "":
					toast("Can't afford to restock %s." % Sim.PRODUCTS[e.product].name, RED)
			"pickPayout":
				toast("Nothing left to pick: +%s instead." % yen(e.amount), GREEN)
			"storeCap":
				toast("Six stores is the most you can run.", RED)
			"takeoverHit":
				toast("%sA suit took %s!" % [where, yen(e.amount)], RED)
			"reviewPosted":
				toast(where + "A fake review went up: -0.35★.", RED)
			"dayEnd":
				day_end = e
	if day_end != null:
		if day_end.bankrupt:
			show_over()
		else:
			audio.play("closing")
			show_report(day_end.report)


## An event's sound: street noise only from the store on screen, good and bad news from any of them.
func sound(e: Dictionary, here: bool) -> void:
	match e.type:
		"sale":
			if here and not e.passive:
				audio.play("sale", randf_range(0.94, 1.08), 0.09)
		"enter":
			if here:
				audio.play("door", 1.0, 0.6)
		"combo":
			if here:
				audio.play("scan", 1.0 + 0.06 * mini(e.count - 1, 8), 0.0)
		"threatHit":
			audio.play("shoo")
		"repelled", "cleaned":
			audio.play("poof")
		"telegraph":
			if here:
				audio.play("alert")
		"attack":
			if here:
				audio.play("attack")
		"restock":
			if here:
				audio.play("restock", 1.0, 0.2)
		"ability":
			audio.play("ability")
		"levelUp":
			audio.play("levelup")
		"rivalDefeated", "milestone", "storeOpened":
			audio.play("fanfare")
		"hired", "reroll":
			audio.play("card")
		"poached":
			if here:
				audio.play("bad", 1.0, 1.5)
		"cantAfford", "reviewPosted", "stolen", "takeoverHit":
			if here:
				audio.play("bad")
		"cantAffordHire", "cantAffordStore", "cantAffordExpansion", "roleFull", "storeCap", "foreclosed":
			audio.play("bad")


func cycle_sound(m := -1) -> void:
	audio.set_mode((audio.mode + 1) % 3 if m < 0 else m)
	sound_btn.icon = sound_icons[audio.mode]
	sound_btn.tooltip_text = "%s  [V]" % Audio.MODES[audio.mode]
	best.set_value("settings", "sound", audio.mode)
	best.save("user://best.cfg")


## Fits the bubble's three lines: older toasts drop off first, then the face beside them, then the type shrinks, so the
## newest line is never cut off. The face shows or hides once layout is done (a box ignores a re-sort asked mid-sort),
## and the text it resizes calls this again.
func fit_info() -> void:
	var lines := info_lines.slice(maxi(0, info_lines.size() - 3))
	if not info_face.visible and (face_cut[0] != info_lines or absf(face_cut[1] - info.size.x) > 2.0):
		info_face.set_deferred("visible", true)
	show_info(lines, 11)
	while lines.size() > 1 and info.get_line_count() > 3:
		lines.pop_front()
		show_info(lines, 11)
	if info_face.visible and info.get_line_count() > 3:
		face_cut = [info_lines, info.size.x + info_face.size.x + 8]
		info_face.set_deferred("visible", false)
	for px in [10, 9]:
		if info.get_line_count() <= 3:
			break
		show_info(lines, px)


## The bubble's lines at px, each [text, colour, bullet]: a toast keeps its own colour behind a bullet of it, its
## wrapped lines hung under its text, and a trailing key hint like "  [P]" sits on a white keycap like the buttons' ones.
## The label may break before any inline image, so a keycap that wrapped alone is laid out again with its last word
## taken down with it by a line separator (which keeps the hanging indent, where a newline would start a new bullet).
func show_info(lines: Array, px: int, held: Array = []) -> void:
	info.clear()
	info.add_theme_font_size_override("normal_font_size", px)
	var caps := []
	for i in lines.size():
		var text: String = lines[i][0]
		var key := ""
		var at := text.rfind("  [")
		if at >= 0 and text.ends_with("]"):
			key = text.substr(at + 3, text.length() - at - 4)
			text = text.substr(0, at)
			var sp := text.rfind(" ")
			if held.has(i) and sp > 0:
				text = text.substr(0, sp) + "\u2028" + text.substr(sp + 1)
			text += "\u2007"
		if i > 0:
			info.newline()
		if lines[i][2]:
			info.push_list(1, RichTextLabel.LIST_DOTS, false, "•")
		info.push_color(lines[i][1])
		info.add_text(text)
		info.pop()
		if key != "":
			var tex := key_cap(key)
			var h := px + 6
			info.add_image(tex, roundi(tex.get_size().x * h / tex.get_size().y), h, Color.WHITE, INLINE_ALIGNMENT_CENTER)
			caps.append([i, info.get_total_character_count() - 1])
		if lines[i][2]:
			info.pop()
	var alone := []
	for c in caps:
		if not held.has(c[0]) and info.get_character_line(c[1]) != info.get_character_line(c[1] - 2):
			alone.append(c[0])
	if not alone.is_empty():
		show_info(lines, px, held + alone)


## A white keycap for `key` with a lip, as `keyed` puts on cream buttons, rendered once at 4x so it stays crisp inline.
func key_cap(key: String) -> Texture2D:
	if cap_tex.has(key):
		return cap_tex[key]
	const S := 4
	var s := box(Color.WHITE, 5 * S, 0, 3 * S)
	s.set_border_width_all(S)
	s.border_width_bottom = 3 * S
	s.border_color = LINE.darkened(0.18)
	s.content_margin_left = 6 * S
	s.content_margin_right = 6 * S
	var cap := PanelContainer.new()
	cap.add_theme_stylebox_override("panel", s)
	var kl := label(key, INK, 11 * S)
	kl.add_theme_font_override("font", bold)
	kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kl.custom_minimum_size.y = 14 * S
	cap.add_child(kl)
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.add_child(cap)
	add_child(vp)
	vp.size = Vector2i(cap.get_combined_minimum_size().ceil())
	cap_tex[key] = vp.get_texture()
	return cap_tex[key]


func toast(text: String, color := INK) -> void:
	toasts.append([text, color, 6.0])
	if toasts.size() > 3:
		toasts.pop_front()


func do_act(a: Dictionary) -> void:
	if modal != null:
		return
	sim.act(a)
	drain()
	if sim.phase == "choice":
		audio.play("card")
		show_choice()
	ui_t = 0.0


func act_open(type: String) -> void:
	if view.mode == "city":
		toggle_city()
	do_act({"type": type})


func open_pick() -> void:
	act_open("openPick")


func toggle_hold() -> void:
	held = not held
	ui_t = 0.0


func cycle_speed() -> void:
	speed = speed % 3 + 1
	ui_t = 0.0


func select_store(i: int) -> void:
	if modal != null:
		return
	sim.act({"type": "switchStore", "index": i})
	drain()
	view.show_branch(sim.active)
	shelf_sig = ""
	ui_t = 0.0


func toggle_city() -> void:
	if modal != null:
		return
	if view.mode == "city":
		if sim.phase == "choice":
			sim.act({"type": "closeChoice"})
		view.set_mode("store")
		view.show_branch(sim.active)
	else:
		view.set_mode("city")
	ui_t = 0.0


func on_lot(li: int) -> void:
	if sim.phase == "choice" and sim.choice.source == "listing":
		for k in sim.choice.options.size():
			if sim.choice.options[k].lot == li:
				show_choice()
				return
	var b = sim.branch_on(li)
	if b != null:
		view.set_mode("store")
		select_store(sim.branches.find(b))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		focused = true
	if view:
		view.paused = not focused
	if audio:
		audio.set_focused(focused)


# ---------- HUD ----------

func refresh_ui() -> void:
	if sim.branches.is_empty():
		return
	var b: Dictionary = sim.branches[sim.active]
	var st: Dictionary = b.store
	if sim.phase != "gameOver":
		audio.follow(Sim.band(sim.hour()).name)
	lbl_cash.text = yen(sim.player.cash)
	lbl_level.text = "Lv %d" % sim.player.level
	xp_bar.value = sim.player.xp / sim.player.xp_next
	lbl_rating.text = stars(st.rating)
	var bills := sim.bills_due()
	var short: bool = sim.player.cash < bills
	lbl_bills.text = "Bills tonight %s" % yen(bills)
	lbl_bills.add_theme_color_override("font_color", Color.WHITE if short else INK)
	(bills_chip.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = RED if short else PAPER
	if seed_code.text != sim.seed_text:
		seed_code.text = sim.seed_text
		seed_btn.custom_minimum_size.x = bold.get_string_size(sim.seed_text, 0, -1, 13).x + 136
	speed_btn.text = "%dx" % speed
	pause_btn.icon = transport_icons[1 if held else 0]
	set_banner("paused" if held else ("listing" if view.pick == "listing" and view.mode == "city" else ""))
	banner.position.x = (size.x - banner.size.x) / 2.0
	banner.position.y = tabs.global_position.y - global_position.y - banner.size.y - 10 if news_line.visible else 48.0

	if tabs.get_child_count() != sim.branches.size():
		for c in tabs.get_children():
			c.queue_free()
		for i in sim.branches.size():
			var t := button("", select_store.bind(i), "Switch store  [Tab]")
			t.custom_minimum_size.y = 26
			t.add_child(alert_badge(RED, "!"))
			t.add_child(alert_badge(ORANGE, "▾"))
			tabs.add_child(t)
	for i in sim.branches.size():
		var o: Dictionary = sim.branches[i]
		var t: Button = tabs.get_child(i)
		var flags := [
			o.threats.any(func(x): return x.type != "spill") or o.rival.telegraph != "",
			o.store.products.values().any(func(p): return float(p.stock) / p.capacity < Sim.LOW_STOCK),
		]
		t.text = "%d  %s" % [i + 1, o.name]
		var s := pill_box(MINT if i == sim.active else PAPER)
		var x := t.size.x - 12.0
		for k in 2:
			var badge: Control = t.get_child(k)
			badge.visible = flags[k]
			if flags[k]:
				badge.position = Vector2(x, -7)
				x -= 15.0
				s.content_margin_right += 9
		t.add_theme_stylebox_override("normal", s)
		t.add_theme_color_override("font_color", Color.WHITE if i == sim.active else INK)

	for i in ABILITY_KEYS.size():
		var id: String = ABILITY_KEYS[i]
		var a: Button = ability_row.get_child(i)
		var ab = sim.player.abilities.get(id)
		var def: Dictionary = Sim.ABILITIES[id]
		var wipe: TextureProgressBar = a.get_child(0)
		if ab == null:
			a.text = "%d" % (i + 1)
			a.disabled = true
			a.tooltip_text = "%s: unlock it from a level-up card." % def.name
			wipe.value = 0.0
		else:
			a.text = "%d · %s" % [i + 1, "I".repeat(ab.level)] if ab.cd <= 0.0 else "%ds" % ceili(ab.cd)
			a.disabled = ab.cd > 0.0 or sim.phase != "playing"
			a.tooltip_text = "%s (level %d)  [%d]" % [def.name, ab.level, i + 1]
			wipe.max_value = def.cd[ab.level - 1]
			wipe.value = ab.cd
		ability_look(a, "locked" if ab == null else ("cooling" if ab.cd > 0.0 else "ready"))
	pick_btn.visible = not sim.pending.is_empty()
	pick_badge.text = str(sim.pending.size())
	var lines := toasts.map(func(t): return [t[0], t[1], true])
	if lines.is_empty():
		lines = [[hint(b), INK, false]]
	if lines != info_lines:
		info_lines = lines
		fit_info()

	head.text = b.name
	var d: Dictionary = Sim.DISTRICTS[b.district]
	event_tag.visible = b.event != null
	if b.event != null:
		event_lbl.text = Sim.EVENTS[b.event.id].name
	kind_lbl.text = d.name
	(kind_chip.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = DISTRICT_COLOR[b.district]
	quirk_lbl.text = Sim.QUIRKS[b.quirk].name
	card_stat("Rent", yen(sim.rent(b)), INK)
	card_stat("Wages", yen(sim.wages(b)), INK)
	card_stat("Served", str(b.day_stats.customers), GREEN if b.day_stats.customers > 0 else INK)
	card_stat("Lost", str(b.day_stats.lost), RED if b.day_stats.lost > 0 else INK)
	card_stat("Regulars", "%d due" % b.regulars, BLUE)
	card_stats.Regulars.visible = b.regulars > 0
	var rv: Dictionary = b.rival
	var chain := Color(Sim.RIVALS[rv.id].color)
	rival_name.text = Sim.RIVALS[rv.id].name
	(rival_chip.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color("a99f8c") if rv.defeated else chain.darkened(0.1)
	rival_bar.visible = not rv.defeated
	if rv.defeated:
		rival_tier.text = "closed"
		rival_lbl.text = "new rival %s" % ("tomorrow" if 2 - rv.closed_days == 1 else "in %d days" % (2 - rv.closed_days))
	else:
		rival_tier.text = "Tier %d" % rv.tier
		rival_lbl.text = "%s / %s" % [Sim.money(ceili(rv.hp)), Sim.money(int(rv.max_hp))]
		rival_bar.value = rv.hp / rv.max_hp
		(rival_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = chain
	refresh_shelves(b)
	store_card.visible = view.mode == "store"  # the map gets the whole screen
	store_card.position.y = top_row.get_rect().end.y + 8
	if news_line.visible:
		store_card.position.y = maxf(store_card.position.y, clock_keys.get_rect().end.y + 8)
	store_card.size = Vector2(CARD_W, 0)  # shrinks back to its content when a store has fewer lines
	var crew: Array = st.crew.map(func(m): return "%s %s" % [ROLE_ICON[m.role], m.name])
	staff_btn.tooltip_text = "Hire and fire at this store  [S]\nCrew: " + (", ".join(crew) if not crew.is_empty() else "just you")
	var exp_ok := not sim.eligible("expansion", st).is_empty()
	grow_btn.tooltip_text = "Expand this store: %s  [G]" % yen(Sim.expansion_cost(st)) if exp_ok else "Every expansion is built here"
	grow_btn.disabled = not exp_ok or sim.phase != "playing"
	store_btn.disabled = sim.branches.size() >= Sim.MAX_STORES or sim.phase != "playing"
	store_btn.tooltip_text = "Open another branch: from %s  [N]" % yen(sim.store_cost())
	staff_btn.disabled = sim.phase != "playing"
	city_btn.text = "Shop" if view.mode == "city" else "City"
	if city_btn.get_meta("mode", "") != view.mode:  # back on the street the key shows the map; on the map, your shop to go back to
		city_btn.set_meta("mode", view.mode)
		city_btn.icon = tex.shop_key if view.mode == "city" else tex.folded_map
		city_btn.tooltip_text = "Back to this store's street  [M]" if view.mode == "city" else "Tokyo map: your branches and their rivals  [M]"


## The banner over the view while paused or picking a lot: a dark plate ringed in cream on its own drop shadow, its
## keys on cream caps like the intro's key legend, rebuilt only when what it says changes.
func set_banner(what: String) -> void:
	if what == banner_text:
		return
	banner_text = what
	for c in banner.get_children():
		c.queue_free()
	banner.visible = what != ""
	if what == "":
		return
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var parts: Array = [label("Paused", PAPER, 16), "Space", label("to resume", LINE, 13)] if what == "paused" else \
		[label("Click a numbered lot", PAPER, 16), label("·", LINE, 13), "Esc", label("to go back", LINE, 13)]
	if what == "paused":
		var g := TextureRect.new()
		g.texture = transport_glyph(false, PAPER)
		g.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		parts.push_front(g)
	for part in parts:
		var c: Control = part if part is Control else null
		if part is String:
			c = PanelContainer.new()
			var s := box(PAPER, 7, 0, 2)
			s.border_color = LINE.darkened(0.3)
			s.content_margin_left = 7
			s.content_margin_right = 7
			c.add_theme_stylebox_override("panel", s)
			var kl := label(part, INK, 12)
			kl.add_theme_font_override("font", bold)
			c.add_child(kl)
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(c)
	banner.add_child(h)
	banner.reset_size()


## A 14 px pause (two rounded bars) or play (a triangle with softened corners) glyph in `c`, its edges smoothed by
## coverage so it stays crisp on the round buttons.
func transport_glyph(play: bool, c: Color) -> ImageTexture:
	const N := 14
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var cover := 0.0
			for sy in 4:
				for sx in 4:
					var p := Vector2(x + (sx + 0.5) / 4.0, y + (sy + 0.5) / 4.0)
					var inside := false
					if play:  # pointing right, its corners eased 0.8 px in
						inside = p.x > 3.0 and p.x < 12.2 and absf(p.y - 7.0) < (12.2 - p.x) * 0.62 and absf(p.y - 7.0) < 5.4
					else:
						for bx in [3.0, 8.0]:
							var d := Vector2(maxf(absf(p.x - bx - 1.5) - 0.9, 0.0), maxf(absf(p.y - 7.0) - 4.4, 0.0))
							inside = inside or d.length() < 0.7
					cover += 1.0 / 16.0 if inside else 0.0
			img.set_pixel(x, y, Color(c, cover))
	return ImageTexture.create_from_image(img)


func sound_glyph(mode: int, c: Color) -> ImageTexture:
	const W := 20
	const N := 14
	var img := Image.create(W, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in W:
			var cover := 0.0
			for sy in 4:
				for sx in 4:
					var p := Vector2(x + (sx + 0.5) / 4.0, y + (sy + 0.5) / 4.0)
					var dy := absf(p.y - 7.0)
					var inside := p.x > 1.5 and p.x < 5.2 and dy < 2.3  # the box, then its cone flaring out
					inside = inside or (p.x >= 5.2 and p.x < 9.0 and dy < minf(2.3 + (p.x - 5.2) * 0.9, 5.4))
					if mode < 2:
						var r := p.distance_to(Vector2(7.4, 7.0))
						var arc := p.x > 10.0 and dy < (p.x - 7.4) * 1.2
						inside = inside or (arc and absf(r - 4.6) < 0.8)
						inside = inside or (mode == 0 and arc and absf(r - 8.0) < 0.8)
					else:
						var q := p - Vector2(14.6, 7.0)
						inside = inside or (maxf(absf(q.x), absf(q.y)) < 3.3 and minf(absf(q.x - q.y), absf(q.x + q.y)) < 1.2)
					cover += 1.0 / 16.0 if inside else 0.0
			img.set_pixel(x, y, Color(c, cover))
	return ImageTexture.create_from_image(img)


func card_stat(k: String, value: String, color: Color) -> void:
	var a: Label = card_stats[k].get_child(1)
	a.text = value
	a.add_theme_color_override("font_color", color)


func hint(b: Dictionary) -> String:
	if sim.day == 1 and sim.time < 40.0:
		return "Click the till to ring customers up (combos earn XP), click threats to chase them off, click shelves to restock. Every sale hurts the rival next door."
	if b.store.registers.any(func(r): return r.active and r.queue.size() >= 4):
		return "The queue is long: ring up at the till [R] or hire a cashier."
	return "Bills are paid at midnight. Run out of cash and the run ends."


func refresh_shelves(b: Dictionary) -> void:
	var st: Dictionary = b.store
	var sig := "%d:%s" % [b.id, ",".join(st.products.keys())]
	if sig != shelf_sig:
		shelf_sig = sig
		for c in shelf_box.get_children():
			shelf_box.remove_child(c)
			c.queue_free()
		# one key per product: its icon, the restock price, and a stock bar along the bottom
		for pid in st.products:
			var k := key_button(do_act.bind({"type": "restock", "product": pid}), "", product_frame(pid), 50, 52, 14)
			k.add_theme_font_size_override("font_size", 10)
			k.add_theme_constant_override("icon_max_width", 24)
			var bar := progress(MINT, 4)
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			bar.offset_left = 7
			bar.offset_right = -7
			bar.offset_top = -9
			bar.offset_bottom = -5
			k.add_child(bar)
			shelf_box.add_child(k)
	var i := 0
	for pid in st.products:
		var p: Dictionary = st.products[pid]
		var k: Button = shelf_box.get_child(i)
		var bar: ProgressBar = k.get_child(0)
		var frac: float = float(p.stock) / p.capacity
		bar.value = frac
		(bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = RED if frac < Sim.LOW_STOCK else MINT
		var missing: int = p.capacity - p.stock
		var cost := Sim.rnd(missing * Sim.PRODUCTS[pid].cost * sim.mods().restock)
		k.text = "+%s" % yen(cost) if missing > 0 else "Full"
		k.tooltip_text = "%s  %d/%d  ·  %s" % [Sim.PRODUCTS[pid].name, p.stock, p.capacity, "click to restock for %s" % yen(cost) if missing > 0 else "full"]
		k.disabled = missing == 0 or sim.phase != "playing"
		if not k.has_meta("full") or k.get_meta("full") != (missing == 0):
			k.set_meta("full", missing == 0)
			# a full shelf reads as stocked (pale mint tile, icon in color, green caption), not as a dead key
			var off: StyleBoxFlat = theme.get_stylebox("disabled", "Button").duplicate() if missing > 0 else box(MINT.lerp(PAPER, 0.8), 14, 4)
			off.set_content_margin_all(4)
			k.add_theme_stylebox_override("disabled", off)
			k.add_theme_color_override("font_disabled_color", GREEN if missing == 0 else Color("cdbd9a"))
			k.add_theme_color_override("icon_disabled_color", Color.WHITE if missing == 0 else Color(1, 1, 1, 0.35))
		i += 1


# ---------- modals ----------

func open_modal(title: String, body: Control, keys := {}, kind := "", color := MINT) -> void:
	close_modal()
	modal = Control.new()
	var dim := ColorRect.new()
	dim.color = Color(0.32, 0.23, 0.1, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", box(PAPER, 26, 20, 0, 10))
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	v.add_child(tag(label(title, Color.WHITE, 22), color))
	v.add_child(body)
	add_child(modal)
	modal.get_child(1).minimum_size_changed.connect(fit_modal)
	fit_modal()
	modal_keys = keys
	modal_kind = kind


## Shrinks a card that would overflow the screen, as a portrait one can, to fit it whole.
func fit_modal() -> void:
	if modal == null:
		return
	var need: Vector2 = modal.get_child(1).get_combined_minimum_size() + Vector2(16, 16)
	var s := minf(1.0, minf(size.x / need.x, size.y / need.y))
	modal.scale = Vector2(s, s)
	modal.size = size / s


## A portrait screen lays the HUD out 480 units wide (or 800 tall) rather than 960, so it isn't shrunk to unreadable,
## and gives the speech bubble and the dock a line each.
func fit_hud() -> void:
	var win := Vector2(get_window().size)
	var base := minf(win.x / 960.0, win.y / 540.0)
	var f := clampf(win.y / base / 800.0, 1.0, 2.0) if win.y > win.x else 1.0
	get_window().content_scale_factor = f
	var narrow := f > 1.0
	if narrow == news_line.visible:
		return
	news_line.visible = narrow
	dock_line.visible = narrow
	bubble.reparent(news_line if narrow else ability_row.get_parent(), false)
	dock.reparent(dock_line if narrow else ability_row.get_parent(), false)
	if modal_kind == "staff":
		show_staff()
	elif modal_kind == "intro":
		show_intro()
	elif modal_kind == "report":
		show_report(report)
	elif modal_kind == "over":
		over_card()
	elif modal_kind == "choice":
		show_choice()


func close_modal() -> void:
	if modal:
		modal.queue_free()
		modal = null
	modal_keys = {}
	modal_kind = ""


func show_intro() -> void:
	var b: Dictionary = sim.branches[0]
	var rv: Dictionary = Sim.RIVALS[b.rival.id]
	var narrow := news_line.visible  # a portrait screen gets two columns of tiles and no key list, so the card shows full size
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	var vs := HBoxContainer.new()
	vs.add_theme_constant_override("separation", 8)
	vs.add_child(chip([label(b.name, Color.WHITE, 15), label(Sim.DISTRICTS[b.district].name, Color(1, 1, 1, 0.85), 11)], DISTRICT_COLOR[b.district]))
	vs.add_child(vs_badge(INK))
	vs.add_child(chip([label(rv.name, Color.WHITE, 15), label("next door", Color(1, 1, 1, 0.85), 11)], Color(rv.color).darkened(0.1)))
	v.add_child(vs)
	v.add_child(para("Your first konbini opens in %s, and %s wants your customers. Every sale you make hits its takings; drive it out of business and a bigger chain moves in." % [b.name, rv.name], INK, 416 if narrow else 560))
	var g := GridContainer.new()
	g.columns = 2 if narrow else 3
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	for t in [
		[picture("perks", 10, 80, Vector2(40, 40)), "Ring up", "Click the till when someone waits. Fast ring-ups build a combo."],
		[picture("perks", 1, 80, Vector2(40, 40)), "Chase off", "Click the flyers, trash, mascots and thieves the rival sends."],
		[icon("onigiri", 40), "Restock", "Click a shelf before it runs dry."],
		[picture("perks", 0, 80, Vector2(40, 40)), "Grow", "Hire staff, buy expansions, pick a card at every level."],
		[intro_shop(), "Branch out", "Open more stores on lots across Tokyo."],
		[picture("perks", 11, 80, Vector2(40, 40)), "Pay the bills", "Rent and wages are due at midnight. Run dry and it's over."],
	]:
		g.add_child(intro_tile(t[0], t[1], t[2]))
	v.add_child(g)
	var keys := HFlowContainer.new()
	keys.visible = not narrow
	keys.custom_minimum_size.x = 560
	keys.add_theme_constant_override("h_separation", 12)
	keys.add_theme_constant_override("v_separation", 6)
	for k in [["Space", "pause"], ["F", "speed"], ["R", "ring up"], ["1-5", "abilities"], ["P", "pick"], ["S", "staff"], ["G", "expand"], ["N", "new store"], ["M", "map"], ["Tab", "next store"], ["V", "sound"]]:
		var cap := PanelContainer.new()
		var s := box(Color.WHITE, 7, 0, 2)
		s.border_color = LINE
		s.content_margin_left = 7
		s.content_margin_right = 7
		cap.add_theme_stylebox_override("panel", s)
		var kl := label(k[0], INK, 11)
		kl.add_theme_font_override("font", bold)
		cap.add_child(kl)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		h.add_child(cap)
		h.add_child(label(k[1], MUTED, 12))
		keys.add_child(h)
	v.add_child(keys)
	var go := func():
		close_modal()
		sim.act({"type": "start"})
	v.add_child(primary(button("Open the shop!  [Space]", go)))
	open_modal("Konbini Empire", v, {KEY_SPACE: go, KEY_ENTER: go}, "intro")


func intro_shop() -> TextureRect:
	var r := picture("storefronts", 0, 256, Vector2(40, 40))
	r.texture.region = Rect2(58, 66, 132, 124)  # your konbini in the first storefront frame
	return r


## One way to play on a sunken tile: its picture on a mint plate, a name and a line.
func intro_tile(pic: Control, what: String, line: String) -> PanelContainer:
	var plate := PanelContainer.new()
	var ps := box(MINT.lerp(PAPER, 0.75), 12, 4)
	ps.border_width_bottom = 2
	ps.border_color = MINT.lerp(PAPER, 0.5)
	plate.add_theme_stylebox_override("panel", ps)
	plate.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	plate.add_child(pic)
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 0)
	c.add_child(label(what, INK, 15))
	var l := para(line, MUTED, 124)
	l.add_theme_font_size_override("font_size", 11)
	c.add_child(l)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(plate)
	h.add_child(c)
	var p := sunken(h)
	var st: StyleBoxFlat = p.get_theme_stylebox("panel")
	st.content_margin_left = 8
	st.content_margin_right = 10
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	return p


## Whatever pick card the sim has open: level-up skills, rewards, expansions or new-store listings.
func show_choice() -> void:
	if sim.choice == null:
		return
	var c: Dictionary = sim.choice
	var narrow := news_line.visible  # a portrait screen stacks the cards, each laid out across, so they show full size
	var h: BoxContainer = VBoxContainer.new() if narrow else HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var keys := {}
	for i in c.options.size():
		var card := PanelContainer.new()
		var rarity: String = "" if c.source == "listing" else Sim.UPGRADES[c.options[i]].rarity
		card.add_theme_stylebox_override("panel", card_frame(DISTRICT_COLOR[c.options[i].district] if rarity == "" else RARITY_COLOR[rarity], rarity != "" and rarity != "common"))
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(376 if narrow else 250 if c.source == "listing" else 190, 0)  # room for the longest pair of listing tags
		col.add_theme_constant_override("separation", 6)
		if narrow and c.source != "listing":
			var across := HBoxContainer.new()
			across.add_theme_constant_override("separation", 12)
			var side := VBoxContainer.new()
			side.custom_minimum_size.x = 130
			side.add_theme_constant_override("separation", 6)
			across.add_child(side)
			col.custom_minimum_size.x = 234
			across.add_child(col)
			card.add_child(across)
		else:
			card.add_child(col)
		if c.source == "listing":
			listing_card(col, c.options[i], narrow)
		else:
			var u: Dictionary = Sim.UPGRADES[c.options[i]]
			var pips := label("★".repeat(RARITY_COLOR.keys().find(u.rarity) + 1), Color(1, 1, 1, 0.9), 11)
			var r := chip([label(u.rarity.capitalize(), Color.WHITE, 11), pips], RARITY_COLOR[u.rarity])
			(r.get_child(0) as HBoxContainer).add_theme_constant_override("separation", 4)
			r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			var side: VBoxContainer = col.get_parent().get_child(0) if narrow else col
			side.add_child(r)
			side.add_child(card_picture(c.options[i], u))
			col.add_child(label(u.name, INK, 16))
			var n: int = (sim.branches[sim.active].store.taken if c.source == "expansion" else sim.player.taken).get(c.options[i], 0)
			col.add_child(para(u.desc + ("" if n == 0 else "  (have %d)" % n), MUTED, 234 if narrow else 190))
		var take := func(): pick(c.options[i] if c.source != "listing" else i)
		var b := button("Take  [%d]" % (i + 1), take)
		if c.source == "listing":
			b.text = "Open for %s  [%d]" % [yen(c.options[i].cost), i + 1]
			b.disabled = sim.player.cash < c.options[i].cost
		elif c.source == "expansion":
			b.disabled = sim.player.cash < c.cost
		keyed(b)
		var gap := Control.new()  # keeps every card's button on one line
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(gap)
		col.add_child(b)
		h.add_child(card)
		keys[KEY_1 + i] = take
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	var title := "Pick a skill"
	match c.source:
		"reward":
			title = "Reward!"
			v.add_child(label(c.reason, GREEN))
		"expansion":
			title = "Expand %s" % sim.branches[sim.active].name
			v.add_child(label("Costs %s. Cash %s." % [yen(c.cost), yen(sim.player.cash)], MUTED))
		"listing":
			title = "New store"
			v.add_child(label("Three lots on offer. Cash %s; bills tonight %s." % [yen(sim.player.cash), yen(sim.bills_due())], MUTED))
	v.add_child(h)
	var row: Container = HFlowContainer.new() if narrow else HBoxContainer.new()  # a portrait card wraps its buttons, each line filled, rather than widen
	for k in (["h_separation", "v_separation"] if narrow else ["separation"]):
		row.add_theme_constant_override(k, 8)
	var rc := sim.reroll_cost()
	var spare: int = sim.player.cash - (c.cost if c.source == "expansion" else 0)
	var rr := button("Reroll %s  [R]" % yen(rc), reroll)
	rr.disabled = spare < rc
	row.add_child(keyed(rr))
	if c.source == "listing":
		row.add_child(keyed(button("See on map  [M]", see_listings)))
		keys[KEY_M] = see_listings
	row.add_child(keyed(button("Later  [Esc]", later)))
	for b in row.get_children() if narrow else []:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(row)
	keys[KEY_R] = reroll
	keys[KEY_ESCAPE] = later
	open_modal(title, v, keys, "choice", {"reward": RARITY_COLOR.legendary, "expansion": Color("5aae55"), "listing": Color("4a9fdc")}.get(c.source, MINT))


## A portrait card sets the lot's name, tags and rival beside its picture, and who buys what beside the figures.
func listing_card(v: VBoxContainer, L: Dictionary, narrow := false) -> void:
	var tokyo: String = sim.districts[sim.lots[L.lot].block].name
	var d: Dictionary = Sim.DISTRICTS[L.district]
	var q: Dictionary = Sim.QUIRKS[L.quirk]
	var rv: Dictionary = Sim.RIVALS[L.rival]
	var pic := lot_picture(L)
	var kinds: BoxContainer = VBoxContainer.new() if narrow else HBoxContainer.new()
	kinds.add_theme_constant_override("separation", 5 if narrow else 6)
	kinds.add_child(chip([label(d.name, Color.WHITE, 11)], DISTRICT_COLOR[L.district]))
	kinds.add_child(chip([label(q.name, INK, 11)], GROUND))
	var traffic: float = d.traffic * q.get("traffic", 1.0)
	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", 0)
	stats.add_child(roll_line("Foot traffic", "x%.2f" % traffic, GREEN if traffic > 1.0 else INK))
	stats.add_child(roll_line("Rent a night", "about " + yen(Sim.rnd(d.rent * q.get("rent", 1.0))), INK))
	var figures := sunken(stats)
	var buys := HBoxContainer.new()  # always a row of the icons' height, so every card's rival sits on one line
	buys.add_theme_constant_override("separation", 2)
	buys.custom_minimum_size.y = 30
	buys.add_child(label("Locals buy", MUTED))
	for k in d.demand:
		var ic := icon(k, 30)
		ic.tooltip_text = Sim.PRODUCTS[k].name
		buys.add_child(ic)
	if d.demand.is_empty():
		buys.add_theme_constant_override("separation", 6)
		buys.add_child(label("a bit of everything", INK))
	for c in buys.get_children():
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rival := chip([label(rv.name, Color.WHITE, 12), label("Tier %d" % L.tier, Color(1, 1, 1, 0.8), 11)], Color(rv.color).darkened(0.1))
	rival.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if narrow:
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 12)
		pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(pic)
		kinds.alignment = BoxContainer.ALIGNMENT_CENTER
		kinds.add_child(label(tokyo, INK, 16))
		kinds.move_child(kinds.get_child(2), 0)
		kinds.add_child(rival)
		for c in kinds.get_children():
			c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		top.add_child(kinds)
		v.add_child(top)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		figures.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(figures)
		buys.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(buys)
		v.add_child(row)
		return
	v.add_child(pic)
	v.add_child(label(tokyo, INK, 16))
	v.add_child(kinds)
	v.add_child(figures)
	v.add_child(buys)
	var next := HBoxContainer.new()
	next.add_theme_constant_override("separation", 8)
	next.add_child(label("Next door", MUTED))
	next.add_child(rival)
	v.add_child(next)


## The lot's picture on a plate in its district's colour: your konbini beside the rival chain's shopfront.
## A chain's shop on its listing, as it stands on the street: white walls under its own color, drawn from the green
## chain's front of the same size (odd frames are the big shops) with every green stripe, awning and sign rim shaded
## over into the chain's color.
func rival_front(id: String) -> AtlasTexture:
	var def: Dictionary = Sim.RIVALS[id]
	var big: bool = def.front % 2 == 1
	var key := "front_" + id
	if not tex.has(key):
		var img: Image = tex.storefronts.get_image().get_region(Rect2i(256 * (7 if big else 6), 0, 256, 192))
		img.clear_mipmaps()
		var c := Color(def.color)
		var mid := Color("28d533").get_luminance()
		for y in img.get_height():
			for x in img.get_width():
				var p := img.get_pixel(x, y)
				if p.a == 0.0 or p.s < 0.35 or p.h < 0.25 or p.h > 0.42:
					continue
				var l := p.get_luminance()
				var q := c.lightened((l - mid) / (1.0 - mid) * 0.6) if l > mid else c.darkened((mid - l) / mid)
				q.a = p.a
				img.set_pixel(x, y, q)
		img.generate_mipmaps()
		tex[key] = ImageTexture.create_from_image(img)
	var t := AtlasTexture.new()
	t.atlas = tex[key]
	t.region = Rect2(16, 42, 226, 144) if big else Rect2(58, 66, 132, 124)
	return t


func lot_picture(L: Dictionary) -> PanelContainer:
	var tint: Color = DISTRICT_COLOR[L.district]
	var theirs := picture("storefronts", 0, 256, Vector2(96, 56))
	theirs.texture = rival_front(L.rival)
	var ours := intro_shop()
	ours.custom_minimum_size = Vector2(60, 56)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	h.add_child(shop_on_shade(ours, 54.0))
	h.add_child(vs_badge(tint.darkened(0.3)))
	# the chain's mascot roundel breaks the corner of its shop, so a red chain's front never reads as a second konbini of yours
	var reg: Rect2 = theirs.texture.region
	var wide := minf(96.0, 56.0 * reg.size.x / reg.size.y)
	var rival := shop_on_shade(theirs, wide * 0.9)
	var right := 48.0 + wide / 2.0
	var face := TextureRect.new()
	face.texture = view.rival_face(L.rival)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.size = Vector2(28, 28)
	face.position = Vector2(right - 18.0, -8.0)
	rival.add_child(face)
	h.add_child(rival)
	var plate := PanelContainer.new()
	var s := box(tint.lerp(PAPER, 0.8), 14, 4)
	s.border_width_bottom = 2
	s.border_color = tint.lerp(PAPER, 0.55)
	plate.add_theme_stylebox_override("panel", s)
	var stage := TextureRect.new()  # the cards' soft spot of light behind the two shops
	stage.texture = card_stage("common")
	stage.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stage.stretch_mode = TextureRect.STRETCH_SCALE
	stage.custom_minimum_size = Vector2(0, 76)
	var skyline := TextureRect.new()
	skyline.texture = lot_backdrop(L.district)
	skyline.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	skyline.stretch_mode = TextureRect.STRETCH_SCALE
	skyline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(skyline)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_bottom = -9
	stage.add_child(h)
	plate.add_child(stage)
	return plate


## The skyline behind a lot card's two shops, so the lots on offer read apart before their tags: glass towers round a
## station, signs stacked up the walls downtown, a clock tower and trees by the campus, tiled roofs and a pagoda down a
## visitor lane, and low shops under striped awnings by a cherry on a shōtengai. Drawn on a 2 px grid in the
## district's colour washed toward the plate, it pales into the haze at its foot and behind the light round the shops.
func lot_backdrop(district: String) -> Texture2D:
	var k := "backdrop_" + district
	if tex.has(k):
		return tex[k]
	const W := 128
	const H := 36
	const BASE := 32
	var tint: Color = DISTRICT_COLOR[district]
	var body := tint.lerp(PAPER, 0.45)
	var roof := tint.lerp(INK, 0.15).lerp(PAPER, 0.35)
	var lit := tint.lerp(PAPER, 0.82)
	var leaf := Color("7fae62").lerp(PAPER, 0.35)
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var r := RandomNumberGenerator.new()
	r.seed = district.hash()
	var x := -r.randi_range(0, 4)
	var landmark := false  # the campus's clock tower or the lane's pagoda, drawn once
	while x < W:
		var bw := 0
		match district:
			"ekimae":  # towers in a grid of windows, now and then a mast on the roof
				bw = r.randi_range(9, 16)
				var bh := r.randi_range(13, 27) if x < 24 or x > 100 or r.randf() < 0.5 else r.randi_range(9, 15)
				img.fill_rect(Rect2i(x, BASE - bh, bw, bh), body)
				img.fill_rect(Rect2i(x, BASE - bh, bw, 1), roof)
				for wy in range(BASE - bh + 2, BASE - 1, 2):
					for wx in range(x + 1, x + bw - 1, 2):
						img.fill_rect(Rect2i(wx, wy, 1, 1), lit)
				if bh > 20 and r.randf() < 0.6:
					img.fill_rect(Rect2i(x + (bw >> 1), BASE - bh - 4, 1, 4), roof)
			"neon":  # mid-rise walls hung with upright signs and a lit board or two
				bw = r.randi_range(8, 13)
				var bh := r.randi_range(13, 24)
				img.fill_rect(Rect2i(x, BASE - bh, bw, bh), body)
				img.fill_rect(Rect2i(x, BASE - bh, bw, 1), roof)
				for wy in range(BASE - bh + 3, BASE - 2, 3):
					if r.randf() < 0.6:
						img.fill_rect(Rect2i(x + 1, wy, bw - 2, 1), lit)
				var glow: Color = [Color("ff5fa2"), Color("46cfe0"), Color("ffcf3f"), Color("8de06a")][r.randi() % 4].lerp(PAPER, 0.3)
				var sh := r.randi_range(6, mini(10, bh - 2))
				img.fill_rect(Rect2i(x + bw - 3, BASE - bh + 2, 2, sh), glow)
				if r.randf() < 0.5:
					img.fill_rect(Rect2i(x + 1, BASE - bh - 3, bw - 5, 3), [Color("ff5fa2"), Color("46cfe0"), Color("ffcf3f")][r.randi() % 3].lerp(PAPER, 0.4))
			"campus":  # long halls in bands of windows, one clock tower, trees between
				if x > 58 and not landmark:
					landmark = true
					bw = 7
					img.fill_rect(Rect2i(x, BASE - 25, bw, 25), body)
					for i in 4:
						img.fill_rect(Rect2i(x + 3 - i, BASE - 29 + i, 1 + 2 * i, 1), roof)
					img.fill_rect(Rect2i(x + 2, BASE - 22, 3, 3), lit)
					img.fill_rect(Rect2i(x + 3, BASE - 21, 1, 1), roof)
					for wy in range(BASE - 16, BASE - 1, 3):
						img.fill_rect(Rect2i(x + 2, wy, 3, 1), lit)
				elif r.randf() < 0.3:
					bw = 6
					var c := Vector2(x + 3, BASE - 6)
					for py in range(BASE - 11, BASE):
						for px in range(x, x + bw):
							if Vector2(px + 0.5, py + 0.5).distance_to(c) < 3.4:
								img.fill_rect(Rect2i(px, py, 1, 1), leaf)
					img.fill_rect(Rect2i(x + 2, BASE - 3, 2, 3), roof)
				else:
					bw = r.randi_range(14, 22)
					var bh := r.randi_range(10, 16)
					img.fill_rect(Rect2i(x, BASE - bh, bw, bh), body)
					img.fill_rect(Rect2i(x - 1, BASE - bh, bw + 2, 2), roof)
					for wy in range(BASE - bh + 4, BASE - 1, 3):
						for wx in range(x + 1, x + bw - 1, 3):
							img.fill_rect(Rect2i(wx, wy, 2, 1), lit)
			"onsen":  # tiled roofs flaring at the eaves, and a five-storey pagoda
				if x > 58 and not landmark:
					landmark = true
					bw = 17
					var mid := x + 8
					var y := BASE
					for i in 5:
						var half := 7 - i
						img.fill_rect(Rect2i(mid - half + 2, y - 4, 2 * half - 3, 4), body)
						img.fill_rect(Rect2i(mid - 1, y - 3, 3, 2), lit)
						img.fill_rect(Rect2i(mid - half, y - 5, 2 * half + 1, 1), roof)
						img.fill_rect(Rect2i(mid - half - 1, y - 6, 1, 1), roof)
						img.fill_rect(Rect2i(mid + half + 1, y - 6, 1, 1), roof)
						y -= 5
					img.fill_rect(Rect2i(mid, y - 5, 1, 5), roof)
				else:
					bw = r.randi_range(10, 15)
					var bh := r.randi_range(7, 11)
					img.fill_rect(Rect2i(x + 1, BASE - bh, bw - 2, bh), body)
					for i in 3:
						img.fill_rect(Rect2i(x + i, BASE - bh - 3 + i, bw - 2 * i, 1), roof)
					img.fill_rect(Rect2i(x - 1, BASE - bh - 4, 1, 1), roof)
					img.fill_rect(Rect2i(x + bw, BASE - bh - 4, 1, 1), roof)
					if r.randf() < 0.6:
						img.fill_rect(Rect2i(x + (bw >> 1) - 1, BASE - bh + 2, 3, 2), lit)
			_:  # low shops under striped awnings, a cherry here and there
				if r.randf() < 0.22:
					bw = 8
					var c := Vector2(x + 4, BASE - 9)
					for py in range(BASE - 14, BASE - 4):
						for px in range(x, x + bw):
							if Vector2(px + 0.5, py + 0.5).distance_to(c) < 4.2:
								img.fill_rect(Rect2i(px, py, 1, 1), Color("f2b4c6").lerp(PAPER, 0.25))
					img.fill_rect(Rect2i(x + 3, BASE - 6, 2, 6), roof)
				else:
					bw = r.randi_range(9, 14)
					var bh := r.randi_range(12, 19)
					img.fill_rect(Rect2i(x, BASE - bh, bw, bh), body)
					img.fill_rect(Rect2i(x, BASE - bh, bw, 1), roof)
					for wy in range(BASE - bh + 2, BASE - 12, 4):
						for wx in range(x + 2, x + bw - 2, 3):
							img.fill_rect(Rect2i(wx, wy, 2, 2), lit)
					for i in range(-1, bw + 1):
						img.fill_rect(Rect2i(x + i, BASE - 11, 1, 3), tint.lerp(PAPER, 0.25) if (x + i) % 4 < 2 else lit)
		x += bw + r.randi_range(0, 2)
	img.resize(W * 2, H * 2, Image.INTERPOLATE_NEAREST)
	for y in H * 2:
		for px in W * 2:
			var c := img.get_pixel(px, y)
			if c.a == 0.0:
				continue
			var spot := clampf(1.0 - Vector2((px + 0.5 - W) / W, (y + 0.5 - H * 0.9) / (H * 1.1)).length() / 0.6, 0.0, 1.0)
			c.a = 0.85 * (1.0 - 0.3 * spot) * (1.0 - smoothstep(BASE * 2 - 18.0, BASE * 2.0, y) * 0.8)
			img.set_pixel(px, y, c)
	tex[k] = ImageTexture.create_from_image(img)
	return tex[k]


## A shop's art standing on its soft shadow, `w` px wide, on the ground line at the bottom of its box.
func shop_on_shade(art: Control, w: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = art.custom_minimum_size
	c.size_flags_vertical = Control.SIZE_SHRINK_END
	if not tex.has("card_shade"):
		tex.card_shade = soft_oval(Color(INK.darkened(0.3), 0.3))
	var shade := TextureRect.new()
	shade.texture = tex.card_shade
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	shade.offset_left = -w / 2.0
	shade.offset_right = w / 2.0
	shade.offset_top = -9
	shade.offset_bottom = 3
	c.add_child(shade)
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(art)
	return c


## A pick card's face, edged all round in its rarity's colour (a listing's in its district's) over a deeper lip,
## the rarer cards lifted off the page on a glow of that colour.
func card_frame(tint: Color, glow: bool) -> StyleBoxFlat:
	var s := box(Color("fffdf5"), 18, 12, 0, 2)
	s.set_border_width_all(2)
	s.border_width_bottom = 5
	s.border_color = tint.lerp(PAPER, 0.35)
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	if glow:
		s.shadow_color = Color(tint, 0.4)
		s.shadow_size = 9
		s.shadow_offset = Vector2(0, 2)
	return s


## The card's picture on a plate tinted by its rarity, lit from behind by a soft spot of light (rays fanning out from it
## on the rarer cards), the art standing over its own shadow, or a person off the street framed chest-up on its lip.
func card_picture(id: String, u: Dictionary) -> PanelContainer:
	var pic: TextureRect
	var bust := false
	if u.has("product"):
		pic = icon(u.product, 60)
	elif u.has("ability"):
		pic = picture("perks", 0, 80, Vector2(60, 60))
		pic.texture = ability_art(u.ability)
	else:
		var ic: Array = CARD_ICON.get(id, ["perks", 11])
		if ic[0] == "drawn":
			pic = drawn(ic[1], Vector2(60, 60))
		elif ic[0] == "walk":
			pic = picture("walk", 0, 80, Vector2(60, 60))
			pic.texture.region = Rect2(Vector2(0, ic[1] * StoreView.PERSON.y), Vector2(StoreView.PERSON.x, BUST_H))
			bust = true
		else:
			pic = picture(ic[0], ic[1], {"perks": 80, "decor": 96}[ic[0]], Vector2(60, 60))
	var stage := TextureRect.new()
	stage.texture = card_stage(u.rarity)
	stage.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stage.stretch_mode = TextureRect.STRETCH_SCALE
	stage.custom_minimum_size = Vector2(0, 76)
	if not tex.has("card_shade"):
		tex.card_shade = soft_oval(Color(INK.darkened(0.3), 0.3))
	var shade := TextureRect.new()
	shade.texture = tex.card_shade
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	shade.offset_left = -27
	shade.offset_right = 27
	shade.offset_top = -13
	shade.offset_bottom = -3
	stage.add_child(shade)
	var half := 31.0 * maxf(1.0, pic.texture.get_width() / float(pic.texture.get_height()))  # a group stands wider
	shade.offset_left = -half + 4
	shade.offset_right = half - 4
	pic.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pic.offset_left = -half
	pic.offset_right = half
	pic.offset_top = -35
	pic.offset_bottom = 27
	if bust:
		shade.visible = false
		half = 38.0 * StoreView.PERSON.x / BUST_H
		pic.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		pic.offset_left = -half
		pic.offset_right = half
		pic.offset_top = -74
		pic.offset_bottom = 2
	stage.add_child(pic)
	var plate := PanelContainer.new()
	var s := box(Color(RARITY_COLOR[u.rarity]).lerp(PAPER, 0.8), 14, 4)
	s.border_width_bottom = 2
	s.border_color = Color(RARITY_COLOR[u.rarity]).lerp(PAPER, 0.55)
	plate.add_theme_stylebox_override("panel", s)
	plate.add_child(stage)
	return plate


## The light behind a card's art, clear at its rim so it melts into the plate: a pale spot, and for rare cards and up
## rays in the rarity's colour, more of them the rarer the card.
func card_stage(rarity: String) -> Texture2D:
	var k := "stage_" + rarity
	if tex.has(k):
		return tex[k]
	var w := 256
	var h := 72
	var tint: Color = RARITY_COLOR[rarity]
	var rays: int = [0, 8, 12, 16][RARITY_COLOR.keys().find(rarity)]
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var q := Vector2((x + 0.5 - w * 0.5) / (w * 0.5), (y + 0.5 - h * 0.45) / (h * 0.55))
			var d := q.length()
			var c := Color(1, 1, 1, 0)
			var spot := pow(clampf(1.0 - d / 0.75, 0.0, 1.0), 1.6)
			c = c.blend(Color(Color("fffdf5"), 0.95 * spot))
			if rays > 0:
				var a := atan2(q.y, q.x * 2.6)  # the fan reads round although the plate is wide
				var beam := smoothstep(0.35, 0.9, cos(a * rays))
				var fade := smoothstep(0.0, 0.3, d) * (1.0 - smoothstep(0.55, 0.98, d))
				c = c.blend(Color(tint.lerp(Color.WHITE, 0.35), 0.3 * beam * fade))
			img.set_pixel(x, y, c)
	tex[k] = ImageTexture.create_from_image(img)
	return tex[k]


## Bench & Planters' picture: the street's wooden bench standing just in front of a potted plant at each end, the
## right one turned so the pair don't read as a copy.
func bench_planters() -> ImageTexture:
	var sheet: Image = tex.decor.get_image()
	sheet.convert(Image.FORMAT_RGBA8)
	var cut := func(i: int, k: float) -> Image:
		var img := sheet.get_region(Rect2i(i * 96, 0, 96, 96))
		img = img.get_region(img.get_used_rect())
		img.resize(roundi(img.get_width() * k), roundi(img.get_height() * k), Image.INTERPOLATE_LANCZOS)
		return img
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var plant: Image = cut.call(0, 0.74)
	var bench: Image = cut.call(1, 1.0)
	var flip := plant.duplicate()
	flip.flip_x()
	var foot := n - 9
	img.blend_rect(plant, Rect2i(Vector2i.ZERO, plant.get_size()), Vector2i(0, foot - plant.get_height()))
	img.blend_rect(flip, Rect2i(Vector2i.ZERO, flip.get_size()), Vector2i(n - flip.get_width(), foot - flip.get_height()))
	img.blend_rect(bench, Rect2i(Vector2i.ZERO, bench.get_size()), Vector2i((n - bench.get_width()) / 2, n - 1 - bench.get_height()))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Delivery Bike's picture: the courier who waits on your car park, off the street on their red scooter, riding
## right with the wind streaking off the delivery box behind.
func delivery_bike() -> ImageTexture:
	var sheet: Image = tex.vehicles.get_image()
	sheet.convert(Image.FORMAT_RGBA8)
	var bike := sheet.get_region(Rect2i(6 * StoreView.VEHICLE_CELL.x, 0, StoreView.VEHICLE_CELL.x, StoreView.VEHICLE_CELL.y))
	bike = bike.get_region(bike.get_used_rect())
	var at := Vector2i(26, 4)  # wheels centred over the card's shadow, with room behind for the streaks
	var img := Image.create(bike.get_width() + 2 * at.x, bike.get_height() + at.y + 2, false, Image.FORMAT_RGBA8)
	var streak: Color = RARITY_COLOR.epic.lerp(PAPER, 0.15)
	for k in 3:
		var y := at.y + roundi(bike.get_height() * (0.36 + 0.2 * k))
		var x0: int = at.x - [16, 24, 10][k]
		img.fill_rect(Rect2i(x0, y, at.x + 12 - x0, 4), streak)  # tucked under the box and the back wheel
	img.blend_rect(bike, Rect2i(Vector2i.ZERO, bike.get_size()), at)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Store Cat's picture: the calico who walks your shop, off the shop floor, dashing right at a rival's flyer that
## tumbles away clawed into strips, a scrap of it flying.
func store_cat() -> ImageTexture:
	var sheet: Image = tex.props.get_image()
	sheet.convert(Image.FORMAT_RGBA8)
	var cat := sheet.get_region(Rect2i(StoreView.PROPS.cat[0] * StoreView.PROP.x, 0, StoreView.PROP.x, StoreView.PROP.y))
	cat = cat.get_region(cat.get_used_rect())
	var w := 72  # drawn on the sprites' own grid, half the art's resolution
	var h := 32
	var at := Vector2i(w - cat.get_width() / 2, 2 * h - 2 - cat.get_height())  # centred over the card's shadow, the flyer's room ahead matching the streaks' behind
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var line := Color("3a2f28")
	# the flyer clawed into three strips fanning apart, and a scrap of it flying: centre, turn, half size, red head's depth
	var sheets := [[Vector2(56.5, 12.5), deg_to_rad(-9.0), Vector2(2.9, 7.0), 3.2], [Vector2(62.5, 11.0), deg_to_rad(3.0), Vector2(2.9, 7.2), 3.2],
			[Vector2(67.6, 13.0), deg_to_rad(10.0), Vector2(2.6, 6.8), 3.2], [Vector2(50.5, 3.0), deg_to_rad(-12.0), Vector2(2.6, 2.0), 2.0]]
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5)
			for f in sheets:
				var q: Vector2 = (p - f[0]).rotated(-f[1])
				var e: float = minf(f[2].x - absf(q.x), f[2].y - absf(q.y))
				if e <= 0:
					continue
				var c := line if e < 1 else (Color("d94b3c") if q.y < -f[2].y + f[3] else Color("fbf7ee"))
				if e >= 1 and f[2].y > 6.0 and (absf(q.y + 0.5) < 0.5 or absf(q.y - 2.5) < 0.5) and absf(q.x) < f[2].x - 1.0:
					c = Color("9a948a")  # its print, torn across the strips
				img.set_pixel(x, y, c)
	img.resize(w * 2, h * 2, Image.INTERPOLATE_NEAREST)
	var streak: Color = RARITY_COLOR.epic.lerp(PAPER, 0.15)
	for k in 3:
		var y := at.y + roundi(cat.get_height() * (0.3 + 0.2 * k))
		var x0: int = at.x - [18, 26, 12][k]
		img.fill_rect(Rect2i(x0, y, at.x + 14 - x0, 4), streak)  # tucked under the tail and the body
	img.blend_rect(cat, Rect2i(Vector2i.ZERO, cat.get_size()), at)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Team Spirit's picture: three of your staff off the street as a crew, the stocker in front with the cleaner and the
## cashier a step behind on either side, both turned in toward the middle.
func team_trio() -> ImageTexture:
	var sheet: Image = tex.walk.get_image()
	sheet.convert(Image.FORMAT_RGBA8)
	var cut := func(role: String, k: float, flip: bool) -> Image:
		var img := sheet.get_region(Rect2i(0, StoreView.WALK_ROW[role] * StoreView.PERSON.y, StoreView.PERSON.x, StoreView.PERSON.y))
		img = img.get_region(img.get_used_rect())
		img.resize(roundi(img.get_width() * k), roundi(img.get_height() * k), Image.INTERPOLATE_LANCZOS)
		if flip:
			img.flip_x()
		return img
	var front: Image = cut.call("stocker", 1.0, false)
	var left: Image = cut.call("cleaner", 0.9, false)
	var right: Image = cut.call("cashier", 0.9, true)
	var w := front.get_width() + roundi((left.get_width() + right.get_width()) * 0.9)  # each just behind the front one's shoulder
	var h := front.get_height() + 2
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var foot := h - 6  # the back pair stand a step up the plate
	img.blend_rect(left, Rect2i(Vector2i.ZERO, left.get_size()), Vector2i(0, foot - left.get_height()))
	img.blend_rect(right, Rect2i(Vector2i.ZERO, right.get_size()), Vector2i(w - right.get_width(), foot - right.get_height()))
	img.blend_rect(front, Rect2i(Vector2i.ZERO, front.get_size()), Vector2i((w - front.get_width()) / 2, h - front.get_height()))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Polite Bow's picture: your cashier off the street bowing from the hips to the grandmother she has just served,
## who turns back to her with her shopping bag.
func polite_bow() -> ImageTexture:
	var sheet: Image = tex.walk.get_image()
	sheet.convert(Image.FORMAT_RGBA8)
	var clerk := sheet.get_region(Rect2i(0, StoreView.WALK_ROW.cashier * StoreView.PERSON.y, StoreView.PERSON.x, StoreView.PERSON.y))
	var used := clerk.get_used_rect()
	clerk = clerk.get_region(used)
	var gran := sheet.get_region(Rect2i(0, 3 * StoreView.PERSON.y, StoreView.PERSON.x, StoreView.PERSON.y))
	gran = gran.get_region(gran.get_used_rect())
	gran.flip_x()
	var cw := clerk.get_width()
	var h := clerk.get_height()
	var waist := 73 - used.position.y  # the apron's hem, where her trousers start
	var pivot := Vector2(cw * 0.45, waist - 2)
	var lean := deg_to_rad(40.0)
	var bw := cw + 30  # room for her head out in front
	var img := Image.create(bw + gran.get_width() + 4, h, false, Image.FORMAT_RGBA8)
	img.blit_rect(clerk, Rect2i(0, waist - 4, cw, h - waist + 4), Vector2i(0, waist - 4))  # legs and hips stay put, filling the back of the bend
	var ss := 3  # samples a side, so the turned pixels keep a clean edge
	for y in h:
		for x in bw:
			var sum := Color(0, 0, 0, 0)
			var n := 0
			for j in ss:
				for i in ss:
					var q := Vector2(x + (i + 0.5) / ss, y + (j + 0.5) / ss) - pivot
					var src := q.rotated(-lean) + pivot
					if src.y > waist or src.x < 0 or src.y < 0 or src.x >= cw:
						continue
					var c := clerk.get_pixel(int(src.x), int(src.y))
					if c.a > 0:
						sum += c
						n += 1
			if n == 0:
				continue
			var c := Color(sum.r / n, sum.g / n, sum.b / n, float(n) / (ss * ss))
			img.set_pixel(x, y, img.get_pixel(x, y).blend(c))
	img.blend_rect(gran, Rect2i(Vector2i.ZERO, gran.get_size()), Vector2i(img.get_width() - gran.get_width(), h - gran.get_height()))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Non-slip Floors' picture, in the sprites' chunky pixels: a yellow A-frame wet-floor sign, a warning triangle on its
## face, standing in a puddle with a glint on it.
func wet_sign() -> ImageTexture:
	var n := 40
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var line := Color("3a2f28")
	var leg := func(p: Vector2, top: float, bot: float, l0: float, r0: float, l1: float, r1: float) -> float:
		var t := (p.y - top) / (bot - top)
		return minf(minf(p.y - top, bot - p.y), minf(p.x - lerpf(l0, l1, t), lerpf(r0, r1, t) - p.x))  # >0 inside, in px
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			var e := Vector2((p.x - 20) / 19.0, (p.y - 36.0) / 3.6).length()
			if e < 1.0:
				c = Color("5aa9d6") if e > 0.78 else Color("a4dcf2")
				if y == 37 and x >= 5 and x <= 9 or y == 36 and x >= 32 and x <= 34:
					c = Color.WHITE
			var back: float = leg.call(p, 4, 34, 24, 27, 30, 36)
			if back > 0:
				c = line if back < 1 else Color("c98f17")
			var front: float = leg.call(p, 2, 36, 13, 27, 7, 32)
			if front > 0:
				var side := lerpf(27, 32, (p.y - 2) / 34.0) - p.x < 3.0
				c = line if front < 1 else (Color("e3a91d") if side else Color("ffcf3a"))
				if y == 5 and x >= 18 and x <= 21 or y >= 30 and y <= 31 and front >= 1:
					c = line
				var tri := minf(27.0 - p.y, ((p.y - 9.0) / 18.0 * 10.0 - absf(p.x - 19.5)) * 0.87)  # the warning triangle
				if tri > 0 and p.y > 9:
					c = line if tri < 1.3 else Color.WHITE
					if x >= 19 and x <= 20 and (y >= 15 and y <= 21 or y >= 23 and y <= 24):
						c = line
			img.set_pixel(x, y, c)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Neon Sign's picture, in the sprites' chunky pixels: the dark board the shop hangs over its back wall, OPEN in the
## pink tube it lights there and 24 in cyan inside a pink frame, each tube a pale core in a halo of its colour.
func neon_board() -> ImageTexture:
	var n := 44
	var glyphs := {
		"O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
		"P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
		"E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
		"N": ["#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#", "#...#"],
		"2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
		"4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
	}
	var pink := Color("ff4fa0")
	var cyan := Color("3fd8ff")
	var tube := {}
	for x in range(3, 41):
		tube[Vector2i(x, 9)] = pink
		tube[Vector2i(x, 35)] = pink
	for y in range(10, 35):
		tube[Vector2i(3, y)] = pink
		tube[Vector2i(40, y)] = pink
	for word in [["OPEN", 7, 13, pink], ["24", 15, 24, cyan]]:
		for k in word[0].length():
			var rows: Array = glyphs[word[0][k]]
			for r in 7:
				for col in 5:
					if rows[r][col] == "#":
						tube[Vector2i(word[1] + k * 8 + col, word[2] + r)] = word[3]
	var board := Color("2b2d42")
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var c := Color(0, 0, 0, 0)
			if (x == 11 or x == 32) and y >= 1 and y <= 6:
				c = Color("6a6d7c") if y > 1 else Color("3a3c48")  # the hangers
			var edge := mini(mini(x - 1, 42 - x), mini(y - 7, 37 - y))
			var corner := (x == 1 or x == 42) and (y == 7 or y == 37)
			if edge < 0 or corner:
				var out := Vector2(maxf(maxf(1 - x, x - 42), 0.0), maxf(maxf(7 - y, y - 37), 0.0)).length()
				if out < 3.0 and not corner:
					c = c.blend(Color(pink, 0.22 * (1.0 - out / 3.0)))
			else:
				c = Color("15161f") if edge == 0 else (board.lightened(0.12) if y == 8 else (board.darkened(0.25) if y == 36 else board))
				if edge > 0:
					var near := 9.0
					var glow := pink
					for dy in range(-2, 3):
						for dx in range(-2, 3):
							var q := Vector2i(x + dx, y + dy)
							if tube.has(q) and Vector2(dx, dy).length() < near:
								near = Vector2(dx, dy).length()
								glow = tube[q]
					if near == 0.0:
						c = glow.lerp(Color.WHITE, 0.62)
					elif near < 1.1:
						c = glow
					elif near < 1.5:
						c = c.lerp(glow, 0.6)
					elif near < 2.9:
						c = c.lerp(glow, 0.2)
			img.set_pixel(x, y, c)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Knock Through a Wall's picture, in the sprites' chunky pixels: a length of the shop's striped wall broken through
## to the floor, the breach's rim showing the blockwork and the room beyond, rubble heaped at its foot and a
## sledgehammer leant against it.
func wall_through() -> ImageTexture:
	var n := 40
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var line := Color("3a2f28")
	var stripe := func(y: float) -> Color:  # the wall's orange and green band, or clear
		return Color("f08a24") if y >= 15 and y < 17 else (Color("2f9e5a") if y >= 17 and y < 19 else Color(0, 0, 0, 0))
	var breach := func(p: Vector2) -> float:  # >0 inside the opening, in px
		var q := p - Vector2(16.5, 24.0)
		var jag := 0.9 * sin(p.y * 1.9 + p.x * 0.4) + 0.6 * sin(p.x * 2.7 - p.y * 1.3)
		return 8.0 + jag - Vector2(q.x, minf(q.y, 0.0) * 1.15).length()
	var foot := Vector2(30.5, 38.5)
	var top := Vector2(26.0, 18.0)
	var along := (top - foot).normalized()
	var across := Vector2(-along.y, along.x)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			var s := (12.0 - p.y) * 1.25
			var td := minf(minf(12.0 - p.y, p.y - 7.0), minf(p.x - 3.0 - s, 31.0 + s - p.x))
			if td > 0:
				c = line if td < 1 else Color("f8f0de")
			s = (p.x - 31.0) * 0.8
			var sd := minf(minf(p.x - 31.0, 36.0 - p.x), minf(p.y - 12.0 + s, 38.0 - s - p.y))
			if sd > 0:
				var band: Color = stripe.call(p.y + s)
				c = line if sd < 1 else (band.darkened(0.3) if band.a > 0 else (Color("6f604f") if p.y + s > 35 else Color("cbbd9d")))
			var fd := minf(minf(p.x - 3.0, 31.0 - p.x), minf(p.y - 12.0, 38.0 - p.y))
			if fd > 0:
				var band: Color = stripe.call(p.y)
				c = band if band.a > 0 else (Color("8c7a66") if p.y > 35 else Color("efe3c8"))
				if fd < 1:
					c = line
				var h: float = breach.call(p)
				if h > 1.6:
					c = Color("dcecee")  # the room beyond, in cool shop light, a fridge against its far wall
					if x >= 13 and x <= 20 and y >= 19 and y <= 30:
						c = Color("4a4f5a") if x == 13 or x == 20 or y == 19 or y == 30 or x == 16 or x == 17 else (Color("cfeefa") if (x + y) % 6 == 0 else Color("6fb6e0"))
					if p.y > 31:
						c = Color("e9e2d2") if (x + 1) % 4 != 0 and y != 34 else Color("c9bfa9")  # its floor tiles
					if h < 3.0:
						c = c.darkened(0.3)  # in the shade of the wall's thickness
				elif h > 0.5:
					c = Color("958b80") if y % 3 == 0 or (x + (y / 3) * 2) % 5 == 0 else Color("c4bcb0")  # the blockwork
				elif h > -0.4 and fd >= 1:
					c = line
			var heap := 37.5 - 6.0 * (1.0 - pow((p.x - 16.5) / 10.0, 2))
			if p.y > heap and p.y < 39.0 and absf(p.x - 16.5) < 10.0:
				var k := (x * 7 + (y / 2) * 13) % 5
				c = line if p.y - heap < 1.0 else [Color("efe3c8"), Color("c4bcb0"), Color("958b80"), Color("e0d2b3"), Color("f08a24")][k if k < 4 or x % 3 == 0 else 1]
				if (x + y * 3) % 7 == 0:
					c = c.darkened(0.35)
			var u := (p - foot).dot(along)
			var w := absf((p - foot).dot(across))
			if u > 0 and u < (top - foot).length() and w < 1.7:
				c = line if w > 0.9 else (Color("d79a55") if (p - foot).dot(across) > 0 else Color("b07a3a"))
			var hq := p - top
			var ha := absf(hq.dot(across))
			var hb := absf(hq.dot(along))
			if ha < 6.0 and hb < 2.8:
				c = line if ha > 5.0 or hb > 1.9 else (Color("aab5c2") if hq.dot(along) > 0.2 else Color("66707c"))
			img.set_pixel(x, y, c)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Thick Skin's picture, in the sprites' chunky pixels: a steel-rimmed shield faced in the shop's cream with its
## orange and green band, a rival's flyer bouncing off it past two impact ticks.
func shield() -> ImageTexture:
	var n := 40
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var line := Color("3a2f28")
	var cx := 15.5
	var fly := Vector2(34.5, 9.0)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			var t := clampf((p.y - 16.0) / 22.0, 0.0, 1.0)
			var half := 13.0 * (1.0 - pow(t, 1.6))
			var corner := Vector2(maxf(absf(p.x - cx) - 10.0, 0.0), maxf(6.0 - p.y, 0.0)).length()
			var d := minf(minf(p.y - 3.0, half - absf(p.x - cx)), 3.0 - corner)  # >0 inside, in px
			if d > 0:
				var lit := p.x < cx + 3.0
				if d < 1:
					c = line
				elif d < 3:
					c = Color("c3ccd6") if lit else Color("7d8794")  # the steel rim
					if p.y < 5.5 and lit:
						c = Color("eef2f5")
				else:
					c = Color("fffdf8") if lit else Color("e4ddce")
					if p.y >= 15 and p.y < 18:
						c = Color("f08a24") if lit else Color("cf7419")
					elif p.y >= 18 and p.y < 21:
						c = Color("2f9e5a") if lit else Color("25804a")
					if d < 4:
						c = c.darkened(0.1)  # the face's shade under the rim
					var g := (p.x - 8.0) + (p.y - 8.0) * 0.6
					if absf(g) < 0.8 and p.y > 6 and p.y < 13 or absf(g + 3.0) < 0.5 and p.y > 6 and p.y < 10:
						c = Color.WHITE  # a glint across the face
				if (x == 5 or x == 25) and y == 5 or x == 15 and y == 34:
					c = line  # rivets
			if y == 17 and x >= 30 and x <= 32 or x - y == 12 and y >= 19 and y <= 21:
				c = line  # impact ticks where the flyer struck the rim
			var q := Vector2(p.x - 34.5 + (9.5 - p.y) * 0.25, p.y - 9.5)  # the flyer, tumbling
			var e := minf(3.8 - absf(q.x), 5.5 - absf(q.y))
			if e > 0:
				c = line if e < 1 else (Color("d94b3c") if q.y < -2.2 else Color("fbf7ee"))
				if e >= 1 and (y == 9 or y == 11) and absf(q.x) < 2.0:
					c = Color("9a948a")  # its print
				if e >= 1 and q.x + q.y > 5.4:
					c = Color("d8d0bf")  # a dog-eared corner
			img.set_pixel(x, y, c)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Counter Campaign's picture, in the sprites' chunky pixels: the rival's red and yellow SALE poster torn in two, its
## halves flung apart on a slash in your shop's orange and green, scraps of it flying.
func torn_sale() -> ImageTexture:
	var n := 40
	var glyphs := {
		"S": ["###", "#..", "###", "..#", "###"], "A": [".#.", "#.#", "###", "#.#", "#.#"], "L": ["#..", "#..", "#..", "#..", "###"],
		"E": ["###", "#..", "##.", "#..", "###"], "5": ["###", "#..", "##.", "..#", "##."], "0": ["###", "#.#", "#.#", "#.#", "###"],
		"%": ["#.#", "..#", ".#.", "#..", "#.#"],
	}
	var words := [["SALE", 5, 5], ["50%", 19, 7]]  # text, row, column on the poster
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var line := Color("3a2f28")
	var c0 := Vector2(19.5, 19.5)
	var along := Vector2(1.0, -0.2).normalized()
	var across := Vector2(-along.y, along.x)
	var halves := [[Vector2(-1.5, -2.3), deg_to_rad(-4.0), -1.0], [Vector2(1.5, 2.3), deg_to_rad(5.0), 1.0]]  # offset, turn, side of the tear
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			for h in halves:
				var q: Vector2 = (p - c0 - h[0]).rotated(-h[1])
				var jag := 1.2 * (absf(fposmod(q.dot(along), 3.0) - 1.5) - 0.75)
				var e: float = (q.dot(across) - jag) * h[2]  # >0 on this half's side of the tear
				var d := minf(12.5 - absf(q.x), 14.5 - absf(q.y))
				if d <= 0 or e <= 0:
					continue
				var col := floori(q.x + 12.5)
				var row := floori(q.y + 14.5)
				if d < 1:
					c = line
				elif e < 1.2:
					c = Color("fbf7ee")  # the paper's torn white edge
				else:
					c = Color("dd3a2c")
					if row in [2, 3] or row in [25, 26]:
						c = Color("f6cf3c")
					for w in words:
						var gx: int = col - w[2]
						var gy: int = row - w[1]
						if gy >= 0 and gy < 5 and gx >= 0 and gx < w[0].length() * 4 and gx % 4 < 3 and glyphs[w[0][gx >> 2]][gy][gx % 4] == "#":
							c = Color.WHITE
					if h[2] > 0:
						c = c.darkened(0.12)  # the half turned away from the light
			var r := p - c0
			var t := r.dot(along)
			var w := r.dot(across)
			var half := 2.2 * (1.0 - pow(t / 19.5, 2.0))
			if absf(t) < 19.5 and absf(w) < half:  # the slash through the tear
				c = Color("f08a24") if w < -0.6 else (Color("2f9e5a") if w > 0.6 else Color("fffdf8"))
			for s in [[Vector2(36, 9), Vector2(2, 2), Color("dd3a2c")], [Vector2(37, 14), Vector2(1, 1), Color("f6cf3c")], [Vector2(1, 23), Vector2(2, 1), Color("f6cf3c")], [Vector2(2, 27), Vector2(1, 2), Color("dd3a2c")]]:
				if Rect2(s[0], s[1]).has_point(p):
					c = s[2]  # scraps of the poster
			img.set_pixel(x, y, c)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Rent Negotiator's picture, in the sprites' chunky pixels: a dog-eared lease, its rent struck through in red over the
## lower figure in green, sealed with a red hanko beside a fountain pen.
func lease_deal() -> ImageTexture:
	var n := 40
	var glyphs := {
		"Y": ["#.#", "#.#", ".#.", "###", ".#."],
		"0": ["###", "#.#", "#.#", "#.#", "###"],
		"1": [".#.", "##.", ".#.", ".#.", "###"],
		"3": ["###", "..#", ".##", "..#", "###"],
		"5": ["###", "#..", "###", "..#", "###"],
	}
	var ink := {}
	for row in [["Y1300", 14, Color("7a6d60")], ["Y1105", 21, Color("2f9e5a")]]:
		for k in row[0].length():
			var g: Array = glyphs[row[0][k]]
			for r in 5:
				for col in 3:
					if g[r][col] == "#":
						ink[Vector2i(8 + k * 4 + col, row[1] + r)] = row[2]
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var line := Color("3a2f28")
	var nib := Vector2(33.0, 35.5)
	var cap := Vector2(37.5, 7.0)
	var along := (cap - nib).normalized()
	var across := Vector2(-along.y, along.x)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			var d := minf(minf(p.x - 4.0, 31.0 - p.x), minf(p.y - 2.0, 37.0 - p.y))  # >0 on the sheet, in px
			var ear := (31.0 - p.x) + (p.y - 2.0)  # <5 where the corner is folded away
			if d > 0 and ear > 5.0:
				c = line if d < 1 or ear < 6.0 else (Color("fbf7ee") if p.x < 29 else Color("ece4d3"))
				if d >= 1 and ear >= 6.0:
					if y >= 5 and y <= 6 and x >= 8 and x <= 19:
						c = Color("5a4a3c")  # the heading
					elif (y == 9 and x >= 8 and x <= 26) or (y == 11 and x >= 8 and x <= 22) or (y == 28 and x >= 8 and x <= 17):
						c = Color("c9bfa9")
					if ink.has(Vector2i(x, y)):
						c = ink[Vector2i(x, y)]
					if y == 16 and x >= 7 and x <= 27:
						c = Color("d94b3c")  # the old rent struck through
					if y >= 31 and y <= 33 and x >= 8 and x <= 17 and y == 32 + roundi(sin(x * 1.3)):
						c = Color("3b5ca8")  # a signature
				if p.x > 26.0 and p.y < 7.0:
					c = line if ear < 6.0 or p.x < 27.0 or p.y > 6.0 else Color("ddd3bf")  # the dog-ear folded down
			var h := Vector2(p.x - 25.0, p.y - 31.5)
			var r := h.length()
			if r < 4.9:
				var glyph := absf(absf(h.x) - 1.5) < 0.6 and absf(h.y) < 2.6 or absf(h.x) < 1.5 and (absf(h.y) < 0.5 or absf(absf(h.y) - 2.1) < 0.5)
				c = Color("fbf0e6") if glyph and r < 3.9 else (Color("d23c3c") if r > 4.4 or r < 3.4 else Color("bd2f2f"))  # 日 left uninked
			var u := (p - nib).dot(along)
			var w := absf((p - nib).dot(across))
			var reach := (cap - nib).length()
			if u > 0 and u < reach and w < 1.8 - (1.0 - clampf(u / 3.5, 0.0, 1.0)) * 1.2:
				if w > 1.0 and u > 3.5:
					c = line
				elif u < 3.5:
					c = Color("e8b33a") if u < 2.5 else Color("aab5c2")  # the nib
				elif u > reach - 9.0 and u < reach - 8.0:
					c = Color("e8b33a")  # the cap's band
				else:
					c = Color("4a5f9e") if (p - nib).dot(across) < 0 else Color("2b3a67")
				if u > reach - 7.0 and u < reach - 1.5 and (p - nib).dot(across) > 0.7:
					c = Color("e8b33a")  # the clip
			img.set_pixel(x, y, c)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Franchise Fame's picture, in the sprites' chunky pixels: your shop's pole sign lit up, its orange ring logo and 24 in
## green over the chain's orange and green bands, crowned by three gold stars and glinting.
func fame_sign() -> ImageTexture:
	var n := 40
	var digits := {"2": ["###", "..#", "###", "#..", "###"], "4": ["#.#", "#.#", "###", "..#", "..#"]}
	var orange := Color("f08a24")
	var green := Color("2f9e5a")
	var line := Color("3a2f28")
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			if absf(p.x - 20.0) < 2.0 and p.y > 29.0 and p.y < 37.0:
				c = line if absf(p.x - 20.0) > 1.2 else (Color("b9bec4") if p.x < 20.0 else Color("8d939a"))  # the pole
				if absf(p.x - 20.0) <= 1.2 and y >= 33:
					c = (Color("e3c34a") if y % 2 == 1 else Color("3b3c40")).darkened(0.0 if p.x < 20.0 else 0.2)  # its hazard sleeve
			if absf(p.x - 20.0) < 4.5 and p.y >= 36.0 and p.y < 39.0:
				c = line if absf(p.x - 20.0) > 3.7 or p.y > 38.0 else Color("c3beb4")  # its footing
			var bd := minf(minf(p.x - 3.0, 37.0 - p.x), minf(p.y - 11.0, 30.0 - p.y))  # >0 on the lightbox
			if bd > 0:
				c = line if bd < 1.0 else (Color("aeb3b9") if bd < 2.0 else Color("fffdf6"))
				if bd >= 2.0:
					if y >= 24 and y <= 25:
						c = orange
					elif y >= 26:
						c = green
					var r := p.distance_to(Vector2(11.0, 18.0))
					if r < 5.3:
						c = orange if r > 3.2 else (green if r < 2.2 else c)
					for k in 2:
						var gx := (x - (19 + k * 8)) / 2
						var gy := (y - 13) / 2
						if x >= 19 + k * 8 and gx < 3 and y >= 13 and gy < 5 and digits["24"[k]][gy][gx] == "#":
							c = green
			for st in [[Vector2(9.0, 6.2), 4.7], [Vector2(20.0, 5.3), 5.6], [Vector2(31.0, 6.2), 4.7]]:  # the stars
				var q: Vector2 = p - st[0]
				var f := absf(wrapf(atan2(q.y, q.x) + PI / 2.0, -PI / 5.0, PI / 5.0)) / (PI / 5.0)
				var d: float = lerpf(st[1], st[1] * 0.45, f) - q.length()
				if d > 0:
					c = line if d < 1.0 else (Color("ffe08a") if q.x + q.y * 1.3 < 0.0 else Color("e2a62e"))
			for g in [Vector2(2.5, 2.5), Vector2(37.5, 17.5)]:  # glints off the sign
				var q: Vector2 = (p - g).abs()
				if q.x < 0.6 and q.y < 2.6 or q.y < 0.6 and q.x < 2.6:
					c = Color("fff6d6") if q.x + q.y < 1.0 else Color("ffd56a")
			img.set_pixel(x, y, c)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Premium Branding's picture, in the sprites' chunky pixels: the shop's cream price tag, a bold ¥ over its orange and
## green band, hung from a gold eyelet on a looped string, a gold rosette with red tails pinned to its corner.
func premium_tag() -> ImageTexture:
	var n := 40
	var yen_glyph := ["##.....##", ".##...##.", "..##.##..", "...###...", "#########", "...###...", "#########", "...###...", "...###...", "...###..."]
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var line := Color("3a2f28")
	var hole := Vector2(17.0, 13.0)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			for k in 24:  # the string, looping up out of the eyelet
				var t := k / 23.0
				var top := hole - Vector2(0.0, 2.0)
				var b := top.lerp(Vector2(18.0, 1.0), t).lerp(Vector2(18.0, 1.0).lerp(Vector2(7.0, 3.0), t), t)
				if p.distance_to(b) < 0.75:
					c = Color("8a6a4a")
			var d := minf(minf(p.x - 7.0, 27.0 - p.x), minf(37.0 - p.y, p.y - 8.0 - maxf(absf(p.x - 17.0) - 4.0, 0.0) * 0.9))  # >0 on the tag
			var r := p.distance_to(hole)
			if d > 0 and r > 1.6:
				c = line if d < 1 else (Color("fffdf8") if p.x < 24.0 else Color("e9e1d0"))
				if d >= 1:
					if y >= 29 and y <= 30:
						c = Color("f08a24") if p.x < 24.0 else Color("cf7419")
					elif y >= 31 and y <= 32:
						c = Color("2f9e5a") if p.x < 24.0 else Color("25804a")
					var gx := x - 13
					var gy := y - 17
					if gx >= 0 and gx < 9 and gy >= 0 and gy < 10 and yen_glyph[gy][gx] == "#":
						c = line
				if r < 3.0:
					c = Color("e8b33a") if r > 2.2 or p.x < hole.x else Color("b8862a")  # the eyelet
					if r > 2.2 and p.x < hole.x and p.y < hole.y:
						c = Color("fff1b8")
			var q := p - Vector2(28.0, 30.0)
			var a := atan2(q.y, q.x)
			for side in [-1.0, 1.0]:  # the rosette's tails, notched at the foot
				var u := Vector2(q.x - side * (1.5 + q.y * 0.35), q.y)
				if q.y > 1.0 and q.y < 9.5 - absf(u.x) * 0.8 and absf(u.x) < 1.8:
					c = line if absf(u.x) > 1.0 else (Color("d94b3c") if side < 0 else Color("b23a2e"))
			var rim := 5.6 + 0.6 * cos(a * 10.0)
			if q.length() < rim:
				c = line if q.length() > rim - 1.0 else (Color("f2c14e") if q.x + q.y < 1.0 else Color("d9a234"))
				if q.length() < 3.3:
					c = Color("ffe08a") if q.length() < 2.6 else Color("b8862a")  # the medal's face in its ring
					if q.x + q.y < -1.5 and q.length() > 1.2:
						c = Color("fff6d6")
			img.set_pixel(x, y, c)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Combo Master's picture, in the sprites' chunky pixels: the till's combo call, a bold orange x10, over a meter of five
## bars stepping up from yellow to red, the tallest glinting.
func combo_meter() -> ImageTexture:
	var n := 40
	var glyphs := {"1": [".#.", "##.", ".#.", ".#.", "###"], "0": ["###", "#.#", "#.#", "#.#", "###"]}
	var fill := {}
	for i in 9:
		for j in 9:
			if i - j in [0, 1] or i + j in [8, 9]:
				fill[Vector2i(3 + i, 7 + j)] = Color("ffc56a") if j == 0 or j == 1 and i in [0, 8] else Color("e07b1a")  # the x, thin enough to stay an x
	for k in [1, 2]:
		var g: Array = glyphs["x10"[k]]
		for gy in 5:
			for gx in 3:
				if g[gy][gx] == "#":
					for s in 9:
						var v := Vector2i(3 + k * 12 + gx * 3 + s % 3, 1 + gy * 3 + s / 3)
						fill[v] = Color("ffc56a") if gy == 0 and s < 3 else Color("e07b1a")  # lit along the glyph's top
	var bar_col := [Color("f6cf3c"), Color("f2ad2e"), Color("f08a24"), Color("e4632c"), Color("d94b3c")]
	for k in 5:
		for y in range(37 - 5 - 3 * k, 37):
			for x in range(3 + k * 7, 9 + k * 7):
				fill[Vector2i(x, y)] = bar_col[k].lightened(0.3) if x == 3 + k * 7 or y == 37 - 5 - 3 * k else bar_col[k]
	fill[Vector2i(36, 21)] = Color("fff6d6")
	var line := Color("3a2f28")
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := Vector2i(x, y)
			if fill.has(v):
				img.set_pixel(x, y, fill[v])
			elif [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return fill.has(v + d)):
				img.set_pixel(x, y, line)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Investor's picture, in the sprites' chunky pixels: a pink piggy bank, a gold coin dropping into the slot on its
## back, and a green arrow climbing beside it for the interest.
func piggy_bank() -> ImageTexture:
	var n := 40
	var line := Color("3a2f28")
	var pink := Color("f7b0c0")
	var shade := Color("e58aa0")
	var fill := {}
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			for k in 4:  # the legs, the far one of each pair in shade
				if absf(p.x - [9.5, 13.5, 23.0, 27.0][k]) < 1.8 and p.y > 28.0 and p.y < 36.0:
					c = Color("b85c72") if p.y > 34.0 else (shade if k % 2 == 0 else pink)
			var t := p - Vector2(4.5, 20.5)
			if absf(t.length() - 2.0) < 0.75 and not (t.x > 0.0 and t.y > 0.0):
				c = shade  # the curly tail
			var b := (p - Vector2(19.0, 23.5)) / Vector2(13.5, 9.5)
			if b.length() < 1.0:
				c = pink if b.y < 0.3 - b.x * 0.35 else shade
				var g := (p - Vector2(14.0, 21.0)) / Vector2(7.0, 4.5)
				if absf(g.length() - 1.0) < 0.13 and g.y < -0.2 and g.x < 0.6:
					c = Color("ffe3ea")  # a glint along the back
			var e := p - Vector2(25.0, 15.5)
			if e.y < 2.0 and e.y > -3.5 + absf(e.x) * 1.5:
				c = Color("d96f89") if e.x > -0.5 else pink  # the ear
			if x >= 15 and x <= 21 and (y == 16 or y == 17):
				c = line if y == 16 else Color("c96a82")  # the slot and its lip
			var s := (p - Vector2(32.5, 24.5)) / Vector2(2.8, 3.4)
			if s.length() < 1.0:
				c = line if s.length() > 0.78 else Color("f39bb0")
				if x == 32 and (y == 23 or y == 25):
					c = Color("b85c72")  # nostrils
			if x == 27 and (y == 20 or y == 21):
				c = line
			var q := p - Vector2(18.0, 7.5)
			if q.length() < 4.6:
				c = Color("d9a234") if q.length() > 3.4 and q.x + q.y > -1.0 else Color("f2c14e")
				if q.length() <= 3.4 and x == 18 and y >= 6 and y <= 8:
					c = Color("b8862a")
				if q.length() > 2.2 and q.length() < 3.4 and q.x + q.y < -2.5:
					c = Color("fff1b8")
			var a := p - Vector2(35.0, 4.0)
			if absf(a.x) < 1.0 and a.y > 5.0 and a.y < 12.0 or a.y > 0.0 and a.y <= 5.5 and absf(a.x) < a.y * 0.75:
				c = Color("3fbf6e") if a.x < 0.0 else Color("2f9e5a")  # the interest climbing
			if c.a > 0.0:
				fill[Vector2i(x, y)] = c
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := Vector2i(x, y)
			if fill.has(v):
				img.set_pixel(x, y, fill[v])
			elif [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return fill.has(v + d)):
				img.set_pixel(x, y, line)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## HR Department's picture, in the sprites' chunky pixels: a kraft pay packet banded in the chain's orange and green,
## yen notes standing up out of it, and orange-handled scissors snipping at the tallest.
func pay_packet() -> ImageTexture:
	var n := 40
	var line := Color("3a2f28")
	var pivot := Vector2(28.5, 9.5)
	var fill := {}
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			if x >= 4 and x <= 26 and y >= 14 and y <= 17:
				c = Color("a8834f")  # the packet's open back
			for b in [[5, 7], [11, 3], [17, 8]]:  # the notes, left to right
				if x >= b[0] and x <= b[0] + 8 and y >= b[1] and y <= 17 and not (b[1] == 3 and x - 11 > 5 + y - 3):
					var edge: bool = x == b[0] or x == b[0] + 8 or y == b[1] or b[1] == 3 and x - 11 == 5 + y - 3
					c = line if edge else (Color("9fbf96") if (Vector2(x, y) - Vector2(b[0] + 4, b[1] + 4)).length() < 2.2 else Color("dbe8cf"))
			if x >= 3 and x <= 27 and y >= 17 and y <= 36:
				c = Color("d9b98a") if x < 23 else Color("c4a06c")
				if y == 17:
					c = Color("ead2a6")  # the front's lip
				elif y >= 27 and y <= 28:
					c = Color("f08a24") if x < 23 else Color("d4741a")
				elif y >= 29 and y <= 30:
					c = Color("2f9e5a") if x < 23 else Color("25804a")
				elif y >= 20 and y <= 22 and x >= 7 and x <= 18:
					c = Color("fbf3e2") if y != 21 or x < 8 or x > 17 else Color("b89a6c")  # the name label
			for tip in [Vector2(17.5, 1.5), Vector2(17.5, 8.5)]:
				var q := Geometry2D.get_closest_point_to_segment(p, pivot, tip)
				var w := 1.6 * clampf((q - tip).length() / 5.0, 0.4, 1.0)
				if (p - q).length() < w:
					c = Color("dfe5ec") if p.y < q.y else Color("9aa6b4")
			for h in [Vector2(35.0, 7.5), Vector2(32.0, 15.0)]:
				var k := Geometry2D.get_closest_point_to_segment(p, pivot, h)
				if (p - k).length() < 1.1 and (p - h).length() > 2.0 or absf((p - h).length() - 2.6) < 0.9:
					c = Color("f08a24") if p.x + p.y < h.x + h.y else Color("d4741a")
			if (p - pivot).length() < 1.1:
				c = Color("e8b33a")  # the rivet
			if c.a > 0.0:
				fill[Vector2i(x, y)] = c
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := Vector2i(x, y)
			if fill.has(v):
				img.set_pixel(x, y, fill[v])
			elif [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return fill.has(v + d)):
				img.set_pixel(x, y, line)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Upsell's picture, in the sprites' chunky pixels: a blue shop basket with an onigiri and a bottle of green tea
## poking out over its rim, and an orange plus badge for the extra item rung up with them.
func upsell_basket() -> ImageTexture:
	var n := 40
	var line := Color("3a2f28")
	var fill := {}
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			if x >= 23 and x <= 29 and y >= 8 and y < 24 or x >= 24 and x <= 28 and y >= 4 and y < 8:
				c = Color("6cbf5a") if x < 27 else Color("4f9e45")  # the tea bottle, its neck narrower
				if y < 8:
					c = Color("e9e4d4") if y > 5 else Color("2f8a4a")  # the cap over a white collar
				elif y >= 13 and y <= 17:
					c = Color("f6f1e1") if y > 13 else Color("e07b1a")  # the label, banded in the shop's orange
				elif x == 24 and y < 13:
					c = Color("b8e6a8")
			var o := p - Vector2(16.0, 9.0)
			if o.y > 0.0 and o.y < 14.0 and absf(o.x) < o.y * 0.68 + 0.6:
				c = Color("f7f3e8") if o.x < 2.0 else Color("e2dccb")  # the onigiri's rice
				if absf(o.x) < 2.8 and o.y > 7.0:
					c = Color("2f3b33") if o.x < 1.5 else Color("1f2823")  # its nori wrap
			var w := 6.0 + (y - 22) * 0.2
			if y >= 22 and y <= 36 and x >= w and x < n - w:
				c = Color("3a8fd0") if x < 26 else Color("2f74b0")
				if y <= 24:
					c = Color("8cc8f0") if y == 22 else Color("5aa8e0")  # the rim, lit along its top
				elif y in [27, 28, 31, 32] and (x - 9) % 5 < 3 and x > w + 1 and x < n - w - 2:
					c = Color("1f4f80")  # the mesh holes
				elif y == 36:
					c = Color("24609a")
			var b := p - Vector2(34.0, 27.0)
			if b.length() < 5.2:
				c = Color("f08a24") if b.y > -2.0 else Color("f6a94a")
				if absf(b.x) < 1.0 and absf(b.y) < 3.2 or absf(b.y) < 1.0 and absf(b.x) < 3.2:
					c = Color("fff6d6")
			if c.a > 0.0:
				fill[Vector2i(x, y)] = c
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := Vector2i(x, y)
			if fill.has(v):
				img.set_pixel(x, y, fill[v])
			elif [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return fill.has(v + d)):
				img.set_pixel(x, y, line)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## National Ad Campaign's picture, in the sprites' chunky pixels: an old television on its legs showing your ad, the
## orange ring logo over the chain's bands across the screen, as broadcast waves ripple off its rabbit-ear aerials.
func tv_ad() -> ImageTexture:
	var n := 40
	var line := Color("3a2f28")
	var fill := {}
	var waves := {}
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			for t: Vector2 in [Vector2(12.5, 8.0), Vector2(27.5, 8.0)]:
				var a := t - Vector2(20.0, 13.0)
				var u := clampf((p - Vector2(20.0, 13.0)).dot(a) / a.length_squared(), 0.0, 1.0)
				if (p - Vector2(20.0, 13.0) - a * u).length() < 0.6:
					c = Color("9aa4ac")  # the aerials
				if (p - t).length() < 1.3:
					c = Color("c9d1d6")
				var w := p - t
				for r: float in [3.6, 6.0]:
					if absf(w.length() - r) < 0.75 and w.normalized().dot(Vector2(signf(t.x - 20.0), -1.0).normalized()) > 0.7:
						waves[Vector2i(x, y)] = Color("e8a317") if r < 4.0 else Color("f6c94a")  # the broadcast going out, unoutlined
			if x >= 9 and x <= 30 and y >= 33 and y <= 37 and (x <= 11 or x >= 28):
				c = Color("6e4a28")  # the legs
			var q := (p - Vector2(20.0, 24.0)).abs() - Vector2(15.0, 8.5)
			if (q.max(Vector2.ZERO)).length() < 2.0:
				c = Color("c9824a") if p.y < 30.0 else Color("a8683a")  # the wooden cabinet
				if p.x > 34.0 or p.y > 32.0:
					c = Color("8f5a2f")
			var s := (p - Vector2(16.0, 24.0)).abs() - Vector2(9.0, 5.5)
			var sr := (s.max(Vector2.ZERO)).length()
			if sr < 1.5:
				c = Color("2b303c")  # the screen's bezel
			if sr < 0.5 and s.x < 0.5 and s.y < 0.5:
				var v := p - Vector2(16.0, 24.0)
				c = Color("bfe6f2").lerp(Color("eaf7e8"), (v.y + 6.0) / 12.0)
				if v.y > 2.6:
					c = Color("f08a24") if v.y < 4.2 else Color("2f9e5a")  # the chain's bands
				var o := (v - Vector2(0.0, -1.0)).length()
				if o < 4.0 and o > 2.2:
					c = Color("f08a24")  # the logo's ring
				elif o <= 2.2 and absf(v.x) < 1.3 and absf(v.y + 1.0) < 1.3:
					c = Color("2f9e5a")
				if y % 2 == 1:
					c = c.darkened(0.06)  # scanlines
				if v.x + v.y < -8.0 and v.x + v.y > -10.0:
					c = c.lerp(Color.WHITE, 0.6)  # a glint off the glass
			if x >= 29 and x <= 32:
				if (p - Vector2(31.0, 19.0)).length() < 1.6 or (p - Vector2(31.0, 24.0)).length() < 1.6:
					c = Color("e9e2d2") if p.x < 31.0 else Color("b8ad98")  # the dials
				elif y >= 27 and y <= 31 and y % 2 == 1:
					c = Color("5c3a1e")  # the speaker's slots
			if (p - Vector2(31.0, 15.6)).length() < 0.9:
				c = Color("e8413c")  # on air
			if c.a > 0.0:
				fill[Vector2i(x, y)] = c
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := Vector2i(x, y)
			if fill.has(v):
				img.set_pixel(x, y, fill[v])
			elif [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return fill.has(v + d)):
				img.set_pixel(x, y, line)
	for v: Vector2i in waves:
		if not fill.has(v):
			img.set_pixel(v.x, v.y, waves[v])
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## War Chest's picture, in the sprites' chunky pixels: an iron-bound money chest, its lid thrown back on a heap of gold
## koban over the brim, a brass lock on its front and one more koban leant on its corner, glinting.
func war_chest() -> ImageTexture:
	var n := 40
	var line := Color("3a2f28")
	var iron := Color("4f5560")
	var fill := {}
	var glints := {}
	var heap := [Vector2(19.5, 10.5), Vector2(14.5, 12.5), Vector2(24.5, 12.5), Vector2(10.0, 15.5), Vector2(19.5, 15.0), Vector2(29.0, 15.5), Vector2(14.5, 18.0), Vector2(24.5, 18.0)]
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			if y >= 3 and y <= 15 and absf(p.x - 20.0) < 12.0 - (15 - y) * 0.2:
				c = Color("6e3a22") if absf(p.x - 20.0) < 9.5 - (15 - y) * 0.2 and y >= 6 else Color("8f4a2a")  # the lid thrown back, its inside dark
				if y <= 4:
					c = iron
			var m := (p.x - 20.0) / 13.5
			if y < 20 and absf(m) < 1.0 and p.y > 9.0 + m * m * 8.0:
				c = Color("9c6a1c")  # the heap's gold in shadow between the coins
			for k: Vector2 in heap:
				var e := (p - k) / Vector2(2.6, 3.4)
				if e.length() < 1.0:
					c = Color("9c6a1c") if e.length() > 0.74 else (Color("ffe08a") if e.x < -0.15 else Color("f2c14e"))
					if e.length() <= 0.72 and absf(e.y) < 0.12:
						c = Color("d9a234")  # a koban's stamped band
			if y >= 17 and y <= 35 and x >= 4 and x <= 35:
				c = Color("b0673a") if y <= 18 else (Color("7a3d22") if (x - 4) % 6 == 0 else Color("8f4a2a"))  # the rim, then planks
				if x <= 6 or x >= 33 or y >= 20 and y <= 21 or y >= 33:
					c = iron if x < 20 or y >= 33 else Color("3f444d")
					if (x == 5 or x == 34) and (y == 20 or y == 34) or y == 20 and (x - 4) % 6 == 3:
						c = Color("c9d1d6")  # rivets
				if y <= 18 and (x <= 6 or x >= 33):
					c = Color("6b7280")
			var l := (p - Vector2(20.0, 27.5)).abs() - Vector2(2.8, 3.4)
			if (l.max(Vector2.ZERO)).length() < 1.0:
				c = Color("e0b040") if p.x < 20.5 else Color("b8862a")  # the brass lock plate
				if absf(p.x - 20.0) < 0.6 and absf(p.y - 27.5) < 1.6:
					c = line  # its keyhole
			var f := (p - Vector2(34.0, 33.5)) / Vector2(2.8, 3.8)
			if f.length() < 1.0:
				c = Color("9c6a1c") if f.length() > 0.74 else (Color("ffe08a") if f.x < -0.15 else Color("f2c14e"))  # a koban leant on its corner
				if f.length() <= 0.74 and absf(f.y) < 0.12:
					c = Color("d9a234")
			if c.a > 0.0:
				fill[Vector2i(x, y)] = c
	for g: Array in [[Vector2i(34, 6), 2], [Vector2i(6, 9), 1]]:
		for d in range(-g[1], g[1] + 1):
			glints[g[0] + Vector2i(d, 0)] = Color("fff6d6") if d == 0 else Color("ffe08a")
			glints[g[0] + Vector2i(0, d)] = Color("fff6d6") if d == 0 else Color("ffe08a")
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := Vector2i(x, y)
			if fill.has(v):
				img.set_pixel(x, y, fill[v])
			elif [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return fill.has(v + d)):
				img.set_pixel(x, y, line)
	for v: Vector2i in glints:
		if not fill.has(v):
			img.set_pixel(v.x, v.y, glints[v])
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Influencer Visit's picture, in the sprites' chunky pixels: a phone held up streaming live, the influencer smiling out
## of its screen under a red LIVE light, and pink hearts floating up off it.
func live_phone() -> ImageTexture:
	var n := 40
	var line := Color("3a2f28")
	var fill := {}
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			var q := (p - Vector2(15.5, 21.5)).rotated(-0.2)  # the phone's own frame, leaning right
			var r := (q.abs() - Vector2(5.5, 12.0)).max(Vector2.ZERO).length()
			if r < 3.0:
				c = Color("2b303c") if q.x < 0.0 or r > 2.0 else Color("1f232c")
				if r > 2.2 and q.x < 0.0 and q.y < 0.0:
					c = Color("4a5263")  # a glint round the far corner
			if q.abs().x < 6.6 and q.abs().y < 12.6:
				c = Color("ffd6e3").lerp(Color("c7b4f2"), (q.y + 12.6) / 25.2)  # the screen
				var h := q - Vector2(0.0, -2.0)
				if Vector2(q.x / 6.5, (q.y - 10.0) / 5.0).length() < 1.0:
					c = Color("3fb8a8") if q.x < 1.5 else Color("2f9e8e")  # shoulders in a mint top
				if absf(q.x) < 1.5 and h.y > 3.0 and h.y < 6.0:
					c = Color("e8b890")  # the neck
				if h.length() < 4.4:
					c = Color("f6d2b0") if h.x < 1.6 else Color("e8b890")  # the face
					if h.y < -1.6 or absf(h.x) > 3.1 and h.y < 1.8:
						c = Color("4a3428")  # hair
					if h.y > -0.4 and h.y < 0.9 and absf(absf(h.x) - 1.6) < 0.6:
						c = Color("2b2c30")  # eyes
					if absf(h.y - 2.3) < 0.55 and absf(h.x) < 1.1:
						c = Color("d9576a")  # the smile
				if q.x > -5.6 and q.x < -1.4 and q.y > -11.6 and q.y < -9.2:
					c = Color("e8413c") if (q - Vector2(-4.4, -10.4)).length() > 0.75 else Color.WHITE  # the LIVE tag's red light
			for hd: Array in [[Vector2(31.5, 16.0), 5.0], [Vector2(35.0, 5.5), 2.9], [Vector2(26.5, 3.0), 1.8]]:
				var hx: float = (p.x - hd[0].x) / hd[1]
				var hy: float = -(p.y - hd[0].y) / hd[1] + 0.2
				if pow(hx * hx + hy * hy - 1.0, 3.0) - hx * hx * hy * hy * hy < 0.0:  # a heart, its lobes up
					c = Color("ff5a8a") if hx - hy < 0.7 else Color("e03a6e")
					if Vector2(hx + 0.5, hy - 0.45).length() < 0.28 and hd[1] > 2.0:
						c = Color("ffc2d4")
			if c.a > 0.0:
				fill[Vector2i(x, y)] = c
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := Vector2i(x, y)
			if fill.has(v):
				img.set_pixel(x, y, fill[v])
			elif [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return fill.has(v + d)):
				img.set_pixel(x, y, line)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## MBA Manager's picture, in the sprites' chunky pixels: a graduate's black mortarboard, its gold tassel swinging off
## the board's corner, perched on a rolled diploma tied in a red ribbon.
func mortarboard() -> ImageTexture:
	var n := 40
	var line := Color("3a2f28")
	var fill := {}
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			if x >= 4 and x <= 32 and y >= 23 and y <= 30:
				c = Color("f6f1e1") if y < 27 else Color("e2d6b8")  # the rolled diploma
				if y == 24:
					c = Color("fffdf6")
			var e := (p - Vector2(33.5, 27.0)) / Vector2(2.4, 4.4)
			if e.length() < 1.0:
				c = Color("efe6cf") if absf(e.length() - 0.5) > 0.2 else Color("c9b98f")  # its end, the roll's curl showing
			if x >= 15 and x <= 18 and y >= 22 and y <= 31:
				c = Color("d23a3a") if x < 17 else Color("a82a2a")  # the ribbon round it
			for t in [[15, -1], [18, 1]]:  # its tails, fanning out below
				var dx: float = p.x - t[0] - (p.y - 31.0) * 0.5 * t[1]
				if p.y > 31.0 and p.y < 36.0 and absf(dx) < 1.2:
					c = Color("d23a3a") if t[1] > 0 else Color("a82a2a")
			var h := (p - Vector2(20.5, 16.0)) / Vector2(8.5, 7.0)
			if h.length() < 1.0 and p.y > 12.0 or absf(h.x) < 1.0 and p.y > 12.0 and p.y < 16.0:
				c = Color("2b303c") if x < 23 else Color("1f232c")  # the cap's crown
				if h.length() > 0.85 and p.y > 19.0:
					c = Color("181b22")
			var b := (p - Vector2(20.0, 11.0)).abs() / Vector2(16.0, 6.0)
			var b2 := (p - Vector2(20.0, 12.5)).abs() / Vector2(16.0, 6.0)
			if b2.x + b2.y < 1.0:
				c = Color("181b22")  # the board's edge
			if b.x + b.y < 1.0:
				c = Color("3d4456") if p.y < 11.0 + (p.x - 20.0) * 0.375 else Color("2f3442")
				if b.x + b.y > 0.86 and p.y < 11.0 and p.x < 20.0:
					c = Color("5a6378")  # a glint along the far edge
			var k := p - Vector2(20.0, 11.0)
			if k.length() < 1.6:
				c = Color("f2c14e")  # the button
			if y == 11 and x > 20 and x < 33 or x == 33 and y >= 11 and y < 17:
				c = Color("f2c14e") if y == 11 else Color("d9a234")  # the cord, over the board and down its corner
			var f := p - Vector2(33.5, 17.0)
			if f.y >= 0.0 and f.y < 7.0 and absf(f.x) < 1.0 + f.y * 0.28:
				c = Color("f2c14e") if f.x < 0.3 else Color("d9a234")  # the tassel
				if f.y < 1.2:
					c = Color("b8862a")
			if c.a > 0.0:
				fill[Vector2i(x, y)] = c
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := Vector2i(x, y)
			if fill.has(v):
				img.set_pixel(x, y, fill[v])
			elif [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return fill.has(v + d)):
				img.set_pixel(x, y, line)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Bulk Buyer's picture, in the sprites' chunky pixels: two cases of green tea stacked up, the bottles standing in each
## case's cardboard tray under a shine of shrink wrap, their caps in rows on top, and a yellow % sticker slapped on.
func bulk_cases() -> ImageTexture:
	var n := 40
	var line := Color("3a2f28")
	var fill := {}
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			for top: int in [26, 13]:  # the bottom case, then the one stacked on it
				var r := y - top
				var k := x - 25  # how far round the case's right side, which climbs a pixel for every one across
				if x >= 3 and x <= 25 and r >= 0 and r <= 11:
					var b := (x - 4) % 4  # each bottle 3 px wide with film between
					c = Color("e3f0e6") if r == 0 else Color("8fb898")
					if x >= 4 and x <= 24 and b < 3 and r >= 1:
						c = Color("6cbf5a") if b < 2 else Color("4f9e45")
						if r == 1:
							c = Color("2f8a4a") if b < 2 else Color("25703c")  # the caps
						elif r == 4 or r == 5:
							c = Color("e07b1a") if r == 4 else Color("f6f1e1")  # the label, banded in the shop's orange
					if r >= 1 and r <= 7 and (x + r == 11 or x + r == 12):
						c = Color("f4fbf6")  # the shine on the wrap
					if r >= 8:
						c = Color("e0ad66") if r == 8 else (Color("d29a52") if r < 11 else Color("b98544"))  # the cardboard tray
				elif k > 0 and k <= 4 and r + k >= 0 and r + k <= 11:
					var rs := r + k
					c = Color("c9dccd") if rs == 0 else (Color("b8641a") if rs == 4 else Color("3f7a37"))  # the right side, in shade
					if rs >= 8:
						c = Color("a8743a") if rs < 11 else Color("8f6230")
				elif top == 13 and r < 0 and r >= -4 and x >= 3 - r and x <= 25 - r:
					var u := x + r - 3
					c = Color("d6e8da")
					if u % 4 >= 1 and u % 4 <= 2 and u < 22:
						c = Color("2f8a4a") if -r % 2 == 1 else Color("5cbf73")  # two rows of caps, each lit on top
			var s := p - Vector2(30.5, 10.5)
			if s.length() < 7.6:
				c = Color("f6cf3c") if s.length() < 6.4 else Color("d9a234")  # the sticker
				if s.length() < 6.4 and s.length() > 5.0 and s.x + s.y < -5.5:
					c = Color("fff1b8")
				if absf(s.x + s.y * 0.75) < 0.8 and absf(s.y) < 4.0 or x >= 27 and x <= 28 and y >= 7 and y <= 8 or x >= 32 and x <= 33 and y >= 12 and y <= 13:
					c = Color("dd3a2c")  # the %
			if c.a > 0.0:
				fill[Vector2i(x, y)] = c
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := Vector2i(x, y)
			if fill.has(v):
				img.set_pixel(x, y, fill[v])
			elif [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return fill.has(v + d)):
				img.set_pixel(x, y, line)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Swift Hands' picture, in the sprites' chunky pixels: a handheld scanner in the till's grey, its red window beaming a
## fan of laser down onto the barcode of a snack box swept past it, speed lines streaming off the box's tail.
func scan_gun() -> ImageTexture:
	var n := 40
	var line := Color("3a2f28")
	var fill := {}
	var beam := {}  # the laser's fan, drawn over the box without an outline of its own
	var eye := Vector2(14.0, 11.5)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			if x >= 2 and x <= 19 and y >= 25 and y <= 37:
				c = Color("f08a24") if y < 36 else Color("cf7419")  # the box, its foot in shade
				if y == 25:
					c = Color("f6b25e")
				if x >= 4 and x <= 17 and y >= 27 and y <= 34:
					c = Color("fffdf8")  # the label
					if y >= 28 and y <= 32 and x >= 5 and x <= 16 and x not in [6, 9, 11, 14]:
						c = Color("2b2420") if x not in [8, 13] else Color("6b625a")  # the barcode's bars
			var h := (p.y - 13.0) * 0.35  # the handle raked back toward the heel
			if p.y >= 12.0 and p.y <= 28.0 and p.x >= 27.0 + h and p.x <= 33.0 + h:
				c = Color("4a5560") if p.x < 31.0 + h else Color("38424c")
				if p.x >= 28.0 + h and p.x < 29.0 + h and p.y < 27.0:
					c = Color("66727d")  # the grip's lit edge
				if p.y >= 19.0 and p.y < 25.0 and p.x >= 29.0 + h and p.x < 31.0 + h and int(p.y) % 2 == 0:
					c = Color("2c343b")  # its ridges
			if x >= 23 and x <= 26 and y >= 13 and y <= 16 and x - 23 <= 16 - y + 1:
				c = Color("f6cf3c") if y < 15 else Color("d9a234")  # the trigger
			var hd := minf(minf(p.x - 14.0, 37.0 - p.x), minf(p.y - 5.0, 14.0 - p.y))
			if hd > 0.0 and not (hd < 1.6 and (p.x > 35.0 or p.x < 15.5) and (p.y < 6.5 or p.y > 12.5)):
				c = Color("5c6873") if p.y < 8.0 else (Color("4a5560") if p.y < 12.0 else Color("38424c"))  # the head
				if p.y < 6.5 and p.x > 16.0 and p.x < 34.0:
					c = Color("8794a0")
				if p.x < 16.0 and p.y > 7.0 and p.y < 13.0:
					c = Color("ff4a3a") if p.y < 10.0 else Color("c42a20")  # the window
				if x >= 22 and x <= 25 and y == 9:
					c = Color("5cd17a")  # the green read light
			if c.a > 0.0:
				fill[Vector2i(x, y)] = c
			var lv := (p - eye)
			var t := lv.y / (30.5 - eye.y)
			if t > 0.0 and t <= 1.0 and not fill.has(Vector2i(x, y)) or t > 0.0 and t <= 1.0 and y >= 27 and y <= 32 and x >= 4 and x <= 17:
				var u := eye.x + (p.x - eye.x) / t  # where along the scan line this point's ray lands
				if u >= 4.0 and u <= 18.0:
					beam[Vector2i(x, y)] = Color(1.0, 0.25, 0.18, 0.3 + 0.15 * t)
			if absf(p.y - 30.5) < 0.6 and x >= 3 and x <= 18:
				beam[Vector2i(x, y)] = Color("ff3b30")  # the scan line across the bars
			for s in [[21, 27, 10], [21, 30, 15], [21, 33, 9]]:
				if y == s[1] and x >= s[0] and x < s[0] + s[2]:
					beam[Vector2i(x, y)] = Color(0.55, 0.85, 0.92, 1.0 - float(x - s[0]) / s[2] * 0.8)  # the sweep's speed lines
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := Vector2i(x, y)
			if fill.has(v):
				img.set_pixel(x, y, fill[v])
			elif [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return fill.has(v + d)):
				img.set_pixel(x, y, line)
			if beam.has(v):
				img.set_pixel(x, y, img.get_pixel(x, y).blend(beam[v]) if beam[v].a < 1.0 else beam[v])
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Second Register's picture, in the sprites' chunky pixels: two tills side by side on the shop's counter, banded in its
## orange and green, the old one's display dim on its 1 and the new one's lit green on a 2, glinting.
func second_till() -> ImageTexture:
	var n := 40
	var line := Color("3a2f28")
	var one := [".#.", "##.", ".#.", ".#.", "###"]
	var two := ["###", "..#", "###", "#..", "###"]
	var fill := {}
	for y in n:
		for x in n:
			var c := Color(0, 0, 0, 0)
			if x >= 1 and x <= 38 and y >= 27 and y <= 37:
				c = Color("fffdf8") if y == 27 else (Color("f4efe4") if y == 28 else Color("efe3c8"))  # the counter, its top lit
				if y == 29:
					c = Color("c4bcb0")
				elif y >= 31 and y <= 32:
					c = Color("f08a24")
				elif y >= 33 and y <= 34:
					c = Color("2f9e5a")
				elif y >= 36:
					c = Color("d9ccb0")
			for t: Array in [[2, false], [21, true]]:
				var u: int = x - t[0]
				var lit: bool = t[1]
				var k := Color(0, 0, 0, 0)
				if u >= 2 and u <= 13 and y >= 2 and y <= 13:
					k = Color("8fe39a") if lit else Color("3d4a4a")  # the display, its number in double pixels
					if u >= 5 and u <= 10 and y >= 3 and y <= 12 and (two if lit else one)[(y - 3) / 2][(u - 5) / 2] == "#":
						k = Color("1f6b35") if lit else Color("6d8a7a")
					elif lit and u == 3 and y <= 4 or lit and u == 4 and y == 3:
						k = Color("c8f5ce")
				elif u >= 6 and u <= 9 and y >= 14 and y <= 16:
					k = Color("c4bcb0") if u < 8 else Color("a9a49a")  # its stalk
				elif u >= 1 and u <= 14 and y >= 17 and y <= 18:
					k = Color("fffdf8") if y == 17 and lit else Color("f4efe4")
				elif u >= 0 and u <= 15 and y >= 19 and y <= 26:
					k = Color("e8e2d4")
					if y >= 23:
						k = Color("c4bcb0") if y == 23 else (Color("d8d0c0") if y < 26 else line)  # the drawer
						if (u == 7 or u == 8) and y >= 24 and y <= 25:
							k = Color("6b625a")
					elif y >= 20 and y <= 21 and u >= 1 and u <= 14 and u % 3 != 0:
						k = [Color("a9a49a"), Color("a9a49a"), Color("e04b3c"), Color("3a7bd5"), Color("f0a020")][u / 3]
				if k.a > 0.0:
					c = k if lit else k.darkened(0.08)
			if c.a > 0.0:
				fill[Vector2i(x, y)] = c
	var glints := {}
	for g: Array in [[Vector2i(19, 8), 2], [Vector2i(38, 4), 1]]:
		for d in range(-g[1], g[1] + 1):
			glints[g[0] + Vector2i(d, 0)] = Color("fff6d6") if d == 0 else Color("ffe08a")
			glints[g[0] + Vector2i(0, d)] = Color("fff6d6") if d == 0 else Color("ffe08a")
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := Vector2i(x, y)
			if fill.has(v):
				img.set_pixel(x, y, fill[v])
			elif [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return fill.has(v + d)):
				img.set_pixel(x, y, line)
	for v: Vector2i in glints:
		if not fill.has(v):
			img.set_pixel(v.x, v.y, glints[v])
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## The run summary's Days survived picture, in the sprites' chunky pixels: a tear-off day calendar headed in your shop's
## orange and green on two binder rings, a bold 31 on its page over the stacked sheets' edges, its corner peeling up.
func day_calendar() -> ImageTexture:
	var n := 40
	var line := Color("3a2f28")
	var three := ["###", "..#", "###", "..#", "###"]
	var one := [".#.", "##.", ".#.", ".#.", "###"]
	var fill := {}
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			if x >= 6 and x <= 33 and y >= 9 and y <= 37:
				if y <= 14:
					c = Color("f08a24") if y <= 12 else Color("2f9e5a")  # the header in the stripes
					if y == 9:
						c = Color("f7a656")
				elif y <= 34:
					c = Color("fffdf8") if x < 30 else Color("f1ebdf")  # the page, its right edge turned from the light
					if y == 15:
						c = Color("d9ccb0")  # the perforation under the header
					var u := x - 12
					if y >= 18 and y <= 27 and (u >= 0 and u < 6 or u >= 9 and u <= 14):
						var d: Array = three if u < 6 else one
						if d[(y - 18) / 2][(u if u < 6 else u - 9) / 2] == "#":
							c = Color("e04b3c")  # the day, red as a Sunday's
					if y == 31 and x >= 10 and x <= 25 and x % 3 != 0:
						c = Color("c4bcb0")  # the weekday and almanac lines in small print
				else:
					c = Color("efe3c8") if y == 36 else Color("d9ccb0")  # the stacked sheets' edges
			for rx in [13.0, 27.0]:
				var e := ((p - Vector2(rx, 10.5)) / Vector2(2.8, 4.6)).length()
				if y <= 11 and e > 0.5 and e < 1.0:
					c = Color("c9d1d6") if p.x < rx else Color("8a929b")  # a binder ring through the header
			if x >= 26 and y >= 28 and y <= 34 and x <= 33:
				var k := x + y
				if k > 62:
					c = Color("e2d6bd") if k > 64 else Color("cfc1a4")  # the next page, in the shade of today's peeling corner
				elif x == 26 or y == 28 or k >= 61:
					c = line
				else:
					c = Color("ebe2cf") if k < 59 else Color("f7f1e6")  # the corner peeling up off the pad, its back lit at the fold
			if c.a > 0.0:
				fill[Vector2i(x, y)] = c
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := Vector2i(x, y)
			if fill.has(v):
				img.set_pixel(x, y, fill[v])
			elif [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return fill.has(v + d)):
				img.set_pixel(x, y, line)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Head Office's picture, in the sprites' chunky pixels: the chain's glass tower, its crown carrying your shop's orange
## ring and a mast, the sky sliding across its curtain wall, its lobby banded in your stripes over lit glass doors.
func head_office() -> ImageTexture:
	var n := 40
	var line := Color("3a2f28")
	var fill := {}
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			var side := x >= 28
			if x >= 5 and x <= 34 and y >= 13 and y <= 37:
				if y <= 31:
					c = Color("7fb0d0") if not side else Color("587f99")
					if fposmod(p.x * 0.7 - p.y, 15.0) < 4.0:
						c = c.lightened(0.45)  # the sky sliding down the glass
					if y == 13:
						c = Color("c9c3b5")  # the setback's ledge
					elif (x - 5) % 3 == 0 or (y - 14) % 3 == 2:
						c = Color("e4e8ec") if not side else Color("a9b0b6")  # mullions and spandrels
				elif y <= 33:
					c = Color("f08a24") if y == 32 else Color("2f9e5a")
					if side:
						c = c.darkened(0.2)
				else:
					c = Color("fffdf6") if not side else Color("cfc9bc")
					if x >= 12 and x <= 24:
						c = Color("ffd98a") if (x - 12) % 3 != 0 else Color("8a949c")  # the lit lobby through its doors
			if x >= 9 and x <= 30 and y >= 3 and y <= 12:
				c = Color("f3eee2") if not side else Color("d6d0c2")  # the crown's cladding
				if y == 12:
					c = c.darkened(0.2)
				var r := p.distance_to(Vector2(18.5, 7.5))
				if r < 4.4:
					c = Color("f08a24") if r > 2.6 else (Color("2f9e5a") if r < 1.6 else Color("fffdf6"))  # your ring
			if x == 26 and y <= 2:
				c = Color("dd3a2c") if y == 0 else Color("b9bec4")  # the mast and its beacon
			if c.a > 0.0:
				fill[Vector2i(x, y)] = c
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := Vector2i(x, y)
			if fill.has(v):
				img.set_pixel(x, y, fill[v])
			elif [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return fill.has(v + d)):
				img.set_pixel(x, y, line)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Central Warehouse's picture, in the sprites' chunky pixels: a ribbed shed banded in your shop's stripes, its roller
## shutter run up over cartons stacked on a pallet, and a green arrow dropping beside it for the cheaper restock.
func warehouse() -> ImageTexture:
	var n := 40
	var line := Color("3a2f28")
	var fill := {}
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			var gable := 6.0 + absf(p.x - 16.5) * 0.6
			if x >= 2 and x <= 30 and y <= 35 and p.y > gable:
				c = Color("e9ece6") if x < 25 else Color("d3d8d2")  # the walls, the far bay in shade
				if x % 3 == 0:
					c = c.darkened(0.08)  # the cladding's ribs
				if y == 18 or y == 19:
					c = Color("f08a24") if y == 18 else Color("2f9e5a")
				var v := (p - Vector2(16.5, 12.5)) / Vector2(2.6, 2.0)
				if v.length() < 1.0:
					c = Color("8a949c") if y % 2 == 0 else Color("5f686f")  # the louvred vent
			var g := p.y - gable
			if g > -2.6 and g <= 0.0 and p.x > 1.0 and p.x < 32.0:
				c = Color("5f7686") if p.x < 16.5 else Color("4a5e6c")  # the roof's two slopes
				if g < -1.8 and p.x < 16.0:
					c = Color("8aa0ae")
			if x >= 8 and x <= 24 and y >= 22 and y <= 35:
				c = Color("4a4038") if x < 22 else Color("3a322c")  # the open loading bay
				if y <= 24:
					c = Color("b4bcc2") if y % 2 == 0 else Color("8f989f")  # the shutter rolled up
				elif y == 25:
					c = Color("6d767c")
				elif y == 35:
					c = Color("9a6b3c") if x % 3 != 0 else Color("6e4a28")  # the pallet's slats
			for b in [[10, 30, 5], [16, 30, 5], [13, 26, 4]]:
				var q := Vector2i(x - b[0], y - b[1])
				if q.x >= 0 and q.x <= 5 and q.y >= 0 and q.y < b[2]:
					c = Color("e0ad66") if q.y == 0 else (Color("b98544") if q.x == 5 else Color("d29a52"))  # the cartons
					if q.x == 2 and q.y > 0:
						c = Color("f0d6a0")  # their tape
			var a := p - Vector2(35.5, 1.0)
			if absf(a.x) < 1.0 and a.y > 0.0 and a.y < 6.0 or a.y >= 6.0 and absf(a.x) < (11.0 - a.y) * 0.75:
				c = Color("3fbf6e") if a.x < 0.0 else Color("2f9e5a")  # the cost coming down
			if c.a > 0.0:
				fill[Vector2i(x, y)] = c
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := Vector2i(x, y)
			if fill.has(v):
				img.set_pixel(x, y, fill[v])
			elif [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return fill.has(v + d)):
				img.set_pixel(x, y, line)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Killer Instinct's picture, in the sprites' chunky pixels: a boxing glove in your shop's orange, its cream cuff banded
## in green, landing a punch in a yellow burst that knocks chips of the rival's red flying.
func knockout_glove() -> ImageTexture:
	var n := 40
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var line := Color("3a2f28")
	var hit := Vector2(31.0, 19.5)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var c := Color(0, 0, 0, 0)
			var q := p - hit
			var spike := absf(fposmod(atan2(q.y, q.x) / TAU * 6.0 + 0.5, 1.0) - 0.5) * 2.0  # 1 on a point, 0 between
			var rim := 4.5 + 4.5 * spike
			if q.length() < rim:
				c = line if q.length() > rim - 1.2 else (Color("fffdf8") if q.length() < rim * 0.5 else Color("f6cf3c"))
			for s in [[Vector2(34, 6), Vector2(2, 2)], [Vector2(38, 10), Vector2(1, 1)], [Vector2(35, 31), Vector2(2, 2)], [Vector2(31, 34), Vector2(1, 1)]]:
				if Rect2(s[0], s[1]).has_point(p):
					c = Color("dd3a2c")  # chips of the rival's red
			var f := (p - Vector2(17.5, 19.5)).abs() - Vector2(4.0, 3.0)
			var d := 7.0 - (Vector2(maxf(f.x, 0.0), maxf(f.y, 0.0)).length() + minf(maxf(f.x, f.y), 0.0))  # >0 on the fist
			var cuff := minf(minf(p.x - 1.0, 11.0 - p.x), 7.5 - absf(p.y - 19.5))
			if cuff > 0 and d < 1.0:
				c = line if cuff < 1 else (Color("fffdf8") if p.y < 21.0 else Color("e4ddce"))
				if cuff >= 1 and x >= 4 and x <= 5:
					c = Color("2f9e5a") if p.y < 21.0 else Color("25804a")
			if d > 0:
				var lit := p.y < 22.5 - (p.x - 17.0) * 0.4
				c = line if d < 1 else (Color("f08a24") if lit else Color("cf7419"))
				if d >= 1:
					var t := (p - Vector2(19.0, 26.5)) / Vector2(7.5, 5.0)  # the thumb folded across the fist's foot
					if absf(t.length() - 1.0) < 0.1 and t.y < 0.0:
						c = line
					elif x >= 24 and x <= 26 and (y == 14 or y == 19):
						c = Color("8f4a14")  # the creases between the fingers
					var g := (p - Vector2(16.0, 18.0)) / Vector2(7.0, 5.5)
					if absf(g.length() - 1.0) < 0.12 and g.y < -0.35 and g.x < 0.5:
						c = Color("ffd6a6")  # a glint over the knuckles
			img.set_pixel(x, y, c)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Shinkansen Service's picture, in the sprites' chunky pixels: a bullet train racing right along its rail, its long
## white nose and blue stripe, the cars behind it streaking away into speed lines.
func bullet_train() -> ImageTexture:
	var n := 40
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var line := Color("3a2f28")
	var tip := 38.5
	for y in n:
		for x in n:
			var row := y - 4  # drawn 4 px high, set down onto the card's shadow
			var p := Vector2(x + 0.5, row + 0.5)
			var c := Color(0, 0, 0, 0)
			var nose := clampf((p.x - 19.0) / (tip - 19.0), 0.0, 1.0)
			var top := 13.0 + 12.0 * pow(nose, 1.7)
			var bottom := 28.0 - 2.5 * pow(clampf((p.x - 34.0) / (tip - 34.0), 0.0, 1.0), 2.0)
			var cut := 2.0 + 7.0 * fposmod(sin(floorf(p.y) * 12.9898) * 43758.5453, 1.0) if fmod(floorf(p.y), 3.0) < 2.0 else 11.0
			if p.y > 3.0 and p.y < 10.0 and row % 3 == 1 and p.x < 2.0 + 10.0 * fposmod(sin(row * 7.7) * 913.1, 1.0):
				c = Color("9cc3e4")  # speed lines over the roof
			if row >= 29 and row <= 30:
				c = Color("b9bec4") if row == 29 else Color("6b7178")  # the rail
			if row == 31 and x % 4 == 1:
				c = Color("8a6a4a")  # its sleepers
			if row >= 28 and row <= 29 and (absf(p.x - 14.0) < 3.0 or absf(p.x - 30.0) < 3.0):
				c = line if row == 29 and x % 2 == 0 else Color("4d5258")  # the bogies, wheels blurred
			if p.y > top + 1.0 and p.y < bottom - 1.0 and row % 2 == 0 and p.x < cut - 1.0 and p.x > cut - 7.0:
				c = Color("9cc3e4")  # the air it tears through
			if p.x < tip and p.y > top and p.y < bottom and p.x > cut:
				var d := minf(minf(p.y - top, bottom - p.y), tip - p.x)
				var lit := p.y < 22.0
				c = line if d < 1.0 or (p.x < 12.0 and (p.y - top < 1.0 or bottom - p.y < 1.0)) else (Color("fffdf8") if lit else Color("e4ddce"))
				if d >= 1.0:
					if row >= 16 and row <= 17 and x >= 3 and x <= 20 and x % 4 != 0:
						c = Color("4a5f9e") if row == 16 and x % 4 == 1 else Color("2b3a67")  # the cabin windows
					if p.y - top > 1.4 and p.y - top < 3.6 and p.x > 23.0 and p.x < 30.0:
						c = Color("6b84c4") if p.x > 28.0 and p.y - top < 2.6 else Color("2b3a67")  # the cab's windscreen
					if row >= 22 and row <= 23:
						c = Color("3b5ca8") if row == 22 else Color("2f4a8a")  # the stripe, running out along the nose
					if absf(p.x - 36.0) < 1.0 and row == 25:
						c = Color("f6cf3c")  # the headlight
				if p.x <= 12.0 and p.x > cut and p.x < cut + 1.0:
					c = Color("e4ddce")  # the cars behind, smeared by speed
			if row == 11 and absf(p.x - 14.0) < 3.0 or (row == 12 and (x == 12 or x == 15)) or (row == 10 and (x == 11 or x == 17)):
				c = Color("6b7178")  # the pantograph on the roof
			img.set_pixel(x, y, c)
	img.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A soft oval of `c`, densest at its centre: a shadow to stand art on.
func soft_oval(c: Color) -> ImageTexture:
	var img := Image.create(64, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 64:
			var d := Vector2((x + 0.5 - 32) / 32.0, (y + 0.5 - 8) / 8.0).length()
			img.set_pixel(x, y, Color(c, c.a * pow(clampf(1.0 - d, 0.0, 1.0), 1.4)))
	return ImageTexture.create_from_image(img)


func pick(id) -> void:
	sim.act({"type": "pickChoice", "id": id})
	drain()
	if sim.phase == "choice":
		show_choice()
		return
	close_modal()
	if view.mode == "city":
		view.set_mode("store")
	view.show_branch(sim.active)
	shelf_sig = ""
	ui_t = 0.0


func reroll() -> void:
	sim.act({"type": "reroll"})
	drain()
	show_choice()


func later() -> void:
	sim.act({"type": "closeChoice"})
	close_modal()
	ui_t = 0.0


func see_listings() -> void:
	close_modal()
	view.pick = "listing"
	view.set_mode("city")
	view.pick = "listing"
	ui_t = 0.0


func show_staff() -> void:
	if sim.phase != "playing":
		return
	var b: Dictionary = sim.branches[sim.active]
	var st: Dictionary = b.store
	var narrow := news_line.visible  # a portrait screen stacks the lists in one column, so the card isn't shrunk to unreadable
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.add_child(para("Cash %s. Hiring costs a day's wage now; wages are paid every midnight." % yen(sim.player.cash), MUTED, 400) if narrow
			else label("Cash %s. Hiring costs a day's wage now; wages are paid every midnight." % yen(sim.player.cash), MUTED))
	var cols: BoxContainer = VBoxContainer.new() if narrow else HBoxContainer.new()
	cols.add_theme_constant_override("separation", 10 if narrow else 22)
	v.add_child(cols)
	var crew := VBoxContainer.new()
	crew.custom_minimum_size.x = 250
	crew.add_theme_constant_override("separation", 4)
	crew.add_child(label("Crew", INK, 15))
	var rows := staff_grid()
	for m in st.crew:
		rows.add_child(role_tag(m.role))
		member_cells(rows, m, 100, narrow)
		rows.add_child(small_button("Fire", staff_act.bind("fire", m.id)))
	crew.add_child(staff_well(rows if st.crew.size() > 0 else label("No crew yet: you ring up alone.", MUTED, 12)))
	var key := VBoxContainer.new()
	key.add_theme_constant_override("separation", 4)
	key.add_child(label("Who does what", INK, 15))
	var roles := GridContainer.new()
	roles.columns = 3
	roles.add_theme_constant_override("h_separation", 10)
	roles.add_theme_constant_override("v_separation", 4)
	for r in [["cashier", "Runs a till of their own."], ["stocker", "Refills low shelves, but keeps tonight's bills in the till."],
			["cleaner", "Mops spills and bags trash."], ["guard", "Sees off flyers, mascots, thieves, suits and blackouts."], ["promoter", "Pulls walkers in off the street."]]:
		roles.add_child(role_plate(r[0]))
		roles.add_child(role_tag(r[0]))
		var l := para(r[1], MUTED, 260 if narrow else 196)
		l.add_theme_font_size_override("font_size", 11)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER  # rows share out the well's spare height
		roles.add_child(l)
	var key_well := staff_well(roles)
	key_well.size_flags_vertical = Control.SIZE_EXPAND_FILL  # down to the foot of the longer column beside it
	key.add_child(key_well)
	key.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(crew)
	var apps := staff_grid()
	for role in Sim.ROLES:
		var have: int = st.crew.filter(func(m): return m.role == role).size()
		var cap := sim.role_cap(st, role)
		var first := true
		for a in st.applicants.filter(func(x): return x.role == role):
			if first and apps.get_child_count() > 0:
				for k in apps.columns:  # a rule between roles, run on over the grid's gutters so it reads as one line
					var rule := Control.new()
					rule.custom_minimum_size.y = 7
					rule.draw.connect(func(): rule.draw_line(Vector2(0.0 if k == 0 else -5.0, 3.5), Vector2(rule.size.x + (0.0 if k == apps.columns - 1 else 5.0), 3.5), LINE.darkened(0.08), 1.0))
					apps.add_child(rule)
			var lead := HBoxContainer.new()
			lead.add_theme_constant_override("separation", 6)
			if first:
				lead.add_child(role_tag(role))
				lead.add_child(label("%d/%d" % [have, cap], GREEN if have < cap else MUTED, 11))
			first = false
			apps.add_child(lead)
			member_cells(apps, a, 150 if narrow else 200, narrow)
			var fee := Sim.rnd(a.wage * sim.mods().wage)
			if have >= cap:
				for c in apps.get_children().slice(-2):
					c.modulate.a = 0.5
				var full := small_button("Full", func(): pass)
				full.disabled = true
				apps.add_child(full)
				continue
			var hb := small_button("Hire %s" % yen(fee), staff_act.bind("hire", a.id))
			hb.disabled = sim.player.cash < fee
			apps.add_child(hb)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 4)
	right.add_child(label("Applicants today", INK, 15))
	right.add_child(staff_well(apps))
	cols.add_child(right)
	if narrow:
		cols.add_child(key)
	else:
		(crew if st.crew.size() <= st.applicants.size() else right).add_child(key)  # under the shorter list
	v.add_child(keyed(button("Close  [Esc]", close_staff)))
	open_modal("Staff  ·  %s" % b.name, v, {KEY_ESCAPE: close_staff, KEY_S: close_staff}, "staff")


func staff_grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 3)
	return g


## A sunken well for one of the staff panel's lists.
func staff_well(c: Control) -> PanelContainer:
	var p := sunken(c)
	var s: StyleBoxFlat = p.get_theme_stylebox("panel")
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return p


## A role's short name on a pill in its color.
func role_tag(role: String) -> PanelContainer:
	var l := label(ROLE_ICON[role], Color.WHITE, 10)
	l.add_theme_font_override("font", bold)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = 38
	var p := chip([l], ROLE_COLOR[role])
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


## The staffer's head and shoulders, cut from their standing frame on the street, in a round badge of their role's color.
func role_plate(role: String) -> PanelContainer:
	var n := 56
	var img: Image = tex.walk.get_image().get_region(Rect2i(10, StoreView.WALK_ROW[role] * StoreView.PERSON.y + 2, n, n))
	img.convert(Image.FORMAT_RGBA8)
	var bg: Color = ROLE_COLOR[role].lerp(PAPER, 0.78)
	for y in n:
		for x in n:
			var d := Vector2(x - n / 2.0 + 0.5, y - n / 2.0 + 0.5).length() / (n / 2.0)
			var c := img.get_pixel(x, y)
			var under: Color = bg.darkened(0.06 * smoothstep(0.2, 1.0, (y + 0.5) / n))  # a touch of shade down to its rim
			c = under.lerp(Color(c.r, c.g, c.b), c.a)
			c.a = clampf((1.0 - d) * n / 2.0, 0.0, 1.0)  # cut round, edge smoothed over a pixel
			img.set_pixel(x, y, c)
	img.generate_mipmaps()  # shown smaller than its 56 px in most windows: without them the head fades to its disc
	var r := TextureRect.new()
	r.texture = ImageTexture.create_from_image(img)
	r.custom_minimum_size = Vector2(30, 30)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var plate := PanelContainer.new()
	var ps := box(ROLE_COLOR[role].lerp(PAPER, 0.35), 17, 2)
	ps.border_width_bottom = 2
	ps.border_color = ROLE_COLOR[role].darkened(0.1)
	plate.add_theme_stylebox_override("panel", ps)
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plate.add_child(r)
	return plate


func small_button(text: String, cb: Callable) -> Button:
	var b := button(text, cb)
	b.add_theme_font_size_override("font_size", 11)
	b.custom_minimum_size = Vector2(76, 24)
	for k in ["normal", "hover", "pressed", "disabled"]:
		var s: StyleBoxFlat = theme.get_stylebox(k, "Button").duplicate()
		s.content_margin_top = 2
		s.content_margin_bottom = 2
		if k == "disabled":  # the theme's off pill vanishes on a staff well
			s.bg_color = LINE.lerp(GROUND, 0.3)
		b.add_theme_stylebox_override(k, s)
	b.add_theme_color_override("font_disabled_color", MUTED)
	return b


## A staffer's name and trait (teal for a special, else green if quicker than steady, red if slower), then the wage.
## Stacked (`fill`, a portrait screen), a special's note drops to a line under the name, so the column fits the card.
func member_cells(g: GridContainer, m: Dictionary, w: int, fill := false) -> void:
	var t: Dictionary = Sim.TRAITS[m.trait_id]
	var tone: Color = BLUE if t.has("desc") else (GREEN if t.speed > 1.0 else (RED if t.speed < 1.0 else MUTED))
	var full: String = t.name + ((" · " + t.desc) if t.has("desc") else "")
	var below := fill and t.has("desc")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.custom_minimum_size.x = w
	if fill:  # stretches its column so stacked wells line their wages and buttons up at the right
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var n := label(m.name, INK, 12)
	n.add_theme_font_override("font", bold)
	h.add_child(n)
	var tl := label(t.name if below else full, tone, 11)
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.tooltip_text = full
	tl.mouse_filter = Control.MOUSE_FILTER_PASS
	h.add_child(tl)
	if below:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -3)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		v.add_child(h)
		v.add_child(label(t.desc, tone, 10))
		g.add_child(v)
	else:
		g.add_child(h)
	var wl := label("%s/day" % yen(Sim.rnd(m.wage * sim.mods().wage)), MUTED, 11)
	wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.add_child(wl)


func staff_act(type: String, id: int) -> void:
	sim.act({"type": type, "id": id})
	drain()
	show_staff()


func close_staff() -> void:
	close_modal()
	ui_t = 0.0


## The day's receipt: a table per store on a sunken card, then the till roll from midnight cash to what's left.
func show_report(r: Dictionary) -> void:
	report = r
	var narrow := news_line.visible  # a portrait screen gives each store two lines and stacks the totals, so the card shows near full size
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.add_child(sunken(report_rows(r.rows) if narrow else report_table(r.rows)))
	var roll := VBoxContainer.new()
	roll.add_theme_constant_override("separation", 3)
	roll.add_child(roll_line("Cash at midnight", yen(r.cash_before), INK))
	if r.interest > 0:
		roll.add_child(roll_line("Interest", "+" + yen(r.interest), GREEN))
	roll.add_child(roll_line("Rent and wages paid", yen(-r.bills), RED))
	if r.foreclosed != null:
		roll.add_child(roll_line("Bank paid for %s" % r.foreclosed.name, "+" + yen(r.foreclosed.value), GREEN))
	var rule := ColorRect.new()
	rule.color = LINE.darkened(0.08)
	rule.custom_minimum_size.y = 2
	roll.add_child(rule)
	var left := roll_line("Cash now", yen(r.cash_after), INK if r.cash_after >= 0 else RED, 22)
	var delta: int = r.cash_after - r.cash_before
	var dl := label(("+" if delta > 0 else "") + yen(delta), Color.WHITE, 12)
	dl.add_theme_font_override("font", bold)
	var dc := chip([dl], GREEN if delta >= 0 else RED)
	dc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left.add_child(dc)
	left.move_child(dc, 1)
	roll.add_child(left)
	var foot: BoxContainer = VBoxContainer.new() if narrow else HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10 if narrow else 16)
	var till := sunken(roll)
	till.custom_minimum_size.x = 0 if narrow else 340
	foot.add_child(till)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 8)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if r.foreclosed != null:
		side.add_child(para("You ran short: the bank took %s." % r.foreclosed.name, RED, 380 if narrow else 200))
	var due := sim.bills_due()
	var ok: bool = due <= sim.player.cash
	var bt := stat_tile(picture("perks", 11, 80, Vector2(40, 40)), "Tomorrow's bills", "about %s" % yen(due), "You can pay them." if ok else "Earn %s more by midnight." % yen(due - sim.player.cash), GREEN if ok else RED, GREEN if ok else RED)
	bt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(bt)
	foot.add_child(side)
	v.add_child(foot)
	var go := func():
		close_modal()
		view.show_branch(sim.active)
		ui_t = 0.0
	v.add_child(primary(button("Next day  [Space]", go)))
	open_modal("Day %d closed" % r.day, v, {KEY_SPACE: go, KEY_ENTER: go}, "report", ORANGE)


## A row's figures, each as text and color: sales, served, lost, stock, rent and wages, net.
func report_figures(row: Dictionary) -> Array:
	var s: Dictionary = row.stats
	var stock: int = s.restock + s.fines
	var bills: int = row.rent + row.wages
	return [
		[yen(s.revenue), INK if s.revenue > 0 else MUTED],
		[str(s.customers), INK if s.customers > 0 else MUTED],
		[str(s.lost), RED if s.lost > 0 else MUTED],
		[yen(-stock) if stock > 0 else "–", INK if stock > 0 else MUTED],
		[yen(-bills) if bills > 0 else "–", INK if bills > 0 else MUTED],
		[("+" if row.net > 0 else "") + yen(row.net), GREEN if row.net > 0 else (RED if row.net < 0 else MUTED)],
	]


func report_table(rows: Array) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 8
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 6)
	for k in 8:
		var hl := report_cell(["Store", "Sales", "Served", "Lost", "Stock", "Rent+wages", "Net", "Rival"][k].to_upper(), MUTED, 10, k in [0, 7])
		hl.add_theme_font_override("font", bold)
		g.add_child(hl)
	for i in rows.size():
		g.add_child(store_cell(i, rows[i]))
		var f := report_figures(rows[i])
		for k in f.size():
			var c := report_cell(f[k][0], f[k][1])
			if k == 5:
				c.add_theme_font_override("font", bold)
			g.add_child(c)
		g.add_child(rival_cell(rows[i]))
	return g


## The portrait table: one line of headings, then each store's pill and rival over its figures, set in the headings' columns.
func report_rows(rows: Array) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	var line := func(cells: Array) -> HBoxContainer:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		h.alignment = BoxContainer.ALIGNMENT_END
		for k in cells.size():
			cells[k].custom_minimum_size.x = [64, 46, 40, 62, 58, 70][k]  # room for six-figure yen, so the columns hold their line
			h.add_child(cells[k])
		return h
	var heads := []
	for t in ["Sales", "Served", "Lost", "Stock", "Bills", "Net"]:
		var hl := report_cell(t.to_upper(), MUTED, 10)
		hl.add_theme_font_override("font", bold)
		heads.append(hl)
	v.add_child(line.call(heads))
	for i in rows.size():
		if i > 0:
			var rule := ColorRect.new()
			rule.color = LINE
			rule.custom_minimum_size.y = 2
			v.add_child(rule)
		var top := HBoxContainer.new()
		top.add_child(store_cell(i, rows[i]))
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(gap)
		top.add_child(rival_cell(rows[i]))
		v.add_child(top)
		var cells := []
		for f in report_figures(rows[i]):
			cells.append(report_cell(f[0], f[1]))
		cells[5].add_theme_font_override("font", bold)
		v.add_child(line.call(cells))
	return v


func report_cell(text: String, color: Color, px := 12, left := false) -> Label:
	var l := label(text, color, px)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


## The store as its tab reads in the dock, its number and name on a pill in its district's colour.
func store_cell(i: int, row: Dictionary) -> Control:
	var num := label(str(i + 1), Color(1, 1, 1, 0.8), 11)
	num.add_theme_font_override("font", bold)
	var n := label(row.name, Color.WHITE, 13)
	n.add_theme_font_override("font", bold)
	var b = sim.branches.filter(func(o): return o.id == row.branch)
	var p := chip([num, n], DISTRICT_COLOR[b[0].district] if not b.is_empty() else MUTED)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


## How much of its takings the rival kept: its mascot's roundel by a short bar in its color, or a green tag once it has closed.
func rival_cell(row: Dictionary) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var face := TextureRect.new()
	face.texture = view.rival_face(row.rival)
	face.custom_minimum_size = Vector2(28, 28)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(face)
	if row.defeated:
		face.modulate = Color(1, 1, 1, 0.55)
		var c := label("CLOSED", Color.WHITE, 10)
		c.add_theme_font_override("font", bold)
		var p := chip([c], GREEN)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(p)
		return h
	var b := rival_gauge(Color(Sim.RIVALS[row.rival].color), 10)
	b.custom_minimum_size.x = 64
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.value = row.rival_hp / row.rival_max
	h.add_child(b)
	h.add_child(report_cell("%d%%" % roundi(100.0 * row.rival_hp / row.rival_max), MUTED, 11))
	return h


## A line of the till roll: what on the left, the amount on the right.
func roll_line(what: String, amount: String, color: Color, px := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var w := label(what, INK if px > 12 else MUTED, px)
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(w)
	var a := label(amount, color, px)
	a.add_theme_font_override("font", bold)
	h.add_child(a)
	return h


## A panel set into the card, a shade darker, for tables and totals.
func sunken(c: Control) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(GROUND, 16, 12)
	s.content_margin_left = 16
	s.content_margin_right = 16
	p.add_theme_stylebox_override("panel", s)
	p.add_child(c)
	return p


func show_over() -> void:
	audio.stop_music()
	audio.play("bankrupt")
	var rs: Dictionary = sim.run_stats
	var score: int = rs.days * 5000 + rs.revenue
	over_prev = best.get_value("best", "score", 0)
	if score > over_prev:
		best.set_value("best", "score", score)
		best.save("user://best.cfg")
	over_card()


func over_card() -> void:
	var rs: Dictionary = sim.run_stats
	var score: int = rs.days * 5000 + rs.revenue
	var prev := over_prev
	var narrow := news_line.visible  # a portrait screen gets two columns of tiles and the seed over the buttons, so the card shows full size
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.add_child(para("Midnight bills of %s bounced. The landlord changed the locks." % yen(sim.summary.bills), RED, 400 if narrow else 470))
	var g := GridContainer.new()
	g.columns = 2 if narrow else 3
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	for t in [
		[drawn("day_calendar", Vector2(40, 40)), "Days survived", str(rs.days), ""],
		[picture("perks", 11, 80, Vector2(40, 40)), "Revenue", yen(rs.revenue), ""],
		[picture("perks", 10, 80, Vector2(40, 40)), "Customers", Sim.money(rs.customers), ""],
		[rival_badge(), "Rivals closed", str(rs.rivals_defeated), ""],
		[drawn("shield", Vector2(40, 40)), "Threats repelled", str(rs.threats_repelled), ""],
		[intro_shop(), "Stores opened", str(rs.stores_opened), "peak %d at once%s" % [rs.peak_stores, "" if rs.foreclosed == 0 else ", %d foreclosed" % rs.foreclosed]],
	]:
		var tile := stat_tile(t[0], t[1], t[2], t[3])
		tile.get_child(0).size_flags_vertical = Control.SIZE_SHRINK_BEGIN  # level with the note tile in its row
		g.add_child(tile)
	v.add_child(g)
	# the score as the run's headline: what it is made of on the left, the number large on the right beside the best
	var total := HBoxContainer.new()
	total.add_theme_constant_override("separation", 14)
	var how := VBoxContainer.new()
	how.add_theme_constant_override("separation", 0)
	how.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	how.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sw := label("SCORE", MUTED, 10)
	sw.add_theme_font_override("font", bold)
	how.add_child(sw)
	how.add_child(label("%d day%s × %s\n+ %s revenue" % [rs.days, "" if rs.days == 1 else "s", Sim.money(5000), yen(rs.revenue)], MUTED, 11))
	total.add_child(how)
	var bl := label("New best!" if score > prev else "Best  %s" % Sim.money(prev), Color.WHITE if score > prev else INK, 12)
	bl.add_theme_font_override("font", bold)
	var bc := chip([bl], GREEN if score > prev else LINE)
	bc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if narrow:  # under the breakdown, so a long score keeps its size
		bc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		how.add_child(bc)
	else:
		total.add_child(bc)
	var sv := label(Sim.money(score), RED, 36)
	sv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	total.add_child(sv)
	var sp := sunken(total)
	var sst: StyleBoxFlat = sp.get_theme_stylebox("panel")
	sst.content_margin_top = 6
	sst.content_margin_bottom = 6
	v.add_child(sp)
	# a footer bar like the other modals' full-width action: the run's level and seed, then retry, then the way on
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var meta := label("Level %d  ·  Seed %s" % [sim.player.level, sim.seed_text], MUTED, 11)
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if narrow:
		meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(meta)
	else:
		h.add_child(meta)
	var again := func(): new_run(sim.seed_text)
	var fresh := func(): new_run("")
	var retry := button("Retry seed  [R]", again)
	retry.custom_minimum_size.x = 150
	keyed(retry).custom_minimum_size.y = 44  # level with New run beside it
	h.add_child(retry)
	var on := primary(button("New run  [Space]", fresh))
	on.custom_minimum_size.x = 300
	if narrow:
		on.custom_minimum_size.x = 0
		on.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(on)
	v.add_child(h)
	open_modal("Bankrupt", v, {KEY_SPACE: fresh, KEY_ENTER: fresh, KEY_R: again}, "over", RED)


## The mascot of the chain you were last up against, in its roundel, so it never reads as one of your own shops.
func rival_badge() -> TextureRect:
	var r := TextureRect.new()
	r.texture = view.rival_face(sim.branches[sim.active].rival.id if sim.active < sim.branches.size() else "tanuki")
	r.custom_minimum_size = Vector2(40, 40)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return r


## One number on its own sunken tile: its picture on a plate tinted like the card, its caption above it, both from the top.
func stat_tile(pic: Control, what: String, value: String, note: String, tint := RED, note_color := MUTED) -> PanelContainer:
	var plate := PanelContainer.new()
	var ps := box(tint.lerp(PAPER, 0.86), 12, 4)
	ps.border_width_bottom = 2
	ps.border_color = tint.lerp(PAPER, 0.7)
	plate.add_theme_stylebox_override("panel", ps)
	plate.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	plate.add_child(pic)
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 0)
	c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var w := label(what.to_upper(), MUTED, 10)
	w.add_theme_font_override("font", bold)
	c.add_child(w)
	c.add_child(label(value, INK, 22))
	if note != "":
		c.add_child(label(note, note_color, 11))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.custom_minimum_size.x = 176
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(plate)
	h.add_child(c)
	var p := sunken(h)
	var st: StyleBoxFlat = p.get_theme_stylebox("panel")
	st.content_margin_left = 8
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	return p


func show_new_run() -> void:
	if modal_kind in ["report", "over"]:
		return
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.add_child(para("Same seed, same street, same rivals and cards. Leave it blank for a random run.", INK, 440))
	var edit := LineEdit.new()
	edit.placeholder_text = "random"
	edit.max_length = 24
	edit.add_theme_font_override("font", bold)
	edit.add_theme_font_size_override("font_size", 22)  # the same size as this run's seed beside it
	edit.add_theme_color_override("font_placeholder_color", LINE.darkened(0.12))
	var start := func(): new_run(edit.text)
	edit.text_submitted.connect(func(_t): start.call())
	var go := primary(button("Start  [Enter]", start))
	var seed_now := label(sim.seed_text, INK, 22)
	seed_now.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 8)
	tiles.add_child(seed_tile(intro_shop(), "This run", seed_now, "Day %d  ·  Level %d" % [sim.day, sim.player.level], button("Replay", func(): new_run(sim.seed_text))))
	tiles.add_child(seed_tile(picture("decor", 3, 96, Vector2(40, 40)), "New run", edit, "Type a seed to share a street", go))
	v.add_child(tiles)
	var prev := modal_kind
	var cancel := func():
		close_modal()
		if prev == "intro":
			show_intro()
		elif sim.phase == "choice":
			show_choice()
	v.add_child(keyed(button("Cancel  [Esc]", cancel)))
	edit.gui_input.connect(func(e):  # the field would only drop focus on the first Esc
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
			edit.accept_event()
			cancel.call())
	open_modal("New run", v, {KEY_ESCAPE: cancel}, "seed")
	seed_now.custom_minimum_size.y = edit.get_minimum_size().y  # only now that the field wears the theme's box
	edit.grab_focus.call_deferred()


## A seed on its own sunken tile: its picture on a mint plate, caption, the seed (or a field for one), a note and the
## button that starts it.
func seed_tile(pic: Control, what: String, value: Control, note: String, b: Button) -> PanelContainer:
	var plate := PanelContainer.new()
	var ps := box(MINT.lerp(PAPER, 0.75), 12, 4)
	ps.border_width_bottom = 2
	ps.border_color = MINT.lerp(PAPER, 0.5)
	plate.add_theme_stylebox_override("panel", ps)
	plate.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	plate.add_child(pic)
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 4)
	c.custom_minimum_size.x = 208
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var w := label(what.to_upper(), MUTED, 10)
	w.add_theme_font_override("font", bold)
	c.add_child(w)
	c.add_child(value)
	c.add_child(label(note, MUTED, 11))
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	c.add_child(b)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.add_child(plate)
	h.add_child(c)
	var p := sunken(h)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st: StyleBoxFlat = p.get_theme_stylebox("panel")
	st.content_margin_top = 10
	st.content_margin_bottom = 12
	return p


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	var k: int = e.keycode
	if modal:
		if modal_keys.has(k):
			modal_keys[k].call()
			get_viewport().set_input_as_handled()
		return
	if view.mode == "city" and k == KEY_ESCAPE:
		toggle_city()
		return
	match k:
		KEY_SPACE:
			toggle_hold()
		KEY_F:
			cycle_speed()
		KEY_TAB:
			select_store((sim.active + 1) % sim.branches.size())
		KEY_M:
			toggle_city()
		KEY_S:
			show_staff()
		KEY_G:
			act_open("openExpansion")
		KEY_N:
			act_open("openListings")
		KEY_V:
			cycle_sound()
		KEY_P:
			open_pick()
		KEY_R:
			var b: Dictionary = sim.branches[sim.active]
			for reg in b.store.registers:
				if reg.active and not reg.queue.is_empty():
					var a = sim.agent_by_id(b, reg.queue[0])
					if a != null and a.at_head:
						do_act({"type": "ringUp", "register": reg.id})
						break
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			do_act({"type": "useAbility", "id": ABILITY_KEYS[k - KEY_1]})
