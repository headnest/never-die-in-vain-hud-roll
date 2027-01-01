extends "res://scripts/hud.gd"

# Roll-stabilized LORE pitch ladder for Never Die in Vain.
# Keeps the game's original center reticle, ring sight, rangefinder, and hit marks unmodified.
# STANDARD and RING SIGHT HUD styles are left unmodified.

var _hud_lore_scr: Script = null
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

func _ensure_lore_script() -> Script:
	if _hud_lore_scr == null:
		_hud_lore_scr = load("res://scripts/hud_lore.gd")
	return _hud_lore_scr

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
	if main != null:
		var z = main.get("zoom")
		if z != null and bool(z.get("scope_on")):
			var zcam = z.get("cam")
			if zcam != null and zcam is Camera3D:
				return clampf(float(zcam.fov), 1.0, 140.0)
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

	var zenith_b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, deg_to_rad(89.9))
	var spoof_pitch_rad: float = deg_to_rad(120.0)

	_spoof_active = true
	world_cam.fov = 1.0
	world_cam.global_transform = Transform3D(zenith_b, _saved_cam_xf.origin)
	p.pitch = spoof_pitch_rad
	p.aim_pitch = spoof_pitch_rad
	p.prev_basis = p.basis()
	if cockpit != null:
		cockpit.s_pitch = spoof_pitch_rad
		cockpit.head_pitch = spoof_pitch_rad
		cockpit._aim_pitch = spoof_pitch_rad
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
	# Spoof only the pre-_reticle() phase of _draw_over() (where HudLore.tapes runs).
	# _reticle() calls _restore_spoof() and leaves world_cam real for the entire
	# post-_reticle() phase (HudTsf.draw red/green/orange brackets, HudObjectives.marks, etc.).
	var is_lore_active: bool = bool(lore) and _is_flight_hud_ready()
	if is_lore_active:
		_apply_spoof()
	super._draw_over()
	_restore_spoof()

func _reticle(f, w, h):
	_restore_spoof()

	var is_lore_active: bool = bool(lore) and _is_flight_hud_ready()
	if is_lore_active:
		_draw_lore_pitch_ladder(f, float(w), float(h), _real_view_pitch_deg, _real_roll_rad)

	super._reticle(f, w, h)

func _proj(at, raw = false):
	var s: bool = _spoof_active
	_restore_spoof()
	var res = super._proj(at, raw)
	if s:
		_apply_spoof()
	return res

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
		# No intersection: either entirely outside (draw) or entirely inside (skip).
		if c_val > 0.0:
			_over.draw_line(p0, p1, col, width, true)
		return

	var sq: float = sqrt(disc)
	var t1: float = (-b - sq) / (2.0 * a)
	var t2: float = (-b + sq) / (2.0 * a)

	# Segment is inside the circle for t in (t1, t2); draw portions outside [t1, t2].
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
	# Circular culling around vanilla center reticle / ring (~64*sc + ticks).
	var cull_c: Vector2 = _ret_at if (_ret_at.x > 1.0 and _ret_at.y > 1.0) else center
	var cull_r: float = 74.0 * sc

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
		var sh_col := Color(0.0, 0.0, 0.0, 0.55 * alpha_k)

		if deg == 0:
			var h_col := Color(l_col.r, l_col.g, l_col.b, l_col.a * 0.78)
			var h_sh := Color(0.0, 0.0, 0.0, 0.45 * alpha_k)
			for side in [-1.0, 1.0]:
				var p0 := _rot_pt(center, side * x_in0, dy, cos_r, sin_r)
				var p1 := _rot_pt(center, side * x_out0, dy, cos_r, sin_r)
				_draw_line_outside_circle(p0, p1, h_sh, 3.4, cull_c, cull_r)
				_draw_line_outside_circle(p0, p1, h_col, 1.6, cull_c, cull_r)
		elif deg > 0:
			for side in [-1.0, 1.0]:
				var p0 := _rot_pt(center, side * x_in, dy, cos_r, sin_r)
				var p1 := _rot_pt(center, side * x_out, dy, cos_r, sin_r)
				var pt := _rot_pt(center, side * x_in, dy + tick_h, cos_r, sin_r)
				_draw_line_outside_circle(p0, p1, sh_col, 3.3, cull_c, cull_r)
				_draw_line_outside_circle(p0, pt, sh_col, 3.2, cull_c, cull_r)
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
					_draw_line_outside_circle(p0, p1, sh_col, 3.3, cull_c, cull_r)
					_draw_line_outside_circle(p0, p1, l_col, 1.5, cull_c, cull_r)
				var pi0 := _rot_pt(center, side * x_in, dy, cos_r, sin_r)
				var pit := _rot_pt(center, side * x_in, dy - tick_h, cos_r, sin_r)
				_draw_line_outside_circle(pi0, pit, sh_col, 3.2, cull_c, cull_r)
				_draw_line_outside_circle(pi0, pit, l_col, 1.4, cull_c, cull_r)

		if deg != 0 and f != null:
			var lbl := str(deg)
			var lp := _rot_pt(center, x_out + 8.0, dy, cos_r, sin_r) + Vector2(0.0, float(fs) * 0.35)
			if lp.distance_to(cull_c) > cull_r + 2.0 and lp.x > center.x - t_dx + 14.0 and lp.x < center.x + t_dx - 28.0:
				_over.draw_string(f, lp + Vector2(1.0, 1.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, sh_col)
				_over.draw_string(f, lp, lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, i_col)

func _rot_pt(center: Vector2, lx: float, ly: float, cos_r: float, sin_r: float) -> Vector2:
	return Vector2(
		center.x + lx * cos_r - ly * sin_r,
		center.y + lx * sin_r + ly * cos_r
	)
