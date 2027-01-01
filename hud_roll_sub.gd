extends "res://scripts/hud.gd"

# Roll-stabilized attitude symbology for LORE (and RING SIGHT) HUD styles.
# Branch x_gun: adds dotless X reticle (shrinks & highlights on BETA target assist)
# and centers the rangefinder readout directly below the X reticle.
# STANDARD HUD is left unmodified.

var _hud_lore_scr: Script = null
var _empty_font: FontFile = null
var _real_ret_font: Font = null
var _spoof_active: bool = false
var _saved_cam_xf: Transform3D = Transform3D.IDENTITY
var _saved_cam_fov: float = 74.0
var _saved_pcam_xf: Transform3D = Transform3D.IDENTITY
var _saved_pcam_fov: float = 74.0
var _saved_scam_xf: Transform3D = Transform3D.IDENTITY
var _saved_scam_fov: float = 74.0
var _saved_has_pcam: bool = false
var _saved_has_scam: bool = false
var _saved_p_pitch: float = 0.0
var _saved_p_aim_pitch: float = 0.0
var _saved_p_prev_basis: Basis = Basis.IDENTITY
var _saved_ck_spitch: float = 0.0
var _saved_ck_hpitch: float = 0.0
var _saved_ck_apitch: float = 0.0
var _real_view_pitch_deg: float = 0.0
var _real_roll_rad: float = 0.0
var _drawing_fan_reticle: bool = false
var _aim_a: float = 0.0
var _assist_a: float = 0.0
var _far_rng_cache: float = INF
var _far_rng_t: float = 0.0
var _prev_kills: int = -1
var _kill_hit_ms: int = -1000000
var _last_my_shot_ms: int = -1000000
var _prev_pull_rounds: int = -1
var _prev_pyl_rounds: int = -1
var _prev_wht_src_ms: int = -1000000
var _prev_org_src_ms: int = -1000000
var _my_wht_ms: int = -1000000
var _my_org_ms: int = -1000000

func _ensure_lore_script() -> Script:
	if _hud_lore_scr == null:
		_hud_lore_scr = load("res://scripts/hud_lore.gd")
	return _hud_lore_scr

func _ensure_empty_font() -> FontFile:
	if _empty_font == null:
		_empty_font = FontFile.new()
	return _empty_font

func _is_flight_hud_ready() -> bool:
	if p == null or world_cam == null:
		return false
	if finished or not p.alive:
		return false
	if String(p.phase) != "mech":
		return false
	return true

func _get_screen_fov() -> float:
	var main := get_tree().root.get_node_or_null("Main")
	var is_chase: bool = main != null and bool(main.get("chase"))
	if not is_chase and cockpit != null:
		var pcam = cockpit.get("pilot_cam")
		if pcam != null and pcam is Camera3D:
			return clampf(float(pcam.fov), 10.0, 140.0)
	if world_cam != null:
		return clampf(float(world_cam.fov), 10.0, 140.0)
	return 74.0

func _sample_attitude() -> void:
	if p == null or world_cam == null:
		_real_view_pitch_deg = 0.0
		_real_roll_rad = 0.0
		return

	# Pitch: from view/camera pitch (TSF translates vertically without pitching hull).
	var cb: Basis = world_cam.global_transform.basis
	var vp = super.view_pitch()
	if vp is float or vp is int:
		_real_view_pitch_deg = float(vp)
	else:
		_real_view_pitch_deg = rad_to_deg(asin(clampf(-cb.z.y, -1.0, 1.0)))

	# Roll: always from TSF hull attitude (works in 1P retinal cockpit and 3P views).
	var mb: Basis = p.render_basis()
	_real_roll_rad = atan2(mb.x.y, mb.y.y)

func view_pitch():
	if _spoof_active:
		return 999.0
	return super.view_pitch()

func _apply_spoof() -> void:
	if _spoof_active or p == null or world_cam == null:
		return
	_saved_cam_xf = world_cam.global_transform
	_saved_cam_fov = world_cam.fov
	_saved_p_pitch = float(p.pitch)
	_saved_p_aim_pitch = float(p.aim_pitch)
	_saved_p_prev_basis = p.prev_basis
	_saved_has_pcam = false
	_saved_has_scam = false
	if cockpit != null:
		_saved_ck_spitch = float(cockpit.s_pitch)
		_saved_ck_hpitch = float(cockpit.head_pitch)
		_saved_ck_apitch = float(cockpit._aim_pitch)

	var fwd: Vector3 = -_saved_cam_xf.basis.z
	var yaw: float = float(p.yaw)
	if Vector2(fwd.x, fwd.z).length_squared() > 1e-6:
		yaw = atan2(-fwd.x, -fwd.z)

	var zenith_b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, deg_to_rad(89.3))

	_spoof_active = true
	world_cam.fov = 1.0
	world_cam.global_transform = Transform3D(zenith_b, _saved_cam_xf.origin)
	p.pitch = deg_to_rad(89.3)
	p.aim_pitch = deg_to_rad(89.3)
	p.prev_basis = p.basis()
	if cockpit != null:
		cockpit.s_pitch = deg_to_rad(89.3)
		cockpit.head_pitch = deg_to_rad(89.3)
		cockpit._aim_pitch = deg_to_rad(89.3)
		var pcam = cockpit.get("pilot_cam")
		if pcam != null and pcam is Camera3D and pcam != world_cam:
			_saved_has_pcam = true
			_saved_pcam_xf = pcam.global_transform
			_saved_pcam_fov = pcam.fov
			pcam.fov = 1.0
			pcam.global_transform = Transform3D(zenith_b, _saved_pcam_xf.origin)
		var scam = cockpit.get("sensor_cam")
		if scam != null and scam is Camera3D and scam != world_cam:
			_saved_has_scam = true
			_saved_scam_xf = scam.global_transform
			_saved_scam_fov = scam.fov
			scam.fov = 1.0
			scam.global_transform = Transform3D(zenith_b, _saved_scam_xf.origin)

func _restore_spoof() -> void:
	if not _spoof_active:
		return
	_spoof_active = false
	if world_cam != null:
		world_cam.global_transform = _saved_cam_xf
		world_cam.fov = _saved_cam_fov
	if p != null:
		p.pitch = _saved_p_pitch
		p.aim_pitch = _saved_p_aim_pitch
		p.prev_basis = _saved_p_prev_basis
	if cockpit != null:
		cockpit.s_pitch = _saved_ck_spitch
		cockpit.head_pitch = _saved_ck_hpitch
		cockpit._aim_pitch = _saved_ck_apitch
		if _saved_has_pcam:
			var pcam = cockpit.get("pilot_cam")
			if pcam != null and pcam is Camera3D:
				pcam.global_transform = _saved_pcam_xf
				pcam.fov = _saved_pcam_fov
		if _saved_has_scam:
			var scam = cockpit.get("sensor_cam")
			if scam != null and scam is Camera3D:
				scam.global_transform = _saved_scam_xf
				scam.fov = _saved_scam_fov

func _draw_static(part):
	var do_spoof: bool = int(part) == 0 and bool(lore) and _is_flight_hud_ready()
	if do_spoof:
		_apply_spoof()
	super._draw_static(part)
	if do_spoof:
		_restore_spoof()

func _draw_over():
	if _is_flight_hud_ready():
		_sample_attitude()
	var is_lore_active: bool = bool(lore) and _is_flight_hud_ready()
	if is_lore_active:
		_apply_spoof()
	super._draw_over()
	_restore_spoof()

func _reticle(f, w, h):
	var was_spoofed: bool = _spoof_active
	_restore_spoof()

	var is_lore_active: bool = bool(lore) and _is_flight_hud_ready()
	if is_lore_active:
		_draw_lore_pitch_ladder(f, float(w), float(h), _real_view_pitch_deg, _real_roll_rad)

	# Pass an empty FontFile to super._reticle so the vanilla upper-right range text
	# is hidden without risking null Font errors; restore the real font for _jam_pips
	# and draw our centered range readout directly below the X reticle.
	if (bool(lore) or bool(fan)) and _is_flight_hud_ready():
		var prev_fan: bool = bool(fan)
		_real_ret_font = f
		_drawing_fan_reticle = true
		fan = false
		super._reticle(_ensure_empty_font(), w, h)
		fan = prev_fan
		_drawing_fan_reticle = false
		_real_ret_font = null
	else:
		super._reticle(f, w, h)

	if was_spoofed or is_lore_active:
		_apply_spoof()

func _jam_pips(f, c, w, h):
	var use_f = _real_ret_font if _real_ret_font != null else f
	super._jam_pips(use_f, c, w, h)

func _hit_marks(c):
	if not (bool(lore) or bool(fan) or _drawing_fan_reticle) or _over == null:
		super._hit_marks(c)
		return

	var now_ms: int = Time.get_ticks_msec()
	var dur_ms: float = 220.0

	var best_age: float = dur_ms + 1.0
	var hit_col := Color(1.0, 1.0, 1.0, 0.0)

	# Priority: Red (player kill only) > Orange (weak-spot / AP hit) > White (ricochet / armor hit)
	var age_red: float = float(now_ms - _kill_hit_ms)
	var age_org: float = float(now_ms - _my_org_ms)
	var age_wht: float = float(now_ms - _my_wht_ms)
	if age_red >= 0.0 and age_red < dur_ms:
		best_age = age_red
		hit_col = Color(1.0, 0.22, 0.18, 1.0)
	elif age_org >= 0.0 and age_org < dur_ms:
		best_age = age_org
		hit_col = Color(1.0, 0.62, 0.18, 1.0)
	elif age_wht >= 0.0 and age_wht < dur_ms:
		best_age = age_wht
		hit_col = Color(1.0, 1.0, 1.0, 1.0)
	else:
		return

	var a: float = clampf(1.0 - best_age / dur_ms, 0.0, 1.0)
	hit_col.a = a
	var h: float = _over.size.y if _over.size.y > 0.0 else 720.0
	var sc: float = h / 720.0
	# Thin ○ circle cleanly inside the ◇ diamond (diamond inradius is 5.0*sc)
	_over.draw_arc(c, 3.2 * sc, 0.0, TAU, 32, hit_col, 1.0, true)

func _fp_marker(w, h):
	var s: bool = _spoof_active
	_restore_spoof()
	super._fp_marker(w, h)
	if s:
		_apply_spoof()

func _waypoint(f, w, h, blink):
	var s: bool = _spoof_active
	_restore_spoof()
	super._waypoint(f, w, h, blink)
	if s:
		_apply_spoof()

func _wing_marks(f, w, h):
	var s: bool = _spoof_active
	_restore_spoof()
	super._wing_marks(f, w, h)
	if s:
		_apply_spoof()

func _laser_arrow(f, w, h):
	var s: bool = _spoof_active
	_restore_spoof()
	super._laser_arrow(f, w, h)
	if s:
		_apply_spoof()

func _supply_arrow(f, w, h):
	var s: bool = _spoof_active
	_restore_spoof()
	super._supply_arrow(f, w, h)
	if s:
		_apply_spoof()

func _line_marks(f, w, h, blink):
	var s: bool = _spoof_active
	_restore_spoof()
	super._line_marks(f, w, h, blink)
	if s:
		_apply_spoof()

func _clinger_marks(f, w, h):
	var s: bool = _spoof_active
	_restore_spoof()
	super._clinger_marks(f, w, h)
	if s:
		_apply_spoof()

func _iff_tag(f):
	var s: bool = _spoof_active
	_restore_spoof()
	super._iff_tag(f)
	if s:
		_apply_spoof()

func _draw_line_outside_circle(p0: Vector2, p1: Vector2, col: Color, width: float, cc: Vector2, cr: float) -> void:
	var d: Vector2 = p1 - p0
	var a: float = d.length_squared()
	if a < 1e-6:
		return
	var f_v: Vector2 = p0 - cc
	var b: float = 2.0 * f_v.dot(d)
	var c_val: float = f_v.length_squared() - cr * cr
	var disc: float = b * b - 4.0 * a * c_val
	if disc <= 0.0:
		if c_val > 0.0:
			_over.draw_line(p0, p1, col, width, true)
		return

	var sq: float = sqrt(disc)
	var t1: float = (-b - sq) / (2.0 * a)
	var t2: float = (-b + sq) / (2.0 * a)

	if t2 <= 0.0 or t1 >= 1.0:
		_over.draw_line(p0, p1, col, width, true)
		return
	if t1 > 0.0:
		_over.draw_line(p0, p0 + d * minf(t1, 1.0), col, width, true)
	if t2 < 1.0:
		_over.draw_line(p0 + d * maxf(t2, 0.0), p1, col, width, true)

func _draw_lore_pitch_ladder(f: Font, w: float, h: float, pitch_deg: float, roll_rad: float) -> void:
	if _over == null:
		return
	var hl := _ensure_lore_script()
	if hl == null:
		return

	var center := Vector2(w * 0.5, h * 0.5)
	var sc: float = h / 720.0
	var cull_c: Vector2 = _ret_at if (_ret_at.x > 1.0 and _ret_at.y > 1.0) else center
	var cull_r: float = (96.0 + 10.0) * sc + 2.0

	var t_dx: float = float(hl.tape_dx(w))
	var t_half: float = float(hl.tape_half(h))
	var fov_rad: float = deg_to_rad(_get_screen_fov())
	var focal_y: float = (h * 0.5) / tan(fov_rad * 0.5)

	var k: float = clampf(float(os_k), 0.2, 1.5)
	var c_line: Color = hl.LINE
	var c_ink: Color = hl.INK
	var base_line := Color(c_line.r * k, c_line.g * k, c_line.b * k, c_line.a)
	var base_ink := Color(c_ink.r * k, c_ink.g * k, c_ink.b * k, c_ink.a)

	var x_in: float = t_dx * 0.275
	var x_out: float = t_dx * 0.625
	var x_in0: float = t_dx * 0.36
	var x_out0: float = t_dx * 0.68
	var tick_h: float = maxf(4.0, t_dx * 0.022)
	var fs: int = maxi(11, int(round(h * 0.014)))

	var cos_r: float = cos(roll_rad)
	var sin_r: float = sin(roll_rad)

	for step_i in range(-8, 9):
		var deg: int = step_i * 10
		var d_deg: float = float(deg) - pitch_deg
		if absf(d_deg) > 52.0:
			continue
		var dy: float = -focal_y * tan(deg_to_rad(d_deg))
		if absf(dy) > t_half:
			continue

		var alpha_k: float = clampf((t_half - absf(dy)) / 24.0, 0.0, 1.0)
		var l_col := Color(base_line.r, base_line.g, base_line.b, base_line.a * alpha_k)
		var i_col := Color(base_ink.r, base_ink.g, base_ink.b, base_ink.a * alpha_k)

		if deg == 0:
			var h_col := Color(l_col.r, l_col.g, l_col.b, l_col.a * 0.78)
			for side in [-1.0, 1.0]:
				var p0 := _rot_pt(center, side * x_in0, dy, cos_r, sin_r)
				var p1 := _rot_pt(center, side * x_out0, dy, cos_r, sin_r)
				_draw_line_outside_circle(p0, p1, h_col, 1.6, cull_c, cull_r)
		elif deg > 0:
			for side in [-1.0, 1.0]:
				var p0 := _rot_pt(center, side * x_in, dy, cos_r, sin_r)
				var p1 := _rot_pt(center, side * x_out, dy, cos_r, sin_r)
				var pt := _rot_pt(center, side * x_in, dy + tick_h, cos_r, sin_r)
				_draw_line_outside_circle(p0, p1, l_col, 1.5, cull_c, cull_r)
				_draw_line_outside_circle(p0, pt, l_col, 1.4, cull_c, cull_r)
		else:
			var span: float = x_out - x_in
			var dash_n: int = 5
			var seg_w: float = span / float(dash_n)
			for side in [-1.0, 1.0]:
				for di in range(dash_n):
					var d0: float = x_in + float(di) * seg_w
					var d1: float = d0 + seg_w * 0.6
					var p0 := _rot_pt(center, side * d0, dy, cos_r, sin_r)
					var p1 := _rot_pt(center, side * d1, dy, cos_r, sin_r)
					_draw_line_outside_circle(p0, p1, l_col, 1.5, cull_c, cull_r)
				var pi0 := _rot_pt(center, side * x_in, dy, cos_r, sin_r)
				var pit := _rot_pt(center, side * x_in, dy - tick_h, cos_r, sin_r)
				_draw_line_outside_circle(pi0, pit, l_col, 1.4, cull_c, cull_r)

		if deg != 0 and f != null:
			var lbl := str(deg)
			var lp := _rot_pt(center, x_out + 8.0, dy, cos_r, sin_r) + Vector2(0.0, float(fs) * 0.35)
			if lp.distance_to(cull_c) > cull_r + 2.0 and lp.x > center.x - t_dx + 14.0 and lp.x < center.x + t_dx - 28.0:
				_over.draw_string(f, lp, lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, i_col)

func _rot_pt(center: Vector2, lx: float, ly: float, cos_r: float, sin_r: float) -> Vector2:
	return Vector2(
		center.x + lx * cos_r - ly * sin_r,
		center.y + lx * sin_r + ly * cos_r
	)

func _process(delta):
	super._process(delta)
	var now_ms: int = Time.get_ticks_msec()

	# Track player's own kill count strictly (never triggers on corpse shots or wingman kills).
	var cur_kills: int = int(kills)
	if _prev_kills >= 0 and cur_kills > _prev_kills:
		_kill_hit_ms = now_ms
	_prev_kills = cur_kills

	# Track when the player themselves fired (arm guns or pintles) so wingman hits are ignored.
	if weapons != null:
		var fired_now: bool = bool(weapons.get("_trig_was")) or bool(weapons.get("_pyl_was"))
		var pr_v = weapons.get("_pull_rounds")
		if pr_v is int:
			if _prev_pull_rounds >= 0 and pr_v != _prev_pull_rounds:
				fired_now = true
			_prev_pull_rounds = pr_v
		var py_v = weapons.get("_pyl_rounds")
		if py_v is int:
			if _prev_pyl_rounds >= 0 and py_v != _prev_pyl_rounds:
				fired_now = true
			_prev_pyl_rounds = py_v
		if fired_now:
			_last_my_shot_ms = now_ms

		var my_fire_window: bool = (now_ms - _last_my_shot_ms) <= 1500
		var org_src: int = -1000000
		var wk_v = weapons.get("_weak_ms")
		if wk_v is int or wk_v is float:
			org_src = maxi(org_src, int(wk_v))
		var ap_v = weapons.get("_ap_hit_ms")
		if ap_v is int or ap_v is float:
			org_src = maxi(org_src, int(ap_v))
		if org_src != _prev_org_src_ms:
			if _prev_org_src_ms > -1000000 and my_fire_window and (now_ms - org_src) < 250:
				_my_org_ms = now_ms
			_prev_org_src_ms = org_src

		var wht_src: int = -1000000
		var rc_v = weapons.get("_ric_ms")
		if rc_v is int or rc_v is float:
			wht_src = maxi(wht_src, int(rc_v))
		var cl_v = weapons.get("_clang_ms")
		if cl_v is int or cl_v is float:
			wht_src = maxi(wht_src, int(cl_v))
		if wht_src != _prev_wht_src_ms:
			if _prev_wht_src_ms > -1000000 and my_fire_window and (now_ms - wht_src) < 250:
				_my_wht_ms = now_ms
			_prev_wht_src_ms = wht_src

	var assist_on: bool = _is_assist_active()
	var aim_on: float = _get_aim_target(assist_on)
	_aim_a = move_toward(_aim_a, aim_on, delta * 7.5)
	_assist_a = move_toward(_assist_a, 1.0 if assist_on else 0.0, delta * 8.5)

	# Refresh long-range laser rangefinder at ~20 Hz when gun convergence is open sky.
	_far_rng_t += delta
	if _far_rng_t >= 0.05:
		_far_rng_t = 0.0
		_far_rng_cache = INF
		if weapons != null and bool(weapons.get("_aim_open")):
			if weapons.has_method("_far_range") and weapons.has_method("aim_from") and weapons.has_method("aim_dir"):
				var fr = weapons._far_range(weapons.aim_from(), weapons.aim_dir())
				if fr is float or fr is int:
					_far_rng_cache = float(fr)

func _is_assist_active() -> bool:
	if weapons != null and bool(weapons.get("_aim_assisted")):
		return true
	return false

func _get_aim_target(assist_on: bool) -> float:
	if assist_on:
		return 1.0
	var a: float = clampf(float(_ret_lock), 0.0, 1.0)
	if weapons != null:
		var fb = weapons.get("_far_beta")
		if fb is Array:
			for v in fb:
				if bool(v):
					a = 1.0
					break
		elif bool(fb):
			a = 1.0
	return a

func _get_range_text() -> String:
	if weapons == null:
		return "---"
	var d: float = INF
	if not bool(weapons.get("_aim_open")):
		var rv = weapons.aim_range() if weapons.has_method("aim_range") else INF
		if rv is float or rv is int:
			d = float(rv)
	else:
		d = _far_rng_cache
	if is_finite(d) and d > 0.5 and d < 99999.0:
		var km_10: float = floor(d / 100.0 + 0.5) / 10.0
		return "%.1f" % km_10
	return "---"

func _reticle_mark(c, col, third):
	if not (bool(lore) or bool(fan) or _drawing_fan_reticle) or p == null or world_cam == null or _over == null:
		super._reticle_mark(c, col, third)
		return

	var pitch_deg: float = _real_view_pitch_deg
	var roll_rad: float = _real_roll_rad

	var h: float = _over.size.y if _over.size.y > 0.0 else 720.0
	var sc: float = h / 720.0
	var ctr: Vector2 = c
	var base_col: Color = col

	var aim_k: float = clampf(_aim_a, 0.0, 1.0)
	if base_col.r > 0.65:
		aim_k = maxf(aim_k, 1.0)
	var assist_k: float = clampf(_assist_a, 0.0, 1.0)
	var arc_col: Color = base_col
	var ink_col: Color = base_col
	if bool(lore):
		var hl := _ensure_lore_script()
		if hl != null:
			var k: float = clampf(float(os_k), 0.2, 1.5)
			var c_line: Color = hl.LINE
			var c_ink: Color = hl.INK
			arc_col = Color(c_line.r * k, c_line.g * k, c_line.b * k, c_line.a)
			ink_col = Color(c_ink.r * k, c_ink.g * k, c_ink.b * k, c_ink.a)

	# 1. Center dotless X reticle (constant HUD color; tightens slightly on target)
	var x_in: float = lerpf(6.0, 5.0, aim_k) * sc
	var x_out: float = lerpf(15.5, 13.0, aim_k) * sc
	for i in range(4):
		var a: float = PI * 0.25 + float(i) * PI * 0.5
		var dir := Vector2(cos(a), sin(a))
		_over.draw_line(ctr + dir * x_in, ctr + dir * x_out, ink_col, 1.5, true)

	# 1b. On-target diamond (◇) fading in to just kiss the inner ends of the X (d_r = x_in * sqrt(2) ~= 7.1*sc)
	var d_r: float = lerpf(11.5, 7.1, aim_k) * sc
	if aim_k > 0.01:
		var d_col := Color(ink_col.r, ink_col.g, ink_col.b, ink_col.a * aim_k)
		var pts_d := PackedVector2Array([
			ctr + Vector2(0.0, -d_r),
			ctr + Vector2(d_r, 0.0),
			ctr + Vector2(0.0, d_r),
			ctr + Vector2(-d_r, 0.0),
			ctr + Vector2(0.0, -d_r),
		])
		_over.draw_polyline(pts_d, d_col, 1.4, true)

	# 1c. Target-assist active: extend 4 cardinal lines outward from the diamond vertices (staying inside X outer radius)
	if assist_k > 0.01:
		var s_col := Color(ink_col.r, ink_col.g, ink_col.b, ink_col.a * assist_k)
		var s_len: float = 4.5 * sc * assist_k
		for i in range(4):
			var ca: float = float(i) * PI * 0.5
			var cd := Vector2(cos(ca), sin(ca))
			_over.draw_line(ctr + cd * d_r, ctr + cd * (d_r + s_len), s_col, 1.4, true)

	# 2. Rangefinder readout centered directly below the X reticle (km, 1 decimal place)
	var rf_font: Font = _real_ret_font if _real_ret_font != null else _font_over
	if rf_font != null:
		var rf_fs: int = maxi(11, int(round(h * 0.014)))
		var rf_txt: String = _get_range_text()
		var rf_w: float = 120.0 * sc
		var rf_pos := Vector2(ctr.x - rf_w * 0.5, ctr.y + 34.0 * sc)
		_over.draw_string(rf_font, rf_pos, rf_txt, HORIZONTAL_ALIGNMENT_CENTER, rf_w, rf_fs, ink_col)

	# 3. Attitude Awareness Arc (1.5x radius = 96*sc, view pitch + TSF roll):
	#    pitch =   0 deg -> 180 deg arc (bottom semicircle)
	#    pitch = +90 deg ->   0 deg (arc disappears)
	#    pitch = -90 deg -> 360 deg (full circle)
	var r_arc: float = 96.0 * sc
	var tick_len: float = 10.0 * sc
	var arc_deg: float = clampf(180.0 - 2.0 * pitch_deg, 0.0, 360.0)
	var nadir_a: float = PI * 0.5 + roll_rad

	if arc_deg >= 359.5:
		_over.draw_arc(ctr, r_arc, 0.0, TAU, 96, arc_col, 1.7, true)
	elif arc_deg > 0.5:
		var half_arc: float = deg_to_rad(arc_deg * 0.5)
		var a_start: float = nadir_a - half_arc
		var a_end: float = nadir_a + half_arc
		var pts: int = maxi(20, int(round(arc_deg / 360.0 * 96.0)))
		_over.draw_arc(ctr, r_arc, a_start, a_end, pts, arc_col, 1.7, true)

		# Outward end-cap ticks (same radial start r_arc and same length tick_len as horizontal ticks)
		for ea in [a_start, a_end]:
			var ed := Vector2(cos(ea), sin(ea))
			_over.draw_line(ctr + ed * r_arc, ctr + ed * (r_arc + tick_len), arc_col, 1.6, true)

	# 4. Reference decorations:
	#    - Screen-fixed horizontal ticks (left & right at 9 & 3 o'clock)
	_over.draw_line(ctr + Vector2(-r_arc, 0.0), ctr + Vector2(-(r_arc + tick_len), 0.0), arc_col, 1.6, true)
	_over.draw_line(ctr + Vector2(r_arc, 0.0), ctr + Vector2(r_arc + tick_len, 0.0), arc_col, 1.6, true)

	#    - Screen-fixed nadir (bottom 6 o'clock) outward chevron (vertex right on r_arc)
	var ch_len: float = 8.5 * sc
	var ch_half_w: float = 5.0 * sc
	var bot_tip := ctr + Vector2(0.0, r_arc)
	_over.draw_line(bot_tip, bot_tip + Vector2(-ch_half_w, ch_len), arc_col, 1.5, true)
	_over.draw_line(bot_tip, bot_tip + Vector2(ch_half_w, ch_len), arc_col, 1.5, true)

	#    - Arc-center (roll-following nadir) inward chevron (vertex right on r_arc)
	if arc_deg > 12.0:
		var rad := Vector2(cos(nadir_a), sin(nadir_a))
		var tan_v := Vector2(-rad.y, rad.x)
		var arc_tip := ctr + rad * r_arc
		var leg_base := arc_tip - rad * ch_len
		_over.draw_line(arc_tip, leg_base - tan_v * ch_half_w, arc_col, 1.5, true)
		_over.draw_line(arc_tip, leg_base + tan_v * ch_half_w, arc_col, 1.5, true)
