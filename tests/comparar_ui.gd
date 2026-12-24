extends SceneTree
## Headless image differ for visual-regression gating. Compares two PNGs, reports
## the fraction of pixels that changed beyond an epsilon plus the mean per-pixel
## color distance, and writes a red heatmap PNG of the changed pixels.
## Headless-safe (pure CPU pixel math).
##
## godot --headless --script res://addons/godot_vr/image_diff.gd -- \
##   --a res://.vr/baseline.png --b res://.vr/current.png \
##   --out res://.vr/diff.png --threshold 0.02 --eps 0.05
##
## Exit codes: 0 = within threshold (PASS), 1 = exceeded (FAIL), 2 = error.

func _initialize() -> void:
	var a_path: String = ""
	var b_path: String = ""
	var out_path: String = ""
	var threshold: float = 0.02
	var eps: float = 0.05

	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		args = OS.get_cmdline_args()
	var i: int = 0
	while i < args.size():
		var a: String = args[i]
		match a:
			"--a":
				if i + 1 < args.size():
					a_path = args[i + 1]
					i += 1
			"--b":
				if i + 1 < args.size():
					b_path = args[i + 1]
					i += 1
			"--out":
				if i + 1 < args.size():
					out_path = args[i + 1]
					i += 1
			"--threshold":
				if i + 1 < args.size():
					threshold = float(args[i + 1])
					i += 1
			"--eps":
				if i + 1 < args.size():
					eps = float(args[i + 1])
					i += 1
		i += 1

	if a_path.is_empty() or b_path.is_empty():
		printerr("[vr-diff] --a and --b are both required")
		quit(2)
		return

	var img_a: Image = _load(a_path)
	var img_b: Image = _load(b_path)
	if img_a == null or img_b == null:
		quit(2)
		return

	if img_a.get_size() != img_b.get_size():
		print("[vr-diff] size mismatch (%s vs %s) — resizing B to match A" % [img_a.get_size(), img_b.get_size()])
		img_b.resize(img_a.get_width(), img_a.get_height(), Image.INTERPOLATE_NEAREST)

	var w: int = img_a.get_width()
	var h: int = img_a.get_height()
	var total: int = w * h
	var changed: int = 0
	var sum_dist: float = 0.0

	var heatmap: Image = Image.create(w, h, false, Image.FORMAT_RGB8)

	var y: int = 0
	while y < h:
		var x: int = 0
		while x < w:
			var ca: Color = img_a.get_pixel(x, y)
			var cb: Color = img_b.get_pixel(x, y)
			var dist: float = (absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)) / 3.0
			sum_dist += dist
			if dist > eps:
				changed += 1
				heatmap.set_pixel(x, y, Color(1.0, 0.0, 0.0))
			else:
				var g: float = ca.get_luminance() * 0.35
				heatmap.set_pixel(x, y, Color(g, g, g))
			x += 1
		y += 1

	var frac: float = float(changed) / float(max(total, 1))
	var mean_dist: float = sum_dist / float(max(total, 1))

	if not out_path.is_empty():
		_ensure_dir_for(out_path)
		var abs_out: String = ProjectSettings.globalize_path(out_path)
		var serr: int = heatmap.save_png(abs_out)
		if serr != OK:
			heatmap.save_png(out_path)

	var verdict: String = "PASS"
	if frac > threshold:
		verdict = "FAIL"
	print("[vr-diff] changed_fraction=%.4f mean_dist=%.4f threshold=%.4f -> %s" % [frac, mean_dist, threshold, verdict])

	if frac > threshold:
		quit(1)
	else:
		quit(0)


func _load(p: String) -> Image:
	var abs_path: String = ProjectSettings.globalize_path(p)
	var img: Image = Image.load_from_file(abs_path)
	if img == null:
		printerr("[vr-diff] failed to load: ", p, " (", abs_path, ")")
		return null
	img.convert(Image.FORMAT_RGB8)
	return img


func _ensure_dir_for(p: String) -> void:
	var dir_path: String = p.get_base_dir()
	if dir_path.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
