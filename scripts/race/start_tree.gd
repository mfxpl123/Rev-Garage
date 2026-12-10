class_name StartTree
extends Control
## Choinka startowa: lewa kolumna świateł to gracz, prawa to rywal.
##
## Układ lampek pochodzi z assets/hud/tree.json (generator). Lampki zapalamy przez
## [method set_column]; zgaszone lampki są narysowane na samej choince.

const TREE_TEX := preload("res://assets/hud/tree.png")
const LAMP_STAGE := preload("res://assets/hud/lamp_stage.png")
const LAMP_AMBER := preload("res://assets/hud/lamp_amber.png")
const LAMP_GREEN := preload("res://assets/hud/lamp_green.png")
const LAMP_RED := preload("res://assets/hud/lamp_red.png")

## Lampki kolumny: "prestage", "stage", "amber0".."amber2", "green", "red".
var _lamps: Array[Dictionary] = [{}, {}]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layout: Dictionary = (load("res://assets/hud/tree.json") as JSON).data
	var bg := TextureRect.new()
	bg.texture = TREE_TEX
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	custom_minimum_size = TREE_TEX.get_size()
	size = custom_minimum_size
	var cols: Array = layout["columns_x"]
	for i in 2:
		var x := float(cols[i])
		_add_lamp(i, "prestage", LAMP_STAGE, Vector2(x, layout["prestage_y"]))
		_add_lamp(i, "stage", LAMP_STAGE, Vector2(x, layout["stage_y"]))
		var ambers: Array = layout["amber_y"]
		for k in ambers.size():
			_add_lamp(i, "amber%d" % k, LAMP_AMBER, Vector2(x, ambers[k]))
		_add_lamp(i, "green", LAMP_GREEN, Vector2(x, layout["green_y"]))
		_add_lamp(i, "red", LAMP_RED, Vector2(x, layout["red_y"]))
	reset()


func _add_lamp(column: int, lamp_name: String, tex: Texture2D, pos: Vector2) -> void:
	var r := TextureRect.new()
	r.texture = tex
	r.position = pos
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	_lamps[column][lamp_name] = r


func reset() -> void:
	for col in _lamps:
		for lamp in col.values():
			lamp.visible = false


## Zapala wybrane lampki kolumny (0 = gracz, 1 = rywal); pozostałe gasi.
## [param amber] to numer zapalonej lampy żółtej (0..2) albo -1.
func set_column(column: int, prestage: bool, stage: bool, amber: int, green: bool, red: bool) -> void:
	var col: Dictionary = _lamps[column]
	col["prestage"].visible = prestage
	col["stage"].visible = stage
	for k in 3:
		col["amber%d" % k].visible = amber == k
	col["green"].visible = green
	col["red"].visible = red
