extends Node

# Autoload watcher that attaches hud_roll_sub.gd to Main.hud on each sortie.
# Touches nothing outside the game.

var _sub_script: Script = null

func _ready() -> void:
	_sub_script = load("res://hud_roll_sub.gd")

func _process(_dt: float) -> void:
	if _sub_script == null:
		return
	var main := get_tree().root.get_node_or_null("Main")
	if main == null:
		return
	var hud = main.get("hud")
	if hud == null or not (hud is Control):
		return
	if hud.get_script() == _sub_script:
		return
	if hud.get("p") == null or hud.get("_over") == null:
		return
	_hook_hud(hud)

func _hook_hud(hud: Control) -> void:
	var saved: Dictionary = {}
	for prop in hud.get_property_list():
		if (prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0:
			var nm: String = prop["name"]
			saved[nm] = hud.get(nm)
	hud.set_script(_sub_script)
	for nm in saved.keys():
		hud.set(nm, saved[nm])
	hud.set_process(true)
	hud.queue_redraw()
	var over = hud.get("_over")
	if over != null and over is CanvasItem:
		over.queue_redraw()
