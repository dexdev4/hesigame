extends SceneTree
## Renders the game's icon (icon.svg) to the sizes Android wants, into assets/brand/:
##   icon_192.png (the launcher icon), icon_fg_432.png (an adaptive icon's foreground: the road and car on clear, inside
##   the middle two thirds that every launcher's mask keeps) and icon_bg_432.png (its background: the guide-sign green),
##   and icon_512.png (for the splash, tools/make_splash.py).
##   godot --headless --path . --script tools/make_brand_art.gd


func _init() -> void:
	var svg := FileAccess.get_file_as_string("res://icon.svg")
	_render(svg, 192, "res://assets/brand/icon_192.png")
	_render(svg, 512, "res://assets/brand/icon_512.png")
	# the adaptive foreground: the drawing without its tile and frame, at the size of the safe zone (66 of 108 dp)
	var fg := svg.replace('<rect width="128" height="128" rx="24" fill="#0d6a42"/>', "")
	fg = fg.replace('<rect x="6" y="6" width="116" height="116" rx="19" fill="none" stroke="#f3f5ef" stroke-width="4"/>', "")
	var inner := 432.0 * 66.0 / 108.0
	var img := Image.new()
	img.load_svg_from_string(fg, inner / 128.0)
	var out := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((432 - img.get_width()) / 2, (432 - img.get_height()) / 2))
	out.save_png("res://assets/brand/icon_fg_432.png")
	var bg := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	bg.fill(Color("#0d6a42"))
	bg.save_png("res://assets/brand/icon_bg_432.png")
	print("brand art written")
	quit()


func _render(svg: String, size: int, path: String) -> void:
	var img := Image.new()
	img.load_svg_from_string(svg, float(size) / 128.0)
	img.save_png(path)
